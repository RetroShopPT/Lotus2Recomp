#!/bin/sh
# Portable tests against the applied checkout. Not a macOS application build.
set -eu
ROOT=$(cd "$1" && pwd)
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
python3 - "$ROOT" "$TMP" <<'PY'
from pathlib import Path
import sys
root,tmp=map(Path,sys.argv[1:]);s=(root/'preview/CRTMaskLibrary.swift').read_text()
s=s.replace('import Cocoa\n','');a=s.index('    func swatch(');b=s.index('    static func selfTest()',a);s=s[:a]+s[b:];s=s.replace('            precondition(mode.swatch(strength:0.55,pitch:1,compensation:true).isValid)\n','');s=s.replace('neutral RGB averages, swatches,','neutral RGB averages,');(tmp/'CRTMaskPortable.swift').write_text(s)
s=(root/'preview/GameConfiguration.swift').read_text();a=s.index('// Host-only presentation. No guest clock or sound adjustment.');b=s.index('// Application-specific bridge',a);(tmp/'HighRefreshPolicy.swift').write_text('import Foundation\n'+s[a:b])
PY
swiftc -Onone "$ROOT/preview/GameConfiguration.swift" "$ROOT/preview/DisplayEngine.swift" "$ROOT/preview/PresentationTimeline.swift" "$ROOT/preview/ControllerMapping.swift" "$TMP/CRTMaskPortable.swift" "$HERE/tests/CombinedModelTest.swift" -o "$TMP/model"
"$TMP/model"
swiftc -Onone "$TMP/HighRefreshPolicy.swift" "$HERE/tests/HighRefreshTest.swift" -o "$TMP/refresh"
"$TMP/refresh"
swiftc -Onone "$ROOT/preview/PresentationTimeline.swift" "$HERE/tests/TimelineHighRefreshTest.swift" -o "$TMP/timeline"
"$TMP/timeline"
PYTHONDONTWRITEBYTECODE=1 python3 "$HERE/tests/test_analyze_fps.py"
python3 "$HERE/tests/gpa_portable_test.py" "$ROOT"
swiftc -Onone "$ROOT/preview/GameArchive.swift" "$HERE/tests/GameArchiveTest.swift" -o "$TMP/archive"
"$TMP/archive"
swiftc -Onone "$ROOT/preview/ArchiveReaderState.swift" "$HERE/tests/ArchiveReaderStateTest.swift" -o "$TMP/reader"
"$TMP/reader"
swiftc -Onone "$ROOT/interface/InterfaceInteraction.swift" "$ROOT/preview/LotusShowcase.swift" "$ROOT/preview/GameArchive.swift" "$HERE/tests/ShowcaseTest.swift" -o "$TMP/showcase"
"$TMP/showcase"
swiftc -swift-version 5 -Onone "$ROOT/interface/InterfaceEngine.swift" "$ROOT/preview/LotusInterfaceProfile.swift" "$HERE/tests/InterfaceEngineTest.swift" -o "$TMP/interface_engine"
"$TMP/interface_engine"
swiftc -swift-version 5 -Onone "$ROOT/interface/InterfaceEngine.swift" "$ROOT/preview/LotusInterfaceProfile.swift" "$HERE/tests/InterfaceDashboardTest.swift" -o "$TMP/dashboard"
"$TMP/dashboard"
swiftc -swift-version 5 -Onone "$ROOT/interface/InterfaceInteraction.swift" "$ROOT/interface/InterfaceQuickMenu.swift" "$ROOT/preview/LotusQuickSettings.swift" "$ROOT/preview/GameConfiguration.swift" "$ROOT/preview/DisplayEngine.swift" "$ROOT/preview/PresentationTimeline.swift" "$TMP/CRTMaskPortable.swift" "$HERE/tests/InterfaceQuickMenuTest.swift" -o "$TMP/quick_menu"
"$TMP/quick_menu"
swiftc -swift-version 5 -Onone "$ROOT/interface/InterfaceInteraction.swift" "$ROOT/preview/LotusShowcase.swift" "$ROOT/preview/GameArchive.swift" "$HERE/tests/InterfaceInteractionTest.swift" -o "$TMP/interaction"
"$TMP/interaction"
swiftc -frontend -parse "$ROOT/interface/InterfaceInteraction.swift" "$ROOT/interface/InterfaceEngine.swift" "$ROOT/interface/InterfaceQuickMenu.swift" "$ROOT/interface/InterfaceQuickOverlay.swift" "$ROOT/preview/LotusInterfaceProfile.swift" "$ROOT/preview/LotusQuickSettings.swift"
for f in LotusShowcase LotusShowcaseView ArchiveReaderState ArchiveReaderWindow GameArchive ConfigurationWindow InteractivePreview CRTDisplay GameConfiguration ControllerMapping ControllerMappingWindow CRTMaskLibrary PresentationTimeline DemosceneTheme; do swiftc -frontend -parse "$ROOT/preview/$f.swift"; done
printf '%s\n' 'PASS: syntax parse of twenty Swift files (not AppKit/Metal type checking)'

printf '%s\n' 'import Foundation' '@main struct IE06AdapterTest { static func main() { LotusInterfaceSession.selfTest() } }' > "$TMP/IE06AdapterTest.swift"
swiftc -swift-version 5 -Onone "$ROOT/interface/InterfaceEngine.swift" "$ROOT/interface/InterfaceInteraction.swift" "$ROOT/interface/InterfaceQuickMenu.swift" "$ROOT/interface/InterfaceHostSession.swift" \
  "$ROOT/interface/InterfaceLanguage.swift" "$ROOT/interface/InterfaceStudioText.swift" "$ROOT/interface/InterfaceStudioOptions.swift" \
  "$ROOT/preview/LotusQuickSettings.swift" "$ROOT/preview/LotusInterfaceSession.swift" "$ROOT/preview/GameConfiguration.swift" "$ROOT/preview/DisplayEngine.swift" "$ROOT/preview/PresentationTimeline.swift" "$TMP/CRTMaskPortable.swift" "$TMP/IE06AdapterTest.swift" -o "$TMP/ie06"
"$TMP/ie06"
