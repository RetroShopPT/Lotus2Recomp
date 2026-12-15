#!/bin/sh
# A single source boundary for the app, private reference run and silent probe.
set -eu
[ "$#" -eq 1 ] || { echo "Usage: $0 ARK_SOURCE" >&2; exit 2; }
pin=$(cat "$(dirname "$0")/ARK_REVISION")
if [ "$(git -C "$1" rev-parse HEAD)" != "$pin" ]; then
    echo "Expected AmigaRecompKit at $pin" >&2
    exit 2
fi
git -C "$1" diff --quiet "$pin" -- interface-engine runtime/ark_session.c runtime/ark_session.h \
    runtime/ark_stereo_queue.c runtime/ark_stereo_queue.h runtime/apple/ARKNative.h \
    runtime/apple/ARKRealtimeStereo.swift audio/paula_hd/apple/PaulaAdaptiveBuffer.swift \
    audio/paula_hd/apple/PaulaAudioRoutes.swift macos/ControllerMapping.swift \
    macos/ControllerEngine/ControllerEngineRouting.swift display-engine/DisplayEngine.swift \
    display-engine/CRTMaskLibrary.swift display-engine/DisplayD7.swift || {
        echo "AmigaRecompKit inputs differ from the pinned revision" >&2
        exit 2
    }
