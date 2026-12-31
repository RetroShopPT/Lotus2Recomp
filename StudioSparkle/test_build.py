"""Offline release checks. No system apps, Keychain entries or network required."""
import base64
import json
from pathlib import Path
import plistlib
import shutil
import tempfile
import unittest
from unittest.mock import patch

import build as b


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.out = self.root / "Test Studio.app"
        self.sdk = self.root / "Fixture SDK"
        self.fw = self.sdk / "Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework"
        for name in ("Resources", "Headers"):
            (self.fw / name).mkdir(parents=True)
        for file in (self.sdk / "LICENSE", self.fw / "Sparkle", self.fw / "Headers/Sparkle.h"):
            file.write_bytes(b"fixture")
        self.metadata()
        self.info = plistlib.loads((b.STUDIO / "Info.plist").read_bytes())
        self.game = json.loads((b.STUDIO / "game.json").read_bytes())
        self.bundle = self.info["CFBundleIdentifier"]
        self.env = dict(STUDIO_BUILD=str(int(self.info["CFBundleVersion"]) + 1),
                        STUDIO_FEED_URL="https://updates.invalid/" + self.bundle + "/appcast.xml",
                        STUDIO_PUBLIC_KEY=base64.b64encode(bytes(range(32))).decode())

    def metadata(self, version="2.10.1", minimum="10.15"):
        data = dict(CFBundleIdentifier="org.sparkle-project.Sparkle",
                    CFBundleShortVersionString=version, LSMinimumSystemVersion=minimum)
        (self.fw / "Resources/Info.plist").write_bytes(plistlib.dumps(data))

    def test_isolation(self):
        info = b.configuration(self.info, self.game, self.env)
        self.assertEqual(info["CFBundleIdentifier"], self.bundle)
        self.assertEqual(info["CFBundleShortVersionString"], self.info["CFBundleShortVersionString"])
        self.assertNotIn("SUFeedURL", self.info)
        for k in ("SUEnableAutomaticChecks", "SUAutomaticallyUpdate", "SUAllowsAutomaticUpdates",
                  "SUSendProfileInfo"):
            self.assertIs(info[k], False)
        for k in ("SURequireSignedFeed", "SUVerifyUpdateBeforeExtraction"):
            self.assertIs(info[k], True)
        self.assertEqual(info["SUSignedFeedFailureExpirationInterval"], 0)

    def test_wrong_launcher(self):
        with self.assertRaises(ValueError):
            b.configuration(dict(self.info, CFBundleIdentifier=self.game["bundle"]),
                            self.game, self.env)

    def test_bad_inputs(self):
        url = self.env["STUDIO_FEED_URL"]
        for field, values in {
            "STUDIO_BUILD": ["", "0", "005", "5.1", "-1", self.info["CFBundleVersion"]],
            "STUDIO_FEED_URL": ["", url.replace("https:", "http:"), url + "?auth=1",
                                url + "#x", url.replace("//", "//user@"),
                                url.replace(".invalid", ".invalid:65536"),
                                url.replace(self.bundle, self.game["bundle"]),
                                url.replace(self.bundle, "../" + self.bundle),
                                url.replace(self.bundle, "pt.retroshoppt.studio.other")],
            "STUDIO_PUBLIC_KEY": ["", "!", base64.b64encode(bytes(32)).decode(),
                                  base64.b64encode(bytes(range(64))).decode()],
        }.items():
            for value in values:
                with self.subTest(field=field, value=value), self.assertRaises(ValueError):
                    b.configuration(self.info, self.game, {**self.env, field: value})

    def test_sdk(self):
        info = self.info.copy()
        self.assertEqual(b.framework(self.sdk, info), self.fw)
        self.assertNotIn("SURequireFeedBundleIdentifier", info)
        self.metadata("2.11")
        b.framework(self.sdk, info)
        self.assertIs(info["SURequireFeedBundleIdentifier"], True)
        for v, minimum in (("2.10.0", "10.15"), ("3", "10.15"), ("2.11", "14.0")):
            self.metadata(v, minimum)
            with self.assertRaises(ValueError):
                b.framework(self.sdk, info)

    def test_existing_destination(self):
        for kind in ("existing", "broken symlink"):
            if kind == "existing":
                self.out.write_bytes(b"keep")
            else:
                self.out.symlink_to(self.root / "missing")
            with self.assertRaisesRegex(ValueError, "new .app"):
                b.build(b.STUDIO, self.sdk, self.out, self.env)
            if kind == "existing":
                self.assertEqual(self.out.read_bytes(), b"keep")
            else:
                self.assertTrue(self.out.is_symlink())
            self.out.unlink()

    def fake_run(self, *args):
        if args[0] == "/bin/bash":
            root = args[-1] / "Contents"
            (root / "Resources").mkdir(parents=True)
            (root / "MacOS").mkdir()
            shutil.copyfile(b.STUDIO / "Info.plist", root / "Info.plist")
            shutil.copyfile(b.STUDIO / "game.json", root / "Resources/game.json")
        elif args[0] == "xcrun":
            if args[1] == "swiftc":
                self.assertIn("Sparkle", args)
                self.assertIn(b.RUNPATH, args)
                self.assertIn(b.STUDIO / "main.swift", args)
                self.assertEqual(any(str(x).endswith("CRTMaskLibrary.swift") for x in args),
                                 self.game["key"] == "lotus")
                self.assertTrue((args[-1].parent / "Updates.o").is_file())
            else:
                self.assertIn(b.HERE / "Updates.m", args)
            args[-1].write_bytes(b"fixture")
        elif args[0] == "/bin/mv":
            args[-2].rename(args[-1])
        elif args[0] != "/usr/bin/codesign":
            self.assertEqual(args[-1], "--check")

    def simulate(self, links):
        with patch.object(b.platform, "system", return_value="Darwin"), \
             patch.object(b.platform, "machine", return_value="arm64"), \
             patch.object(b, "run", side_effect=self.fake_run) as commands, \
             patch.object(b.subprocess, "check_output", side_effect=links):
            b.build(b.STUDIO, self.sdk, self.out, self.env)
        self.assertEqual(commands.call_args_list[-2].args[-1], "--check")
        self.assertIn("--verify", commands.call_args_list[-3].args)

    def test_staged_bundle(self):
        self.simulate(["@rpath/Sparkle.framework/Versions/B/Sparkle", "path " + b.RUNPATH + " "])
        root = self.out / "Contents"
        self.assertEqual(plistlib.loads((root / "Info.plist").read_bytes()),
                         b.configuration(self.info, self.game, self.env))
        self.assertEqual(json.loads((root / "Resources/game.json").read_bytes()), self.game)
        self.assertTrue((root / "Resources/LICENSE-Sparkle.txt").is_file())
        self.assertTrue((root / "Frameworks/Sparkle.framework/Sparkle").is_file())

    def test_missing_link_does_not_publish(self):
        with self.assertRaisesRegex(ValueError, "linkage"):
            self.simulate(["", ""])
        self.assertFalse(self.out.exists())
        self.assertFalse(list(self.root.glob(".studio-*")))


if __name__ == "__main__":
    unittest.main()
