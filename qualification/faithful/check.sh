#!/bin/bash
set -euo pipefail
test -f "$1" || { echo "Supply PRIVATE_ADF" >&2; exit 2; }
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
for mode in pal ntsc; do
    for engine in faithful t3 musashi; do
        build-faithful/faithful_race "$1" "$mode" "$engine" > "$out/$engine"
    done
    cmp "$out/faithful" "$out/t3"
    echo "PASS $mode Faithful/C14 $(wc -l < "$out/t3") checkpoints"
done
