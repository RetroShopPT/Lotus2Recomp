#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
stage=$(mktemp -d "${TMPDIR:-/tmp}/studio-test.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
app="$stage/Studio Probe.app"
mkdir -p "$app/Contents/MacOS"
swiftc -swift-version 5 Library.swift tests/Probe.swift -o "$stage/driver"
cp "$stage/driver" "$app/Contents/MacOS/Probe"
python3 - "$app/Contents/Info.plist" <<'PY'
import plistlib, sys, uuid
with open(sys.argv[1], "wb") as out:
    plistlib.dump(dict(CFBundleIdentifier="pt.retroshoppt.collection.probe." + uuid.uuid4().hex,
                       CFBundleName="Studio Probe", CFBundleVersion="1", CFBundlePackageType="APPL",
                       LSUIElement=True, CFBundleExecutable="Probe"), out)
PY
codesign --force --sign - "$app"
"$stage/driver" "$app" games.json
