#!/usr/bin/env python3
"""Verify the copied D16 files against the pinned reusable engine."""
import pathlib
import subprocess
import sys
kit = pathlib.Path(sys.argv[1])
rev = "b917bbc21bb17cc9fa5b21c5fda8677c811993aa"
files = {"preview/" + n: "display-engine/" + n for n in (
    "CRTMaskLibrary.swift", "DisplayCheck.swift", "DisplayStudio.swift",
    "DisplayStudioRenderer.swift", "MonitorGallery.swift")}
files["display-tests/DisplayStudioTest.swift"] = "display-engine/tests/DisplayStudioTest.swift"
for host, shared in files.items():
    expected = subprocess.check_output(["git", "-C", str(kit), "show", rev + ":" + shared])
    if pathlib.Path(host).read_bytes() != expected:
        raise SystemExit("D16 source mismatch: " + host)
print("PASS six shared D16 sources at " + rev)
