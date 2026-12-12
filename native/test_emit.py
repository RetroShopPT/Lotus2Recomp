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
for invalid in (0x4afc,0x4a10,0x50c0,0x7100,0x4e75):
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
