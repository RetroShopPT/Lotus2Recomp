#!/bin/sh
# Private headless qualification of the actual native collection host.
set -eu
[ "$#" -eq 5 ] || { echo "Usage: $0 ARK_SOURCE MUSASHI PRIVATE_ADF EXISTING_MANUALS_DIR IE16_SOURCE" >&2; exit 2; }
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
ark=$(CDPATH= cd -- "$1" && pwd)
musashi=$(CDPATH= cd -- "$2" && pwd)
fixture=$(python3 -c 'import sys;from pathlib import Path;print(Path(sys.argv[1]).resolve())' "$3")
manuals=$(CDPATH= cd -- "$4" && pwd)
ie=$(CDPATH= cd -- "$5" && pwd)
[ "$(uname -s)" = Darwin ] && [ "$(uname -m)" = arm64 ]
[ "$(git -C "$musashi" rev-parse HEAD)" = 313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd ]
git -C "$ark" diff --quiet 46b007d3f18397602141c44b578e6dfb76913715 -- runtime/ark_session.c runtime/ark_session.h interface-engine/InterfacePauseOverlay.swift \
    macos/ControllerMapping.swift macos/ControllerEngine/ControllerEngineRouting.swift \
    runtime/ark_stereo_queue.c runtime/ark_stereo_queue.h runtime/apple/ARKNative.h \
    runtime/apple/ARKRealtimeStereo.swift audio/paula_hd/apple/PaulaAdaptiveBuffer.swift audio/paula_hd/apple/PaulaAudioRoutes.swift
cd "$root"
# Only consume the pinned shared UI, excluding unrelated engine adapters.
git -C "$ie" diff --quiet be90e01c1a950780127900b6df06620b5024fd06 -- interface-engine
set -- trilogy/interface/BackupEngine.swift
for src in trilogy/interface/Interface*.swift InterfaceVisualProfileEditor.swift InterfaceVisualProfileEditorPanel.swift; do
    set -- "$@" "$ie/interface-engine/${src##*/}"
done
build=build/ark-stereo-qualification
make BUILD="$build" MUSASHI="$musashi" "$build/lotus_trilogy.o"
clang -std=c11 -O2 -Wall -Wextra -Werror -pedantic trilogy/lotus2_worker.c "$build/lotus_trilogy.o" "$musashi/m68kcpu.o" "$musashi/m68kops.o" "$musashi/m68kdasm.o" "$musashi/softfloat/softfloat.o" -o "$build/lotus2-worker"
clang -std=c11 -O2 -Wall -Wextra -Werror -pedantic trilogy/collection/protocol_fixture.c -o "$build/protocol-fixture"
clang -std=c11 -O2 -Wall -Wextra -Werror -pedantic -I "$ark/runtime" -c "$ark/runtime/ark_session.c" -o "$build/ark_session.o"
clang -std=c11 -O2 -Wall -Wextra -Werror -pedantic -I "$ark/runtime" -c "$ark/runtime/ark_stereo_queue.c" -o "$build/ark_stereo_queue.o"
swiftc -DTRILOGY_QUALIFICATION -swift-version 5 -O -whole-module-optimization -num-threads 2 -framework AppKit -framework GameController -framework Metal -framework MetalKit -framework AVFoundation -framework CoreAudio -import-objc-header "$ark/runtime/apple/ARKNative.h" \
    "$ark/runtime/apple/ARKRealtimeStereo.swift" "$ark/audio/paula_hd/apple/PaulaAdaptiveBuffer.swift" "$ark/audio/paula_hd/apple/PaulaAudioRoutes.swift" \
    "$ark/macos/ControllerMapping.swift" "$ark/macos/ControllerEngine/ControllerEngineRouting.swift" \
    trilogy/collection/LivePresentationProbe.swift trilogy/collection/LiveGamepads.swift trilogy/collection/LiveGamepadTests.swift \
    trilogy/collection/LiveStereo.swift trilogy/collection/LiveStereoTests.swift "$build/ark_stereo_queue.o" \
     trilogy/manual-reader/ManualReader.swift trilogy/collection/CollectionRuntime.swift trilogy/collection/CollectionWindow.swift trilogy/collection/CollectionDisplayView.swift preview/DisplayEngine.swift preview/GameConfiguration.swift preview/PresentationTimeline.swift preview/CRTMaskLibrary.swift preview/DisplayD7.swift preview/CRTDisplay.swift trilogy/collection/LivePreview.swift trilogy/collection/CollectionTests.swift trilogy/collection/CollectionController.swift trilogy/collection/CollectionIE16Tests.swift trilogy/collection/CollectionVisualTools.swift trilogy/collection/CollectionVisualEditor.swift "$@" "$ark/interface-engine/InterfacePauseOverlay.swift" trilogy/collection/ARKCollectionQualification.swift "$build/ark_session.o" -o "$build/collection-qualification"
"$build/collection-qualification" "$manuals" "$build/protocol-fixture" "$build/lotus2-worker" "$fixture"
