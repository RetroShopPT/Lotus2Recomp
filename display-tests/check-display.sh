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
cc -O2 -std=c11 -Wall -Wextra -Werror -I "$ROOT/preview" "$ROOT/preview/display_compare.c" "$ROOT/display-tests/compare_test.c" -o "$TMP/compare"
if [ "${DISPLAY_COMPARE_BENCH:-0}" = 1 ]; then "$TMP/compare" --benchmark; else "$TMP/compare"; fi
# D19 portable CPU pixel conversion; vImage parity is Mac-only.
if [ "$(uname -s)" = Darwin ]; then D19_ACCEL="-framework Accelerate"; else D19_ACCEL=""; fi
cc -O3 -std=c11 -Wall -Wextra -Werror -I "$ROOT/preview" "$ROOT/preview/display_compare.c" "$ROOT/display-tests/rgba_convert_test.c" $D19_ACCEL -o "$TMP/d19-convert"
"$TMP/d19-convert"
cc -O3 -DDISPLAY_FORCE_SCALAR -std=c11 -Wall -Wextra -Werror -I "$ROOT/preview" "$ROOT/preview/display_compare.c" "$ROOT/display-tests/rgba_convert_test.c" $D19_ACCEL -o "$TMP/d19-convert-scalar"
"$TMP/d19-convert-scalar"
# D20 conservative CPU-only pixel conversion dispatcher qualification.
cc -O3 -std=c11 -Wall -Wextra -Werror -I "$ROOT/preview" "$ROOT/preview/display_compare.c" "$ROOT/preview/monica_convert.c" "$ROOT/display-tests/monica_convert_test.c" $D19_ACCEL -o "$TMP/d20-convert"
"$TMP/d20-convert"
cc -O3 -DDISPLAY_FORCE_SCALAR -std=c11 -Wall -Wextra -Werror -I "$ROOT/preview" "$ROOT/preview/display_compare.c" "$ROOT/preview/monica_convert.c" "$ROOT/display-tests/monica_convert_test.c" $D19_ACCEL -o "$TMP/d20-convert-scalar"
"$TMP/d20-convert-scalar"
# D26 AUTO dispatch boundary: normal, scalar and optional sanitizer variants.
for extra in normal scalar; do
  if [ "$extra" = scalar ]; then force=-DDISPLAY_FORCE_SCALAR; else force=; fi
  cc -O2 -std=c11 -Wall -Wextra -Werror $force -I "$ROOT/preview/" "$ROOT/preview/display_compare.c" "$ROOT/preview/monica_convert.c" "$ROOT/display-tests/monica_auto_threshold_test.c" $D19_ACCEL -o "$TMP/d26-auto-$extra"
  "$TMP/d26-auto-$extra"
done
if [ "${MONICA_D22_SANITIZE:-0}" = 1 ]; then
  for extra in normal scalar; do
    if [ "$extra" = scalar ]; then force=-DDISPLAY_FORCE_SCALAR; else force=; fi
    cc -O1 -g -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -fno-omit-frame-pointer $force -I "$ROOT/preview/" "$ROOT/preview/display_compare.c" "$ROOT/preview/monica_convert.c" "$ROOT/display-tests/monica_auto_threshold_test.c" $D19_ACCEL -o "$TMP/d26-auto-sanitize-$extra"
    "$TMP/d26-auto-sanitize-$extra"
  done
fi
# D22 deterministic pixel/aliasing fuzz: two CPU backends.
cc -O3 -std=c11 -Wall -Wextra -Werror -I "$ROOT/preview" "$ROOT/preview/display_compare.c" "$ROOT/preview/monica_convert.c" "$ROOT/display-tests/monica_convert_fuzz.c" $D19_ACCEL -o "$TMP/d22-fuzz"
"$TMP/d22-fuzz"
cc -O3 -DDISPLAY_FORCE_SCALAR -std=c11 -Wall -Wextra -Werror -I "$ROOT/preview" "$ROOT/preview/display_compare.c" "$ROOT/preview/monica_convert.c" "$ROOT/display-tests/monica_convert_fuzz.c" $D19_ACCEL -o "$TMP/d22-fuzz-scalar"
"$TMP/d22-fuzz-scalar"
# D23 exact allocation-boundary guard page tests: macOS only.
if [ "$(uname -s)" = Darwin ]; then
  for extra in normal scalar; do
    if [ "$extra" = scalar ]; then force=-DDISPLAY_FORCE_SCALAR; else force=; fi
    cc -O3 -std=c11 -Wall -Wextra -Werror $force -I "$ROOT/preview" "$ROOT/preview/display_compare.c" "$ROOT/preview/monica_convert.c" "$ROOT/display-tests/monica_convert_guard.c" $D19_ACCEL -o "$TMP/d23-guard-$extra"
    "$TMP/d23-guard-$extra"
  done
fi
# Optional ASan/UBSan gate on macOS, never in the shipped app.
if [ "${MONICA_D22_SANITIZE:-0}" = 1 ]; then
  [ "$(uname -s)" = Darwin ] || { echo 'D22 sanitizers require macOS'; exit 2; }
  for extra in normal scalar; do
    if [ "$extra" = scalar ]; then force=-DDISPLAY_FORCE_SCALAR; else force=; fi
    cc -O1 -g -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -fno-omit-frame-pointer $force -I "$ROOT/preview" "$ROOT/preview/display_compare.c" "$ROOT/preview/monica_convert.c" "$ROOT/display-tests/monica_convert_fuzz.c" $D19_ACCEL -o "$TMP/d22-sanitize-$extra"
    "$TMP/d22-sanitize-$extra"
    cc -O1 -g -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -fno-omit-frame-pointer $force -I "$ROOT/preview" "$ROOT/preview/display_compare.c" "$ROOT/preview/monica_convert.c" "$ROOT/display-tests/monica_convert_guard.c" $D19_ACCEL -o "$TMP/d23-sanitize-$extra"
    "$TMP/d23-sanitize-$extra"
  done
fi
cc -O2 -std=c11 -Wall -Wextra -Werror -c "$ROOT/preview/display_compare.c" -o "$TMP/display_compare.o"
swiftc -D DISPLAY_NATIVE_COMPARE -import-objc-header "$ROOT/preview/display_compare.h" -O "$TMP/display_compare.o" "$ROOT/preview/DisplayEngine.swift" "$ROOT/preview/GameConfiguration.swift" "$ROOT/preview/PresentationTimeline.swift" "$TMP/CRTMaskPortable.swift" "$ROOT/display-tests/DisplayEngineTest.swift" -o "$TMP/test"
"$TMP/test"
for f in DisplayEngine CRTDisplay CRTMaskLibrary GameConfiguration PresentationTimeline ConfigurationWindow InteractivePreview; do swiftc -frontend -parse "$ROOT/preview/$f.swift"; done
printf '%s\n' 'PASS: seven Swift files parsed; AppKit and Metal not typechecked by this script'
