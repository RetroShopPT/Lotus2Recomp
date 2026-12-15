#!/bin/bash
# Run only against an already assembled app and a private, validated disk.
set -euo pipefail
app=$1
adf=$2
out=$3
bin="$app/Contents/MacOS/InteractivePreview"
test -x "$bin"
test -f "$adf"
test "$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$app/Contents/Info.plist")" = 36
test "$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")" = 0.36.1
test "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Contents/Info.plist")" = com.retroshoppt.ultimatelotus2.progressive
codesign --verify --deep --strict "$app"
mkdir -p "$out"

run_race() {
    local label=$1 expected=$2
    shift 2
    echo "Running $label"
    "$bin" --race-smoke-test "$@" "$adf" >"$out/$label.log" 2>&1 || {
        tail -10 "$out/$label.log"
        return 1
    }
    cat "$out/$label.log"
    python3 - "$out/$label.log" "$expected" "$label" <<'PY'
import pathlib, re, sys
log = pathlib.Path(sys.argv[1]).read_text()
engine, label = sys.argv[2:]
summary = next((s for s in log.splitlines() if s.startswith('RACE_GUI_SMOKE ')), None)
assert summary is not None, label + ' ended without a race summary'
values = dict(re.findall(r'(\w+)=(\S+)',summary))
assert values['engine'] == engine and 'drained=true' in log
assert int(values['gamePrompt']) < int(values['frame'])
assert int(values['inputs']) == 31 and int(values['presented']) > 100
assert int(values['errors']) == int(values['drops']) == 0
assert int(values['valid']) > 1500 and int(values['nonzero']) > 0
assert (int(values['neoRetired']) > 0) == (engine in ('rc1', 't3'))
baseline = {'default-pal': '551daf8fcc904c53', 'default-ntsc': '683a5d13a90656c9', 'rc1-pal': '9cc597dd54302633', 'musashi-pal': '1d55728b099dbb93'}
baseline.update({'max-68010-pal': '62c6f95516df9293', 'max-68010-ntsc': 'ef520531dfd4429d',
                 'max-68020-pal': '442419817343d53', 'max-68020-ntsc': '640f85228364cc3b'})
if engine in ('68010', '68020'):
    assert 'MUSASHI_MODEL '+engine in log
if 'max-' in label:
    assert 'MAX_PERFORMANCE' in log and 'adaptiveQueue=true protection=true' in log
assert 'hash=' + baseline[label] + ' ' in log
PY
}
if [ "${LOTUS_CHECK:-all}" = ntsc ]; then
    run_race default-ntsc t3 --ntsc-force --windowed
    echo "PASS T3 display check in forced NTSC"
    exit 0
fi
if [ "${LOTUS_CHECK:-all}" = display ]; then
    run_race default-pal t3 --pal
    run_race default-ntsc t3 --ntsc-force
    echo "PASS T3 display checks in PAL and forced NTSC"
    exit 0
fi
for cpu in 68010 68020; do
    run_race "max-$cpu-pal" "$cpu" --pal "--cpu-$cpu" --max-performance
    run_race "max-$cpu-ntsc" "$cpu" --ntsc-force "--cpu-$cpu" --max-performance
done
run_race default-pal t3 --pal
run_race default-ntsc t3 --ntsc-force
run_race rc1-pal rc1 --pal --cpu-rc1
run_race musashi-pal musashi --pal --cpu-musashi
echo "PASS eight CPU and timing race checks"
