#!/bin/bash
# Called from the project root. Private outputs go to a new local directory.
set -euo pipefail
umask 077
: "$PRIVATE_ADF" "$NC28_SOURCE" "$NC29_SOURCE" "$ARK_AS04_SOURCE" "$FAITHFUL_SOURCE"
test -f "$PRIVATE_ADF"
out="$1"
mkdir -m 700 "$out"
export AS04_PALETTE_EXPERIMENT=1 PYTHONDONTWRITEBYTECODE=1
for v in 28 29; do
    export LOTUS_NC_VERSION="$v"
    if [ "$v" = 28 ]; then export LOTUS_NC_SOURCE="$NC28_SOURCE"
    else export LOTUS_NC_SOURCE="$NC29_SOURCE";fi
    build="build-nc$v"
    make -j2 BUILD="$build" "$build/faithful_race" "$build/InteractivePreviewARK" "$build/nc-race" >"$out/build$v.log" 2>&1
    LOTUS_QUALIFICATION_BUILD="$build" bash qualification/faithful/package.sh "$out/pkg$v" >"$out/package$v.log" 2>&1
    codesign --verify --deep --strict "$out/pkg$v/Ultimate Lotus 2 Faithful.app"
    "$build/faithful_race" "$PRIVATE_ADF" pal faithful --stage >"$out/race$v.rows" 2>"$out/race$v.summary"
    test "$(wc -l <"$out/race$v.rows")" -eq 255
done
cmp "$out/race28.rows" "$out/race29.rows"
failure=0
for v in 28 29; do
    bin="$out/pkg$v/Ultimate Lotus 2 Faithful.app/Contents/MacOS/InteractivePreview"
    rc=0
    /usr/bin/caffeinate -di "$bin" --realtime-race-test --finish-stage --cpu-faithful --pal --windowed \
        --fps-trace --max-performance --display-low-latency --display-reuse --fps=60 \
        --no-smooth-motion --no-promotion-enhanced "$PRIVATE_ADF" >"$out/live$v.log" 2>&1 || rc=$?
    if [ "$rc" -ne 0 ] && [ "$rc" -ne 8 ]; then exit "$rc";fi
    if [ "$rc" -eq 8 ];then failure=8;fi
    python3 qualification/nc29/analyse.py windowed "$v" "$out/live$v.log" || {
        rc=$?
        if [ "$rc" -ne 8 ];then exit "$rc";fi
        failure=8
    }
done
for v in 29 28; do
    "build-nc$v/nc-race" "$PRIVATE_ADF" pal faithful --stage >"$out/gpu$v.rows" 2>"$out/gpu$v.log"
    cmp "$out/race28.rows" "$out/gpu$v.rows"
    python3 qualification/nc29/analyse.py offscreen "$v" "$out/gpu$v.log"
done
exit "$failure"
