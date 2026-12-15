#!/bin/bash
# Assemble a separate Progressive app. Read only the license notices from the exact 0.32 archive.
set -euo pipefail
cd "$(dirname "$0")/../.."
old=$1
app="$PWD/build/Release033/Ultimate Lotus 2.app"
test ! -e "$app"
test -n "$SPARKLE_DIR"
test "$(shasum -a 256 "$old" | cut -d' ' -f1)" = 77b9ba4a844115f92443567c8fe0acec30179a147d9cd7da9c837c3b807bb950
preview/package-app.sh build/InteractivePreviewARK "$app" preview/Info-Hybrid.plist "" "$SPARKLE_DIR"
python3 - "$old" "$app" <<'PY'
import json, pathlib, plistlib, sys, zipfile
base=pathlib.Path(sys.argv[2])/"Contents"
plist=plistlib.loads((base/"Info.plist").read_bytes())
assert plist["CFBundleIdentifier"]=="com.retroshoppt.ultimatelotus2.progressive"
assert (plist["CFBundleShortVersionString"],plist["CFBundleVersion"])==("0.33","33")
assert plist["SURequireSignedFeed"] and plist["SUVerifyUpdateBeforeExtraction"]
manifest=json.loads((base/"Resources/Manuals/manifest.json").read_text())
assert manifest["edition"]=="0.33"
assert {i["code"] for i in manifest["languages"]}=={"en","pt-PT","es","fr","it","de"}
assert not any(f.suffix.lower() in {".adf",".ipf",".hdf",".dms",".rom"} for f in base.rglob("*"))
notices=base/"Resources/Licenses"
notices.mkdir()
with zipfile.ZipFile(sys.argv[1]) as archive:
    for name in ("AmigaRecompKit-MIT","Sparkle","Lotus-MIT","SoftFloat","Musashi"):
        text=archive.read("Ultimate Lotus 2.app/Contents/Resources/Licenses/"+name+".txt")
        assert text.strip()
        (notices/(name+".txt")).write_bytes(text)
PY
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
echo "PASS assembled disk-free 0.33 candidate, six manuals and five license notices"
