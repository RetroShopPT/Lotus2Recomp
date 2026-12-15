#!/bin/bash
# Run only against an already assembled app and a private, validated disk.
set -euo pipefail
app=$1
adf=$2
out=$3
bin="$app/Contents/MacOS/InteractivePreview"
test -x "$bin"
test -f "$adf"
test "$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$app/Contents/Info.plist")" = 30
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
summary = next(s for s in log.splitlines() if s.startswith('RACE_GUI_SMOKE '))
values = dict(re.findall(r'(\w+)=(\S+)',summary))
assert values['engine'] == engine and 'drained=true' in log
assert int(values['gamePrompt']) < int(values['frame'])
assert int(values['inputs']) == 31 and int(values['presented']) > 100
assert int(values['errors']) == int(values['drops']) == 0
assert int(values['valid']) > 1500 and int(values['nonzero']) > 0
assert (int(values['neoRetired']) > 0) == (engine in ('rc1', 't2'))
baseline = {'rc1-pal': '9cc597dd54302633', 'musashi-pal': '1d55728b099dbb93'}
if label in baseline:
    assert 'hash=' + baseline[label] + ' ' in log
PY
}
run_race default-pal t2 --pal
run_race default-ntsc t2 --ntsc-force
run_race rc1-pal rc1 --pal --cpu-rc1
run_race musashi-pal musashi --pal --cpu-musashi
"$bin" --audio-smoke-test --pal "$adf" >"$out/pause.log" 2>&1 || {
    tail -10 "$out/pause.log"
    exit 1
}
grep -F 'PASS: actual game pause overlay' "$out/pause.log"
grep -E 'AUDIO_GUI_SMOKE .*pause=true engine=t2 neoRetired=[1-9]' "$out/pause.log"
echo "PASS packaged Timing T2 and compatibility checks"
