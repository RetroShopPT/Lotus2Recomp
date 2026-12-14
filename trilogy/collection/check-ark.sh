#!/bin/sh
# Private headless qualification of the actual native collection host.
set -eu
[ "$#" -eq 4 ] || { echo "Usage: $0 ARK_SOURCE MUSASHI PRIVATE_ADF EXISTING_MANUALS_DIR" >&2; exit 2; }
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
ark=$(CDPATH= cd -- "$1" && pwd)
musashi=$(CDPATH= cd -- "$2" && pwd)
fixture=$(python3 -c 'import sys;from pathlib import Path;print(Path(sys.argv[1]).resolve())' "$3")
manuals=$(CDPATH= cd -- "$4" && pwd)
[ "$(uname -s)" = Darwin ] && [ "$(uname -m)" = arm64 ]
[ "$(git -C "$musashi" rev-parse HEAD)" = 313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd ]
git -C "$ark" diff --quiet 06b331cbbcc6be3c9149feec2c6f81f94a6dac14 -- runtime/ark_session.c runtime/ark_session.h runtime/apple/ARKOriginalMedia.swift display-engine/DisplayD7.swift
cd "$root"
build=build/ark-collection-int09
make BUILD="$build" MUSASHI="$musashi" "$build/lotus_preview.o"
clang -std=c11 -O2 -Wall -Wextra -Werror -pedantic trilogy/lotus2_worker.c "$build/lotus_preview.o" "$musashi/m68kcpu.o" "$musashi/m68kops.o" "$musashi/m68kdasm.o" "$musashi/softfloat/softfloat.o" -o "$build/lotus2-worker"
clang -std=c11 -O2 -Wall -Wextra -Werror -pedantic trilogy/collection/protocol_fixture.c -o "$build/protocol-fixture"
clang -std=c11 -O2 -Wall -Wextra -Werror -pedantic -I "$ark/runtime" -c "$ark/runtime/ark_session.c" -o "$build/ark_session.o"
swiftc -swift-version 5 -O -framework AppKit -framework Metal -framework AVFoundation -import-objc-header "$ark/runtime/ark_session.h" trilogy/manual-reader/ManualReader.swift trilogy/collection/CollectionRuntime.swift trilogy/collection/CollectionWindow.swift trilogy/collection/LivePreview.swift trilogy/collection/CollectionTests.swift trilogy/collection/ARKCollectionQualification.swift "$ark/runtime/apple/ARKOriginalMedia.swift" "$ark/display-engine/DisplayD7.swift" "$build/ark_session.o" -o "$build/collection-qualification"
"$build/collection-qualification" "$manuals" "$build/protocol-fixture" "$build/lotus2-worker" "$fixture"
