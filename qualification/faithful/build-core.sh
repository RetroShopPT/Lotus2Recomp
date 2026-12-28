#!/bin/bash
# Compile the candidate into a separate symbol namespace. Fail on any
# leaked unprefixed 68k reference, including one satisfied by C14 at link.
set -euo pipefail
src="$1/native"
out="$2"
shift 2
mkdir -p "$out"
tmp=$(mktemp -d "$out/objects.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
cc=${CC:-clang}
flags=(-O3 -Wall -Wextra -Werror -I "$src")
for name in "$@"; do
    "$cc" "${flags[@]}" -c "$src/$name.c" -o "$tmp/$name.o"
done
nm -gUj "$tmp"/*.o | awk '/^_neo[A-Za-z0-9_]+$/{sub(/^_/,"");print "#define "$0" faithful_"$0}' | LC_ALL=C sort -u > "$tmp/prefix.h"
grep -q '^#define neo_bcpu_latch_rte_berr_t3 ' "$tmp/prefix.h"
for name in "$@"; do
    "$cc" "${flags[@]}" -include "$tmp/prefix.h" -c "$src/$name.c" -o "$tmp/$name.o"
done
"$cc" "${flags[@]}" -include "$tmp/prefix.h" -c preview/faithful_bridge.c -o "$tmp/bridge.o"
nm -gj "$tmp"/*.o > "$tmp/symbols"
if grep '^_neo' "$tmp/symbols"; then echo 'Unisolated CPU symbol' >&2; exit 1; fi
ar rcs "$tmp/core.a" "$tmp"/*.o
mv "$tmp/core.a" "$out/libfaithful.a"
