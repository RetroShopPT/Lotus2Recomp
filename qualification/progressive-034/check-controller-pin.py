#!/usr/bin/env python3
"""Compare the consumer's shared controller source to the reviewed kit commit."""
from pathlib import Path
import subprocess,sys
root=Path(__file__).resolve().parents[2]
pin='a9b37ffd2ba7596ec24ec455dee7655c7dbe2b0a'
files=sorted(p for p in (root/'controller-engine').iterdir() if p.is_file())
assert len(files)==18
for p in files:
    assert p.read_bytes()==subprocess.check_output(['git','-C',sys.argv[1],'show',pin+':macos/ControllerEngine/'+p.name]),p.name
print('PASS Controller Dev13 shared source pin: 18 exact files at '+pin)
