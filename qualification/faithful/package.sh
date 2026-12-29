#!/bin/bash
# Local experiment only. No embedded disk, updater or shared preferences.
set -euo pipefail
out=${LOTUS_QUALIFICATION_BUILD:-build-faithful}
bin="$out/InteractivePreviewARK"
dest=${1:-"$out"}
mkdir -p "$dest"
app="$dest/Ultimate Lotus 2 Faithful.app"
test -x "$bin"
test ! -e "$app"
python3 - "$out/Info-Faithful.plist" <<'PY'
import plistlib,sys
from pathlib import Path
src=plistlib.loads(Path("preview/Info-Hybrid.plist").read_bytes())
info={k:v for k,v in src.items() if not k.startswith("SU")}
info.update(CFBundleIdentifier="com.retroshoppt.ultimatelotus2.faithful",
            CFBundleDisplayName="Ultimate Lotus 2 Faithful",CFBundleName="Ultimate Lotus 2 Faithful",
            CFBundleShortVersionString="0.40.1",CFBundleVersion="401")
Path(sys.argv[1]).write_bytes(plistlib.dumps(info))
PY
bash preview/package-app.sh "$bin" "$app" "$out/Info-Faithful.plist" "" ""
test ! -e "$app/Contents/Resources/reference.adf"
test ! -e "$app/Contents/Frameworks/Sparkle.framework"
