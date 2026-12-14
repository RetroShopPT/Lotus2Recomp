#!/bin/sh
set -eu
cd "$(dirname "$0")"
build=$(mktemp -d); trap 'rm -rf "$build"' EXIT HUP INT TERM
swiftc -warnings-as-errors -O SagaOptions.swift SagaOptionsTest.swift -o "$build/check-options"
"$build/check-options"
if [ "$(uname -s)" = Darwin ]; then
 swiftc -typecheck -warnings-as-errors -target "$(uname -m)-apple-macos12.0" SagaOptions.swift SagaOptionsView.swift SagaPreferencesDialog.swift
else
 swiftc -frontend -parse SagaOptionsView.swift SagaPreferencesDialog.swift
 echo 'SwiftUI source parsed; macOS framework typecheck not run'
fi
