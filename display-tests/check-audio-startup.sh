#!/bin/sh
set -eu
[ "$(uname -s)" = Darwin ] || { echo 'D29 realtime audio device qualification requires macOS' >&2; exit 2; }
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
TEMP=$(mktemp -d)
trap 'rm -rf "$TEMP"' EXIT HUP INT TERM
# Never run automatically in headless CI: this opens the default system audio
# graph and must be explicitly opted in on the authorized local Mac.
swiftc -O -framework AVFoundation "$ROOT/preview/AudioRouteDiagnostics.swift" \
    "$ROOT/preview/HostPCMOutput.swift" \
    "$ROOT/display-tests/AudioStartupTest.swift" -o "$TEMP/audio-startup-test"
"$TEMP/audio-startup-test"
"$TEMP/audio-startup-test" --isolated
"$TEMP/audio-startup-test" --boundaries
swiftc -O "$ROOT/preview/AudioRouteDiagnostics.swift" \
    "$ROOT/display-tests/AudioRouteDiagnosticsTest.swift" -o "$TEMP/audio-route-diagnostics-test"
"$TEMP/audio-route-diagnostics-test"
