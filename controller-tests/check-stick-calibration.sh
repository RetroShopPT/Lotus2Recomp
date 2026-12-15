#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
swiftc -swift-version 5 -whole-module-optimization -O preview/ControllerMapping.swift \
    controller-engine/ControllerLabAtlas.swift \
    controller-engine/ControllerEngine{Analog,Profiles,Sessions,Persistence,MixedGame,SmartAssign,Driving,Stick}.swift \
    controller-tests/StickRuntime.swift -o "$work/check"
"$work/check"
