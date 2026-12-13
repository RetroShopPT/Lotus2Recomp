#!/usr/bin/env python3
"""Build a synthetic, data-independent instruction fixture for AOT testing."""
from pathlib import Path
import sys
from emit68k import emit, decode, extension_count, ea_words
ops=[]
for r in range(8):
    for imm in (0,1,127,128,255):
        ops.append((0x7000|(r<<9)|imm,0))
    for ext in (0xfffe,4,0xfffc):
        ops.append((0x51c8|r,ext))
    for size in range(3):
        ops.append((0x4a00|(size<<6)|r,0))
        for sub in range(2):
            for imm in (0,1,7):
                ops.append((0x5000|(imm<<9)|(sub<<8)|(size<<6)|r,0))
for dst in range(8):
    for src in range(8):
        for size in range(3):
            ops.append(((1,3,2)[size]<<12|dst<<9|src,0))
            for top in (8,9,11,12,13):
                ops.append((top<<12|dst<<9|size<<6|src,0))
            ops.append((0xB100|dst<<9|size<<6|src,0))
    for size in range(3):
        for base in (0x4200,0x4400,0x4600):
            ops.append((base|size<<6|dst,0))
        for kind in range(4):
            for left in range(2):
                for arg in (0,1,7):
                    for register in range(2):
                        ops.append((0xE000|arg<<9|left<<8|size<<6|register<<5|kind<<3|dst,0))
    for base in (0x4840,0x4880,0x48C0):
        ops.append((base|dst,0))
for cc in (0,*range(2,16)):
    for disp in (2,0x7e,0xfc):
        ops.append((0x6000|cc<<8|disp,0))
    for ext in (0x100,0xfffc):
        ops.append((0x6000|cc<<8,ext))
# Address-register and RAM transfers. Test same An, A7 and different regs.
for r in (0,3,7):
    for d in (0,3,7):
        for size in (1,2):
            for sub in (0,1):
                ops.append((0x5008|d<<9|sub<<8|size<<6|r,0))
            for top in (9,11,13):
                for sm in (0,1):
                    ops.append((top<<12|d<<9|((3 if size==1 else 7)<<6)|sm<<3|r,0))
        for sm,sr,ext in ((2,r,0),(5,r,4),(6,r,0x7004),(7,0,0x200),(7,2,0x20),(7,3,0x7004)):
            ops.append((0x41c0|d<<9|sm<<3|sr,ext))
        for top in (1,2,3):
            for sm in range(7):
                for dm in (0,1,2,3,4,5,6):
                    if top==1 and (sm==1 or dm==1):continue
                    if sm==0 and dm==0:continue
                    if sm>=5 and dm>=5:continue
                    ext=0x7004 if sm==6 or dm==6 else 4 if sm==5 or dm==5 else 0
                    ops.append((top<<12|d<<9|dm<<6|sm<<3|r,ext))
            for sm,sr,ext in ((7,0,0x200),(7,2,0x20),(7,3,0x7004),(7,4,0x80a5)):
                if top==2 and sr==4:continue
                for dm in (0,1,2,4):
                    if top==1 and dm==1:continue
                    ops.append((top<<12|d<<9|dm<<6|sm<<3|sr,ext))
            for sm in (0,2,3,4):
                ops.append((top<<12|0<<9|7<<6|sm<<3|r,0x200))
# ALU memory operands: all legal source/destination directions in the subset,
# A7 byte increment, address aliasing, indexed D7 and PC-relative loads.
for r in (0,3,7):
    for sz in range(3):
        for m,sr,ext in [(2,r,0),(3,r,0),(4,r,0),(5,r,4),(6,r,0x7004),(7,0,0x200)]:
            ops.append((0x4a00|sz<<6|m<<3|sr,ext))
            for top in (8,9,11,12,13):
                for d in (0,7):
                    ops.append((top<<12|d<<9|sz<<6|m<<3|sr,ext))
                    ops.append((top<<12|d<<9|(sz+4)<<6|m<<3|sr,ext))
        for top in (8,9,11,12,13):
            for d in (0,7):
                for sr,ext in ((2,0x20),(3,0x7004),(4,0x80a5)):
                    if sr==4 and sz==2:continue
                    ops.append((top<<12|d<<9|sz<<6|7<<3|sr,ext))
