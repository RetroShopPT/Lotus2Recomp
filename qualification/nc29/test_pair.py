"""Synthetic tests for the read-only, two-stage audit."""
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import pair


SAMPLES = [
    "NC_FLOW field=2260 port=1 ready=1.010 accepted=1.011",
    "NC_FLOW field=2261 port=2 ready=2.002 accepted=2.003",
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
