#!/usr/bin/env python3
"""Compare actual Hybrid executable's Original PCM in two backends, both clocks."""
import os
from pathlib import Path
import re
import subprocess
import sys

binary, fixture, logs = map(Path, sys.argv[1:])
logs.mkdir(parents=True, exist_ok=True)
env = {k:v for k,v in os.environ.items() if not k.startswith(("LOTUS_D7_", "LOTUS_D8_", "LOTUS_D9_")) and k!="LOTUS_LEGACY_PAULA"}
keys=("frame","valid","errors","gamePrompt","inputs","pcm","nonzero","drops","native","fetched")
for mode, flag in (("pal","--pal"),("ntsc","--ntsc-force")):
    observations=[]
    for kind in ("legacy","shared"):
        e=dict(env)
        if kind=="legacy":e["LOTUS_LEGACY_PAULA"]="1"
        path=logs/(mode+"-"+kind+".log")
        with path.open("w") as log:
            result=subprocess.run([str(binary.resolve()),"--race-smoke-test",flag,str(fixture.resolve())],env=e,stdout=log,stderr=subprocess.STDOUT,timeout=120)
        output=path.read_text()
        print(output[-1500:],flush=True)
        if result.returncode:raise SystemExit(result.returncode)
        assert "AUDIO_BACKEND "+("ARK Original" if kind=="shared" else "Original")+"\n" in output
        pcm=re.search(r"^AUDIO_PARITY hash=([0-9a-f]+) drained=true$",output,re.M)
        summary=re.search(r"^RACE_GUI_SMOKE (.+)$",output,re.M)
        assert pcm and summary
        fields=dict(re.findall(r"(\w+)=([^\s]+)",summary.group(1)))
        assert fields["errors"]==fields["drops"]=="0"
        observations.append((pcm.group(1),[fields[k] for k in keys]))
    assert observations[0]==observations[1],(mode,observations)
    print("PASS: "+mode+" actual Hybrid app, same PCM hash and guest counters, shared drain/detach",flush=True)
print("LOTUS_FUSION_ORIGINAL_PARITY_PASS",flush=True)
