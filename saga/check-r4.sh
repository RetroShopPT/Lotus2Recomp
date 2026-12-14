#!/bin/sh
set -eu
cd "$(dirname "$0")"
sh check.sh
sh check-options.sh
python3 test_adapter.py
build=$(mktemp -d); trap 'rm -rf "$build"' EXIT HUP INT TERM
swiftc -warnings-as-errors -O SagaOptions.swift SagaCalibrationR4.swift SagaCalibrationR4Test.swift -o "$build/r4"
"$build/r4"
swiftc -frontend -parse SagaDecodeBenchmark.swift SagaMetal.swift
