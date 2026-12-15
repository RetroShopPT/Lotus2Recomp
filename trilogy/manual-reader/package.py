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

VERSION = "0.1.9"
LOCALES = ("en", "pt-PT", "es", "fr", "de", "it", "ja")
ROOT = Path(__file__).resolve().parents[2]
MANUAL = ROOT / "trilogy" / "MANUAL.md"
SOURCES = ROOT / "trilogy" / "manual-reader"
COLLECTION = ROOT / "trilogy" / "collection"
INTERFACE = ROOT / "trilogy" / "interface"
MUSASHI_PIN = "313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd"
ARK_SESSION_PIN = "46b007d3f18397602141c44b578e6dfb76913715"
INTERFACE_PIN = "be90e01c1a950780127900b6df06620b5024fd06"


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
    chapters = re.split(r"^## [1-8]\. ", text, flags=re.M)[1:]
    if any(len(part.partition("\n")[2].strip()) < 80 for part in chapters):
        raise ValueError(f"{locale}: empty or incomplete chapter")
    if any("Live Stereo" not in chapters[i] for i in (2, 7)):
        raise ValueError(f"{locale}: missing playback or recovery instructions")
    if "IE16" not in chapters[3] or "macOS" not in chapters[3] or "ESC" not in chapters[2]:
        raise ValueError(f"{locale}: missing keyboard and controller instructions")
    if any(field not in chapters[2] for field in ("Gamepads + Keys", "Gamepads swapped", "Copper", "Metal")):
        raise ValueError(f"{locale}: missing gamepad or interactive pause instructions")
    if not all(token in chapters[2] for token in ("Host", "50", "30", "Gaps", "Images", "COLOR00")):
        raise ValueError(f"{locale}: missing host delivery meter instructions")
    if any(field not in chapters[7] for field in ("Release controls", "Gaps")):
        raise ValueError(f"{locale}: missing input or output recovery instructions")
    if ARK_SESSION_PIN not in text or INTERFACE_PIN not in text:
        raise ValueError(f"{locale}: missing kit revisions")
    return data, blocks


