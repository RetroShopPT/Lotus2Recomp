#!/bin/sh
set -eu
[ "$(uname -s)" = Darwin ] || { echo 'D27 requires macOS and Metal'; exit 2; }
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
variants="normal scalar"
[ "${MONICA_D22_SANITIZE:-0}" != 1 ] || variants="$variants sanitize sanitize-scalar"
for variant in $variants; do
    force=
    case "$variant" in *scalar) force=-DDISPLAY_FORCE_SCALAR;; esac
    flags="-O2"
    case "$variant" in sanitize*) flags="-O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer";; esac
    cc $flags -std=c11 -Wall -Wextra -Werror $force -I "$ROOT/preview" -c "$ROOT/preview/display_compare.c" -o "$TMP/compare.o"
    cc $flags -std=c11 -Wall -Wextra -Werror $force -I "$ROOT/preview" -c "$ROOT/preview/monica_convert.c" -o "$TMP/convert.o"
    cc $flags -fobjc-arc -Wall -Wextra -Werror -I "$ROOT/preview" "$ROOT/display-tests/monica_offscreen_test.m" "$TMP/compare.o" "$TMP/convert.o" -framework Foundation -framework Metal -framework Accelerate -o "$TMP/offscreen"
    "$TMP/offscreen"
done
