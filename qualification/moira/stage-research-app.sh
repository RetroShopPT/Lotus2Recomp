#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
# Isolated local qualification output. Never install over the signed 0.40.
# Build variants are distinct: a research package must never silently use the
# normal non-Moira binary cached by another build.
SOURCE="${LOTUS_BIN:-build/InteractivePreviewARKMoira}"
REPORT="${LOTUS_BENCHMARK_REPORT:-build/benchmark-results-041/report.html}"
DEST="${LOTUS_RESEARCH_DEST:-build/Research041}"
APP="$DEST/Ultimate Lotus 2.app"
SPARKLE_DIR="${SPARKLE_DIR:-$HOME/Library/CodexBuilds/Dependencies/Sparkle-2.10.1}"
test -x "$SOURCE"
# Check the actual linked implementation, not just the command-line label.
if ! nm -g "$SOURCE" | grep -F ' _lotus_moira_step' >/dev/null; then
    echo "Research package refused: Moira CPU is not linked in $SOURCE" >&2
    exit 3
fi
test -f "$REPORT"
test "$(grep -o '<svg' "$REPORT" | wc -l | tr -d '[:space:]')" -ge 4
mkdir -p "$DEST"
cp preview/Info-Hybrid.plist "$DEST/Info-Research041.plist"
/usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.41' "$DEST/Info-Research041.plist"
/usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 41' "$DEST/Info-Research041.plist"
/usr/libexec/PlistBuddy -c 'Set :SUEnableAutomaticChecks false' "$DEST/Info-Research041.plist"
/usr/libexec/PlistBuddy -c 'Set :SUAutomaticallyUpdate false' "$DEST/Info-Research041.plist"
/usr/libexec/PlistBuddy -c 'Set :SUAllowsAutomaticUpdates false' "$DEST/Info-Research041.plist"
# Optional private media only within ignored local build directory; never commit.
preview/package-app.sh "$SOURCE" "$APP" "$DEST/Info-Research041.plist" "${PRIVATE_ADF:-}" "$SPARKLE_DIR"
mkdir -p "$APP/Contents/Resources/Benchmark"
cp "$REPORT" "$APP/Contents/Resources/Benchmark/report.html"
codesign --force --sign - "$APP"
codesign --verify --deep --strict "$APP"
test "$(plutil -extract LSApplicationCategoryType raw "$APP/Contents/Info.plist")" = public.app-category.games
test "$(plutil -extract CFBundleShortVersionString raw "$APP/Contents/Info.plist")" = 0.41
test "$(plutil -extract SUEnableAutomaticChecks raw "$APP/Contents/Info.plist")" = false
cmp "$REPORT" "$APP/Contents/Resources/Benchmark/report.html"
echo "RESEARCH_APP_STAGED $APP"
echo "GAME_MODE_ELIGIBILITY Games category and native full screen; runtime activation remains unverified."
echo "SIGNATURE_VALID and SPARKLE_DISABLED. Not installed or distributed."
