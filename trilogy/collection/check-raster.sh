#!/bin/sh
# Two deterministic private runs. No framebuffer, RAM or audio export.
set -eu
[ "$#" -eq 2 ] || { echo "Usage: $0 MUSASHI PRIVATE_ADF" >&2; exit 2; }
musashi=$(CDPATH= cd -- "$1" && pwd)
reference=$(python3 -c 'from pathlib import Path; import sys; print(Path(sys.argv[1]).resolve(strict=True))' "$2")
cd "$(dirname "$0")/../.."
[ "$(git -C "$musashi" rev-parse HEAD)" = 313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd ] ||
    { echo "Unexpected Musashi version" >&2; exit 2; }
mkdir -p build/coverage
run_raster_audit() {
    label=$1
    shift
    clang -std=c11 -O3 -Wall -Wextra -Werror -DLOTUS_RASTER_AUDIT "$@" \
        -I research -I "$musashi" -I preview preview/lotus_preview.c trilogy/collection/RasterCoverage.c \
        "$musashi/m68kcpu.o" "$musashi/m68kops.o" "$musashi/m68kdasm.o" "$musashi/softfloat/softfloat.o" \
        -o "build/coverage/$label"
    echo "Checking $label"
    "build/coverage/$label" "$reference"
}
run_raster_audit baseline
run_raster_audit color00 -DLOTUS_OCS_BACKGROUND
