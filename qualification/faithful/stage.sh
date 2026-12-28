#!/bin/bash
# Keep the synthetic port tape and all comparison rows local and temporary.
set -euo pipefail
test -f "$1" || { echo "Supply PRIVATE_ADF" >&2; exit 2; }
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
runner=build-faithful/faithful_race
"$runner" "$1" pal faithful --stage-record "$out/inputs" >"$out/faithful"
"$runner" "$1" pal t3 --stage-replay "$out/inputs" >"$out/c14"
cmp "$out/faithful" "$out/c14"
test "$(wc -l < "$out/faithful")" -eq 255
echo 'PASS PAL first stage, Faithful and C14 matched all 255 checkpoints'
