#!/bin/bash
# Test future engine inputs without replacing the production runtime.
set -euo pipefail
cd "$(dirname "$0")/../.."
kit=$1
: "${MUSASHI:?Path to compiled Musashi checkout required}"
out=$(mktemp -d "$PWD/build/engine-preflight.XXXXXX")
git -C "$kit" archive a9891e4c56ec76bf8f63a132cddf22e505b86b35 native | tar -xf - -C "$out"
mkdir "$out/nc13"
git -C "$kit" archive bea4ef0d069e33c76cc5ca02e550b5ed821110f0 neo-chipset hardware | tar -xf - -C "$out/nc13"
n="$out/native"
clang -O3 -Wall -Wextra -Werror -UNDEBUG -DLOTUS_NEO68K -I "$n" -I research -I "$MUSASHI" -I preview qualification/neo68k-t3/adapter_test.c "$n"/neo68k_{bus_cpu,bus_exception,bus_prefetch,runtime,exception,memory_bridge,ram_flight,exception_flight}.c "$MUSASHI"/m68kcpu.o "$MUSASHI"/m68kops.o "$MUSASHI"/m68kdasm.o "$MUSASHI"/softfloat/softfloat.o -o "$out/c14-adapter"
for mode in t3 rc1 odd irq; do "$out/c14-adapter" "$mode"; done
cd "$out/nc13"
for t in neo-chipset/tests/*_test.c; do
    clang -O2 -Wall -Wextra -Wpedantic -Werror -std=c11 -I neo-chipset -I hardware neo-chipset/*.c "$t" -o test-bin
    ./test-bin
done
echo PREFLIGHT_PASS
