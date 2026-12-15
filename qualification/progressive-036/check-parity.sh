#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
old=$1
: "${MUSASHI:?}" "${PRIVATE_ADF:?}"
mkdir -p build/parity036
for name in old new; do
 if [ "$name" = old ]; then dir="$old/build"; cpu=libneo68k-t3.a; else dir="$PWD/build"; cpu=libneo68k-c14.a; fi
 rt="$dir/ark-consumer/ark-runtime"
 clang -O3 -Wall -Wextra -Werror -UNDEBUG -I preview qualification/progressive-036/parity.c "$dir/lotus_preview_ark.o" "$dir/$cpu" "$MUSASHI"/m68kcpu.o "$MUSASHI"/m68kops.o "$MUSASHI"/m68kdasm.o "$MUSASHI"/softfloat/softfloat.o "$rt/libark_paula_bridge.a" "$rt"/paula/libpaula_{host,spatial,acoustic,dsp,capture,meter,studio}.a -lc++ -o "build/parity036/$name"
done
for cpu in t3 rc1 musashi; do
 for mode in pal ntsc; do
  for name in old new; do
   "build/parity036/$name" "$PRIVATE_ADF" "$mode" "$cpu" >"build/parity036/$name-$cpu-$mode.txt"
  done
  cmp "build/parity036/old-$cpu-$mode.txt" "build/parity036/new-$cpu-$mode.txt"
  echo "PASS $cpu $mode: 600 fields, 10 RAM/counter/PCM/pixel checkpoints"
 done
done
