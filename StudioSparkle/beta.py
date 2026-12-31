"""Stage one full Studio beta in a NEW local folder. Never upload or edit a live feed."""
import argparse
import json
import os
from pathlib import Path
import plistlib
import re
import subprocess
import tempfile
import xml.etree.ElementTree as ET
import zipfile

from build import STUDIO, configuration, framework, require, run

NS = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"
TRAILER = re.compile(rb"<!-- sparkle-signatures:\s+edSignature: (\S+)\s+length: (\d+)\s+-->\s*\Z")
VERIFY = """
const { createPublicKey, verify } = require("node:crypto");
const key = createPublicKey({ format: "jwk", key: {
  kty: "OKP", crv: "Ed25519", x: Buffer.from(process.argv[1], "base64").toString("base64url")
}});
const data = require("node:fs").readFileSync(0);
if (!verify(null, data, key, Buffer.from(process.argv[2], "base64"))) process.exit(2);
"""


def authenticate(key, data, signature):
    require(signature and re.fullmatch(r"[A-Za-z0-9+/]{86}==", signature), "missing signature")
    status = subprocess.run(["node", "-e", VERIFY, "--", key, signature],
                            input=data, timeout=30, capture_output=True)
    require(status.returncode == 0, "Ed25519 verification failed")


def validate_pair(old, new):
    source = plistlib.loads((STUDIO / "Info.plist").read_bytes())
    game = json.loads((STUDIO / "game.json").read_bytes())
    require(old["CFBundleIdentifier"] == source["CFBundleIdentifier"] and
            old["CFBundleExecutable"] == "Studio" and old.get("SURequireSignedFeed") is True,
            "select a trusted Studio build with Sparkle")
    build = new["CFBundleVersion"]
    expected = configuration(source, game, dict(STUDIO_BUILD=build,
                             STUDIO_FEED_URL=old["SUFeedURL"], STUDIO_PUBLIC_KEY=old["SUPublicEDKey"]))
    require(int(build) > int(old["CFBundleVersion"]), "candidate must be newer")
    for field, value in expected.items():
        require(new.get(field) == value, "candidate differs at " + field)
    if old.get("SURequireFeedBundleIdentifier"):
        require(new.get("SURequireFeedBundleIdentifier") is True, "weaker feed policy")


def verify(folder, old, new):
    validate_pair(old, new)
    key = old["SUPublicEDKey"]
    data = (folder / "appcast.xml").read_bytes()
    sig = TRAILER.search(data)
    require(sig and sig.start() == int(sig[2]), "invalid signed catalogue length")
    authenticate(key, data[:sig.start()], sig[1].decode("ascii"))
    root = ET.fromstring(data)
    require(root.tag == "rss" and len(root.findall("channel")) == 1, "expected one RSS channel")
    channel = root.find("channel")
    identifiers = [x.text for x in channel.findall(NS + "bundleIdentifier")]
    if identifiers or new.get("SURequireFeedBundleIdentifier"):
        require(identifiers == [old["CFBundleIdentifier"]], "wrong feed bundle")
    require(len(channel.findall("item")) == 1, "expected a single beta item")
    item = channel.find("item")
    build = new["CFBundleVersion"]
    for field, value in (("channel", "beta"), ("version", build),
                         ("shortVersionString", new["CFBundleShortVersionString"])):
        require([x.text for x in item.findall(NS + field)] == [value], "unexpected " + field)
    require(len(item.findall(".//enclosure")) == 1 and item.find("enclosure") is not None,
            "expected one full archive")
    entry = item.find("enclosure")
    name = "Studio-" + build + ".zip"
    require(entry.get("url") == old["SUFeedURL"].rsplit("/", 1)[0] + "/" + name and
            NS + "deltaFrom" not in entry.attrib, "unexpected download")
    archive = folder / name
    require(entry.get("length") == str(archive.stat().st_size), "wrong ZIP length")
    authenticate(key, archive.read_bytes(), entry.get(NS + "edSignature"))
    with zipfile.ZipFile(archive) as z:
        names = [p for p in z.namelist() if re.fullmatch(r"[^/]+\.app/Contents/Info\.plist", p)]
        require(len(names) == 1 and plistlib.loads(z.read(names[0])) == new,
                "unexpected archived launcher")


def stage(trusted, candidate, folder, sdk):
    require(not os.path.lexists(folder), "choose a new staging folder")
    old, new = [plistlib.loads((app / "Contents/Info.plist").read_bytes())
                for app in (trusted, candidate)]
    validate_pair(old, new)
    checked = new.copy()
    framework(sdk, checked)
    require(checked == new, "use a candidate built with this SDK")
    bundle = old["CFBundleIdentifier"]
    build = new["CFBundleVersion"]
    for app in (trusted, candidate):
        require(app.suffix == ".app" and app.resolve() not in folder.resolve().parents,
                "stage outside both applications")
        run("/usr/bin/codesign", "--verify", "--deep", "--strict", app)
    resources = candidate / "Contents/Resources"
    require({p.name for p in resources.iterdir()} ==
            {"game.json", "Studio.icns", "LICENSE-Sparkle.txt"} and
            all(p.is_file() and not p.is_symlink() for p in resources.iterdir()) and
            (resources / "game.json").read_bytes() == (STUDIO / "game.json").read_bytes(),
            "unexpected launcher resources")
    actual = subprocess.check_output([sdk / "bin/generate_keys", "--account", bundle, "-p"],
                                     text=True).strip()
    require(actual == old["SUPublicEDKey"], "unexpected signing account")
    folder.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=folder.parent, prefix=".beta-") as tmp:
        work = Path(tmp) / "beta"
        work.mkdir(mode=0o700)
        archive = work / ("Studio-" + build + ".zip")
        run("/usr/bin/ditto", "-c", "-k", "--norsrc", "--keepParent", candidate, archive)
        prefix = old["SUFeedURL"].rsplit("/", 1)[0] + "/"
        run(sdk / "bin/generate_appcast", "--account", bundle, "--channel", "beta",
            "--versions", build, "--maximum-deltas", "0", "--download-url-prefix", prefix,
            "-o", work / "appcast.xml", work)
        verify(work, old, new)
        ready = Path(tmp) / "verified"
        ready.mkdir(mode=0o700)
        for file in (archive, work / "appcast.xml"):
            file.rename(ready / file.name)
        require(not os.path.lexists(folder), "staging folder already exists")
        ready.rename(folder)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("trusted", "candidate", "folder"):
        parser.add_argument(name, type=Path)
    args = parser.parse_args()
    try:
        stage(args.trusted.absolute(), args.candidate.absolute(), args.folder.absolute(),
              Path(os.environ["SPARKLE_SDK"]).resolve())
    except (ValueError, KeyError, OSError, subprocess.SubprocessError, ET.ParseError,
            zipfile.BadZipFile, plistlib.InvalidFileException) as error:
        parser.exit(1, f"Beta staging failed: {error}\n")
    print("Signed beta verified locally. Nothing uploaded.")
