#!/usr/bin/env python3
"""Emit guarded, specialized C functions for a restricted 68000 AOT subset.
Input is a *local* profile (native_site pc opcode extension count).
Generated game-specific output is private and belongs in ignored build/.
No proprietary instructions or ROM data are shipped with this tool.
"""
import argparse
from collections import defaultdict
from pathlib import Path

def decode(op, ext):
    if op & 0xF100 == 0x7000:
        return f"n68_moveq(s,{(op>>9)&7},{op&255})"
    if op & 0xFFF8 == 0x51C8:
        d=ext if ext<32768 else ext-65536
        if d&1:
            raise ValueError("odd DBRA branch")
        return f"n68_dbra(s,{op&7},{d})"
    size=(op>>6)&3
    if op & 0xFF38 == 0x4A00 and size!=3:
        return f"n68_tst(s,{op&7},{8<<size})"
    if op & 0xF038 == 0x5000 and size!=3:
        return f"n68_quick(s,{op&7},{8<<size},{(op>>9)&7 or 8},{(op>>8)&1})"
    top,mode=op>>12,(op>>6)&7
    dst,src=(op>>9)&7,op&7
    if op&0x01F8==0 and 1<=top<=3:
        return f"n68_move(s,{dst},{src},{ {1:8,2:32,3:16}[top] })"
    unary={0x4200:0,0x4400:1,0x4600:2}
    if op&0xFF38 in unary and size!=3:
        return f"n68_unary(s,{src},{8<<size},{unary[op&0xFF38]})"
    special={0x4840:(32,3),0x4880:(16,4),0x48C0:(32,5)}
    if op&0xFFF8 in special:
        width,kind=special[op&0xFFF8]
        return f"n68_unary(s,{src},{width},{kind})"
    alu={8:0,9:1,11:2,12:3,13:4}
    if op&0x38==0 and top in alu and mode<=2:
        return f"n68_alu(s,{dst},{src},{8<<mode},{alu[top]})"
    if op&0x38==0 and top==11 and 4<=mode<=6:
        return f"n68_alu(s,{src},{dst},{8<<(mode-4)},5)"
    if top==14 and size!=3:
        return f"n68_shift(s,{src},{8<<size},{(op>>3)&3},{(op>>8)&1},{(op>>5)&1},{dst})"
    if top==6 and ((op>>8)&15)!=1 and not op&1 and op!=0x60FE:
        word=(op&255)==0
        d=ext if word else op&255
        bound=65536 if word else 256
        if d>=bound//2:d-=bound
        if d&1 or (op==0x6000 and d==-2):
            raise ValueError("unsafe branch")
        return f"n68_branch(s,{(op>>8)&15},{d},{int(word)})"
    raise ValueError("unsupported instruction")

def parse(path):
    sites={}
    for line in path.read_text().splitlines():
        if not line.startswith("native_site "):
            continue
        _,pc,op,ext,count=line.split()
        pc,op,ext=int(pc,16),int(op,16),int(ext,16)
        count=int(count)
        if pc&1 or not 0<=pc<=0xfffffa or not 0<=op<=65535 or not 0<=ext<=65535 or count<=0:
            raise ValueError("invalid site")
        decode(op,ext)
        if op & 0xFFF8 != 0x51C8 and not (op>>12==6 and op&255==0) and ext:
            raise ValueError("unexpected extension")
        key=(pc,op,ext)
        sites[key]=sites.get(key,0)+count
    return sorted(((count,*key) for key,count in sites.items()),reverse=True)

def emit(sites):
    out=["/* Generated locally; do not commit game-specific output. */",
         "#ifndef LOTUS_NATIVE_GENERATED_H","#define LOTUS_NATIVE_GENERATED_H",
         '#include "native68k.h"']
    groups=defaultdict(list)
    for i,(_,pc,op,ext) in enumerate(sites):
        name=f"n68_site_{i}"
        out.append(f"static unsigned {name}(Native68kState *s){{return {decode(op,ext)};}}")
        groups[pc].append((op,ext,name))
    out.append("static Native68kFn n68_lookup(uint32_t pc,uint16_t op,uint16_t ext){switch(pc){")
    for pc,items in sorted(groups.items()):
        out.append(f"case 0x{pc:06x}:")
        for op,ext,name in items:
            out.append(f" if(op==0x{op:04x}&&ext==0x{ext:04x})return {name};")
        out.append(" break;")
    out+=["default:break;}return (Native68kFn)0;}","#endif"]
    return "\n".join(out)+"\n"

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("profile",type=Path);p.add_argument("output",type=Path)
    p.add_argument("--limit",type=int,default=128)
    a=p.parse_args()
    if not 1<=a.limit<=4096:raise SystemExit("limit must be 1..4096")
    sites=parse(a.profile)
    chosen=sites[:a.limit]
    if not chosen:raise SystemExit("no candidate sites")
    a.output.write_text(emit(chosen))
    print("AOT sites",len(chosen),"profile executions",sum(s[0] for s in chosen),"of eligible",sum(s[0] for s in sites))

if __name__=="__main__":main()
