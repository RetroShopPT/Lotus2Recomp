#!/bin/sh
set -eu
cd "$(dirname "$0")"
build=$(mktemp -d); trap 'rm -rf "$build"' EXIT HUP INT TERM
cc=${CC:-clang}
for opt in native scalar; do
 flags=""; [ "$opt" != scalar ] || flags="-DSAGA_DISABLE_NEON"
 "$cc" -std=c11 -O2 -Wall -Wextra -Werror $flags saga_host.c test_saga.c -o "$build/test"
 "$build/test"
done
"$cc" -std=c11 -O1 -g -fsanitize=address,undefined -fno-omit-frame-pointer saga_host.c test_saga.c -o "$build/test-san"
"$build/test-san"