# Long/multi-extension MOVE, MOVEA, LEA and ALU. Distinct extension
# words and different addresses test big-endian packing and operand order.
for r in (0,3,7):
    for d in (0,3,7):
        for top in (1,2,3):
            src=[(5,r,[4]),(6,r,[0x7004]),(7,0,[0x200]),(7,1,[4,0x100]),(7,2,[0x20]),(7,3,[0x7004]),(7,4,[0x89ab,0xcdef] if top==2 else [0x80a5])]
            dst=[(0,d,[]),(2,d,[]),(4,d,[]),(5,d,[8]),(6,d,[0x7008]),(7,0,[0x204]),(7,1,[4,0x110])]
            if top!=1:dst.append((1,d,[]))
            for sm,sr,se in src:
                for dm,dr,de in dst:
                    if len(se+de)<2:continue
                    ext=0
                    for word in se+de:ext=(ext<<16)|word
                    ops.append((top<<12|dr<<9|dm<<6|sm<<3|sr,ext))
            # Absolute long destination from a plain register or indirect source.
            for sm in (0,2,3,4):
                ops.append((top<<12|1<<9|7<<6|sm<<3|r,0x40110))
        ops.append((0x41f9|d<<9,0x12345678))
for sz in range(3):
    ops.append((0x4a39|sz<<6,0x40100))
    for top in (8,9,11,12,13):
        for d in (0,7):
            ops.append((top<<12|d<<9|sz<<6|0x39,0x40100))
            ops.append((top<<12|d<<9|(sz+4)<<6|0x39,0x40100))
            if sz==2:
                for value in (0,1,0x80000000,0x89abcdef,0xffffffff):
                    ops.append((top<<12|d<<9|sz<<6|0x3c,value))
# Immediate ALU and memory unary/quick arithmetic, with A7, aliasing,
# distinct immediate and EA extensions, signed displacement, edge values.
for sz in range(3):
    vals=(0,1,0x80a5,0xffff) if sz<2 else (0,1,0x80000000,0x89abcdef,0xffffffff)
    for r in (0,3,7):
        for m,sr,words in ((0,r,[]),(2,r,[]),(3,r,[]),(4,r,[]),(5,r,[0xfffc]),(6,r,[0x7004]),(7,0,[0x200]),(7,1,[4,0x110])):
            ext=0
            for word in words:ext=(ext<<16)|word
            for base in (0,0x200,0x400,0x600,0xa00,0xc00):
                for val in vals:
                    ops.append((base|sz<<6|m<<3|sr,(val<<(16*len(words)))|ext))
            if m>=2:
                for base in (0x4200,0x4400,0x4600):
                    ops.append((base|sz<<6|m<<3|sr,ext))
                for imm in (0,1,7):
                    for sub in (0,1):
                        ops.append((0x5000|imm<<9|sub<<8|sz<<6|m<<3|sr,ext))
for top in (9,11,13):
    for sz in (1,2):
        for r in (0,3,7):
            for d in (0,3,7):
                for m,sr,ext in ((2,r,0),(3,r,0),(4,r,0),(5,r,0xfffc),(6,r,0x7004),(7,0,0x200),(7,1,0x40100),(7,2,0x20),(7,3,0x7004),(7,4,0x80a5 if sz==1 else 0x89abcdef)):
                    ops.append((top<<12|d<<9|(3 if sz==1 else 7)<<6|m<<3|sr,ext))
# Extended add/subtract and negate: all register pairings and widths,
# predecrement aliasing, A7 byte special case, cumulative X/Z flags.
ops.append((0x4e71,0))
for sz in range(3):
    for dst in range(8):
        for src in range(8):
            for base in (0x9100,0xd100):
                for mem in (0,8):
                    ops.append((base|dst<<9|sz<<6|mem|src,0))
    for r in range(8):
        ops.append((0x4000|sz<<6|r,0))
    for r in (0,3,7):
        for m,sr,ext in ((2,r,0),(3,r,0),(4,r,0),(5,r,0xfffc),(6,r,0x7004),(7,0,0x200),(7,1,0x40100)):
            ops.append((0x4000|sz<<6|m<<3|sr,ext))
# Control-flow: guard stack and target; include A7 alias and PC-relative EAs.
ops.append((0x4e75,0))
for d in (2,0x7e,0x80,0xfc):ops.append((0x6100|d,0))
for ext in (0x100,0xfffc):ops.append((0x6100,ext))
for base in (0x4e80,0x4ec0):
    for r in range(8):
        for m,ext in ((2,0),(5,4),(6,0x7004)):
            ops.append((base|m<<3|r,ext))
    for r,ext in ((0,0x200),(1,0x40100),(2,0x20),(3,0x7004)):
        ops.append((base|0x38|r,ext))
# Immediate/register bits: boundaries, aliases, byte and long targets.
for k in range(4):
    for dst in range(8):
        for src in range(8):ops.append((0x0100|src<<9|k<<6|dst,0))
        for bit in (0,1,7,8,31,32,255,0xffff):ops.append((0x0800|k<<6|dst,bit))
    for r in (0,3,7):
        for m,sr,ext in ((2,r,0),(3,r,0),(4,r,0),(5,r,4),(6,r,0x7004),(7,0,0x200),(7,1,0x40100)):
            ew=ea_words(m,sr,8,k==0)
            for src in (0,3,7):ops.append((0x0100|src<<9|k<<6|m<<3|sr,ext))
            for bit in (0,7,8,31):ops.append((0x0800|k<<6|m<<3|sr,(bit<<(16*ew))|ext))
