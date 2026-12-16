#!/usr/bin/env python3
"""Purely synthetic compile-time Moira compatibility differential, no Lotus assets.

Checks whether Moira COMPATIBILITY=MUSASHI changes the observable 68000
instruction/IRQ behavior of our C05/C06 API fixture. This is not a hardware
fidelity test or a general Moira compatibility certification.
"""
from __future__ import annotations

import argparse
import re
import subprocess


def run(executable: str, scenario: str) -> list[str]:
    p = subprocess.run([executable, scenario], capture_output=True, text=True, check=True)
    lines = p.stdout.splitlines()
    if len([line for line in lines if line.startswith("STEP ")]) != 80:
        raise AssertionError(f"Incomplete CPU test: {scenario}")
    if not any(line.startswith("RESULT ") for line in lines):
        raise AssertionError("Missing final CPU/MMIO state")
    return lines


def find(lines: list[str], prefix: str) -> dict[str, str]:
    matches = [line for line in lines if line.startswith(prefix + " ")]
    if len(matches) != 1:
        raise AssertionError(f"Expected exactly one {prefix}, got {len(matches)}")
    return dict(re.findall(r"(\w+)=([0-9a-f]+)", matches[0]))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("musashi")
    parser.add_argument("moira_default_precise")
    parser.add_argument("moira_musashi_compat_precise")
    args = parser.parse_args()

    cases = ("plain", "irq") + tuple(f"irqcycle:{t}" for t in (tuple(range(0, 321, 16)) + (100, 112)))
    saved_pc_gaps = 0
    equal_moira_traces = 0
    for scenario in cases:
        a = run(args.musashi, scenario)
        b = run(args.moira_default_precise, scenario)
        c = run(args.moira_musashi_compat_precise, scenario)
        if b != c:
            first = next((i for i, (x, y) in enumerate(zip(b, c)) if x != y), None)
            raise AssertionError(f"Moira compile-time compatibility changes trace in {scenario} at {first}")
        equal_moira_traces += 1
        if find(a, "RESULT") != find(b, "RESULT"):
            raise AssertionError(f"Musashi/Moira final synthetic CPU/MMIO mismatch {scenario}")
        if scenario.startswith("irqcycle:"):
            ma = find(a, "IRQ_ASSERT")
            mb = find(b, "IRQ_ASSERT")
            if ma != mb:
                raise AssertionError(f"Different IPL3 request cycle/PC {scenario}")
            ea = find(a, "IRQ_ENTRY")
            eb = find(b, "IRQ_ENTRY")
            if ea["savedpc"] == eb["savedpc"]:
                raise AssertionError(f"Expected C06 exception-frame PC divergence {scenario}")
            saved_pc_gaps += 1
    assert saved_pc_gaps == 23 and equal_moira_traces == 25
    print("PASS C07: 25/25 original synthetic traces identical between Moira precise DEFAULT and MUSASHI compatibility")
    print("PASS C07: 23/23 IRQ saved-PC differences from Musashi remain; final CPU/MMIO state still agrees")
    print("NOTE: compile-time compatibility is not an IRQ-acceptance adapter or hardware oracle")


if __name__ == "__main__":
    main()
