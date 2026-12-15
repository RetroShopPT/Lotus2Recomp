#!/usr/bin/env python3
"""Verify the exact shared Interface Engine source subset consumed by this host."""
from hashlib import sha256
from pathlib import Path
import subprocess
import sys

root = Path(__file__).resolve().parents[2]
manifest = root / "interface" / "IE17.sha256"
lines = manifest.read_text(encoding="utf-8").splitlines()
ref = lines[0].removeprefix("# RetroShopPT/AmigaRecompKit ")
if len(ref) != 40 or any(c not in "0123456789abcdef" for c in ref):
    sys.exit("Invalid Interface Engine revision")
pins = {}
for line in lines[1:]:
    checksum, name = line.split("  ", 1)
    pins[name] = checksum
files = {p.name: p for p in (root / "interface").glob("Interface*.swift")}
if set(pins) != set(files) or len(pins) != 23 or len(lines) != 24:
    sys.exit("Unexpected Interface Engine source set")
if len(sys.argv) > 2:
    sys.exit("Usage: check_ie17.py [path-to-AmigaRecompKit]")

for name, path in sorted(files.items()):
    data = path.read_bytes()
    if sha256(data).hexdigest() != pins[name]:
        sys.exit(f"Changed shared file: {name}")
    if len(sys.argv) == 2:
        original = subprocess.check_output(
            ["git", "-C", sys.argv[1], "show", f"{ref}:interface-engine/{name}"]
        )
        if original != data:
            sys.exit(f"Source differs from upstream commit: {name}")
print(f"PASS IE17 shared sources: {len(pins)} files at {ref}")
