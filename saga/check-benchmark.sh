#!/bin/sh
set -eu
cd "$(dirname "$0")"
build=$(mktemp -d); trap 'rm -rf "$build"' EXIT HUP INT TERM
out=${1:-/tmp/saga-benchmark.json}
cc=${CC:-clang}
"$cc" -std=c11 -O3 -Wall -Wextra -Werror -c saga_host.c -o "$build/saga_host.o"
if [ "$(uname -s)" = Darwin ]; then
 swiftc -swift-version 5 -O -import-objc-header saga_host.h -framework Metal SagaOptions.swift SagaCalibrationR4.swift SagaMetal.swift SagaDecodeBenchmark.swift "$build/saga_host.o" -o "$build/bench"
 if [ "${SAGA_METAL:-0}" = 1 ]; then "$build/bench" "$out" SagaKernels.metal; else "$build/bench" "$out"; fi
else
 [ "${SAGA_METAL:-0}" != 1 ] || { echo "Metal requires macOS" >&2; exit 2; }
 swiftc -warnings-as-errors -O -import-objc-header saga_host.h SagaOptions.swift SagaCalibrationR4.swift SagaDecodeBenchmark.swift "$build/saga_host.o" -o "$build/bench"
 "$build/bench" "$out"
fi