for r,ext in ((2,0x20),(3,0x7004)):
    for bit in (0,7,31):ops.append((0x0838|r,(bit<<16)|ext))
    for src in (0,3,7):ops.append((0x0138|src<<9|r,ext))
for src in range(8):ops.append((0x013c|src<<9,0x80a5))
# Variable-cycle 68000 multiplies, eight RAM shifts, user CCR operations.
for sign in (0,1):
    for dst in range(8):
        for src in range(8):ops.append((0xc0c0|sign<<8|dst<<9|src,0))
        for r in (0,3,7):
            for m,sr,ext in ((2,r,0),(3,r,0),(4,r,0),(5,r,4),(6,r,0x7004),(7,0,0x200),(7,1,0x40100),(7,2,0x20),(7,3,0x7004)):
                ops.append((0xc0c0|sign<<8|dst<<9|m<<3|sr,ext))
        for x in (0,1,0x7fff,0x8000,0xffff,0xaaaa,0x5555,0x1234):
            ops.append((0xc0fc|sign<<8|dst<<9,x))
for k in range(8):
    for r in (0,3,7):
        for m,sr,ext in ((2,r,0),(3,r,0),(4,r,0),(5,r,4),(6,r,0x7004),(7,0,0x200),(7,1,0x40100)):
            ops.append((0xe0c0|k<<8|m<<3|sr,ext))
for r in range(8):ops.append((0x44c0|r,0))
for r in (0,3,7):
    for m,sr,ext in ((2,r,0),(3,r,0),(4,r,0),(5,r,4),(6,r,0x7004),(7,0,0x200),(7,1,0x40100),(7,2,0x20),(7,3,0x7004)):
        ops.append((0x44c0|m<<3|sr,ext))
for x in (0,1,2,4,8,16,31,0xffff,0x2700,0x8000,0x1234):
    for op in (0x44fc,0x003c,0x023c,0x0a3c):ops.append((op,x))
# Ordered MOVEM transfers, masks including base register and empty list.
for w in (0,64):
    for load in (0,1):
        for r in (0,3,7):
            modes=((2,r,0),(3 if load else 4,r,0),(5,r,4),(6,r,0x7004),(7,0,0x200),(7,1,0x40100))
            if load:modes+=((7,2,0x20),(7,3,0x7004))
            for m,sr,ext in modes:
                ew=ea_words(m,sr,32 if w else 16,bool(load))
                for mask in (0,1,0x8000,0xffff,0x00ff,0xff00,0x8181,0x5555):
                    ops.append((0x4880|w|load<<10|m<<3|sr,(mask<<(16*ew))|ext))
for d in range(8):
    for r in range(8):
        for base in (0xc140,0xc148,0xc188,0xb108,0xb148,0xb188,0x9048,0x9088,0xb048,0xb088,0xd048,0xd088,0x80c0,0x81c0):
            ops.append((base|d<<9|r,0))
for sign in (0,1):
    for d in (0,3,7):
        for r in (0,3,7):
            for m,sr,ext in ((2,r,0),(3,r,0),(4,r,0),(5,r,4),(6,r,0x7004),(7,0,0x200),(7,1,0x40100),(7,2,0x20),(7,3,0x7004)):
                ops.append((0x80c0|sign<<8|d<<9|m<<3|sr,ext))
        for x in (1,2,0x7fff,0x8000,0xffff,0x1234):
            ops.append((0x80fc|sign<<8|d<<9,x))
for cc in range(16):
    for r in (0,3,7):
        for m,sr,ext in ((0,r,0),(2,r,0),(3,r,0),(4,r,0),(5,r,4),(6,r,0x7004),(7,0,0x200),(7,1,0x40100)):
            ops.append((0x50c0|cc<<8|m<<3|sr,ext))
ops.append((0x4e73,0))
# Remove duplicates while preserving the original fixture ordering.
ops=list(dict.fromkeys(ops))
for invalid in (0x4afc,0x4a3a,0x007c,0x027c,0x0a7c,0x46fc,0x44c8,0xc0c8,0xe8d0,0x0c3a,0x50fc,0x7100,0x6101,0x4ed8,0x083c,0x60fe,0x6001,0xe0c0):
    try: decode(invalid,0)
    except ValueError: pass
    else: raise AssertionError("invalid opcode accepted")
sites=[(1,0x1000+i*16,op,ext) for i,(op,ext) in enumerate(ops)]
header=emit(sites)
header+="\nstatic const struct {uint32_t pc;uint16_t op;uint64_t ext;} fixtures[]={\n"
header+="\n".join(f"{{0x{pc:04x},0x{op:04x},UINT64_C(0x{ext:016x})}}," for _,pc,op,ext in sites)
header+="\n};\n"
Path(sys.argv[1]).write_text(header)
print("Synthetic generated sites",len(sites))
