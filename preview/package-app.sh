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
/usr/bin/swift "$src/MakeAppIcon.swift" "$tmp/AppIcon.iconset"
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
# Generate the offline user manual from the version-controlled PT-PT source.
python3 "$src/../docs/manual/render_manual.py" "$src/../docs/manual/Manual-PT-PT.md" "$app/Contents/Resources/User-Manual-PT-PT.html"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
