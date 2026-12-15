#!/usr/bin/env python3
"""Synthetic evidence only. No disk image, macOS or device required."""
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from audit_rc7 import CASES, audit, windows


def sample():
    blocks = []
    for case in CASES:
        pal = " pal " in case
        count, region, hz = (3122, "pal", 50) if pal else (3600, "ntsc", 60)
        total = 2992307 if pal else 2877389
        mode = ("AUDIO_ROUTE_PASS defaultUnchanged=1\nAUDIO_STUDIO_PASS muted=1 exact=1 raw4Samples=400 capturedFrames=100"
                if case.startswith("studio") else "AUDIO_SPATIAL_PASS renderer=HRTF HQ raw4Aligned=1 muted=1")
        blocks.append(f"""BEGIN {case}
AUDIO_BACKEND ARK Original
PASS: actual game pause overlay, frozen field, audio queue flush and resume
AUDIO_GUI_SMOKE engine=rc1 neoRetired={48082410 if pal else 46082650} nonzero={2277756 if pal else 2227298} gamePrompt={978 if pal else 1116} pause=true frame={count} pcm={total} scheduled={total} completed={total-100} coreDrops=0 errors=0 rejected=0 peak=3997
REALTIME_RACE inputs=31 valid={1999 if pal else 2262} timing={region}
D12_RUNTIME Output SDR | visible true | drawable 640x480 | headroom 1.0
REALTIME_DISPLAY timing={region} fields={hz} render=110 target=120 samples=60 overlay=true
AUDIO_BUFFER_PASS profile=lowLatency prefill=1600 target=2400 observedCompleted={total-100} meanPendingMs=45 empty=1
{mode}
AUDIO_AV_PASS packets={count} pcm={total} completed={total-100} discarded=100 pending=0 faults=0 maxSampleError=0 resumes=1 retired=1
REALTIME_GATE passed=true
PASS {case} exit 0""")
    return "\n".join(blocks) + "\nPASS RC7 3/3\n"


class Evidence(unittest.TestCase):
    def test_cli_visibility_and_errors(self):
        with tempfile.TemporaryDirectory() as root:
            log = Path(root) / "races.log"
            cmd = [sys.executable, "-B", str(Path(__file__).with_name("audit_rc7.py")), str(log)]
            log.write_text(sample().replace("visible true", "visible false", 1))
            self.assertEqual(subprocess.run(cmd, capture_output=True).returncode, 0)
            strict = subprocess.run(cmd + ["--require-visible"], capture_output=True, text=True)
            self.assertEqual(strict.returncode, 1)
            self.assertIn("visibleAtEnd=False cadence=True", strict.stdout)
            log.write_text(sample().split("PASS RC7")[0])
            self.assertEqual(subprocess.run(cmd, capture_output=True).returncode, 2)

    def test_old_cpu_label(self):
        self.assertEqual(audit(sample()), audit(sample().replace("neoRetired", "rc1Retired")))

    def test_window(self):
        log = sample()
        for region, end, nominal in [("pal", 3122, 50.08), ("ntsc", 3600, 60.05)]:
            marker = f"REALTIME_DISPLAY timing={region}"
            log = log.replace(marker, (
                f"D13_WINDOW start=800 end={end} stable=true visible=200 hidden=0 focused=0 "
                "hiddenSamples=0 changes=0 resets=0 screens=0 resized=false submitted=200 "
                "callbacks=195 valid=190 zero=5 invalid=0 unobserved=5 intervals=189 "
                "coverageOK=true p50ms=8.33 p95ms=16.67\n"
                f"D13_GATES engine=rc1 nominal={nominal} rateOK=true audioOK=true recent=5\n"
                + marker))
        self.assertEqual(len(audit(log)), 3)
        self.assertEqual([r[2] for r in windows(log)], [[], [], []])
        for before, after, issue in [("hiddenSamples=0", "hiddenSamples=1", "window"),
                                     ("coverageOK=true", "coverageOK=false", "coverage"),
                                     ("end=3600", "end=1120", "field-window"),
                                     ("resized=false", "resized=true", "window")]:
            self.assertIn(issue, next(windows(log.replace(before, after)))[2])
        reset = log.replace("visible=200", "visible=320").replace("resets=0", "resets=3")
        self.assertEqual(next(windows(reset))[2], ["window", "coverage"])
        for bad in [sample(), log.replace("visible=200", "visible=199"),
                    log.replace("callbacks=195", "callbacks=196")]:
            with self.assertRaises(ValueError):
                list(windows(bad))

    def test_segments(self):
        import contextlib
        import io
        from audit_rc7 import segments
        log = sample()
        for region, end, seconds, hz in [("pal", 3122, 12, 50), ("ntsc", 3600, 10, 60)]:
            marker = f"REALTIME_DISPLAY timing={region}"
            log = log.replace(marker, (
                f"D13_WINDOW resets=851\nRC7_SEGMENT invalid=851 stale=0 lastReset=1800 "
                f"start={end-600} end={end} seconds={seconds} hz={hz} samples=601 "
                "hidden=0 resized=false changed=false screen=false stable=true\n" + marker))
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(list(segments(log)), [True] * 3)
            self.assertFalse(next(segments(log.replace("stable=true", "stable=false"))))
            for bad in ["hidden=1", "seconds=0", "hz=nan", "end=3599", "changed=true"]:
                key = bad.split("=")[0]
                import re
                with self.assertRaises(ValueError):
                    next(segments(re.sub(key + r"=\S+", bad, log, count=1)))

    def test_records(self):
        rows = audit(sample())
        self.assertEqual(len(rows), 3)
        self.assertEqual(rows[1], (2992307, 2992207, 50, 45, 1, True, True))

    def test_visibility_independent(self):
        rows = audit(sample().replace("visible true", "visible false"))
        self.assertEqual(rows[0][-2:], (False, True))

    def test_display_failure_preserves_accounting(self):
        s = sample().replace("fields=60", "fields=40", 1).replace("passed=true", "passed=false", 1)
        s = s.replace(f"PASS {CASES[0]} exit 0", f"FAIL {CASES[0]} exit 8").replace("PASS RC7 3/3", "FAIL RC7 2/3")
        self.assertEqual(audit(s)[0], (2877389, 2877289, 40, 45, 1, True, False))

    def test_invalid_evidence(self):
        for before, after in [("neoRetired=", "rc1Retired=46082650 neoRetired="),
                ("46082650", "46082651"), ("valid=2262", "valid=2200"), ("nonzero=2227298", "nonzero=0"),
                ("PASS: actual game", "GUI fault:"), ("target=2400", "target=12"),
                ("target=120", "target=inf"), ("discarded=100", "discarded=0"), ("pending=0", "pending=1"),
                ("fields=60", "fields=nan"), ("fields=50", "fields=27"), ("peak=3997", "peak=5900"),
                ("raw4Samples=400", "raw4Samples=401"), ("raw4Aligned=1", "raw4Aligned=0"),
                ("engine=rc1", "engine=t3"), ("visible true", "visible ?"), ("exit 0", "exit 8"),
                ("passed=true", "passed=false"), ("faults=0", "faults=0 faults=0"),
                ("BEGIN ", "MISSING "), ("3/3", "1/3"), ("retired=1", "retired=0")]:
            with self.subTest(before=before), self.assertRaises(ValueError):
                audit(sample().replace(before, after, 1))


if __name__ == "__main__":
    unittest.main()
