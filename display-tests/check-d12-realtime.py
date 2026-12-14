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
    args = parser.parse_args()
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
               "--display-filter=nearest", "--fps=120", str(reference)]
    all_ok = True
    for name, edr, direct, expected in (
        ("sdr", "0", "0", "SDR"),
        ("edr-reference", "1", "0", "EDR-reference"),
        ("edr-direct", "1", "1", "EDR-direct"),
    ):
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
                                "D9_RUNTIME", "D12_RUNTIME", "D10_RUNTIME", "Preview failed:")):
                print(name + " " + line, flush=True)
        mode = next((line for line in lines if line.startswith("D12_RUNTIME ")), "")
        match = re.search(r"Output (\S+) \| changes (\d+) \| completed SDR (\d+) EDR reference (\d+) direct (\d+)", mode)
        count = int(match.group({"SDR":3, "EDR-reference":4, "EDR-direct":5}[expected])) if match else 0
        actual = match.group(1) if match else "unknown"
        passed = code == 0 and actual == expected and count > 0
        all_ok &= passed
        print(f"D12_COMPARE mode={name} exit={code} actual={actual} completed={count} workload_pass={passed} elapsed_s={time.monotonic()-started:.2f}", flush=True)
    return 0 if all_ok else 1

if __name__ == "__main__":
    sys.exit(main())
