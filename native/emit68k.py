#!/usr/bin/env python3
"""Emit guarded, specialized C functions for a restricted 68000 AOT subset.
Input is a *local* profile (native_site pc opcode extension count).
Generated game-specific output is private and belongs in ignored build/.
No proprietary instructions or ROM data are shipped with this tool.
"""
import argparse
from pathlib import Path

def ea_words(mode,reg,width,source):
    if mode<=4:return 0
    if mode<=6 or reg==0:return 1
    if reg==1:return 2
    if source and reg in (2,3):return 1
    if source and reg==4:return 2 if width==32 else 1
    return 5

def extended(op):
    top=op>>12
    sm,sr=(op>>3)&7,op&7
    dm,dr=(op>>6)&7,(op>>9)&7
    if op==0x4e73:return ("n68_rte",0)
    if op&0xfb80==0x4880:
        load=(op>>10)&1
        if sm in (2,5,6,3 if load else 4) or (sm==7 and sr<=(3 if load else 1)):
            return ("n68_movem",1+ea_words(sm,sr,32 if op&64 else 16,bool(load)))
    if op&0xf0c0==0x80c0 and sm!=1 and (sm<7 or sr<=4):return ("n68_div",ea_words(sm,sr,16,True))
    if op&0xf1f8 in (0xc140,0xc148,0xc188):return ("n68_exg",0)
    if op&0xf138==0xb108 and dm&3!=3:return ("n68_cmpm",0)
    if op&0xf0c0==0x50c0 and sm!=1 and (sm<7 or sr<=1):return ("n68_scc",ea_words(sm,sr,8,False))
    if top in (9,11,13) and dm in (1,2) and sm==1:return ("n68_an_alu",0)
    if op&0xf0c0==0xc0c0 and sm!=1 and (sm<7 or sr<=4):return ("n68_mul",ea_words(sm,sr,16,True))
    if op&0xf8c0==0xe0c0 and sm>=2 and (sm<7 or sr<=1):return ("n68_mem_shift",ea_words(sm,sr,16,False))
    if op in (0x003c,0x023c,0x0a3c):return ("n68_ccr",1)
    if op&0xffc0==0x44c0 and sm!=1 and (sm<7 or sr<=4):return ("n68_ccr",ea_words(sm,sr,16,True))
    if op==0x4e75:return ("n68_control",0)
    if op&0xff00==0x6100 and not op&1:return ("n68_control",int((op&255)==0))
    if op&0xffc0 in (0x4e80,0x4ec0) and (sm in (2,5,6) or sm==7 and sr<=3):
        return ("n68_control",ea_words(sm,sr,32,True))
    st=op&0xff00==0x0800
    k=(op>>6)&3
    if (st or op&0xf100==0x0100) and sm!=1 and (sm<7 or sr<=1 or not k and (sr<=3 or not st and sr==4)):
        return ("n68_bit",int(st)+ea_words(sm,sr,32 if sm==0 else 8,not k))
    if op&0xb130==0x9100 and dm&3!=3:return ("n68_extend",0)
    if op&0xff00==0x4000 and dm&3!=3 and sm!=1 and (sm<7 or sr<=1):
        return ("n68_negx",ea_words(sm,sr,8<<(dm&3),False))
    if 1<=top<=3:
        width={1:8,2:32,3:16}[top]
        if width==8 and (sm==1 or dm==1):return None
        words=ea_words(sm,sr,width,True)+ea_words(dm,dr,width,False)
        if words<=4:return ("n68_transfer",words)
    if op&0xF038==0x5008 and dm&3 in (1,2):return ("n68_address",0)
    if op&0xF1C0==0x41C0:
        if sm in (2,5,6) or (sm==7 and sr<=3):return ("n68_address",ea_words(sm,sr,32,True))
    if top in (9,11,13) and dm in (3,7) and (sm<7 or sr<=4):return ("n68_address",ea_words(sm,sr,16 if dm==3 else 32,True))
    if sm>=2:
        if op&0xff00==0x4a00 and dm<=2 and (sm<7 or sr<=1):
            return ("n68_ea_alu",ea_words(sm,sr,8<<dm,False))
        if top in (8,9,11,12,13):
            if dm<=2 and (sm<7 or sr<=4):
                return ("n68_ea_alu",ea_words(sm,sr,8<<dm,True))
            if 4<=dm<=6 and (sm<7 or sr<=1):
                return ("n68_ea_alu",ea_words(sm,sr,8<<(dm-4),False))
    sz=dm&3
    if sz<3 and sm!=1 and (sm<7 or sr<=1) and op&0xff00 in (0,0x200,0x400,0x600,0xa00,0xc00):
        return ("n68_immediate",(2 if sz==2 else 1)+ea_words(sm,sr,8<<sz,False))
    if sz<3 and sm>=2 and (sm<7 or sr<=1) and (op&0xff00 in (0x4200,0x4400,0x4600) or top==5):
        return ("n68_mem_unary",ea_words(sm,sr,8<<sz,False))
    return None

