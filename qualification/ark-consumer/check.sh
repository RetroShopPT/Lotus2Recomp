#!/bin/sh
# Local private fixture only. Never copy or package the ADF.
set -eu
[ "$#" -eq 2 ] || { echo "Usage: $0 BUILD_DIRECTORY PRIVATE_ADF" >&2; exit 2; }
build=$(CDPATH= cd -- "$1" && pwd)
fixture=$2
[ -f "$fixture" ] || { echo "Private fixture is missing" >&2; exit 2; }
logs="$build/logs"
mkdir -p "$logs"
for kind in reference shared; do
  "$build/lotus_ark_$kind"
done
for mode in pal ntsc; do
  for kind in reference shared; do
    log="$logs/$mode-$kind.log"
    if ! "$build/lotus_ark_$kind" "$fixture" "$mode" 3128 >"$log" 2>&1; then
      tail -20 "$log" >&2
      exit 1
    fi
    grep -E '^(TIMING|state_checkpoints|custom_bus_word_events|custom_cia_byte_events)' "$log" > "$logs/$mode-$kind.summary"
    [ "$(wc -l < "$logs/$mode-$kind.summary" | tr -d ' ')" = 4 ]
  done
  grep -q '^PASS: ARK Original audio bridge drained and detached$' "$logs/$mode-shared.log"
  cmp "$logs/$mode-reference.summary" "$logs/$mode-shared.summary"
  echo "PASS: $mode identical observed timing, PCM and state/MMIO/RAM hashes"
done
echo LOTUS_ARK_PARITY_PASS
