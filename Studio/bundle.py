"""Create launcher metadata with standard Python, independent of the macOS SDK."""
import json
from pathlib import Path
import plistlib
import sys


def metadata(game, name):
    return dict(
        CFBundleDevelopmentRegion="pt",
        CFBundleDisplayName=name,
        CFBundleName=name,
        CFBundleExecutable="Studio",
        CFBundleIdentifier="pt.retroshoppt.collection." + game["key"],
        CFBundlePackageType="APPL",
        CFBundleIconFile="Studio.icns",
        CFBundleShortVersionString="0.1",
        CFBundleVersion="1",
        LSMinimumSystemVersion="13.0",
        NSHighResolutionCapable=True,
        UCGame=game["key"],
    )


def main(data, argv):
    games = json.loads(data)
    if [g["key"] for g in games] != ["sws", "lotus", "cave", "offroad"]:
        raise ValueError("Check the order of the four tabs")
    if len(set(g["bundle"] for g in games)) != 4:
        raise ValueError("Game identifiers must be distinct")
    for g in games:
        info = metadata(g, g["name"] + " Studio")
        if len(g["profiles"]) != 3 or info["CFBundleIdentifier"] == g["bundle"]:
            raise ValueError("Invalid launcher")
        if plistlib.loads(plistlib.dumps(info)) != info:
            raise ValueError("Bad plist")
    if argv == ["--check"]:
        import hashlib
        print("PASS 4 plist round trips, unique identities", hashlib.sha256(data).hexdigest()[:16])
        return
    key, name, dest = argv
    game = next(g for g in games if g["key"] == key)
    Path(dest).write_bytes(plistlib.dumps(metadata(game, name)))


if __name__ == "__main__":
    main(Path(__file__).with_name("games.json").read_bytes(), sys.argv[1:])
