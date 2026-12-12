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
codesign --force --sign - "$app"
codesign --verify --strict "$app"
