// Exact per-game launcher contract. No installed game is needed.
const assert = require("node:assert/strict");
const game = process.env.UC_FIXTURE
  ? JSON.parse(Buffer.from(process.env.UC_FIXTURE,"base64"))
  : require("./game.json");

assert.equal(game.key, "lotus");
assert.equal(game.bundle, "com.retroshoppt.ultimatelotus2.progressive");
assert.equal(game.app, "Ultimate Lotus 2.app");
assert.equal(game.support, "Ultimate Lotus 2 Recomp/Race Checkpoints");
assert.equal(new Set(game.profiles.map(p => p.label)).size, 3);
assert.deepEqual(game.profiles.map(p => p.args), [
  [
    "--display-adaptive",
    "--display-reuse",
    "--promotion-enhanced"
  ],
  [
    "--mask=off",
    "--display-integer",
    "--display-filter=nearest",
    "--display-reuse",
    "--no-smooth-motion",
    "--no-promotion-enhanced"
  ],
  [
    "--mask=slot",
    "--mask-strength=0.35",
    "--mask-pitch=1",
    "--display-reuse"
  ]
]);
console.log("PASS",process.platform,process.arch,game.key,"one bundle, three profiles");
