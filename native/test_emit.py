#!/usr/bin/env python3
"""Build a synthetic, data-independent instruction fixture for AOT testing."""
from pathlib import Path
import sys
from emit68k import emit, decode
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
for invalid in (0x4afc,0x4a10,0x50c0,0x7100,0x4e75,0x6102,0x60fe,0x6001,0xe0c0):
    try: decode(invalid,0)
    except ValueError: pass
    else: raise AssertionError("invalid opcode accepted")
sites=[(1,0x1000+i*8,op,ext) for i,(op,ext) in enumerate(ops)]
header=emit(sites)
header+="\nstatic const struct {uint32_t pc;uint16_t op,ext;} fixtures[]={\n"
header+="\n".join(f"{{0x{pc:04x},0x{op:04x},0x{ext:04x}}}," for _,pc,op,ext in sites)
header+="\n};\n"
Path(sys.argv[1]).write_text(header)
print("Synthetic generated sites",len(sites))