def run(*args):
    subprocess.run([str(x) for x in args], check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--localizations", required=True, type=Path,
                        help="Private directory containing pt-PT.md, es.md, fr.md, de.md, it.md and ja.md")
    parser.add_argument("--musashi", required=True, type=Path, help="Prebuilt pinned Musashi checkout")
    parser.add_argument("--ark-source", required=True, type=Path, help="Pinned shared AmigaRecompKit session source")
    parser.add_argument("--interface-source", required=True, type=Path, help="Pinned IE16 checkout")
    parser.add_argument("--output", required=True, type=Path, help="New .app path; existing apps are preserved")
    args = parser.parse_args()
    output = args.output.resolve()
    if output.suffix != ".app" or output.exists():
        parser.error("output must be a new .app path")
    musashi = args.musashi.resolve()
    ark = args.ark_source.resolve()
    ie = args.interface_source.resolve()
    if subprocess.run(["git", "-C", str(ie), "diff", "--quiet", INTERFACE_PIN, "--",
                       "interface-engine"]).returncode != 0:
        parser.error("Shared interface sources differ from the qualified IE16 pin")
    shared = [ie / "interface-engine" / f.name for f in sorted(INTERFACE.glob("Interface*.swift"))]
    shared += [ie / "interface-engine" / f for f in
               ("InterfaceVisualProfileEditor.swift", "InterfaceVisualProfileEditorPanel.swift")]
    if subprocess.run(["git", "-C", str(ark), "diff", "--quiet", ARK_SESSION_PIN, "--",
                       "runtime/ark_session.c", "runtime/ark_session.h", "interface-engine/InterfacePauseOverlay.swift",
                       "macos/ControllerMapping.swift", "macos/ControllerEngine/ControllerEngineRouting.swift",
                       "runtime/ark_stereo_queue.c", "runtime/ark_stereo_queue.h", "runtime/apple/ARKNative.h",
                       "runtime/apple/ARKRealtimeStereo.swift",
                       "audio/paula_hd/apple/PaulaAdaptiveBuffer.swift",
                       "audio/paula_hd/apple/PaulaAudioRoutes.swift"]).returncode != 0:
        parser.error("ARK session, interface or audio sources differ from the qualified pin")

    if subprocess.check_output(["git", "-C", str(musashi), "rev-parse", "HEAD"], text=True).strip() != MUSASHI_PIN:
        parser.error("Musashi checkout does not match the pinned commit")
    subprocess.run(["make", "build/lotus_trilogy.o", "MUSASHI=" + str(musashi)], cwd=ROOT, check=True)
    canonical, english_blocks = check_document(MANUAL, "en")
    documents = {"en": canonical}
    for locale in LOCALES[1:]:
        data, blocks = check_document(args.localizations / (locale + ".md"), locale)
        if blocks != english_blocks:
            raise ValueError(f"{locale}: technical examples must exactly match English")
        documents[locale] = data
    if len({b"\n".join(data.splitlines()[3:]) for data in documents.values()}) != len(LOCALES):
        raise ValueError("Duplicate manuals")
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".trilogy-manual-", dir=output.parent) as temp:
        stage = Path(temp) / output.name
        contents = stage / "Contents"
        resources = contents / "Resources" / "Manuals"
        macos = contents / "MacOS"
        resources.mkdir(parents=True)
        macos.mkdir()
        helpers = contents / "Helpers"
        helpers.mkdir()
        worker = helpers / "lotus2-worker"
        run("clang", "-std=c11", "-O2", "-Wall", "-Wextra", "-Werror", "-pedantic",
            ROOT / "trilogy" / "lotus2_worker.c", ROOT / "build" / "lotus_trilogy.o",
            musashi / "m68kcpu.o", musashi / "m68kops.o", musashi / "m68kdasm.o",
            musashi / "softfloat" / "softfloat.o", "-o", worker)
        fixture = Path(temp) / "protocol-fixture"
        run("clang", "-std=c11", "-O2", "-Wall", "-Wextra", "-Werror", "-pedantic",
            COLLECTION / "protocol_fixture.c", "-o", fixture)
        invalid = Path(temp) / "invalid.adf"
        invalid.write_bytes(b"synthetic invalid resource")
        rejected = subprocess.run([str(worker), "--pal", str(invalid)], capture_output=True, timeout=5)
        if rejected.returncode == 0 or not rejected.stdout.startswith(b"ERR OPEN "):
            raise RuntimeError("Bundled reference worker did not reject invalid media")
        run("codesign", "--force", "--sign", "-", worker)
        for locale, data in documents.items():
            (resources / (locale + ".md")).write_bytes(data)
        manifest = {"edition": VERSION, "locales": {locale: hashlib.sha256(data).hexdigest()
                                                    for locale, data in documents.items()}}
        (resources / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
        metadata = {
            "CFBundleName": "Ultimate Lotus Trilogy",
            "CFBundleDisplayName": "Ultimate Lotus Trilogy - Live 0.1.9",
            "CFBundleIdentifier": "com.retroshoppt.ultimatelotustrilogy.live019.qualification",
            "CFBundleExecutable": "UltimateLotusTrilogy",
            "CFBundlePackageType": "APPL",
            "CFBundleShortVersionString": VERSION,
            "CFBundleVersion": "9",
            "CFBundleDevelopmentRegion": "en",
            "NSHighResolutionCapable": True,
        }
        with (contents / "Info.plist").open("wb") as file:
            plistlib.dump(metadata, file)
        executable = macos / "UltimateLotusTrilogy"
        session = Path(temp) / "ark_session.o"
        run("clang", "-std=c11", "-O2", "-Wall", "-Wextra", "-Werror", "-pedantic",
            "-I", ark / "runtime", "-c", ark / "runtime" / "ark_session.c", "-o", session)
        stereo = Path(temp) / "ark_stereo_queue.o"
        run("clang", "-std=c11", "-O2", "-Wall", "-Wextra", "-Werror", "-pedantic",
            "-I", ark / "runtime", "-c", ark / "runtime/ark_stereo_queue.c", "-o", stereo)
        run("swiftc", "-swift-version", "5", "-O", "-whole-module-optimization", "-num-threads", "2",
            "-framework", "GameController", "-framework", "AppKit", "-framework", "Metal", "-framework", "MetalKit",
            "-framework", "AVFoundation", "-framework", "CoreAudio",
            "-import-objc-header", ark / "runtime/apple/ARKNative.h",
            ark / "runtime/apple/ARKRealtimeStereo.swift", ark / "audio/paula_hd/apple/PaulaAdaptiveBuffer.swift",
            ark / "audio/paula_hd/apple/PaulaAudioRoutes.swift",
            ark / "macos/ControllerMapping.swift", ark / "macos/ControllerEngine/ControllerEngineRouting.swift",
            COLLECTION / "LiveGamepads.swift", COLLECTION / "LiveGamepadTests.swift",
            COLLECTION / "LiveStereo.swift", COLLECTION / "LiveStereoTests.swift", stereo,
            SOURCES / "ManualReader.swift", COLLECTION / "CollectionRuntime.swift",
            COLLECTION / "CollectionWindow.swift", COLLECTION / "CollectionDisplayView.swift",
            *(ROOT / "preview" / source for source in ("DisplayEngine.swift", "GameConfiguration.swift", "PresentationTimeline.swift", "CRTMaskLibrary.swift", "DisplayD7.swift", "CRTDisplay.swift")),
            COLLECTION / "LivePreview.swift", COLLECTION / "CollectionTests.swift",
            COLLECTION / "CollectionController.swift", COLLECTION / "CollectionIE16Tests.swift",
            COLLECTION / "CollectionVisualTools.swift", COLLECTION / "CollectionVisualEditor.swift", INTERFACE / "BackupEngine.swift", *shared, ark / "interface-engine/InterfacePauseOverlay.swift",
            SOURCES / "main.swift", session, "-o", executable)
        run("codesign", "--force", "--sign", "-", stage)
        run("codesign", "--verify", "--deep", "--strict", stage)
        run(executable, "--self-test", "--fixture", fixture)
        # No game assets, synthetic fixture, translations in source, or updater.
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
