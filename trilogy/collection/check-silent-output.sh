#!/bin/sh
# A separate, explicitly requested zero-sample test of the Mac default output.
set -eu
[ "$#" -eq 2 ] && [ "$2" = --silent-output ] || { echo "Usage: $0 ARK_SOURCE --silent-output" >&2; exit 2; }
ark=$(CDPATH= cd -- "$1" && pwd)
cd "$(dirname "$0")/../.."
git -C "$ark" diff --quiet 114ca5b42d7f786a7df0377936c57d7fa2617c16 -- \
    runtime/ark_stereo_queue.c runtime/ark_stereo_queue.h runtime/apple/ARKNative.h runtime/apple/ARKRealtimeStereo.swift \
    audio/paula_hd/apple/PaulaAdaptiveBuffer.swift audio/paula_hd/apple/PaulaAudioRoutes.swift
mkdir -p build/zero-test
clang -std=c11 -O2 -Wall -Wextra -Werror -pedantic -I "$ark/runtime" -c "$ark/runtime/ark_stereo_queue.c" -o build/zero-test/queue.o
xcrun swiftc -swift-version 5 -O -whole-module-optimization -num-threads 2 -framework AVFoundation -framework CoreAudio \
    -import-objc-header "$ark/runtime/apple/ARKNative.h" "$ark/runtime/apple/ARKRealtimeStereo.swift" \
    "$ark/audio/paula_hd/apple/PaulaAdaptiveBuffer.swift" "$ark/audio/paula_hd/apple/PaulaAudioRoutes.swift" \
    trilogy/collection/LiveStereo.swift trilogy/collection/LivePreview.swift trilogy/collection/SilentOutputCheck.swift \
    build/zero-test/queue.o -o build/zero-test/check
build/zero-test/check --silent-output
