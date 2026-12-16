# Monica HD Engine D22 — deterministic CPU-buffer stress qualification

16 December 2026. **Experimental test-only milestone** built from the D21 checkpoints:
AmigaRecompKit `c8d20cfe035d75b3d22be58fba01cd3073b1f02a` and
Lotus2Recomp `1bc4138c8a60b0d35d7cf7417ab088d51d26fc52`.

## Why

D21 introduced an explicit-length RGBA8/BGRA8 CPU conversion interface.
D22 adds an independent deterministic stress corpus before considering a
real app caller. It does *not* link the converter to the Lotus game,
change its CRT/MetalFX render paths, or claim a frame-rate improvement.

The corpus generates source data with a fixed xorshift32 PRNG and checks:

- 8,000 varied rectangular fixtures (up to 97 × 40 pixels), with different
  channel contents, source/destination strides and misalignments;
- 32,000 successful conversions across forced NEON, vImage and automatic
  selection, plus exact in-place conversion using the checked interface;
- 56,000 rejected invalid-length and partial-overlap calls with unchanged
  destination canaries;
- byte-for-byte parity with the independent D19 scalar reference;
- intact source buffers, intra-row padding and post-allocation sentinels.

`sh display-engine/check.sh` in the kit and
`sh display-tests/check-display.sh` in Lotus run two ordinary builds:
compiled NEON and forced scalar. On macOS, set `MONICA_D22_SANITIZE=1` to
also repeat the corpus with AddressSanitizer and UndefinedBehaviorSanitizer
for both variants. These sanitizers apply to the standalone native test
binary, not the installed Mac application.

The D20 and D21 fixtures remain part of the ordinary test scripts. The
full Apple Silicon kit Metal D7–D11 and Lotus `preview-check` still serve
as independent regression gates. Deterministic fuzzing increases coverage
but does not mathematically prove memory safety for arbitrary callers.

No ROM/ADF/HDF, licensed game data, unverified benchmark claims, credentials
or private user logs are stored in the repository. No Sparkle publishing,
installer changes, merge to stable branches or automatic game modification.

## Mac test checkpoint — 16 December 2026

- Both repositories passed the ordinary D22 corpus twice (native NEON
  and forced scalar) and, with `MONICA_D22_SANITIZE=1`, twice more with
  ASan and UBSan. Each run checked 8,000 fixtures, 32,000 successful and
  56,000 rejected conversions. Both sanitizer variants exited with code 0.
- Full native AmigaRecompKit D7–D11 Metal, portable and NEON regressions
  passed (exit code zero).
- Full Lotus2Recomp `display-engine-check` and linked `preview-check`
  passed (exit code zero), including direct/reference EDR, MetalFX,
  configuration migration, offline PCM, input and update-check tests.
- All tests used synthetic images; no actual game run, physical display,
  live audio or user-input latency test was claimed. No shipped binaries,
  game render path, Sparkle feed or stable branch was modified.
