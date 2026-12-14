#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
python3 - "$ROOT" "$TMP" <<'PY'
from pathlib import Path
import sys
root,tmp=map(Path,sys.argv[1:]);s=(root/'preview/CRTMaskLibrary.swift').read_text()
s=s.replace('import Cocoa\n','');a=s.index('    func swatch(');b=s.index('    static func selfTest()',a);s=s[:a]+s[b:];s=s.replace('            precondition(mode.swatch(strength:0.55,pitch:1,compensation:true).isValid)\n','');s=s.replace('neutral RGB averages, swatches,','neutral RGB averages,');(tmp/'CRTMaskPortable.swift').write_text(s)
PY
swiftc -O "$ROOT/preview/DisplayEngine.swift" "$ROOT/preview/GameConfiguration.swift" "$ROOT/preview/PresentationTimeline.swift" "$TMP/CRTMaskPortable.swift" "$ROOT/display-tests/DisplayEngineTest.swift" -o "$TMP/test"
"$TMP/test"
for f in DisplayEngine CRTDisplay CRTMaskLibrary GameConfiguration PresentationTimeline ConfigurationWindow InteractivePreview; do swiftc -frontend -parse "$ROOT/preview/$f.swift"; done
printf '%s\n' 'PASS: seven Swift files parsed; AppKit and Metal not typechecked by this script'
