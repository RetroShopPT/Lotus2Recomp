#!/bin/bash
# Build the four native launchers together. Require a fresh destination.
set -euo pipefail
out=${1:-"$PWD/build/Ultimate Collection"}
if [[ -e "$out" || -L "$out" ]]; then
    echo "Choose a new destination. Nothing replaced in $out" >&2
    exit 2
fi
mkdir -p "$(dirname "$out")"
out=$(cd "$(dirname "$out")" && pwd -P)/$(basename "$out")
cd "$(dirname "$0")"
stage=$(mktemp -d "$(dirname "$out")/.studio-build.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/collection"
python3 -B bundle.py --check
swiftc -swift-version 5 -target arm64-apple-macos13.0 -O -whole-module-optimization \
    -framework AppKit -framework GameController ./*.swift -o "$stage/Studio"
for key in sws lotus cave offroad; do
    case "$key" in
        sws) name="Ultimate SWS Studio";;
        lotus) name="Lotus 2 Studio";;
        cave) name="DonPachi Studio";;
        offroad) name="Off Road Studio";;
    esac
    app="$stage/collection/$name.app"
    root="$app/Contents"
    mkdir -p "$root/MacOS" "$root/Resources"
    cp "$stage/Studio" "$root/MacOS/Studio"
    cp games.json "$root/Resources/"
    python3 -B bundle.py "$key" "$name" "$root/Info.plist"
    plutil -lint "$root/Info.plist"
    if [[ "$key" == sws ]]; then
        "$root/MacOS/Studio" --render "$stage/art"
    fi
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
done
[[ ! -e "$out" && ! -L "$out" ]]
mv "$stage/collection" "$out"
echo "Ready in $out"
