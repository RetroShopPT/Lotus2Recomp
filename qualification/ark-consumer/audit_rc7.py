#!/usr/bin/env python3
"""Audit the three muted RC7 race records without reading private media."""
import argparse
import math
from pathlib import Path
import re
import sys

CASES = ("studio lowLatency ntsc-force race", "spatial lowLatency pal race",
         "spatial lowLatency ntsc-force race")


def one(lines, prefix):
    matches = [line for line in lines if line.startswith(prefix + " ")]
    if len(matches) != 1:
        raise ValueError(f"Expected one {prefix} record")
    return matches[0]


def fields(lines, prefix):
    items = re.findall(r"(\w+)=([^\s]+)", one(lines, prefix))
    if len(items) != len(dict(items)):
        raise ValueError(f"Duplicate key in {prefix}")
    return dict(items)


def check_case(label, lines):
    if (one(lines, "PASS: actual game") !=
            "PASS: actual game pause overlay, frozen field, audio queue flush and resume"
            or any(line.startswith("GUI fault:") for line in lines)):
        raise ValueError("Missing pause proof or GUI fault")
    gui = fields(lines, "AUDIO_GUI_SMOKE")
    clock = fields(lines, "AUDIO_AV_PASS")
    queue = fields(lines, "AUDIO_BUFFER_PASS")
    display = fields(lines, "REALTIME_DISPLAY")
    gate = fields(lines, "REALTIME_GATE")
    race = fields(lines, "REALTIME_RACE")
    visibility = re.findall(r"\| visible (true|false) \|", one(lines, "D12_RUNTIME"))
    if len(visibility) != 1:
        raise ValueError("Missing or ambiguous visibility sample")
    ntsc = "ntsc-force" in label
    region = "ntsc" if ntsc else "pal"
    target = 7159090 / 119210 if ntsc else 7093790 / 141648
    rate, render = float(display["fields"]), float(display["render"])
    pending, empty = float(queue["meanPendingMs"]), int(queue["empty"])
    pcm = int(clock["pcm"])
    completed = int(clock["completed"])
    # Frozen reference values from the original RC1 scripted run.
    # The host renamed the same CPU counter between 0.29 and 0.35.
    counters = [int(gui[k]) for k in ("rc1Retired", "neoRetired") if k in gui]
    if (counters != [46082650 if ntsc else 48082410]
            or int(gui["nonzero"]) != (2227298 if ntsc else 2277756)
            or int(gui["gamePrompt"]) != (1116 if ntsc else 978)
            or int(race["valid"]) != (2262 if ntsc else 1999)):
        raise ValueError(f"Different scripted RC1 workload in {label}")
    if not (one(lines, "AUDIO_BACKEND") == "AUDIO_BACKEND ARK Original"
            and gui["engine"] == "rc1" and gui["pause"] == "true"
            and int(gui["frame"]) == int(clock["packets"]) == (3600 if ntsc else 3122)
            and pcm == (2877389 if ntsc else 2992307)
            and pcm == int(gui["pcm"]) == int(gui["scheduled"])
            and completed == int(gui["completed"]) == int(queue["observedCompleted"])
            and 0 < completed <= pcm and completed + int(clock["discarded"]) == pcm
            and all(int(gui[k]) == 0 for k in ("coreDrops", "errors", "rejected"))
            and all(int(clock[k]) == 0 for k in ("pending", "faults", "maxSampleError"))
            and clock["resumes"] == clock["retired"] == "1"
            and queue["profile"] == "lowLatency" and 0 <= pending <= 120
            and 0 < int(queue["prefill"]) <= int(queue["target"]) <= 5760
            and 0 < int(gui["peak"]) <= 5760 and empty >= 0):
        raise ValueError(f"Invalid audio accounting in {label}")
    if label.startswith("studio"):
        capture = fields(lines, "AUDIO_STUDIO_PASS")
        if not (capture["muted"] == capture["exact"] == "1"
                and int(capture["raw4Samples"]) == 4 * int(capture["capturedFrames"]) > 0
                and fields(lines, "AUDIO_ROUTE_PASS")["defaultUnchanged"] == "1"):
            raise ValueError("Invalid capture or route")
    elif not re.fullmatch(r"AUDIO_SPATIAL_PASS renderer=HRTF HQ raw4Aligned=1 muted=1",
                          one(lines, "AUDIO_SPATIAL_PASS")):
        raise ValueError("HRTF HQ alignment not confirmed")
    if not (race["timing"] == display["timing"] == region and race["inputs"] == "31"
            and all(math.isfinite(x) for x in (rate, render))):
        raise ValueError("Wrong race fixture or invalid rate")
    ceiling = float(display["target"])
    if not (math.isfinite(ceiling) and ceiling > 0 and int(display["samples"]) >= 3
            and display["overlay"] in ("true", "false")):
        raise ValueError("Invalid display sample")
    expected = (abs(rate-target) < 3 and 5 < render <= ceiling+5 and display["overlay"] == "true")
    passed = gate["passed"] == "true"
    verdict = ("PASS " + label + " exit 0") if passed else ("FAIL " + label + " exit 8")
    if (gate["passed"] not in ("true", "false") or [line for line in lines if line.startswith(("PASS ", "FAIL ")) and " exit " in line] != [verdict]
            or passed != expected):
        raise ValueError("Inconsistent display result")
    return (pcm, completed, rate, pending, empty, visibility[0] == "true", passed)


