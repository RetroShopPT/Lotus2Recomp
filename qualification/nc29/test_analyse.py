"""Synthetic tests for the NC-29 time aggregation and failure paths."""
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import analyse


class TimingTests(unittest.TestCase):
    def setUp(self):
        directory=tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.log=Path(directory.name)/"test.log"

    def write(self, no_time=0):
        lines=["NC_COMPAT version=29"]
        # Unequal frame spacing makes quantiles observable.
        for n in range(20):
            field=analyse.START+round(n*(analyse.END-analyse.START)/19)
            port=10+2*n
            end=0 if n<no_time else port+0.030
            lines.append(f"NC_PRESENT field={field} port={port} submit={port+0.001*(n+1)} end={end}")
            lines.append(f"NEO_FPS field={field} time={port} rendered={120*n} "
                         f"repeated={20*n} target=60 interpolated=0")
        self.log.write_text("\n".join(lines)+"\n")

    @patch.object(analyse.realtime,"check")
    def test_present(self, check):
        self.write(1)
        result=analyse.windowed(self.log,"29")
        self.assertTrue(result["cadence_passed"])
        self.assertEqual(result["render_fps"],60)
        self.assertEqual(result["nonrepeat_fps"],50)
        self.assertEqual(result["port_to_preencode_ms"]["p95"],19)
        self.assertEqual(result["port_to_present_ms"]["p50"],30)
        self.assertEqual(result["valid_presentations"],19)
        self.assertTrue(check.call_args.kwargs["require_stage"])

    @patch.object(analyse.realtime,"check")
    def test_zero_and_cadence(self, check):
        self.write(20)
        check.side_effect=ValueError("cadence outside tolerance")
        result=analyse.windowed(self.log,"29")
        self.assertFalse(result["cadence_passed"])
        self.assertIsNone(result["port_to_present_ms"])
        self.assertEqual(result["valid_presentations"],0)
        self.assertEqual(result["port_to_preencode_ms"]["n"],20)

    @patch.object(analyse.realtime,"check")
    def test_incomplete(self, check):
        self.write(2)
        self.assertIsNone(analyse.windowed(self.log,"29")["port_to_present_ms"])
        with self.assertRaises(ValueError):
            analyse.windowed(self.log,"28")
        check.side_effect=ValueError("stage banner or input stream diverged")
        with self.assertRaises(ValueError):
            analyse.windowed(self.log,"29")

    @patch.object(analyse.realtime,"check")
    def test_duplicate(self, check):
        self.write()
        with self.log.open("a") as stream:
            stream.write("NC_PRESENT field=2260 port=5 submit=6 end=7\n")
        with self.assertRaises(ValueError):
            analyse.windowed(self.log,"29")

    @patch.object(analyse,"START",1)
    @patch.object(analyse,"END",3)
    def test_flow(self):
        rows=[dict(field=n,queued=q,port=q+.001,ready=q+.005,accepted=q+.007)
              for n,q in enumerate([1.,1.02,2.4],1)]
        result=analyse.flow_stats(rows)
        self.assertEqual(result["worker"]["p95"],4)
        self.assertEqual(result["main_handoff"]["p50"],2)
        self.assertEqual(result["between_packets"]["max"],1373)
        self.assertEqual(result["between_packets"]["over_50ms"],1)
        self.assertEqual(result["between_packets"]["worst_field"],3)
        with self.assertRaises(ValueError):
            analyse.flow_stats(rows[1:])
        rows[1]["queued"]=1.002
        with self.assertRaises(ValueError):
            analyse.flow_stats(rows)
        rows[1]["queued"]=1.02
        rows[1]["accepted"]=float("nan")
        with self.assertRaises(ValueError):
            analyse.flow_stats(rows)

    def test_offscreen(self):
        summary=("faithful firstFinish=14783 finishFields=305 commands=e8e03d28bfc2e6c\n"
                 "faithful pal fields=15300 valid=13956 dropped=0 inputs=23 retired=219024896\n")
        rows=[f"NC_GPU {n} {n} {n+.002} {n+.003} 0.6\n"
              for n in range(analyse.START,analyse.END+1)]
        self.log.write_text("".join(rows)+summary)
        result=analyse.offscreen(self.log,"28")
        self.assertEqual(result["port_to_rgba_ms"]["p95"],2.0)
        self.assertEqual(result["port_to_metal_done_ms"]["p50"],3.0)
        self.log.write_text("".join(rows[1:])+summary)
        with self.assertRaises(ValueError):
            analyse.offscreen(self.log,"28")


if __name__=="__main__":
    unittest.main()
