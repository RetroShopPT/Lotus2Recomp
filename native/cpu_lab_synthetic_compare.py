#!/usr/bin/env python3
"""Differential smoke tests on original synthetic 68000 code, no game assets."""
from __future__ import annotations

import argparse
import re
import subprocess


def run(executable: str, scenario: str):
    p = subprocess.run([executable, scenario], check=True, capture_output=True, text=True)
    lines = p.stdout.splitlines()
    steps = [dict(re.findall(r"(\w+)=([0-9a-f]+)", line)) for line in lines if line.startswith("STEP ")]
    result = next((dict(re.findall(r"(\w+)=([0-9a-f]+)", line)) for line in lines if line.startswith("RESULT ")), None)
    assert len(steps) == 80 and result is not None, "Missing trace or result"
    return steps, result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("musashi")
    parser.add_argument("precise_moira")
    args = parser.parse_args()

    pm, rm = run(args.musashi, "plain")
    po, ro = run(args.precise_moira, "plain")
    assert pm == po, "Uninterrupted instruction, state or cycle divergence"
    assert rm == ro, "Uninterrupted final state differs"
    assert rm["writes"] == "21" and rm["d0"] == "00000014", rm
    assert rm["d1"] == "00000000", rm
    print("PASS C05 plain: 80/80 identical per-step PC/SR/D0/D1/SP/cycles/MMIO and final write hash")

    im, rim = run(args.musashi, "irq")
    io, rio = run(args.precise_moira, "irq")
    assert rim == rio, "IRQ final state, register or MMIO write hash differs"
    assert rim["writes"] == "20" and rim["d0"] == "00000013" and rim["d1"] == "00000001", rim
    assert im[8]["pc"] == "001102" and im[8]["cycles"] == "48", im[8]
    assert io[9]["pc"] == "001100" and io[9]["cycles"] == "44", io[9]
    assert io[10]["pc"] == "001102" and io[10]["cycles"] == "4", io[10]
    assert int(im[8]["cycles"], 10) == int(io[9]["cycles"], 10) + int(io[10]["cycles"], 10)
    # The IRQ signal was asserted at the same host API iteration but accepted
    # at different boundaries; saved PC is the most diagnostic state here.
    print("IRQ Musashi saved PC", im[8]["savedpc"], "Moira saved PC", io[9]["savedpc"])
    assert im[8]["savedpc"] != io[9]["savedpc"], "IRQ acceptance boundary was expected to differ"
    print("PASS C05 IRQ: equivalent final Dn and custom word-write hash; separate IRQ boundary, 48 combined cycles")
    print("WARNING: Host polling at execute(1) boundary is not a physical 68000 interrupt timing test")


if __name__ == "__main__":
    main()
