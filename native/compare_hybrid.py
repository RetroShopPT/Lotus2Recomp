#!/usr/bin/env python3
"""Check reference and hybrid diagnostics, without reading game contents."""
import argparse
from pathlib import Path

def read(path):
    lines=path.read_text().splitlines()
    prefixes=("pixel_compare ","preview steps=","PCM frames=","channel=",
              "unsupported ","state_checkpoints=")
    selected=[line for line in lines if line.startswith(prefixes)]
    for prefix,count in zip(prefixes,(6,1,1,4,1,1)):
        if sum(line.startswith(prefix) for line in selected)!=count:
            raise SystemExit(f"{path}: incomplete {prefix} results")
    if any(not x.endswith("differing_components=0") for x in selected if x.startswith("pixel_compare ")):
        raise SystemExit(f"{path}: image mismatch")
    return selected,lines

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("baseline",type=Path)
    p.add_argument("hybrid",type=Path)
    a=p.parse_args()
    base,_=read(a.baseline)
    hybrid,lines=read(a.hybrid)
    if base!=hybrid:
        for x,y in zip(base,hybrid):
            if x!=y:print("baseline:",x,"\nhybrid:  ",y)
        raise SystemExit("Hybrid regression mismatch")
    dispatch=[x for x in lines if x.startswith("dispatch seen=")]
    if len(dispatch)!=1:raise SystemExit("Missing dispatch report")
    counts={k:int(v) for k,v in (part.split("=") for part in dispatch[0].split()[1:])}
    if not counts["native"] or counts["seen"]!=counts["native"]+counts["interpreted"]:
        raise SystemExit("Invalid dispatch counts")
    print("PASS: identical image, PCM, CPU/MMIO checkpoint digest and final full RAM SHA-256")
    print(f'Native dispatches: {counts["native"]:,} / {counts["seen"]:,} ({100*counts["native"]/counts["seen"]:.2f}%)')
if __name__=="__main__":main()
