#!/usr/bin/env python3
"""Compare local-only CPU Lab MMIO traces; never publish game-derived logs."""
from __future__ import annotations

import argparse
from collections import Counter
from dataclasses import dataclass
from difflib import SequenceMatcher
from pathlib import Path


@dataclass(frozen=True)
class Mmio:
    frame: int
    tick: int
    reg: int
    write: int
    value: int
    pc: int | None = None
    sr: int | None = None
    irq: int | None = None
    step: int | None = None

    @property
    def semantic(self) -> tuple[int, int, int, int]:
        return self.frame, self.reg, self.write, self.value


def parse_line(line: str) -> Mmio | None:
    fields = line.strip().split()
    if not fields or fields[0] != "MMIO":
        return None
    if len(fields) not in (6, 10):
        raise ValueError(f"MMIO line must have 6 or 10 fields: {len(fields)}")
    frame, tick, reg, write, value = fields[1:6]
    result = dict(frame=int(frame), tick=int(tick), reg=int(reg, 16),
                  write=int(write), value=int(value, 16))
    if result["write"] not in (0, 1) or not 0 <= result["reg"] < 0x200:
        raise ValueError("Invalid MMIO write flag or register offset")
    if len(fields) == 10:
        tags = {}
        for item in fields[6:]:
            name, sep, val = item.partition("=")
            if not sep or name in tags:
                raise ValueError("Malformed/duplicate MMIO field")
            tags[name] = val
        if set(tags) != {"pc", "sr", "irq", "step"}:
            raise ValueError("Missing or unknown MMIO context field")
        result.update(pc=int(tags["pc"], 16), sr=int(tags["sr"], 16),
                      irq=int(tags["irq"]), step=int(tags["step"]))
    return Mmio(**result)


def read_trace(path: Path) -> tuple[list[Mmio], list[str]]:
    events: list[Mmio] = []
    irqs: list[str] = []
    for number, line in enumerate(path.read_text().splitlines(), 1):
        try:
            event = parse_line(line)
        except ValueError as exc:
            raise ValueError(f"{path.name}:{number}: {exc}") from exc
        if event is not None:
            events.append(event)
        elif line.startswith("IRQ "):
            irqs.append(line)
    if not events:
        raise ValueError(f"No MMIO records in {path.name}")
    return events, irqs


def analyze(a: list[Mmio], b: list[Mmio]) -> dict:
    sa = [x.semantic for x in a]
    sb = [x.semantic for x in b]
    matcher = SequenceMatcher(None, sa, sb, autojunk=False)
    opcodes = matcher.get_opcodes()
    first = next((entry for entry in opcodes if entry[0] != "equal"), None)
    shared = sum(x[2] - x[1] for x in opcodes if x[0] == "equal")
    # The per-frame tick is an instruction-boundary timestamp, not bus timing.
    deltas = [a[i].tick - b[j].tick
              for kind, i0, i1, j0, j1 in opcodes if kind == "equal"
              for i, j in zip(range(i0, i1), range(j0, j1))]
    counts_a = Counter(sa)
    counts_b = Counter(sb)
    return {
        "first": first,
        "common_ordered": shared,
        "only_a": sum((counts_a - counts_b).values()),
        "only_b": sum((counts_b - counts_a).values()),
        "matched_tick_delta_range": (min(deltas), max(deltas)) if deltas else None,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("musashi", type=Path)
    parser.add_argument("moira", type=Path)
    args = parser.parse_args()
    a, irq_a = read_trace(args.musashi)
    b, irq_b = read_trace(args.moira)
    info = analyze(a, b)
    print(f"MMIO events Musashi={len(a)} Moira={len(b)}")
    print(f"MMIO equal ordered={info['common_ordered']} multiset-only-Musashi="
          f"{info['only_a']} multiset-only-Moira={info['only_b']}")
    print(f"First alignment difference: {info['first']}")
    if info["first"]:
        _, i0, i1, j0, j1 = info["first"]
        for name, arr, lo, hi in (("Musashi", a, i0, i1), ("Moira", b, j0, j1)):
            for event in arr[lo:min(hi, lo + 4)]:
                print(f"{name} frame={event.frame} tick={event.tick} reg={event.reg:03x} "
                      f"write={event.write} val={event.value:04x} pc={event.pc} "
                      f"sr={event.sr} irq={event.irq} step={event.step}")
    print(f"Matched instruction-boundary cycle deltas: {info['matched_tick_delta_range']}")
    print(f"IRQ level transitions Musashi={len(irq_a)} Moira={len(irq_b)}")
    print("Do not publish raw diagnostic logs or infer physical timing from this report.")


if __name__ == "__main__":
    main()
