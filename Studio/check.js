// Portable regression tests. No game, shell or network access required.
const fs = require("node:fs");
const path = require("node:path");
const assert = require("node:assert/strict");
const data = process.env.UC_FIXTURE
  ? Buffer.from(process.env.UC_FIXTURE, "base64")
  : fs.readFileSync(path.join(__dirname, "games.json"));
const games = JSON.parse(data);
assert.deepEqual(games.map(g => g.key), ["sws", "lotus", "cave", "offroad"]);
assert.deepEqual(games.map(g => g.bundle), [
  "pt.retroshop.ultimatesws", "com.retroshoppt.ultimatelotus2.progressive",
  "com.retroshoppt.donpachi", "local.offroad.recomp.hd171"
]);
const expected = [
  [["--renderer=accel","--vsync=on","--scaling=smooth","--subpixel=on"],
   ["--renderer=sdl","--scaling=sharp","--subpixel=off"],[]],
  [["--display-adaptive","--display-reuse","--promotion-enhanced"],
   ["--mask=off","--display-integer","--display-filter=nearest"],
   ["--mask=slot","--mask-strength=0.35","--mask-pitch=1"]],
  [["--arcade-timing"],["--scale","2"],[]],
  [["--edition-index","0","5"],["--edition-index","0","4"],["--edition-index","0","1"]]
];
for (const [i, game] of games.entries()) {
  assert.match(game.app, /^[^/\\]+\.app$/);
  assert(!game.support.split("/").some(part => ["",".",".."].includes(part)));
  assert.equal(new Set(game.profiles.map(p => p.label)).size, 3);
  assert.deepEqual(game.profiles.map(p => p.args), expected[i]);
}
console.log("PASS", process.platform, process.arch, "4 targets, 12 profiles, exact argument arrays",
  require("node:crypto").createHash("sha256").update(data).digest("hex").slice(0,16));
