"""Build a separate Sparkle-enabled Studio launcher on Apple Silicon."""
import argparse
import base64
import json
import os
from pathlib import Path
import platform
import plistlib
import re
import shutil
import subprocess
import tempfile
from urllib.parse import urlsplit

HERE = Path(__file__).resolve().parent
STUDIO = HERE.parent / "Studio"
ARCH = "arm64-apple-macos13.0"
RUNPATH = "@executable_path/../Frameworks"


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def version(value):
    require(re.fullmatch(r"[0-9]+(?:\.[0-9]+){0,2}", value), "invalid version")
    parts = [int(x) for x in value.split(".")]
    return tuple(parts + [0] * (3 - len(parts)))


def configuration(info, game, env):
    key = game["key"]
    bundle = "pt.retroshoppt.studio." + key
    require(key in ("lotus", "offroad", "sws", "cave") and
            info["CFBundleIdentifier"] == bundle and bundle != game["bundle"] and
            info["CFBundleExecutable"] == "Studio", "expected the matching Studio launcher")
    build = env.get("STUDIO_BUILD", "")
    require(re.fullmatch(r"[1-9][0-9]{0,8}", build) and
            int(build) > int(info["CFBundleVersion"]), "increase STUDIO_BUILD")
    feed = env.get("STUDIO_FEED_URL", "")
    require(re.fullmatch(r"https://[A-Za-z0-9.-]+(?::[0-9]+)?/[A-Za-z0-9._/-]+", feed),
            "expected a plain HTTPS STUDIO_FEED_URL without credentials")
    url = urlsplit(feed)
    require(url.hostname and url.port != 0 and
            all(re.fullmatch(r"[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?", label)
                for label in url.hostname.split(".")) and
            not set(url.path.split("/")[1:]).intersection(("", ".", "..")) and
            url.path.endswith("/" + bundle + "/appcast.xml"),
            "expected a dedicated /" + bundle + "/appcast.xml")
    public = env.get("STUDIO_PUBLIC_KEY", "")
    raw = base64.b64decode(public, validate=True)
    require(len(raw) == 32 and any(raw) and base64.b64encode(raw).decode() == public,
            "invalid STUDIO_PUBLIC_KEY")
    return dict(info, CFBundleVersion=build, SUFeedURL=feed, SUPublicEDKey=public,
                SUEnableAutomaticChecks=False, SUAutomaticallyUpdate=False,
                SUAllowsAutomaticUpdates=False, SUSendProfileInfo=False,
                SURequireSignedFeed=True, SUVerifyUpdateBeforeExtraction=True,
                SUSignedFeedFailureExpirationInterval=0)


def framework(sdk, info):
    fw = sdk / "Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework"
    for item in (sdk / "LICENSE", fw / "Sparkle", fw / "Headers/Sparkle.h",
                 fw / "Resources/Info.plist"):
        require(item.is_file() and sdk.resolve() in item.resolve().parents,
                "missing or external SDK file " + item.name)
    meta = plistlib.loads((fw / "Resources/Info.plist").read_bytes())
    v = version(meta["CFBundleShortVersionString"])
    require(meta["CFBundleIdentifier"] == "org.sparkle-project.Sparkle" and
            (2, 10, 1) <= v < (3, 0, 0), "expected Sparkle 2.10.1 or later in 2.x")
    require(version(meta.get("LSMinimumSystemVersion", "0")) <=
            version(info["LSMinimumSystemVersion"]), "incompatible SDK deployment target")
    if v >= (2, 11, 0):
        info["SURequireFeedBundleIdentifier"] = True
    return fw


def compile_commands(studio, fw, work, key):
    sources = sorted(studio.glob("*.swift"))
    if key == "lotus":
        sources.append(studio.parent / "preview/CRTMaskLibrary.swift")
    obj = work / "Updates.o"
    common = ["-target", ARCH, "-F", fw.parent]
    return [
        ["xcrun", "clang", *common, "-fobjc-arc", "-O2", "-c", HERE / "Updates.m", "-o", obj],
        ["xcrun", "swiftc", *common, "-swift-version", "5", "-O", "-whole-module-optimization",
         "-framework", "AppKit", "-framework", "GameController", "-framework", "Sparkle",
         "-Xlinker", "-rpath", "-Xlinker", RUNPATH, *sources, obj, "-o", work / "Studio"],
    ]


def run(*args):
    subprocess.run(args, check=True)


def build(studio, sdk, out, env):
    source = (studio / "Info.plist").read_bytes()
    manifest = (studio / "game.json").read_bytes()
    game = json.loads(manifest)
    info = configuration(plistlib.loads(source), game, env)
    fw = framework(sdk, info)
    require(out.suffix == ".app" and not os.path.lexists(out), "choose a new .app path")
    require(platform.system() == "Darwin" and platform.machine() == "arm64",
            "build on Apple Silicon")
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out.parent, prefix=".studio-") as tmp:
        work = Path(tmp)
        app = work / out.name
        # Reuse the stock icon, assets and offscreen checks in a disposable copy.
        run("/bin/bash", studio / "build.sh", app)
        root = app / "Contents"
        plist = root / "Info.plist"
        resources = root / "Resources"
        require(plist.read_bytes() == source and (resources / "game.json").read_bytes() == manifest,
                "launcher changed during build")
        for command in compile_commands(studio, fw, work, game["key"]):
            run(*command)
        binary = root / "MacOS/Studio"
        (work / "Studio").replace(binary)
        shutil.copytree(fw, root / "Frameworks/Sparkle.framework", symlinks=True)
        shutil.copyfile(sdk / "LICENSE", resources / "LICENSE-Sparkle.txt")
        plist.write_bytes(plistlib.dumps(info))
        run("/usr/bin/codesign", "--force", "--sign", "-", app)
        run("/usr/bin/codesign", "--verify", "--deep", "--strict", app)
        links = subprocess.check_output(["/usr/bin/otool", "-L", binary], text=True)
        commands = subprocess.check_output(["/usr/bin/otool", "-l", binary], text=True)
        require("@rpath/Sparkle.framework/" in links and "path " + RUNPATH + " " in commands,
                "missing Sparkle linkage or runpath")
        run(binary, "--check")
        require(not os.path.lexists(out), "destination already exists")
        run("/bin/mv", "-n", app, out)
        require(not app.exists() and out.is_dir(), "could not place new launcher")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    try:
        build(STUDIO, Path(os.environ["SPARKLE_SDK"]).resolve(), args.output.absolute(), os.environ)
    except (ValueError, KeyError, OSError, subprocess.CalledProcessError,
            plistlib.InvalidFileException) as error:
        parser.exit(1, f"Studio build failed: {error}\n")
    print("Local test build only. Verify distribution signing and beta delivery separately.")
