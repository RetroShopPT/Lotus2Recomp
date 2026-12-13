#!/bin/bash
# Publish only to a private, locally synced folder. No upload or share changes.
# The complete update is signed before the signed feed is atomically replaced.
set -euo pipefail
app=$1
folder=$2
sparkle=$3
channel=${4:-stable}
notes=${5:-"Ultimate Lotus 2 Hybrid update."}
case "$channel" in stable|experimental) ;; *) echo "Invalid channel" >&2;exit 1;; esac
plist="$app/Contents/Info.plist"
pb=/usr/libexec/PlistBuddy
id=$("$pb" -c 'Print CFBundleIdentifier' "$plist")
case "$id" in
  com.retroshoppt.ultimatelotus2.hybrid) ;;
  com.retroshoppt.ultimatelotus2.hybrid.updatetest)
    case "$folder" in */private/*test*|*/private/*Test*) ;; *) echo "Test bundle must remain in a private test folder" >&2;exit 1;; esac ;;
  *) echo "Unexpected bundle identifier" >&2;exit 1 ;;
esac
test "$("$pb" -c 'Print SUPublicEDKey' "$plist")" = "$("$sparkle/bin/generate_keys" --account ultimatelotus2 -p)"
test "$("$pb" -c 'Print SURequireSignedFeed' "$plist")" = true
test "$("$pb" -c 'Print SUVerifyUpdateBeforeExtraction' "$plist")" = true
test ! -e "$app/Contents/Resources/reference.adf"
# Fail closed on any disk/ROM resource anywhere inside the package.
if find "$app" -type f \( -iname '*.adf' -o -iname '*.rom' -o -iname '*.dms' -o -iname '*.ipf' \) | grep -q .;then
  echo "Proprietary disk/ROM asset found; refusing to publish" >&2;exit 1
fi
codesign --verify --deep --strict "$app"
version=$("$pb" -c 'Print CFBundleShortVersionString' "$plist")
build=$("$pb" -c 'Print CFBundleVersion' "$plist")
[[ "$version" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ && "$build" =~ ^[0-9]+$ ]]
mkdir -p "$folder"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
name="Ultimate-Lotus2-$version-$build.zip"
test ! -e "$folder/$name" || { echo "Archive already exists; choose a new build version." >&2;exit 1; }
ditto -c -k --sequesterRsrc --keepParent "$app" "$stage/$name"
signature=$("$sparkle/bin/sign_update" --account ultimatelotus2 -p "$stage/$name")
"$sparkle/bin/sign_update" --account ultimatelotus2 --verify "$stage/$name" "$signature"
length=$(stat -f %z "$stage/$name")
if [ -f "$folder/appcast.xml" ];then
  "$sparkle/bin/sign_update" --account ultimatelotus2 --verify "$folder/appcast.xml"
  cp "$folder/appcast.xml" "$stage/previous.xml"
fi
python3 - "$stage" "$name" "$version" "$build" "$channel" "$length" "$signature" "$notes" <<'PY'
import sys,pathlib,xml.etree.ElementTree as E,email.utils
stage,name,version,build,channel,length,signature,notes=sys.argv[1:]
stage=pathlib.Path(stage)
ns='http://www.andymatuschak.org/xml-namespaces/sparkle'
E.register_namespace('sparkle',ns)
sp=lambda s:'{'+ns+'}'+s
old=stage/'previous.xml'
if old.exists():
    root=E.parse(old).getroot()
    c=root.find('channel')
    assert root.tag=='rss' and c is not None
else:
    root=E.Element('rss',version='2.0');c=E.SubElement(root,'channel')
    E.SubElement(c,'title').text='Ultimate Lotus 2 Private Updates'
items=c.findall('item')
assert all(int(x.findtext(sp('version'),'-1'))<int(build) for x in items if (x.findtext(sp('channel')) or 'stable')==channel),'Build must increase monotonically within channel'
item=E.Element('item')
E.SubElement(item,'title').text='Ultimate Lotus 2 '+version
E.SubElement(item,sp('version')).text=build
E.SubElement(item,sp('shortVersionString')).text=version
if channel!='stable':E.SubElement(item,sp('channel')).text=channel
E.SubElement(item,'pubDate').text=email.utils.formatdate(usegmt=True)
E.SubElement(item,'description').text=notes
E.SubElement(item,'enclosure',{'url':name,'length':length,'type':'application/octet-stream',sp('edSignature'):signature})
c.insert(1,item)
E.indent(root)
E.ElementTree(root).write(stage/'appcast.xml',encoding='utf-8',xml_declaration=True)
PY
"$sparkle/bin/sign_update" --account ultimatelotus2 "$stage/appcast.xml"
"$sparkle/bin/sign_update" --account ultimatelotus2 --verify "$stage/appcast.xml"
cp "$stage/$name" "$folder/.$name.pending"
cmp "$stage/$name" "$folder/.$name.pending"
mv "$folder/.$name.pending" "$folder/$name"
cp "$stage/appcast.xml" "$folder/.appcast.xml.pending"
cmp "$stage/appcast.xml" "$folder/.appcast.xml.pending"
mv -f "$folder/.appcast.xml.pending" "$folder/appcast.xml"
echo "SIGNED_PRIVATE_UPDATE $version $build $channel $name"
