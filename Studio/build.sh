#!/bin/bash
# Build this standalone launcher. Require a fresh destination.
set -euo pipefail
out=${1:-"$PWD/build/Lotus 2 Studio.app"}
if [[ -e "$out" || -L "$out" ]]; then
    echo "Choose a new destination. Nothing replaced in $out" >&2
    exit 2
fi
mkdir -p "$(dirname "$out")"
out=$(cd "$(dirname "$out")" && pwd -P)/$(basename "$out")
cd "$(dirname "$0")"
stage=$(mktemp -d "$(dirname "$out")/.studio-build.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
if command -v node >/dev/null; then node check.js; fi
swiftc -swift-version 5 -target arm64-apple-macos13.0 -O -whole-module-optimization \
    -framework AppKit -framework GameController ../preview/CRTMaskLibrary.swift ./*.swift -o "$stage/Studio"
key=lotus
app="$stage/Lotus 2 Studio.app"
root="$app/Contents"
mkdir -p "$root/MacOS" "$root/Resources"
cp "$stage/Studio" "$root/MacOS/Studio"
cp game.json "$root/Resources/"
cp Info.plist "$root/Info.plist"
plutil -lint "$root/Info.plist"
"$root/MacOS/Studio" --render "$stage/art"
icons="$stage/$key.iconset"
mkdir "$icons"
for size in 16 32 128 256 512; do
    for multiple in 1 2; do
        suffix=""
        if [[ "$multiple" == 2 ]]; then suffix="@2x"; fi
        px=$((size*multiple))
        sips -z "$px" "$px" "$stage/art/$key-icon.png" \
          --out "$icons/icon_${size}x${size}${suffix}.png" >/dev/null
    done
done
iconutil -c icns "$icons" -o "$root/Resources/Studio.icns"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
"$root/MacOS/Studio" --check
[[ ! -e "$out" && ! -L "$out" ]]
mv "$app" "$out"
echo "Ready in $out"
