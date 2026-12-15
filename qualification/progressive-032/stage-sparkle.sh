#!/bin/bash
# Generate a signed update in a fresh local test directory. Never replace a live feed.
set -euo pipefail
cd "$(dirname "$0")/../.."
app="$PWD/build/Release032/Ultimate Lotus 2.app"
plist="$app/Contents/Info.plist"
folder="$PWD/build/Updates-032"
tools="$SPARKLE_DIR/bin"
account="ultimatelotus2-progressive"
pb=/usr/libexec/PlistBuddy
test ! -e "$folder"
test "$("$pb" -c 'Print CFBundleIdentifier' "$plist")" = com.retroshoppt.ultimatelotus2.progressive
test "$("$pb" -c 'Print CFBundleVersion' "$plist")" = 32
test "$("$pb" -c 'Print CFBundleShortVersionString' "$plist")" = 0.32
test "$("$pb" -c 'Print SURequireSignedFeed' "$plist")" = true
test "$("$pb" -c 'Print SUVerifyUpdateBeforeExtraction' "$plist")" = true
test "$("$pb" -c 'Print SUPublicEDKey' "$plist")" = "$("$tools/generate_keys" --account "$account" -p)"
codesign --verify --deep --strict "$app"
test -z "$(find "$app" -type f \( -iname '*.adf' -o -iname '*.rom' -o -iname '*.dms' -o -iname '*.ipf' -o -iname '*.hdf' \) -print -quit)"
mkdir "$folder"
zip="$folder/Ultimate-Lotus2-0.32-32.zip"
ditto -c -k --sequesterRsrc --keepParent "$app" "$zip"
sig=$("$tools/sign_update" --account "$account" -p "$zip")
"$tools/sign_update" --account "$account" --verify "$zip" "$sig"
python3 - "$zip" "$sig" "$plist" <<'PY'
import email.utils, pathlib, plistlib, sys, xml.etree.ElementTree as ET
archive=pathlib.Path(sys.argv[1])
info=plistlib.loads(pathlib.Path(sys.argv[3]).read_bytes())
ns="http://www.andymatuschak.org/xml-namespaces/sparkle"
ET.register_namespace("sparkle",ns)
def sp(name): return "{"+ns+"}"+name
root=ET.Element("rss",{"version":"2.0"})
channel=ET.SubElement(root,"channel")
ET.SubElement(channel,"title").text="Ultimate Lotus 2"
it=ET.SubElement(channel,"item")
ET.SubElement(it,"title").text="0.32"
ET.SubElement(it,"pubDate").text=email.utils.formatdate(usegmt=True)
ET.SubElement(it,sp("version")).text=info["CFBundleVersion"]
ET.SubElement(it,sp("shortVersionString")).text=info["CFBundleShortVersionString"]
ET.SubElement(it,sp("minimumSystemVersion")).text=info["LSMinimumSystemVersion"]
notes=pathlib.Path("qualification/progressive-032/release-notes.md").read_text()
ET.SubElement(it,"description",{sp("format"):"markdown"}).text=notes
ET.SubElement(it,"enclosure",{"url":archive.name,"length":str(archive.stat().st_size),
    "type":"application/octet-stream",sp("edSignature"):sys.argv[2]})
ET.indent(root)
ET.ElementTree(root).write(archive.with_name("appcast.xml"),encoding="utf-8",xml_declaration=True)
PY
"$tools/sign_update" --account "$account" "$folder/appcast.xml"
"$tools/sign_update" --account "$account" --verify "$folder/appcast.xml"
(cd "$folder" && shasum -a 256 Ultimate-Lotus2-0.32-32.zip appcast.xml >SHA256SUMS && shasum -a 256 -c SHA256SUMS)
echo "PASS signed local 0.32 archive and feed"
