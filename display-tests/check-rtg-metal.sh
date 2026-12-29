#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
if [ "$(uname -s)" != Darwin ]; then echo 'NOT RUN: requires macOS and Metal';exit 2;fi
TMP=$(mktemp -d);trap 'rm -rf "$TMP"' EXIT HUP INT TERM
swiftc -I "$ROOT/shared/metal_pacing" -swift-version 5 -O -framework Cocoa -framework Metal \
 "$ROOT/preview/DisplayEngine.swift" "$ROOT/preview/GameConfiguration.swift" "$ROOT/preview/PresentationTimeline.swift" \
 "$ROOT/preview/CRTMaskLibrary.swift" "$ROOT/preview/DisplayD7.swift" "$ROOT/preview/CRTDisplay.swift" "$ROOT/saga/SagaMetal.swift" \
 "$ROOT/display-tests/RTGMetalTest.swift" -o "$TMP/test"
"$TMP/test" "$ROOT/saga/SagaKernels.metal"
