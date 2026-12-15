#!/usr/bin/env python3
"""Run the muted private RC7 qualification serially. Never write game data."""
import argparse
import os
from pathlib import Path
import subprocess
import sys


def run(executable, media, mode, profile, region, race=False, evidence=False):
    args = [str(executable), "--cpu-rc1", "--windowed", "--" + region,
            "--buffer=" + profile, "--" + mode + "-audio-smoke-test"]
    if race:
        args.append("--realtime-race-test")
    if evidence:
        args.append("--paula-race-evidence")
    args.append(str(media))
    label = f"{mode} {profile} {region} {'race' if race else 'short'}"
    print("HOST_LOAD_1M", os.getloadavg()[0], flush=True)
    print("BEGIN", label, flush=True)
    env = os.environ.copy()
    env.pop("LOTUS_LEGACY_PAULA", None)
    if evidence:
        env["LOTUS_D7_PACING"] = "1"
    try:
        result = subprocess.run(args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                text=True, errors="replace", timeout=240 if race else 150, env=env)
    except subprocess.TimeoutExpired:
        print("TIMEOUT", label, flush=True)
        return False

    lines = result.stdout.splitlines()
    for line in lines:
        if line.startswith(("AUDIO_", "REALTIME_", "D12_RUNTIME", "RC7_SEGMENT", "D13_WINDOW", "D13_GATES", "GUI fault:", "PASS: actual game")):
            print(line, flush=True)
    required = ["AUDIO_BACKEND ARK Original", "AUDIO_GUI_SMOKE ", "AUDIO_BUFFER_PASS profile=" + profile + " ",
                "AUDIO_AV_PASS ", "PASS: actual game"]
    required += ["AUDIO_ROUTE_PASS ", "AUDIO_STUDIO_PASS "] if mode == "studio" else ["AUDIO_SPATIAL_PASS "]
    if race:
        required += ["REALTIME_RACE ", "REALTIME_DISPLAY "]
    ok = result.returncode == 0 and all(any(line.startswith(prefix) for line in lines) for prefix in required)
    print("PASS" if ok else "FAIL", label, "exit", result.returncode, flush=True)
    return ok


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("executable", type=Path)
    parser.add_argument("media", type=Path)
    parser.add_argument("--suite", choices=["all", "ntsc", "races", "spatial"], default="all")
    parser.add_argument("--evidence", action="store_true", help="Measure the post-resume window in muted races")
    args = parser.parse_args()
    if args.evidence and args.suite != "races":
        parser.error("--evidence requires --suite races")
    exe, media = args.executable.resolve(), args.media.resolve()
    if not exe.is_file() or not media.is_file():
        parser.error("Provide the native RC7 executable and a private reference disk.")
    cases = []
    if args.suite in ("ntsc", "all"):
        for i in range(3):
            profiles = ("classic", "lowLatency") if i % 2 == 0 else ("lowLatency", "classic")
            cases.extend(("studio", p, "ntsc-force", False) for p in profiles)
    if args.suite == "spatial":
        cases.extend(("spatial", "lowLatency", region, False) for region in ("pal", "ntsc-force"))
    if args.suite in ("races", "all"):
        cases.extend([("studio", "lowLatency", "ntsc-force", True),
                      ("spatial", "lowLatency", "pal", True),
                      ("spatial", "lowLatency", "ntsc-force", True)])
    passed = 0
    for case in cases:
        if run(exe, media, *case, evidence=args.evidence):
            passed += 1
    success = passed == len(cases)
    print("PASS" if success else "FAIL", f"RC7 {passed}/{len(cases)}")
    return 0 if success else 1


if __name__ == "__main__":
    sys.exit(main())
