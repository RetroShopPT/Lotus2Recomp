#!/usr/bin/env python3
"""Build a signed, local development app with offline help in seven languages."""
import argparse
import hashlib
import json
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import tempfile

VERSION = "0.1.1"
LOCALES = ("en", "pt-PT", "es", "fr", "de", "it", "ja")
ROOT = Path(__file__).resolve().parents[2]
MANUAL = ROOT / "trilogy" / "MANUAL.md"
SOURCES = ROOT / "trilogy" / "manual-reader"


def check_document(path, locale):
    data = path.read_bytes()
    if not 4096 <= len(data) <= 131072:
        raise ValueError(f"{locale}: unexpected document size")
    text = data.decode("utf-8")
    lines = text.splitlines()
    expected = [f"<!-- manual-version: {VERSION} -->", f"<!-- locale: {locale} -->", "# Ultimate Lotus Trilogy"]
    if lines[:3] != expected:
        raise ValueError(f"{locale}: version, locale or title mismatch")
    if re.findall(r"^## ([1-8])\. ", text, re.M) != list("12345678"):
        raise ValueError(f"{locale}: all eight ordered chapters are required")
    blocks = re.findall(r"^```[^\n]*\n(.*?)^```[ \t]*$", text, re.M | re.S)
    if len(blocks) != 2 or len([line for line in lines if line.startswith("```")]) != 4:
        raise ValueError(f"{locale}: missing or malformed code blocks")
    return data, blocks


def run(*args):
    subprocess.run([str(x) for x in args], check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--localizations", required=True, type=Path,
                        help="Private directory containing pt-PT.md, es.md, fr.md, de.md, it.md and ja.md")
    parser.add_argument("--output", required=True, type=Path, help="New .app path; existing apps are preserved")
    args = parser.parse_args()
    output = args.output.resolve()
    if output.suffix != ".app" or output.exists():
        parser.error("output must be a new .app path")
    canonical, english_blocks = check_document(MANUAL, "en")
    documents = {"en": canonical}
    for locale in LOCALES[1:]:
        data, blocks = check_document(args.localizations / (locale + ".md"), locale)
        if blocks != english_blocks:
            raise ValueError(f"{locale}: technical examples must exactly match English")
        documents[locale] = data
    if len(set(documents.values())) != len(LOCALES):
        raise ValueError("Duplicate manuals")
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".trilogy-manual-", dir=output.parent) as temp:
        stage = Path(temp) / output.name
        contents = stage / "Contents"
        resources = contents / "Resources" / "Manuals"
        macos = contents / "MacOS"
        resources.mkdir(parents=True)
        macos.mkdir()
        for locale, data in documents.items():
            (resources / (locale + ".md")).write_bytes(data)
        manifest = {"edition": VERSION, "locales": {locale: hashlib.sha256(data).hexdigest()
                                                    for locale, data in documents.items()}}
        (resources / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
        metadata = {
            "CFBundleName": "Ultimate Lotus Trilogy",
            "CFBundleDisplayName": "Ultimate Lotus Trilogy - Development",
            "CFBundleIdentifier": "com.retroshoppt.ultimatelotustrilogy.development",
            "CFBundleExecutable": "UltimateLotusTrilogy",
            "CFBundlePackageType": "APPL",
            "CFBundleShortVersionString": VERSION,
            "CFBundleVersion": "1",
            "CFBundleDevelopmentRegion": "en",
            "NSHighResolutionCapable": True,
        }
        with (contents / "Info.plist").open("wb") as file:
            plistlib.dump(metadata, file)
        executable = macos / "UltimateLotusTrilogy"
        run("swiftc", "-swift-version", "5", "-O", "-framework", "AppKit",
            SOURCES / "ManualReader.swift", SOURCES / "main.swift", "-o", executable)
        run("codesign", "--force", "--sign", "-", stage)
        run("codesign", "--verify", "--deep", "--strict", stage)
        run(executable, "--self-test")
        # No game assets, worker binaries, translations in source, or updater.
        expected = set(locale + ".md" for locale in LOCALES) | {"manifest.json"}
        if {path.name for path in resources.iterdir()} != expected:
            raise RuntimeError("Unexpected help resources")
        if output.exists():
            raise FileExistsError(output)
        shutil.move(stage, output)
    run("codesign", "--verify", "--deep", "--strict", output)
    print(f"PASS signed local app: {output}")


if __name__ == "__main__":
    main()
