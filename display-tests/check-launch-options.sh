#!/bin/sh
set -eu
[ "$#" -eq 2 ] || { echo "Usage: $0 /path/to/InteractivePreview /path/to/SparkleFrameworkRoot" >&2; exit 2; }
EXEC="$1"
FRAMEWORK_ROOT="$2"
[ -x "$EXEC" ] || { echo "Missing host executable: $EXEC" >&2; exit 2; }
TEMP=$(mktemp -d)
trap 'rm -rf "$TEMP"' EXIT HUP INT TERM
# A misspelled test flag must never enter interactive startup,
# construct the Metal presenter or reach AVAudioEngine/game-file lookup.
for OPTION in --manual-test --unknown-qualification-test; do
    CODE=0
    # Set inside the script: SIP can clear DYLD_* when executing /bin/sh.
    DYLD_FRAMEWORK_PATH="$FRAMEWORK_ROOT" "$EXEC" "$OPTION" > "$TEMP/out" 2> "$TEMP/err" || CODE=$?
    [ "$CODE" -eq 2 ] || { echo "FAIL: $OPTION exited $CODE (wanted 2)" >&2; exit 1; }
    grep -F "Unknown qualification option: $OPTION. Refusing normal startup." "$TEMP/err" >/dev/null || {
        echo "FAIL: $OPTION did not report safe refusal" >&2; exit 1;
    }
    [ ! -s "$TEMP/out" ] || { echo "FAIL: $OPTION entered application startup" >&2; exit 1; }
done
echo "PASS D30: unknown test options refused before normal app startup"
