#!/bin/bash
# Assemble a new candidate using license notices from a verified 0.36 app.
set -euo pipefail
cd "$(dirname "$0")/../.."
old=$1
app="$PWD/build/Release0361/Ultimate Lotus 2.app"
test ! -e "$app"
test -n "$SPARKLE_DIR"
test -n "$LOTUS_MANUAL_TRANSLATIONS_DIR"
codesign --verify --deep --strict "$old"
test "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$old/Contents/Info.plist")" = com.retroshoppt.ultimatelotus2.progressive
test "$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$old/Contents/Info.plist")" = 36
preview/package-app.sh build/InteractivePreviewARK "$app" preview/Info-Hybrid.plist "" "$SPARKLE_DIR"
python3 - "$old" "$app" <<'PY'
import json,pathlib,plistlib,sys
old,new=[pathlib.Path(p)/'Contents' for p in sys.argv[1:]]
plist=plistlib.loads((new/'Info.plist').read_bytes())
assert plist['CFBundleIdentifier']=='com.retroshoppt.ultimatelotus2.progressive'
prior=plistlib.loads((old/'Info.plist').read_bytes())
assert prior['CFBundleShortVersionString']=='0.36'
assert {k:v for k,v in prior.items() if k.startswith('SU')}=={k:v for k,v in plist.items() if k.startswith('SU')}
assert (plist['CFBundleShortVersionString'],plist['CFBundleVersion'])==('0.36.1','36')
assert plist['SURequireSignedFeed'] and plist['SUVerifyUpdateBeforeExtraction']
m=json.loads((new/'Resources/Manuals/manifest.json').read_text())
assert m['edition']=='0.36.1' and {i['code'] for i in m['languages']}=={'en','pt-PT','es','fr','it','de'}
assert all('Monica HD Engine' in (new/'Resources/Manuals'/row['file']).read_text() for row in m['languages'])
assert not any(f.suffix.lower() in {'.adf','.ipf','.hdf','.dms','.rom'} for f in new.rglob('*'))
notices=new/'Resources/Licenses';notices.mkdir()
for name in ('AmigaRecompKit-MIT','Sparkle','Lotus-MIT','SoftFloat','Musashi'):
    path=name+'.txt';data=(old/'Resources/Licenses'/path).read_bytes();assert data.strip();(notices/path).write_bytes(data)
PY
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
echo 'PASS: signed disk-free 0.36.1 local build, six manuals and five license notices'
