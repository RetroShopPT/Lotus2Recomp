# Display Engine D6 — adaptive spatial quality and SDR phosphor glow

Experimental source checkpoint on D5. Guest CPU, chipset, audio, input,
refresh and source raster remain unchanged. The saved filter is never replaced.
All three new controls default off (glow defaults to zero).

* **Adaptive spatial quality:** live OCS only. Starts with the requested
  effective D4 filter (including the existing bilinear minification fallback).
  Measures actual positive Metal command-buffer GPU durations in 30-completion
  windows, against the requested host presentation interval. If p90 exceeds
  85% of budget for two consecutive windows, descend one tier. After eight
  consecutive windows at or below 45%, attempt to restore one tier. The
  Lanczos3 ladder is Lanczos3 → Lanczos2 → Bicubic → Bilinear; Lanczos2 and
  Bicubic begin at their corresponding tier. Legacy, nearest and bilinear
  never change. Missing/invalid/error samples clear partial evidence without
  selecting a faster tier. Reset on geometry, refresh, visual configuration
  or motion context changes. Generation tokens discard late completions
  from earlier contexts or tiers. Report effective filter and GPU p50/p90/p99
  with display telemetry. This is GPU workload feedback, not scanout latency,
  native game FPS or a guarantee of any display refresh. RTG remains explicit.
* **Separable spatial shader (experimental):** optional separable row accumulation with
  factored normalization and zero-weight tap skipping, including signed
  Lanczos/Catmull-Rom weights. Original D4 branch remains available; identical
  mathematical result in the portable reference, but native floating point
  rounding and actual timing must be checked. RTG opt-in uses the explicit
  `optimizedSampling` parameter on `encode` / `encodeUploaded`.
* **Phosphor glow (SDR):** adjustable four-neighbor source-domain highlight
  halo, above a fixed per-channel 0.5 threshold. Preserves alpha, clamps SDR,
  runs before CRT masks/color/edges and stays inside the viewport. For motion
  use the nearer source for the halo (not motion-compensated); may show a
  temporal discontinuity at the midpoint. This is not a full bloom pass or
  calibrated HDR. Appearance profiles save the glow strength; adaptive
  quality and optimized sampling are independent performance preferences.
* **Native compatibility:** fix the Swift Metal texture view check from the
  obsolete `parentTexture` spelling to `parent` in both presenters, based
  on the D5 Apple SDK compile error. No relaxation of view/buffer alias guard.

## Qualification

Portable tests: `make display-engine-check` (Lotus) or
`sh display-engine/check.sh` (kit). Includes all prior D1–D5 tests and
61,740 quality completion decisions, 43,320 separable-filter parity fixtures,
420 glow fixtures, malformed/migrated preferences and profile isolation.
`make saga-r4-check` for SAGA regressions. Native tests:
`make display-rtg-metal-check` or `DISPLAY_METAL=1 sh display-engine/check.sh`
checks both sampling branches and SDR glow (synthetic assets only). Test
readback is not used in live rendering. Full application AppKit tests and
private 1P/2P replay remain required before release. See checkpoint test logs
for actual native outcomes. No HDR/EDR output path or benchmark-based automatic
NEON selection is introduced in D6. No ROMs, ADFs or game assets included.

## Native checkpoint, Apple M1 Pro

Both native RTG parity suites passed (114 filter cases, 19,464 pixels, maximum
channel error one; glow 140 pixels; pooled upload and SAGA decode-to-render).
Lotus standalone OCS `Presenter.selfTest()` passed, including 48,384/48,384
motion midpoint matches, twelve custom masks and 24 changing pooled frames.
The C NEON equality suite passed natively. The explicit `SIMD3<Double>` fixture
type fixes an Apple Swift inference error. `SpatialBenchmark.swift` measured
nine clean RTG workloads: the separable path was slower in all nine medians,
so keep the D4 reference path as default; neither path implies live FPS.
See the accompanying D6 native results text for observations and timings.
Adaptive quality is only synthetically exercised, and full AppKit application
validation and private gameplay replay remain pending. The new standalone
Lotus `make display-ocs-metal-check` target reproduces the OCS self-test.
For the reusable kit benchmark, run from the repository root:

```sh
TMP=$(mktemp -d)
swiftc -swift-version 5 -O -framework Cocoa -framework Metal \
  display-engine/DisplayEngine.swift display-engine/CRTMaskLibrary.swift \
  display-engine/RTGPresenter.swift display-engine/tests/SpatialBenchmark.swift \
  -o "$TMP/spatial-bench"
"$TMP/spatial-bench"
rm -rf "$TMP"
```
