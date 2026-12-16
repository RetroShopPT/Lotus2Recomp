# Monica HD Engine D21 — checked CPU conversion boundaries

16 December 2026. **Experimental CPU-only interface; not connected to the
Lotus Metal presenter, installed application, game data or updater.**

Parent checkpoints: AmigaRecompKit D20
`22c99ad37c9bbe2b3b5b332c096ad78c708597c7` and Lotus2Recomp D20
`2c7d0759fecceb3f1a2c7f9d2e6a499aa44e7e86`.

## New checked entry point

`monica_rgba_to_bgra_checked(dst, dst_length, src, src_length,
width, height, dst_stride, src_stride, requested, actual)` validates
allocation extents before any pixel processing. Both lengths count the
accessible bytes beginning at the corresponding pointer. It checks:

- mode, null pointers, zero-area conventions and width × four overflow;
- row-byte minimum and final pixel span for each stride, including
  `SIZE_MAX` arithmetic and `PTRDIFF_MAX` limits;
- address-range wrapping and conservative rejection of any partial
  source/destination overlap, including overlap involving padding;
- exact in-place conversion only when the two pointers and strides agree;
- a full final stride before choosing Apple vImage. If the declared buffer
  ends immediately after the last active pixel, the checked entry point
  deliberately falls back to the compiled NEON/scalar rows.

A failed validation does not modify destination pixels. Actual backend
selection is meaningful on successful conversion only. Zero dimensions
succeed without reading or writing data (after validating the mode).
The function cannot verify that the caller truthfully declared its allocation
lengths; passing forged sizes or pointers remains invalid. The older D20
`monica_rgba_to_bgra_rect` API is retained for trusted/internal sources;
external adapters should use the checked entry point.

## Qualification

- 230 checked allocations, truncated lengths, overlapping and in-place
  cases, including address wrap, invalid strides and explicit vImage
  fallback on truncated last-row padding.
- D20's 2,912 geometry fixtures remain; both standard NEON and forced
  scalar builds must pass in both repositories.
- All expected outputs are byte-identical to the D19 scalar RGBA8-to-BGRA8
  reference. The test corpus is synthetic, without private gameplay frames.
- The complete kit portable/Metal D7–D11 suite and Lotus native
  `preview-check` (offline audio/input/interface) are regression gates.

## Limitations

This research does not implement GPU/CPU hybrid scheduling, MetalFX Temporal,
frame interpolation, or an end-to-end rendering speedup. It has not been
promoted to the game, Sparkle or the stable branches. D16–D20 remain
untouched. A separate live-game audio issue from an earlier experimental
candidate remains outside this module's test coverage.

## Mac test checkpoint — 16 December 2026

- 230 checked-buffer cases passed in both standard ARM64 NEON and forced
  scalar builds on each repository. The tests include zero areas, short
  input and output lengths, overlapping address spans, exact in-place,
  overflow guards and vImage fallback when last-row padding is unavailable.
- D20's 2,912 geometry fixtures passed in each build variant.
- Full native AmigaRecompKit D7–D11 Metal, portable and NEON regressions
  passed (exit code zero).
- Full Lotus2Recomp `display-engine-check` and linked `preview-check`
  passed (exit code zero), including direct/reference EDR, MetalFX,
  configuration migration, offline PCM, input and update-check tests.
- No installed app, Sparkle feed, main branch or game rendering path was
  modified. No performance or game-FPS advantage is claimed.
