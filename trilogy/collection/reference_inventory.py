#!/usr/bin/env python3
"""Read-only inventory of explicitly selected, lawfully obtained DD Amiga disk images."""
import argparse
import hashlib
import json
from pathlib import Path
import stat

SIZE = 901120
LOTUS_II = "82dc1faf56823653cd3b0b299e179932c1fae117b03cae220e121d96ae8b3a06"

def inventory(path):
    # No disk contents, game code, assets or paths in the output.
    if not stat.S_ISREG(path.stat().st_mode) or path.stat().st_size != SIZE:
        raise ValueError("Expected a regular 901120-byte DD ADF")
    with path.open("rb") as file:
        data = file.read(SIZE + 1)
    if len(data) != SIZE:
        raise ValueError("Unexpected image length")
    digest = hashlib.sha256(data).hexdigest()
    boot = data[:1024]
    # The standard Amiga boot checksum is a big-endian end-around carry.
    checksum = 0
    for offset in range(0, 1024, 4):
        checksum += int.from_bytes(boot[offset:offset+4], "big")
        checksum = (checksum & 0xFFFFFFFF) + (checksum >> 32)
    return {
        "bytes": SIZE,
        "sha256": digest,
        "standard_dos_signature": boot[:3] == b"DOS",
        "boot_checksum_matches_standard": checksum == 0xFFFFFFFF,
        "reference": "lotus2-qualified-image" if digest == LOTUS_II else "unqualified-candidate",
        "note": "Unknown hashes do not identify a game or establish compatibility."
    }

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("adf", type=Path, nargs="+")
    args = parser.parse_args()
    for i, path in enumerate(args.adf, 1):
        try:
            print(json.dumps({"candidate": i, **inventory(path)}, sort_keys=True))
        except (OSError, ValueError):
            parser.exit(1, f"Candidate {i}: unreadable or unsupported resource.\n")

if __name__ == "__main__":
    main()
