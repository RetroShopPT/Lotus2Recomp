# Display Engine D8 — integration candidate (2026-12-14)

D8 is an opt-in extension of D7, retaining the original game raster, CPU,
chipset, audio, input and guest time. No stable branch, assets or releases.
The existing SDR full-resolution D7 path and D1–D6 options remain available.

## Optimizations
- Half-resolution linear-light bloom: threshold RGB before 2x2 averaging;
  five horizontal taps at half resolution, vertical linear reconstruction.
  Odd sizes and 1x1 surfaces are bounded, alpha and output viewport retained.
  Half mode is an approximation, not byte-identical to full mode.
- Bounded scratch leases: total 96 MiB tracked logical allocation, max 64 MiB
  per submission, four idle entries, most-recent return eviction, no reuse until
  Metal completion (or discard of an uncommitted buffer). Off mode drains
  unused idle resources. If bloom scratch fails, skip bloom; if EDR still
  cannot allocate, switch the app to SDR after in-flight buffers finish.
  Driver padding and drawable resources are not included in logical budget.
- Optional MiSTer v1/v2 shadow-mask import with strict 16x16 limits, 64 KiB
  input and 32 variants, selection by drawable height and rotation. V1 uses
  default on/off nibbles (2/A); v2 RGB gains follow the published format.
  No compensation applied twice; the host SDR clamp/color pipeline remains
  an approximation of FPGA output, not measured CRT response.
  No imported files are included or redistributed in this repository.
  References: https://github.com/MiSTer-devel/ShadowMasks_MiSTer
  and https://github.com/MiSTer-devel/Main_MiSTer/blob/master/video.cpp
- Pacing probe now tests queue depths 1–3, pressure, drawable availability,
  GPU errors and actual presentation timestamps. It does not change the
  emulation clock or promise a stable live 120 Hz.
- Launch toggles: LOTUS_D8_HALF_BLOOM=1, LOTUS_D8_REUSE_SCRATCH=1,
  LOTUS_D8_MASK=/path/to/user-owned-mask.txt, LOTUS_D8_MASK_ROTATE=1.
  Existing D7 environment variables retained; all enhancements opt-in.
  AppKit integration must preserve the newer Studio configuration and
  preference namespace when merging this candidate.

## M1 Pro results

Final native D8 tests PASS: 35,568 half-bloom channel comparisons, max SDR
error one channel step, EDR error 0.001082, 1,868 extended values; odd/1px
dimensions, alpha and viewport. Scratch overlap isolation, exact reuse,
completion pin, double finish, bounded refusal, no-reuse drain, LRU PASS.
12 locally installed MiSTer files / 22 resolution variants loaded and
rotated into Metal; strict parser, color gains, rotation readback PASS.
Actual OCS Presenter imported-mask strength-zero and border, half bloom
and RGBA16Float EDR path PASS. No imported assets are stored.

Paired native postprocess benchmarks after LRU fix (15 measured per path,
3 warmup, offscreen GPU medians, NOT complete frame/game FPS):
| Output | Full | Half | Logical full / half |
|---|---:|---:|---:|
| 960x600 | 0.4890 ms | 0.2495 ms | 6,912,000 / 4,608,000 B |
| 1920x1200 | 1.1542 ms | 0.4993 ms | 27,648,000 / 18,432,000 B |
| 2560x1440 | 1.2884 ms | 0.6200 ms | 44,236,800 / 29,491,200 B |

An earlier run gave 0.2459/0.1149, 0.7127/0.3435, 1.1325/0.5993 ms.
Variation is expected; both runs show substantial reduction, not a
guaranteed performance claim. Final suite 125 hits, 10 allocs, 0 refused
(outside intentional budget refusal in independent pool test).

Real small-window MetalKit probe on 120 Hz screen (potential EDR 16,
available 1.20), one short run per depth:
| Depth | p50/p95 | Intervals | Late | Zero timestamps | Pressure |
|---|---|---:|---:|---:|---:|
| 1 | 8.33/8.33 ms | 403 | 3 | 0 | 2 |
| 2 | 8.33/8.33 ms | 397 | 6 | 0 | 0 |
| 3 | 8.33/8.33 ms | 394 | 6 | 0 | 0 |

All three met synthetic criterion (p95 < 12.5 ms, >=150 intervals).
No drawable unavailable or GPU errors. Prefer depth 2 as a conservative
initial live evaluation, not automatic selection based on three short tests.

D7 regression (82,944 channels), normal full macOS app build and
preview-check (input, Metal, audio offline, HID), RTG Metal and portable
display-engine-check all PASS. Native 49,248 NEON comparison cases.
macOS 27 audio API deprecation and pre-existing linker alignment warnings.
No actual game replay, physical HDR brightness, iPadOS, sustained live
adaptive quality or two-player gameplay qualified by these tests.

## Integration handoff

The integration team has INT-03 (IE04 + D7), commit f62e79ff9c4a615b5fad5286d5cd31f9f29300f1.
Use a new branch/worktree, preserve its persistent D7 settings and build
identity; import the new shared DisplayD7.swift and OCS renderer changes.
Extend Studio settings for half bloom and scratch reuse using opt-in
defaults. External mask loading currently explicit file path, no new
persistent path or copied library. Keep the existing app upgrade feed,
runtime separation, and original graphics/audio/control semantics.
Run display-engine-check, display-d7-check, display-d8-check,
display-rtg-metal-check and preview-hybrid-check; then actual 1P/2P replay
with D7/D8 off/on, compare source frame timing, audio and input; check
screen migration, memory pressure and physical display behavior.

