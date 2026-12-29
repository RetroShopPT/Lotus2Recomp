"""Synthetic tests for the read-only, two-stage audit."""
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import pair


SAMPLES = [
    "NC_FLOW field=2260 queued=0.999 port=1 ready=1.010 accepted=1.011",
    "NC_FLOW field=2261 queued=1.999 port=2 ready=2.002 accepted=2.003",
    "NC_PRESENT field=2261 port=2 submit=2.008 end=2.040",
    "NC_PRESENT field=2260 port=1 submit=1.015 end=1.020",
]


class PairTests(unittest.TestCase):
    def test_same_sample(self):
        peaks = pair.breakdown(SAMPLES, True)
        self.assertEqual(peaks["preencode"]["total"], 15)
        self.assertEqual(peaks["presentation"], dict(worker=2, main_handoff=1,
                         accepted_to_preencode=5, preencode_to_present=32, total=40))
        self.assertNotIn("presentation", pair.breakdown(SAMPLES, False))

    def test_draw_split_on_same_sample(self):
        rows = SAMPLES + [
            "NC_DRAW field=2260 begin=1.012 acquired=1.014 submitted=1.016",
            "NC_DRAW field=2261 begin=2.004 acquired=2.007 submitted=2.041",
        ]
        peak = pair.breakdown(rows, True)["presentation"]
        self.assertEqual(peak, dict(worker=2, main_handoff=1, accepted_to_draw=1,
                                   drawable_acquire=3, acquired_to_preencode=1,
                                   preencode_to_present=32, total=40))
        with self.assertRaises(ValueError):
            pair.breakdown(rows[:-1], True)
        with self.assertRaises(ValueError):
            pair.breakdown(rows[:-1] + [rows[-1].replace("2.004", "2.002")], True)

    def test_acquisition_intersections(self):
        rows = [
            "NC_FLOW field=2260 queued=1 port=1 ready=1.01 accepted=1.02",
            "NC_FLOW field=2261 queued=1.10 port=1.11 ready=1.12 accepted=1.13",
            "NC_FLOW field=2262 queued=1.20 port=1.21 ready=1.29 accepted=1.30",
            "NC_FLOW field=2263 queued=1.31 port=1.32 ready=1.33 accepted=1.34",
        ]
        legacy = pair.stall_stats(rows)
        self.assertNotIn("long_wait_acquire_seconds", legacy)
        rows.extend(["NC_DRAW field=2260 begin=1.07 acquired=1.11",
                     "NC_DRAW field=2261 begin=1.16 acquired=1.22",
                     "NC_DRAW field=2262 begin=1.30 acquired=1.36"])
        s = pair.stall_stats(rows)
        self.assertEqual(s["seconds"], dict(worker=.1, main_handoff=.03,
                                           between_packets=.16, dispatch_to_port=.03))
        self.assertEqual(s["over_50ms"], 3)
        self.assertEqual(s["longest_part_over_50ms"]["between_packets"], 2)
        self.assertEqual(s["longest_part_over_50ms"]["worker"], 1)
        self.assertEqual(s["long_waits"], 2)
        self.assertEqual(s["long_wait_seconds"], .15)
        self.assertEqual(s["long_wait_acquire_seconds"], .07)
        self.assertEqual(s["acquisitions_over_50ms"], 2)

    def test_clock_mismatch(self):
        for bad in ("port=1.001 submit=1.015", "port=1 submit=1.009"):
            with self.assertRaises(ValueError):
                pair.breakdown(SAMPLES + ["NC_PRESENT field=2260 " + bad + " end=1.020"], True)

    @patch.object(pair, "windowed")
    def test_pair_gate_and_session_integrity(self, analyse):
        with tempfile.TemporaryDirectory() as tmp:
            directory = Path(tmp)
            state = directory / "visible.json"
            state.write_text('{"state":"waiting"}')
            with self.assertRaises(ValueError):
                pair.audit(directory)
            analyse.assert_not_called()
            runs = {}
            for v in ("28", "29"):
                (directory / ("visible" + v + ".log")).write_text("\n".join(SAMPLES))
                runs[v] = dict(version=v, exit=0, first=2260, last=14783, guest_hz=50,
                               render_fps=59, cadence_passed=True, valid_presentations=2,
                               below_50_fps=0, fps_intervals=250, flow_ms={},
                               port_to_present_ms=dict(p50=20, p95=40, p99=40, max=40))
            state.write_text(json.dumps(dict(state="finished", results=runs)))
            analyse.side_effect = lambda log, v: dict(runs[v])
            self.assertEqual(pair.audit(directory)["presentation_difference_ms"]["p95"], 0)
            runs["28"]["port_to_present_ms"] = None
            self.assertIsNone(pair.audit(directory)["presentation_difference_ms"])
            runs["28"]["render_fps"] = 54
            with self.assertRaises(ValueError):
                pair.audit(directory)


if __name__ == "__main__":
    unittest.main()
