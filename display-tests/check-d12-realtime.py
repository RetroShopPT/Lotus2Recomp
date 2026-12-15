#!/usr/bin/env python3
"""Compare the three D12 output paths in the same private realtime workload.

The reference file stays local. A successful workload exit is not a
qualification of physical scanout or of an EDR panel's luminance.
"""
import argparse
import os
from pathlib import Path
import re
import subprocess
import sys
import time

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--executable", type=Path, required=True)
    parser.add_argument("--reference", type=Path, required=True)
    parser.add_argument("--sparkle-dir", type=Path, required=True)
    parser.add_argument("--evidence", action="store_true", help="Require a stable visible post-pause window and D11 timestamp coverage")
    parser.add_argument("--cpu", choices=("rc1", "musashi", "hybrid"))
    parser.add_argument("--fps", type=int, choices=(60, 120), default=120)
    parser.add_argument("--reverse", action="store_true", help="Run direct EDR first to check for order effects")
    args = parser.parse_args()
    if args.evidence:
        from display_evidence import assess
        if not args.cpu:
            parser.error("--evidence needs an explicit --cpu for reproducibility")
    exe = args.executable.resolve(strict=True)
    reference = args.reference.resolve(strict=True)
    sparkle = args.sparkle_dir.resolve(strict=True)
    if not exe.is_file() or not reference.is_file() or not sparkle.is_dir():
        parser.error("Expected an executable, a private reference file and a framework directory")
    common = dict(
        DYLD_FRAMEWORK_PATH=str(sparkle), LOTUS_LEGACY_PAULA="0",
        LOTUS_D7_BLOOM="0", LOTUS_D7_RADIUS="2", LOTUS_D7_MOTION="0",
        LOTUS_D7_PACING="1", LOTUS_D8_HALF_BLOOM="0",
        LOTUS_D8_REUSE_SCRATCH="1", LOTUS_D9_ADAPTIVE_BLOOM="0",
        LOTUS_D10_REALTIME_PROTECTION="0", LOTUS_D8_MASK="",
        LOTUS_D8_MASK_ROTATE="0",
    )
    command = [str(exe), "--realtime-display-test", "--ntsc-enhanced",
               "--no-smooth-motion", "--display-reuse", "--display-telemetry",
               "--display-filter=nearest", f"--fps={args.fps}", str(reference)]
    if args.cpu:
        command.insert(-1, "--cpu-" + args.cpu)
    if args.evidence:
        command.insert(-1, "--display-evidence")
    baseline_size = None
    all_ok = True
    modes = (
        ("sdr", "0", "0", "SDR"),
        ("edr-reference", "1", "0", "EDR-reference"),
        ("edr-direct", "1", "1", "EDR-direct"),
    )
    for name, edr, direct, expected in (reversed(modes) if args.reverse else modes):
        if args.evidence:
            print(f"D13_HOST mode={name} load1={os.getloadavg()[0]:.2f} logical_cpus={os.cpu_count()}", flush=True)
        env = os.environ.copy()
        env.update(common, LOTUS_D7_EDR=edr, LOTUS_D12_DIRECT_EDR=direct)
        started = time.monotonic()
        try:
            result = subprocess.run(command, env=env, stdout=subprocess.PIPE,
                                    stderr=subprocess.STDOUT, text=True, timeout=90)
            code, lines = result.returncode, result.stdout.splitlines()
        except subprocess.TimeoutExpired as e:
            code = 124
            output = e.stdout or b""
            if isinstance(output, bytes):
                output = output.decode(errors="replace")
            lines = output.splitlines()
        for line in lines:
            if line.startswith(("AUDIO_BACKEND", "AUDIO_GUI_SMOKE", "REALTIME_DISPLAY",
                                "D13_WINDOW", "D13_GATES", "D9_RUNTIME", "D12_RUNTIME", "D10_RUNTIME",
                                "D13_USAGE", "ARK qualification requires", "Preview failed:")):
                print(name + " " + line, flush=True)
        mode = next((line for line in lines if line.startswith("D12_RUNTIME ")), "")
        match = re.search(r"Output (\S+) \| changes (\d+) \| completed SDR (\d+) EDR reference (\d+) direct (\d+)", mode)
        count = int(match.group({"SDR":3, "EDR-reference":4, "EDR-direct":5}[expected])) if match else 0
        actual = match.group(1) if match else "unknown"
        passed = code == 0 and actual == expected and count > 0
        print(f"D12_COMPARE mode={name} exit={code} actual={actual} completed={count} workload_pass={passed} elapsed_s={time.monotonic()-started:.2f}", flush=True)
        if args.evidence:
            failures, size = assess(lines, args.cpu, args.fps)
            # An interrupted process can leave no drawable or output record.
            # Only compare observations that actually exist.
            if size is not None:
                if baseline_size is None:
                    baseline_size = size
                elif size != baseline_size:
                    failures.append("drawable-mismatch")
            if match and (actual != expected or not count):
                failures.append("output-path")
            elif not match and "malformed-or-missing" not in failures:
                failures.append("missing-output")
            if code:
                failures.append("timeout" if code == 124 else f"exit-{code}")
            passed = passed and not failures
            print(f"D13_COMPARE mode={name} cpu={args.cpu} fps={args.fps} size={size} "
                  f"pass={passed} issues={','.join(failures) or 'none'}", flush=True)
        all_ok &= passed
    return 0 if all_ok else 1

if __name__ == "__main__":
    sys.exit(main())
