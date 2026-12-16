# Monica HD Engine D23 — protected-page boundary qualification

16 December 2026. **Experimental CPU-only converter safety milestone.**

Parent checkpoints: AmigaRecompKit D22
`414cd61c45b6e025c2529b4792c7411ecc26ee46` and Lotus2Recomp D22
`08e67294cc915900cc6393f876d34e741144a0e8`.

## Why

D21 added a length-checked RGBA8 to BGRA8 conversion API, and D22 added
8,000 deterministic synthetic fuzz cases and optional ASan/UBSan tests.
D23 examines a complementary risk: a vectorized or vImage backend could
cross a valid buffer boundary without a small padded heap fixture catching
it. Guarded virtual-memory pages offer a stronger, independently observable
test of the **declared** allocation extent.

## Changes

- `tests/monica_convert_guard.c` / `display-tests/monica_convert_guard.c`
  allocate buffers whose last accessible byte is followed immediately by a
  `PROT_NONE` memory page. Input pages become `PROT_READ` during conversion.
  The test checks input immutability and detects read/write access beyond the
  accessible page boundary. It uses synthetic patterns, never game data.
- Exercises 12 widths, three heights, three padding configurations and two
  final-row allocation layouts, plus a separate 3840 × 2160 buffer: **217
  layouts**, each with three selected backend modes, three negative-length
  calls and an in-place conversion: **1,519 checks per binary**.
- All expected output pixels and padding bytes are independently compared
  to a scalar reference. An invalid declared destination span is rejected
  before any write, even if the buffer is placed against a guard page.
- Exact in-place is supported; vImage falls back to NEON when the caller's
  supplied length omits the final row padding that vImage might inspect.
- `monica_rgba_to_bgra_checked` now leaves the optional `actual` backend
  output unchanged on validation failure. Zero-area success reports NEON;
  successful conversion continues to report its actual backend.
- Both repositories run this standalone guard test with native NEON and
  forced scalar on macOS, with optional AddressSanitizer and
  UndefinedBehaviorSanitizer when `MONICA_D22_SANITIZE=1`.

## Limits and safety

The helper remains outside the running Lotus app; the game presentation
and MetalFX path do not require this CPU conversion. No guest timing,
NeoChipset, CPU engine, audio, settings, Sparkle, installed application or
stable branches are modified. A guard-page test is stronger than an
ordinary heap canary, but still does not establish safety for forged
allocations or arbitrary concurrent clients. The unresolved interactive
CoreAudio startup issue from D17 is outside this milestone.

On the kit run `MONICA_D22_SANITIZE=1 sh display-engine/check.sh`. On the
Lotus host run `MONICA_D22_SANITIZE=1 sh display-tests/check-display.sh`.
The complete native kit D7–D11 suite and host `preview-check` remain
required regression gates before a future integration decision.

## Mac test checkpoint — 16 December 2026

- On the M1 Pro macOS host, both repositories passed 1,519 guard-page
  checks with native NEON and forced scalar implementations, plus an
  independent repeat in each backend under ASan/UBSan. All eight D23
  test binaries returned exit code zero; each used 217 layouts including
  a 4K native vImage path and protected read-only source pages.
- D22 deterministic 8,000-case fuzz tests passed unmodified on both
  implementations, with and without ASan/UBSan. All D19–D21 conversion
  fixtures remained green.
- AmigaRecompKit native D7–D11 Metal, portable and NEON regressions passed.
- Lotus2Recomp linked `make display-engine-check preview-check` passed,
  including MetalFX/direct EDR, settings migration, offline AVAudioEngine,
  controllers, updater and presentation test fixtures.
- No live game, physical HDR panel, input-to-photon timing or interactive
  CoreAudio stability test was performed. No installed app or Sparkle
  update was changed.
