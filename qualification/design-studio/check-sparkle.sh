#!/bin/bash
# Test a disposable copy of an earlier Progressive build. No production feed writes.
set -euo pipefail
cd "$(dirname "$0")/../.."
zip=$1
stage="$PWD/build/Updates-039"
feed=$(cd "${2:-$stage}" && pwd -P)
expected="$PWD/build/Release039/Ultimate Lotus 2.app"
case "$(shasum -a 256 "$zip" | cut -d' ' -f1)" in
    07a68812f6d6895f7610a6e9c04cc40fc8373ad9a0abfa59fc3d7a57fb1b8730) old=29 ;;
    b7613283148c87dfd71a5f627084a45cff0901530cb2a120a05ebe197d656982) old=30 ;;
    5442b811839e309ff5443c45073f329792e5fb41015566a0f2b126bb7b5e3b60) old=31 ;;
    77b9ba4a844115f92443567c8fe0acec30179a147d9cd7da9c837c3b807bb950) old=32 ;;
    94f4a84782530adb7b5d48640041968b8a351498c2035db704cfbf7041d057cb) old=33 ;;
    f70afb6febe267e7f838eb40a59880ea99579480f8f5db307ffc964e7fe66e4a) old=36 ;;
    ecac67bf83f85b33b7179a2525d4b991b24d6600cbb218e8326797b822f8978f) old=37 ;;
    b9bcd1a4476d1d23e46b9537d632ee1132a8198fc117383d4a0d759b45cd1a4b) old=38 ;;
    *) echo "Unexpected input archive" >&2; exit 1 ;;
esac
(cd "$feed" && shasum -a 256 -c "$stage/SHA256SUMS")
"$SPARKLE_DIR/bin/sign_update" --account ultimatelotus2-progressive --verify "$feed/appcast.xml"
trial=$(mktemp -d "$PWD/build/Trial0$old.XXXXXX")
ditto -x -k "$zip" "$trial"
app="$trial/Ultimate Lotus 2.app"
binary="$app/Contents/MacOS/InteractivePreview"
pb=/usr/libexec/PlistBuddy
codesign --verify --deep --strict "$app"
test "$("$pb" -c 'Print CFBundleVersion' "$app/Contents/Info.plist")" = "$old"
"$binary" --sparkle-probe "$feed" >"$trial/probe.log" 2>&1
grep 'SPARKLE_FOUND 39' "$trial/probe.log"
"$binary" --sparkle-install-test "$feed" >"$trial/install.log" 2>&1
grep 'SPARKLE_INSTALL_ON_QUIT 39' "$trial/install.log"
for i in {1..90};do
    if test "$("$pb" -c 'Print CFBundleVersion' "$app/Contents/Info.plist" 2>/dev/null || true)" = 39 &&
        codesign --verify --deep --strict "$app" 2>/dev/null;then break;fi
    sleep 1
done
test "$("$pb" -c 'Print CFBundleVersion' "$app/Contents/Info.plist")" = 39
codesign --verify --deep --strict "$app"
cmp "$binary" "$expected/Contents/MacOS/InteractivePreview"
diff -qr "$app/Contents/Resources/Manuals" "$expected/Contents/Resources/Manuals"
test ! -e "$app/Contents/Resources/reference.adf"
echo "PASS isolated 0.$old to 0.39 installation, signed app, executable and manuals"