def audit(text):
    blocks = re.split(r"^BEGIN ", text, flags=re.M)[1:]
    labels = [b.splitlines()[0] for b in blocks]
    if tuple(labels) != CASES:
        raise ValueError("Use a single complete --suite races log in the original order")
    rows = [check_case(label, b.splitlines()[1:]) for label, b in zip(labels, blocks)]
    count = sum(row[-1] for row in rows)
    verdict = ("PASS" if count == 3 else "FAIL") + f" RC7 {count}/3"
    if text.strip().splitlines()[-1] != verdict:
        raise ValueError("Missing or inconsistent final result")
    return rows


def windows(text):
    """Call only after validating the ordered audio cases with audit()."""
    import runpy
    assess = runpy.run_path(str(Path(__file__).resolve().parents[2] /
                                "display-tests/display_evidence.py"))["assess"]
    for label, block in zip(CASES, re.split(r"^BEGIN ", text, flags=re.M)[1:]):
        lines = block.splitlines()[1:]
        ntsc = "ntsc-force" in label
        failures, size = assess(lines, "rc1", 120, timing="ntsc" if ntsc else "pal",
                                end=3600 if ntsc else 3122)
        if "malformed-or-missing" in failures or "counters" in failures:
            raise ValueError(f"Bad presentation evidence for {label}")
        w = fields(lines, "D13_WINDOW")
        yield (size, w, failures)


def segments(text):
    # This optional diagnosis never overrides a failed whole-window audit.
    for label, block in zip(CASES, re.split(r"^BEGIN ", text, flags=re.M)[1:]):
        lines = block.splitlines()[1:]
        seg = fields(lines, "RC7_SEGMENT")
        resets = int(fields(lines, "D13_WINDOW")["resets"])
        ntsc = "ntsc-force" in label
        end = 3600 if ntsc else 3122
        seconds, hz = float(seg["seconds"]), float(seg["hz"])
        invalid, stale, last = (int(seg[k]) for k in ("invalid", "stale", "lastReset"))
        samples, hidden = int(seg["samples"]), int(seg["hidden"])
        flags = [seg[k] for k in ("resized", "changed", "screen", "stable")]
        if not (int(seg["end"]) == end and int(seg["start"]) == end - 600 and
                0 < seconds < 240 and math.isclose(hz, 600 / seconds) and
                min(invalid, stale, last, resets) >= 0 and last <= end and
                0 <= hidden <= samples and all(x in ("true", "false") for x in flags)):
            raise ValueError(f"Bad segment for {label}")
        stable = flags[-1] == "true"
        if stable and (samples < 600 or hidden or last > end - 600 or "true" in flags[:-1]):
            raise ValueError("Inconsistent segment stability")
        nominal = 7159090 / 119210 if ntsc else 7093790 / 141648
        print(f"{label} invalid={invalid} stale={stale} observedResets={resets} lastReset={last} "
              f"segmentHz={hz:.3f} stable={stable}")
        yield stable and abs(hz - nominal) < 3


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path)
    parser.add_argument("--require-visible", action="store_true", help="Require a visible final window sample")
    parser.add_argument("--require-window", action="store_true",
                        help="Require stable post-resume visibility and D13 timestamp coverage at 120 Hz")
    parser.add_argument("--segments", action="store_true", help="Also check the final 600 fields")
    options = parser.parse_args()
    try:
        log = options.log.read_text()
        rows = audit(log)
        reports = list(windows(log)) if options.require_window or options.segments else []
        results = list(segments(log)) if options.segments else []
    except (OSError, KeyError, ValueError, IndexError) as error:
        print("Invalid evidence", error, file=sys.stderr)
        return 2
    for label, (pcm, done, hz, ms, empty, visible, passed) in zip(CASES, rows):
        print(f"{label} pcm={pcm} completed={done} discarded={pcm-done} fieldsHz={hz:.3f} "
              f"pendingMs={ms:.3f} empty={empty} visibleAtEnd={visible} cadence={passed}")
    for label, (size, w, failures) in zip(CASES, reports):
        print(f"{label} drawable={size} visible={w['visible']} hidden={w['hidden']} "
              f"resets={w['resets']} lastGenerationValid={w['valid']}/{w['submitted']} "
              f"p95ms={w['p95ms']} issues={','.join(failures) or 'none'}")
    return int(not all(results) or any(r[2] for r in reports) or any(not row[-1] or (options.require_visible and not row[-2]) for row in rows))


if __name__ == "__main__":
    sys.exit(main())
