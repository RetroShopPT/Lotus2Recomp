#!/usr/bin/env python3
"""Merge private, actually fetched AOT misses into a private profile.

No runtime translation or bypass: each new key must pass the same decoder.
The merged profile is local input, never a published artifact.
"""
import argparse
from pathlib import Path
from emit68k import parse, decode

def merge(profile, log):
    existing={(pc,op,ext):count for count,pc,op,ext in parse(profile)}
    lines=log.read_text().splitlines()
    reports=[line for line in lines if line.startswith("dispatch seen=")]
    overflow=[line for line in lines if line.startswith("dispatch_miss_overflow=")]
    if len(reports)!=1 or overflow!=["dispatch_miss_overflow=0"]:
        raise ValueError("missing or incomplete miss diagnostics")
    counts=dict(part.split("=") for part in reports[0].split()[1:])
    total=0
    added=0
    observed=set()
    for line in lines:
        if not line.startswith("dispatch_miss_site "):continue
        _,pc,op,ext,count=line.split()
        pc,op,ext,count=int(pc,16),int(op,16),int(ext,16),int(count)
        key=(pc,op,ext)
        if key in observed or count<=0 or pc&1 or not 0<=pc<=0xfffffa or not 0<=op<=65535:
            raise ValueError("invalid or duplicate miss")
        decode(op,ext)
        observed.add(key)
        total+=count
        if key not in existing:
            existing[key]=count
            added+=1
    if total!=int(counts["misses"]):
        raise ValueError("miss count mismatch")
    if len(existing)>16384:raise ValueError("AOT capacity exceeded")
    result="".join(f"native_site {pc:06x} {op:04x} {ext:016x} {count}\n" for (pc,op,ext),count in sorted(existing.items()))
    return result,added,total,len(existing)

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("profile",type=Path);p.add_argument("log",type=Path);p.add_argument("output",type=Path)
    a=p.parse_args()
    result,added,total,sites=merge(a.profile,a.log)
    if a.output.resolve() in (a.profile.resolve(),a.log.resolve()):
        raise SystemExit("refusing to overwrite inputs")
    with a.output.open("x") as f:f.write(result)
    print(f"Added {added} distinct fetched sites from {total} misses; total sites={sites}")

if __name__=="__main__":main()
