#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
xcrun clang -std=c11 -O2 -Wall -Wextra -Werror -UNDEBUG -Ipreview \
    controller-tests/InputMonitorProbe.c preview/classic_hid.c \
    -framework IOKit -framework CoreFoundation -o "$work/probe"
"$work/probe" "$@"
