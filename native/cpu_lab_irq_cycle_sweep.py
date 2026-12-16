#!/usr/bin/env python3
"""Independent, original synthetic IPL3 comparison at absolute guest-cycle thresholds.

This is a scheduler/API experiment only. It does NOT prove hardware-accurate
interrupt timing or select a correct emulator. No game image is required.
"""
from __future__ import annotations

import argparse
import re
import subprocess


def decode(log: str, prefix: str) -> dict[str, str]:
    lines = [line for line in log.splitlines() if line.startswith(prefix + " ")]
    if len(lines) != 1:
        raise AssertionError(f"Expected exactly one {prefix}, got {len(lines)}")
    return dict(re.findall(r"(\w+)=([0-9a-f]+)", lines[0]))


def run(executable: str, threshold: int) -> tuple[dict[str, str], ...]:
    result = subprocess.run([executable, f"irqcycle:{threshold}"],
                            capture_output=True, check=True, text=True)
    return tuple(decode(result.stdout, tag)
                 for tag in ("IRQ_ASSERT", "IRQ_ENTRY", "RESULT"))


def compare(musashi: str, moira: str) -> None:
    thresholds = tuple(range(0, 321, 16)) + (100, 112)
    differing_pc = matching_entry_cycle = 0
    max_entry_delta = 0
    for threshold in thresholds:
        ma, me, mr = run(musashi, threshold)
        oa, oe, or_ = run(moira, threshold)
        assert ma == oa, (threshold, "same host cycle / PC required", ma, oa)
        assert mr == or_, (threshold, "same final CPU state & MMIO digest required", mr, or_)
        assert int(ma["cycle"]) >= threshold, (threshold, ma)
        assert int(me["cycle"]) >= int(ma["cycle"]), (threshold, ma, me)
        assert int(oe["cycle"]) >= int(oa["cycle"]), (threshold, oa, oe)
        assert me["savedpc"] != oe["savedpc"], (threshold, me, oe)
        assert mr["writes"] == "20" and mr["d0"] == "00000013" and mr["d1"] == "00000001"
        differing_pc += int(me["savedpc"] != oe["savedpc"])
        matching_entry_cycle += int(me["cycle"] == oe["cycle"])
        max_entry_delta = max(max_entry_delta, abs(int(me["cycle"]) - int(oe["cycle"])))
    print(f"PASS CPU Lab C06: {len(thresholds)} synthetic IPL3 thresholds, identical requested"
          f" host cycles/PC and final D0/D1/MMIO hashes")
    print(f"Recorded saved-PC divergence: {differing_pc}/{len(thresholds)} thresholds;")
    print(f"matching reported IRQ entry host cycles: {matching_entry_cycle}/{len(thresholds)};"
          f" maximum absolute entry-cycle delta: {max_entry_delta}")
    print("NOTE: instruction-boundary scheduling is not mid-instruction polling or physical timing")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("musashi")
    parser.add_argument("precise_moira")
    args = parser.parse_args()
    compare(args.musashi, args.precise_moira)


if __name__ == "__main__":
    main()
