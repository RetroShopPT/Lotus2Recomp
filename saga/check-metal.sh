#!/bin/sh
set -eu
cd "$(dirname "$0")"
[ "$(uname -s)" = Darwin ] || { echo 'Metal requires macOS'; exit 2; }
build=$(mktemp -d); trap 'rm -rf "$build"' EXIT HUP INT TERM
swiftc -O -framework Metal SagaMetal.swift MetalQualification.swift -o "$build/check-metal"
"$build/check-metal" SagaKernels.metal
