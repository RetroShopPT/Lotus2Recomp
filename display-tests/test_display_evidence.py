"""Synthetic D12/D13 transcripts only. No app, display, framework or game required."""
import contextlib
import io
from pathlib import Path
import runpy
import subprocess
import sys
import unittest
from unittest.mock import patch

from display_evidence import assess


def sample(mode="SDR"):
    counts = {"SDR": (2050, 0, 0), "EDR-reference": (0, 2050, 0), "EDR-direct": (0, 0, 2050)}
    sdr, reference, direct = counts[mode]
    return [
        "AUDIO_GUI_SMOKE frame=1120 errors=0 coreDrops=0 rejected=0 pause=true engine=rc1",
        "D13_WINDOW start=800 end=1120 stable=true visible=200 hidden=0 focused=0 hiddenSamples=0 "
        "changes=0 resets=0 screens=0 resized=false submitted=200 callbacks=195 valid=190 zero=5 "
        "invalid=0 unobserved=5 intervals=189 coverageOK=true p50ms=8.333 p95ms=16.667",
        f"D12_RUNTIME Output {mode} | changes 1 | completed SDR {sdr} EDR reference {reference} "
        f"direct {direct} | visible true | drawable 1920x990 | headroom 1.0",
        "REALTIME_DISPLAY timing=enhanced target=120.0 render=102.05 fields=50.02 samples=20 overlay=true motionPairs=0",
        "D13_GATES engine=rc1 nominal=50.08 rateOK=true audioOK=true recent=5",
    ]


class EvidenceTests(unittest.TestCase):
    def test_exact_coverage_boundary_and_unfocused_window(self):
        self.assertEqual(assess(sample(), "rc1", 120), ([], "1920x990"))

    def test_fail_closed(self):
        changes = [
            ("valid=190", "valid=189", "coverage"),
            ("unobserved=5", "unobserved=4", "counters"),
            ("p95ms=16.667", "p95ms=nan", "intervals"),
            ("hiddenSamples=0", "hiddenSamples=1", "window"),
            ("visible true", "visible false", "window"),
            ("resets=0", "resets=1", "window"),
            ("screens=0", "screens=1", "window"),
            ("resized=false", "resized=true", "window"),
            ("rateOK=true", "rateOK=false", "cadence"),
            ("fields=50.02", "fields=44.84", "cadence"),
            ("fields=50.02", "fields=nan", "cadence"),
            ("end=1120", "end=1119", "field-window"),
            ("target=120", "target=60", "settings"),
            ("engine=rc1", "engine=musashi", "cpu"),
            ("coreDrops=0", "coreDrops=1", "audio-or-render"),
            ("D13_GATES", "OTHER", "malformed-or-missing"),
            ("valid=190", "valid=190 valid=190", "malformed-or-missing"),
        ]
        for old, new, expected in changes:
            with self.subTest(change=new):
                result, _ = assess([s.replace(old, new) for s in sample()], "rc1", 120)
                self.assertIn(expected, result)
        self.assertIn("malformed-or-missing", assess(sample() * 2, "rc1", 120)[0])

    def matrix(self, scenarios, strict=True, reverse=False):
        script = Path(__file__).with_name("check-d12-realtime.py")
        main = runpy.run_path(str(script))["main"]
        args = [str(script), "--executable", str(script), "--reference", str(script),
                "--sparkle-dir", str(script.parent)]
        if reverse:
            args.append("--reverse")
        if strict:
            args += ["--evidence", "--cpu", "rc1"]
        results = [s if isinstance(s, Exception) else subprocess.CompletedProcess([], s[0], "\n".join(s[1]))
                   for s in scenarios]
        output = io.StringIO()
        with patch.object(sys, "argv", args), patch.object(subprocess, "run", side_effect=results) as run:
            with contextlib.redirect_stdout(output):
                status = main()
        self.assertEqual(run.call_count, 3)
        for call in run.call_args_list:
            self.assertEqual("--display-evidence" in call.args[0], strict)
        return status, output.getvalue()

    def test_modes_exit_and_size(self):
        ok = [(0, sample(mode)) for mode in ("SDR", "EDR-reference", "EDR-direct")]
        self.assertEqual(self.matrix(ok)[0], 0)
        status, output = self.matrix(ok[::-1], reverse=True)
        self.assertEqual(status, 0)
        self.assertTrue(output.startswith("D13_HOST mode=edr-direct"))
        for failure, reason in [
            ((8, sample()), "exit-8"),
            ((0, sample("EDR-reference")), "output-path"),
            ((0, [s.replace("1920x990", "960x495") for s in sample()]), "drawable-mismatch"),
        ]:
            with self.subTest(reason=reason):
                status, output = self.matrix([failure] + ok[1:])
                self.assertEqual(status, 1)
                self.assertIn(reason, output)
        timeout = subprocess.TimeoutExpired("probe", 90, output=b"unparseable")
        status, output = self.matrix(ok[:1] + [timeout] + ok[2:])
        self.assertEqual(status, 1)
        self.assertIn("timeout", output)
        self.assertNotIn("drawable-mismatch", output)
        self.assertNotIn("output-path", output)
        legacy = [(0, [s for s in lines if not s.startswith("D13_")]) for _, lines in ok]
        self.assertEqual(self.matrix(legacy, strict=False)[0], 0)
        self.assertEqual(self.matrix(legacy)[0], 1)


if __name__ == "__main__":
    unittest.main()
