#!/bin/sh
set -eu
binary=$1
app=$2
src=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary" "$app/Contents/MacOS/InteractivePreview"
plist=${3:-"$src/Info.plist"}
cp "$plist" "$app/Contents/Info.plist"
minos=$(vtool -show-build "$binary" | awk '/minos/{print $2;exit}')
test -n "$minos"
/usr/bin/plutil -replace LSMinimumSystemVersion -string "$minos" "$app/Contents/Info.plist"
/usr/bin/plutil -lint "$app/Contents/Info.plist"
# Build original vector artwork as a multi-resolution AppIcon.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
if [ -f "$src/UltimateLotus2Icon.png" ]; then
    mkdir -p "$tmp/AppIcon.iconset"
    for size in 16 32 128 256 512; do
        sips -z "$size" "$size" "$src/UltimateLotus2Icon.png" --out "$tmp/AppIcon.iconset/icon_${size}x${size}.png" >/dev/null
        doubled=$((size*2))
        sips -z "$doubled" "$doubled" "$src/UltimateLotus2Icon.png" --out "$tmp/AppIcon.iconset/icon_${size}x${size}@2x.png" >/dev/null
    done
else
    /usr/bin/swift "$src/MakeAppIcon.swift" "$tmp/AppIcon.iconset"
fi
/usr/bin/iconutil -c icns "$tmp/AppIcon.iconset" -o "$app/Contents/Resources/AppIcon.icns"
/usr/bin/plutil -replace CFBundleIconFile -string AppIcon "$app/Contents/Info.plist" 2>/dev/null || /usr/bin/plutil -insert CFBundleIconFile -string AppIcon "$app/Contents/Info.plist"
# Optional personal-use resource; never part of a source-only build.
private_adf=${4:-}
resource="$app/Contents/Resources/reference.adf"
if [ -n "$private_adf" ]; then
    test -f "$private_adf"
    test "$(wc -c < "$private_adf" | tr -d '[:space:]')" = 901120
    cp "$private_adf" "$resource"
    cmp "$private_adf" "$resource"
else
    rm -f "$resource"
fi
sparkle_dir=${5:-}
if [ -n "$sparkle_dir" ]; then
    test -d "$sparkle_dir/Sparkle.framework"
    mkdir -p "$app/Contents/Frameworks"
    ditto "$sparkle_dir/Sparkle.framework" "$app/Contents/Frameworks/Sparkle.framework"
fi
# English is the public source; complete translations are optional private input.
manual_source="$src/../docs/manual/Manual-EN.md"
manual_output="$app/Contents/Resources/Manuals"
if [ -n "${LOTUS_MANUAL_TRANSLATIONS_DIR:-}" ]; then
    PYTHONDONTWRITEBYTECODE=1 python3 "$src/../docs/manual/build_manuals.py" "$manual_source" "$manual_output" --translations "$LOTUS_MANUAL_TRANSLATIONS_DIR"
else
    PYTHONDONTWRITEBYTECODE=1 python3 "$src/../docs/manual/build_manuals.py" "$manual_source" "$manual_output"
fi
# Remove only the obsolete generated resource, never the source manual.
rm -f "$app/Contents/Resources/User-Manual-PT-PT.html"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