def extension_count(op):
    if op&0xfff8==0x51c8 or (op>>12==6 and op&255==0):return 1
    e=extended(op)
    return e[1] if e else 0

def decode(op, ext):
    words=extension_count(op)
    if not 0<=ext<(1<<(16*words)):raise ValueError("invalid extension width")
    if op==0x6100 and ext&1:raise ValueError("odd BSR displacement")
    if op==0x4e71:return "n68_nop(s)"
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
    e=extended(op)
    if e:
        name,words=e
        if not words and ext:raise ValueError("unexpected extension")
        return f"{name}(s,0x{op:04x},UINT64_C(0x{ext:016x}))"
    raise ValueError("unsupported instruction")

def parse(path):
    sites={}
    for line in path.read_text().splitlines():
        if not line.startswith("native_site "):
            continue
        _,pc,op,ext,count=line.split()
        pc,op,ext=int(pc,16),int(op,16),int(ext,16)
        count=int(count)
        if pc&1 or not 0<=pc<=0xfffffa or not 0<=op<=65535 or not 0<=ext<=0xffffffffffffffff or count<=0:
            raise ValueError("invalid site")
        decode(op,ext)
        if op & 0xFFF8 != 0x51C8 and not (op>>12==6 and op&255==0) and not (extended(op) and extended(op)[1]) and ext:
            raise ValueError("unexpected extension")
        key=(pc,op,ext)
        sites[key]=sites.get(key,0)+count
    return sorted(((count,*key) for key,count in sites.items()),reverse=True)

def site_hash(pc,op,ext):
    h=((pc>>1)*2654435761 ^ op*40503 ^ (ext&0xffffffff) ^ (ext>>32))&0xffffffff
    return h^(h>>16)

def emit(sites):
    """Deduplicate identical specialized bodies; bounded, exact-key lookup."""
    if not sites or len(sites)>16384:raise ValueError("invalid site count")
    out=["/* Generated locally; do not commit game-specific output. */",
         "#ifndef LOTUS_NATIVE_GENERATED_H","#define LOTUS_NATIVE_GENERATED_H",
         '#include "native68k.h"']
    bodies={}
    entries=[]
    cap=1
    while cap<len(sites)*2:cap*=2
    slots=[0]*cap
    keys=set()
    for _,pc,op,ext in sites:
        key=(pc,op,ext)
        if key in keys:raise ValueError("duplicate site")
        keys.add(key)
        body=decode(op,ext)
        if body not in bodies:
            name=f"n68_site_{len(bodies)}"
            bodies[body]=name
            out.append(f"static unsigned {name}(Native68kState *s){{return {body};}}")
        name=bodies[body]
        entries.append((pc,op,ext,name))
        k=site_hash(pc,op,ext)&(cap-1)
        while slots[k]:k=(k+1)&(cap-1)
        slots[k]=len(entries)
    out.append("typedef struct {uint64_t ext;Native68kFn fn;uint32_t pc;uint16_t op;} N68GeneratedSite;")
    out.append("static const N68GeneratedSite n68_generated_sites[]={")
    for pc,op,ext,name in entries:
        out.append(f" {{UINT64_C(0x{ext:016x}),{name},0x{pc:06x},0x{op:04x}}},")
    out.append("};")
    out.append(f"enum {{N68_LOOKUP_CAP={cap}}};")
    out.append("static const uint16_t n68_generated_slots[N68_LOOKUP_CAP]={")
    for i in range(0,cap,16):
        out.append(" "+",".join(map(str,slots[i:i+16]))+",")
    out.append("};")
    out += [
        "static inline Native68kFn n68_lookup(uint32_t pc,uint16_t op,uint64_t ext){",
        " uint32_t h=((pc>>1)*UINT32_C(2654435761))^((uint32_t)op*40503u)^(uint32_t)ext^(uint32_t)(ext>>32);",
        " unsigned k=(h^(h>>16))&(N68_LOOKUP_CAP-1);",
        " for(unsigned n=0;n<N68_LOOKUP_CAP;n++,k=(k+1)&(N68_LOOKUP_CAP-1)){",
        "  unsigned i=n68_generated_slots[k];if(!i)return (Native68kFn)0;",
        "  const N68GeneratedSite *s=&n68_generated_sites[i-1];",
        "  if(s->pc==pc&&s->op==op&&s->ext==ext)return s->fn;",
        " }return (Native68kFn)0;",
        "}","#endif"]
    return "\n".join(out)+"\n"

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("profile",type=Path);p.add_argument("output",type=Path)
    p.add_argument("--limit",type=int,default=128)
    a=p.parse_args()
    if not 1<=a.limit<=16384:raise SystemExit("limit must be 1..16384")
    sites=parse(a.profile)
    chosen=sites[:a.limit]
    if not chosen:raise SystemExit("no candidate sites")
    a.output.write_text(emit(chosen))
    print("AOT sites",len(chosen),"profile executions",sum(s[0] for s in chosen),"of eligible",sum(s[0] for s in sites))

if __name__=="__main__":main()
