#!/usr/bin/env python3
"""Check C runtime eligibility versus Python emitter, independent of game data."""
import os
import shlex
import subprocess
import tempfile
from pathlib import Path
from emit68k import decode, extension_count

SOURCE = r'''
#include "native68k.h"
#include <stdio.h>
#include <inttypes.h>
int main(void){
 for(unsigned op=0;op<65536;op++){
  unsigned k=n68_kind((uint16_t)op);
  unsigned w=k?n68_extension_count((uint16_t)op,k):0;
  uint64_t values[]={0,1,2,0xffff,0xfffe,UINT64_C(0x10000),
      UINT64_C(0xffffffff),UINT64_C(0x100000000),UINT64_MAX};
  unsigned accept=0;
  for(unsigned i=0;i<sizeof values/sizeof values[0];i++)
   if(k&&n68_words_valid((uint16_t)op,k,values[i]))accept|=1u<<i;
  printf("%04x %u %u %u\n",op,k,w,accept);
 }
}
'''
def main():
    values=[0,1,2,0xffff,0xfffe,0x10000,0xffffffff,0x100000000,0xffffffffffffffff]
    root=Path(__file__).resolve().parent
    with tempfile.TemporaryDirectory(prefix="amiga-decode-audit-") as tmp:
        src=Path(tmp)/"audit.c"
        out=Path(tmp)/"audit"
        src.write_text(SOURCE)
        subprocess.run(shlex.split(os.environ.get("CC","cc"))+["-std=c11","-O2","-Wall","-Wextra","-Werror","-I",str(root),str(src),"-o",str(out)],check=True)
        lines=subprocess.check_output([str(out)],text=True).splitlines()
    assert len(lines)==65536
    errors=[]
    accepted=0
    for i,line in enumerate(lines):
        op,k,w,mask=line.split()
        op,k,w,mask=int(op,16),int(k),int(w),int(mask)
        assert i==op
        expected=0
        for bit,ext in enumerate(values):
            try:decode(op,ext)
            except ValueError:continue
            expected|=1<<bit
        if expected:accepted+=1
        if expected!=mask or (expected and extension_count(op)!=w):
            errors.append((f"{op:04x}",k,w,extension_count(op),mask,expected))
    for e in errors[:40]:print("Mismatch:",e)
    print(f"Decoder audit: 65,536 opcodes x {len(values)} extension cases; accepted opcodes={accepted}, mismatches={len(errors)}")
    if errors:raise SystemExit(1)
if __name__=="__main__":main()
