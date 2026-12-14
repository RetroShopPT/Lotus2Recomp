# Display Engine D7 Experimental — Apple EDR, CRT bloom, motion and pacing

Source checkpoint on D6 (Lotus 9dc0c35, kit 40d08b3). No guest CPU,
chipset, audio, input, refresh or raster changes. All D7 settings default off.
No releases, game assets, ROM/ADF, binary or stable-branch changes.

## Features

- Optional Apple Metal output postprocess on the existing D6 SDR picture.
  Decode encoded SDR to linear sRGB; output either BGRA8 SDR (sRGB transfer
  and clamp) or RGBA16Float extended-linear sRGB. EDR highlight expansion
  is artistic, not reconstruction of HDR scene data or HDR10/PQ mastering.
  Current screen headroom is bounded to 1...4. On macOS, the Lotus view
  negotiates potential EDR support via NSScreen and CAMetalLayer; unsupported
  displays remain SDR. A screen that advertises EDR but currently has headroom
  1 can show a linear SDR-range image. Format changes wait for no submissions
  in flight. Physical EDR brightness, screen migration and full app still
  require testing. iPadOS host integration is not implemented.
- Optional five-tap horizontal/vertical Gaussian-like bloom in linear light,
  threshold 0.4, strength 0...1, radius 1...4 output pixels. Alpha preserved,
  no light bleeds into letterbox, independent of the D6 source-domain glow.
  Scratch is capped to 64 MiB per command (not total driver memory); at large
  outputs bloom is bypassed if scratch cannot be allocated. No pool yet;
  if EDR scratch cannot be allocated the render fails rather than committing
  a mismatched pass. No readback in production.
- Lotus optional motion shader defers the original current/previous spatial
  samples until needed; trusted motion samples avoid redundant filters.
  Narrow disagreement band 0.15...0.22 gradually switches to the nearer
  source field; strong disagreement retains scene-cut/occlusion fallback.
  Exact endpoints and original reference remain. No automatic selection,
  interpolation is synthetic, not additional guest frames.
- Native drawable presentation telemetry (addPresentedHandler, presentedTime)
  separate from existing GPU completion timing. Bounded recent 240 intervals,
  actual median/p95, late gaps >1.5 target intervals, zero/unconfirmed
  timestamps, invalid samples, generation resets. Late gaps are not necessarily
  dropped frames; compositor/VRR/other work influence results.
- D7-specific experimental preference suite and no update feed. Launch
  variables LOTUS_D7_EDR=1, LOTUS_D7_BLOOM=0.6, LOTUS_D7_RADIUS=2,
  LOTUS_D7_MOTION=1 and LOTUS_D7_PACING=1 enable individually. No persistent
  settings UI yet. D6 and Classic modes remain default.

## Native M1 Pro qualification — 2026-12-14

- D1-D6 portable regression suite PASS including 49,248 ARM64 NEON compare
  fixtures, 61,740 adaptive quality decisions and 43,320 D6 filter fixtures.
- OCS Metal regression PASS; D7 motion matched 48,384/48,384 trusted
  midpoint pixels, endpoints and scene cut. Cached synthetic 640x480
  workloads, 3 warmups/15 alternating measured pairs:
  Bicubic reference 1.0639 ms / deferred 0.5770 ms;
  Lanczos2 reference 1.1413 ms / deferred 0.6151 ms;
  Lanczos3 reference 1.2172 ms / deferred 0.6424 ms.
  This is a ~46–47% GPU median reduction on these cases, not game FPS.
- Native postprocess PASS: 82,944 channel comparisons, max SDR error one
  8-bit channel, max EDR absolute error 0.002108, 3,744 values above 1,
  alpha and letterbox preserved. Zero bloom SDR byte identity. Bounds test.
  Median GPU milliseconds (postpass only; 3 warmups, 15 measured):
  960x600 copy 0.0748, SDR bloom 0.4962, EDR 0.1111, EDR bloom 0.4782.
  1920x1200 copy 0.1650, SDR bloom 2.0694, EDR 0.3116, EDR bloom 1.9780.
  These synthetic results are not complete frame timings.
- 480 synthetic 120 Hz intervals and invalid/stale/drop/gap policy PASS.
- Visible synthetic MetalKit drawable probe: screen maximum 120 Hz,
  potential EDR 16, observed available EDR 1.20. 370 intervals, median
  8.33 ms, p95 16.67 ms, 18 late gaps, zero zero-timestamp callbacks.
  **NOT QUALIFIED** against p95 <12.5 ms criterion. No claim of stable
  gameplay 120 Hz, scanout latency or physical HDR. Other concurrent
  activity and compositor/VRR may contribute; causality not established.
- The free space on the Mac fluctuated and fell to 376 MiB. Full app
  compilation, D7 runtime window/layer integration, RTG regression rerun,
  live adaptive quality, private 1P/2P replay and iPadOS remain pending.

## Reproducible checks

Lotus: make display-engine-check; make display-ocs-metal-check;
make display-d7-check; make display-rtg-metal-check.
Opt-in visible test: make display-d7-pacing-probe.
Kit: DISPLAY_D7=1 sh display-engine/check.sh (native Metal only);
DISPLAY_METAL=1 for pre-existing RTG tests. Same D7 postprocess,
test and pacing probe sources, not a second independent qualification.
Kit has no Lotus motion shader; host motion integration remains app-specific.
Next: repeat whole-app build when sufficient disk is available, check
EDR monitor switching and SDR fallback, low-memory degradation, full
gameplay adaptive quality / pacing, 1P and 2P. Keep D7 optional until qualified.

