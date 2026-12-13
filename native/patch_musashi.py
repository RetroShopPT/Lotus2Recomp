#!/usr/bin/env python3
"""Build a private dispatch-enabled copy of the exact supported Musashi source.

The upstream checkout is never modified. The generated CPU file retains the
original license. This is intentionally a pinned integration, not a generic
patch for arbitrary Musashi versions/configurations.
"""
import argparse
import hashlib
from pathlib import Path

CPU_SHA = "0d98c1bfd104929ca393ab6020c05adaa3de5433961cbf924d0ab78a82778405"
CONF_SHA = "8193cf670f6bfe61ad373055e7f44039427174195109bee78167ff3e0630dca4"

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("musashi", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    source = (args.musashi/"m68kcpu.c").read_bytes()
    conf = (args.musashi/"m68kconf.h").read_bytes()
    if hashlib.sha256(source).hexdigest()!=CPU_SHA or hashlib.sha256(conf).hexdigest()!=CONF_SHA:
        raise SystemExit("Unsupported Musashi source/configuration: refusing integration")
    text=source.decode("utf-8")
    marker="int m68k_execute(int num_cycles)\n"
    old="\t\t\tREG_IR = m68ki_read_imm_16();\n\t\t\tm68ki_instruction_jump_table[REG_IR]();\n\t\t\tUSE_CYCLES(CYC_INSTRUCTION[REG_IR]);"
    if text.count(marker)!=1 or text.count(old)!=1:
        raise SystemExit("Unexpected dispatcher")
    text=text.replace(marker, '#include "dispatch_hook.h"\n\n'+marker)
    entry=marker+"{\n"
    if text.count(entry)!=1:
        raise SystemExit("Unexpected execute entry")
    text=text.replace(entry,entry+"\tif(num_cycles==1){int direct=n68d_try_direct_step();if(direct)return direct;}\n",1)

    text=text.replace(old, "\t\t\tREG_IR = m68ki_read_imm_16();\n\t\t\tif(!n68_dispatch_after_fetch()) {\n\t\t\t\tm68ki_instruction_jump_table[REG_IR]();\n\t\t\t\tUSE_CYCLES(CYC_INSTRUCTION[REG_IR]);\n\t\t\t}")
    args.output.write_text(text)
    print("Pinned CPU dispatcher generated; upstream untouched")

if __name__=="__main__":
    main()
