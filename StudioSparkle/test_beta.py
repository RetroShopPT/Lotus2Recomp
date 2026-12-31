"""Exercise beta staging with disposable keys and a synthetic archive."""
import base64
import json
import plistlib
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
import zipfile

import beta
import build

# A test key lives only inside this subprocess. Each line is a fixture to sign.
SIGNER = """
const { generateKeyPairSync, sign } = require("node:crypto");
const { privateKey, publicKey } = generateKeyPairSync("ed25519");
console.log(Buffer.from(publicKey.export({format: "jwk"}).x, "base64url").toString("base64"));
require("node:readline").createInterface({input: process.stdin}).on("line", line =>
  console.log(sign(null, Buffer.from(line, "base64"), privateKey).toString("base64")));
"""


@unittest.skipUnless(shutil.which("node"), "requires Node.js 18+")
class BetaTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.signer = subprocess.Popen(["node", "-e", SIGNER], text=True,
                                       stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        self.addCleanup(self.close)
        self.key = self.signer.stdout.readline().strip()
        info = plistlib.loads((build.STUDIO / "Info.plist").read_bytes())
        self.bundle = info["CFBundleIdentifier"]
        self.prefix = "https://updates.invalid/" + self.bundle + "/"
        game = json.loads((build.STUDIO / "game.json").read_bytes())
        self.old = build.configuration(info, game, dict(STUDIO_BUILD=str(int(info["CFBundleVersion"]) + 1),
                                       STUDIO_PUBLIC_KEY=self.key, STUDIO_FEED_URL=self.prefix + "appcast.xml"))
        self.number = str(int(self.old["CFBundleVersion"]) + 1)
        self.new = dict(self.old, CFBundleVersion=self.number)
        self.archive = self.root / ("Studio-" + self.number + ".zip")

    def close(self):
        self.signer.stdin.close()
        self.signer.wait(timeout=10)
        self.signer.stdout.close()

    def sign(self, data):
        self.signer.stdin.write(base64.b64encode(data).decode() + "\n")
        self.signer.stdin.flush()
        return self.signer.stdout.readline().strip()

    def fixture(self, folder, channel="beta", archive_info=None):
        archive = folder / self.archive.name
        with zipfile.ZipFile(archive, "w") as z:
            z.writestr("Test.app/Contents/Info.plist", plistlib.dumps(archive_info or self.new))
        data = archive.read_bytes()
        xml = f"""<rss xmlns:sparkle="{beta.NS[1:-1]}"><channel><item>
<sparkle:channel>{channel}</sparkle:channel>
<sparkle:version>{self.number}</sparkle:version>
<sparkle:shortVersionString>{self.new["CFBundleShortVersionString"]}</sparkle:shortVersionString>
<enclosure url="{self.prefix}{archive.name}" length="{len(data)}" sparkle:edSignature="{self.sign(data)}"/>
</item></channel></rss>""".encode()
        trailer = f"<!-- sparkle-signatures:\nedSignature: {self.sign(xml)}\nlength: {len(xml)}\n-->"
        (folder / "appcast.xml").write_bytes(xml + trailer.encode())

    def test_signed_and_corrupted(self):
        self.fixture(self.root)
        beta.verify(self.root, self.old, self.new)
        data = self.archive.read_bytes()
        self.archive.write_bytes(data[:-1] + bytes([data[-1] ^ 1]))
        with self.assertRaisesRegex(ValueError, "Ed25519"):
            beta.verify(self.root, self.old, self.new)
        feed = self.root / "appcast.xml"
        feed.write_bytes(feed.read_bytes().replace(b"beta", b"test"))
        with self.assertRaisesRegex(ValueError, "Ed25519"):
            beta.verify(self.root, self.old, self.new)

    def test_signed_but_wrong(self):
        self.fixture(self.root, channel="stable")
        with self.assertRaisesRegex(ValueError, "channel"):
            beta.verify(self.root, self.old, self.new)
        self.fixture(self.root, archive_info=self.old)
        with self.assertRaisesRegex(ValueError, "archived"):
            beta.verify(self.root, self.old, self.new)

    def test_reject_replay_or_switch(self):
        for candidate in (self.old, dict(self.new, CFBundleIdentifier="other"),
                          dict(self.new, SUFeedURL="https://updates.invalid/game/appcast.xml"),
                          dict(self.new, SUPublicEDKey="changed")):
            with self.assertRaises(ValueError):
                beta.validate_pair(self.old, candidate)

    def test_stage(self):
        old, new, out = [self.root / p for p in ("old.app", "new.app", "ready")]
        for app, info in ((old, self.old), (new, self.new)):
            resources = app / "Contents/Resources"
            resources.mkdir(parents=True)
            (resources.parent / "Info.plist").write_bytes(plistlib.dumps(info))
            shutil.copyfile(build.STUDIO / "game.json", resources / "game.json")
            for name in ("Studio.icns", "LICENSE-Sparkle.txt"):
                (resources / name).touch()

        def run(*cmd):
            if Path(cmd[0]).name == "generate_appcast":
                self.assertEqual(cmd[cmd.index("--channel") + 1], "beta")
                self.assertEqual(cmd[cmd.index("--account") + 1], self.bundle)
                self.assertEqual(cmd[cmd.index("--versions") + 1], self.number)
                self.fixture(cmd[-1])

        with patch.object(beta, "framework"), patch.object(beta, "run", side_effect=run), \
             patch.object(beta.subprocess, "check_output", return_value=self.key):
            beta.stage(old, new, out, self.root)
            self.assertEqual({p.name for p in out.iterdir()}, {"appcast.xml", self.archive.name})
            with self.assertRaisesRegex(ValueError, "new staging"):
                beta.stage(old, new, out, self.root)
            (new / "Contents/Resources/extra.dat").touch()
            with self.assertRaisesRegex(ValueError, "resources"):
                beta.stage(old, new, self.root / "more", self.root)


if __name__ == "__main__":
    unittest.main()
