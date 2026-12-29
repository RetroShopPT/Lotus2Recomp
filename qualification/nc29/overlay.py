"""Select pinned NC hardware in a private build overlay. No source tree writes."""
from pathlib import Path
import subprocess
import sys

pins = {"28": "d6739f05318c303d8146c705fa0b450e5216f751",
        "29": "29745bfe0d07d33806bf7e0764e0ba2b4791ff3b"}
version, root, shared, dest = sys.argv[1:]
src, base, out = Path(root), Path(shared), Path(dest)
git = ["git", "-C", root]
if version not in pins or subprocess.check_output(git+["rev-parse","HEAD"],text=True).strip()!=pins[version]:
    raise SystemExit("Incorrect NC pin")
if subprocess.check_output(git+["status","--porcelain","--","hardware","neo-chipset"]):
    raise SystemExit("Modified NC source")
out.mkdir(parents=True,exist_ok=True)
for name in ("beam_clock","copper_model","blitter_area","blitter_subset","ocs_raster","ocs_snapshot","cia_input"):
    filename = name+".h"
    data = (src/"hardware"/filename).read_bytes()
    if data != (base/filename).read_bytes():
        raise SystemExit("Incompatible original header "+filename)
    if version=="29" and name=="blitter_area":
        # Retain the immediate area executor and replace only its word kernel.
        old = b"out=blit_logic(mt,ahold,s->bhold,cval);"
        if data.count(old)!=1:
            raise SystemExit("Unexpected area executor")
        data = data.replace(old,old.replace(b"blit_logic",b"nc29_logic"))
        data = (b"#include <stdint.h>\nstatic inline uint16_t nc29_logic(unsigned,uint16_t,uint16_t,uint16_t);\n" + data)
    (out/filename).write_bytes(data)
print("Pinned NC-"+version+" compatibility overlay",pins[version])
