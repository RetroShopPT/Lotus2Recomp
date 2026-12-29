# Experimental AS-04 consumer integration (2026-12-29)

Based on Faithful pin 779c208de8d43636b63fea4cd2e90d9bac1a8d1d
and AS-04 benchmark pin abab45e1e7fb4c79722ed4bbab504199d0430a3d.
Preserves NC13 raster state machine and existing ARK host/audio pin.
The AS-04 policy is evaluated once when opening a session; native ARM64
integer NEON only, with unqualified/disabled/unavailable policy falling
back to scalar. No changes to guest DMA scheduling, clock, CPU, audio or
stable default. The NC13 and AS-04 snapshot headers must be byte-identical.
No Swift capability call needed in the C/headless path.

Build in a separate clean checkout. Use the existing exact dependency
exports from ../faithful/README.md plus ARK_AS04_SOURCE at the AS-04 pin:

    export ARK_AS04_SOURCE=/absolute/pinned/as04-bench
    make -j2 as04-raster-check
    make -j2 AS04_PALETTE_EXPERIMENT=1 build-faithful/InteractivePreviewARK

The palette-cache kernel is **opt-in** and only used on qualified NEON;
scalar fallback retains the old kernel. Colors are cached for each
snapshot, never across scanlines. Do not select by default in production.

## Source-only qualification

With both policy-only and palette experiment, each test compared 245,760
synthetic observations (159,744 rendered), all pixels and raster pointers,
counters, invalid bounds, DMA gating, changing palettes and four policy
states. Native Mac arm64 Clang, Linux-02 GCC 15.2 ASan/UBSan and Windows-01
LLVM-MinGW Clang 23.1.8 each passed both variants before restricting the
palette experiment to NEON. No game assets or private traces transferred.
Native benchmark: five alternating 20,000-line pairs per 1–5 planes,
median speed ratios 1.19, 1.21, 1.21, 1.23, 1.18 respectively. Linux x86
scalar medians 0.65, 0.73, 0.80, 0.81, 0.83: do not use palette caching on
scalar. These are isolated scanline measurements, not end-to-end FPS.
The final NEON-only gate must repeat native differential and build checks.

## Baseline (without AS04, new Faithful)
The preceding Mac native build achieved PAL 48.37 guest Hz and NTSC
58.90 guest Hz over entire sampled real-time traces, with both extended
auditors passing; slow intervals still exist (30/157 PAL, 12/148 NTSC).
Headless Faithful/C14 130 PAL and 150 NTSC checkpoints matched; Metal
checks passed. This is the comparison baseline, **not** AS-04 performance.
A matched-load AS-04 full race and cadence comparison remains necessary.
No public release, no stable replacement or hardware certification.
