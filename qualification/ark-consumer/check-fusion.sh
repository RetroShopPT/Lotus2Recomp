#!/bin/sh
# Build the actual IE06/D9 Hybrid frontend with shared Original audio.
# Private source-only qualification. No app installation or updater.
set -eu
[ "$#" -eq 3 ] || { echo "Usage: $0 ARK_SOURCE MUSASHI NATIVE_PROFILE" >&2; exit 2; }
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
ark=$(CDPATH= cd -- "$1" && pwd)
musashi=$(CDPATH= cd -- "$2" && pwd)
profile=$3
[ -f "$profile" ] || { echo "Private native profile is missing" >&2; exit 2; }
case "$profile" in /*) ;; *) profile="$(pwd)/$profile";; esac
cd "$root"
cmake -S qualification/ark-consumer -B build/ark-consumer -DCMAKE_BUILD_TYPE=Release \
  -DARK_SOURCE="$ark" -DMUSASHI="$musashi"
cmake --build build/ark-consumer --parallel 2 --target lotus_ark_reference lotus_ark_shared paula_meter paula_studio
make -j2 preview-hybrid-check BUILD=build/ark-fusion ARK_QUALIFICATION=1 \
  ARK_SOURCE="$ark" MUSASHI="$musashi" NATIVE_PROFILE="$profile"
