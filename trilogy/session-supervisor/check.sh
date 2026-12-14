#!/bin/sh
# Native source-only worker + actual pinned Session Engine. No app or media copy.
set -eu
[ "$#" -eq 3 ] || { echo "Usage: $0 ARK_SOURCE MUSASHI PRIVATE_ADF" >&2; exit 2; }
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
ark=$(CDPATH= cd -- "$1" && pwd)
musashi=$(CDPATH= cd -- "$2" && pwd)
fixture=$(python3 -c 'import sys;from pathlib import Path;print(Path(sys.argv[1]).resolve())' "$3")
[ "$(uname -s)" = Darwin ] && [ "$(uname -m)" = arm64 ]
[ "$(git -C "$musashi" rev-parse HEAD)" = 313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd ]
git -C "$ark" diff --quiet c8d47e56d570126c45660868b3c1692ddaf51850 -- runtime/ark_session.c runtime/ark_session.h
cd "$root"
build=build/session-int06
make BUILD="$build" MUSASHI="$musashi" "$build/lotus_preview.o"
clang -std=c11 -O2 -Wall -Wextra -Werror -pedantic trilogy/lotus2_worker.c "$build/lotus_preview.o" "$musashi/m68kcpu.o" "$musashi/m68kops.o" "$musashi/m68kdasm.o" "$musashi/softfloat/softfloat.o" -o "$build/lotus2-worker"
clang -std=c11 -O2 -Wall -Wextra -Werror -pedantic -dynamiclib -I "$ark/runtime" trilogy/session-supervisor/session_binding.c "$ark/runtime/ark_session.c" -o "$build/libark-session-binding.dylib"
PYTHONDONTWRITEBYTECODE=1 python3 trilogy/session-supervisor/session_test.py "$build/libark-session-binding.dylib" "$build/lotus2-worker" "$fixture"
