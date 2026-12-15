# Monica HD Engine D18 — composed MetalFX Spatial candidate

Baseline: D17 (AmigaRecompKit 14583efa187650434df20abd6528683c0504c6ca).
The Lotus host baseline is dedf6b1de82883999dcc21840edfbe48acdd7fc7.

Display Studio has a new Scaling filter option, **MetalFX · Enhanced (2×)**.
It is off by default and persisted in optional picture configuration. Select
a conventional scaling filter to disable it; D17 profiles retain their
original JSON interpretation. The existing MetalFX comparison checkbox is
still an isolated calibration tool, independent of the saved choice.

The native OCS and RTG renderers now encode MetalFX Spatial before CRT
presentation on the same command buffer (no CPU readback). The physical
shadow-mask raster and original guest line pitch remain unchanged. Red/blue
offsets and bloom radius are kept in original source-pixel units. The normal
CRT shader, D17 surface effects and SDR/direct/reference EDR routes remain
available with the enhanced texture. The post-scale sampler is bilinear.

The bounded private 2× output pool leases storage until GPU completion.
The scaler is cached by source size; session reset drops cached resources.
A device without native MetalFX, a viewport below 2×, source larger than
1024×1024, allocation failure, motion/intermediate-frame rendering,
active half-float phosphor history, or a reduced D10 quality tier uses the
standard fallback sampler. The menu expresses a request, not a guarantee of
activation. Disable phosphor half-life to use MetalFX with an otherwise
active CRT profile. No Apple temporal upscaling or frame interpolation is
implemented here. There are no fabricated guest motion vectors.

The original Pixel look, CRT modes and enhanced filter are freely
combinable. All tests are original synthetic GPU/display signals.
D16 and D17 branches stay available. The Lotus build remains a private
0.39/39 local candidate; no automatic update feed or installed application
is changed. Normal interactive audio and external HDR display qualification
remain outstanding.

## Mac qualification

- D18 composed MetalFX + CRT tests passed: repeated deterministic output,
  original beam/mask pitch (uniform fixture, <=2 UNORM values), texture pool
  reuse, profile migration and D17 optical history fallback.
- OCS direct/reference EDR: 1,228,800 channels, maximum error 0.0037841797,
  tolerance 0.012.
- Offscreen 640×480 GPU median ~0.131 ms standard, ~0.261 ms enhanced
  (p90 ~0.147 and ~0.311 ms respectively). This is not end-to-end input
  latency or a game benchmark.
- Standalone arm64 D18 compiled, ad-hoc signed, native startup self-test passed.

- Full kit portable/NEON/Metal D7–D11 and native Studio regression passed.
- Full linked host preview-check passed, including picture preference
  round-trip, input/controller, update and offline audio tests. A second
  offscreen run measured standard 0.224 ms and enhanced 0.437 ms median;
  both are GPU-only timings subject to workload and clock variability.
- Local candidate package verified by ad-hoc signature, no disk/ROM assets,
  all six private offline manuals rendered and opened by the native reader.
- D17's interactive CoreAudio exception is not diagnosed by these offline
  tests. Do not promote D18 through Sparkle yet.
