# Moira 68000 — 0.41 accelerated qualification snapshot

Date: 16 December 2026. macOS 27.4, Apple Silicon MacBook Pro. Exact Moira upstream revision `990e3d574a12bfed5d8c8a7868ca9afb371a2824`. Full race workload using private reference media, but **no media, memory dumps, audio hashes or private test logs** are included.

One accelerated run per engine/video mode, same executable, no warm-up normalization. Wall clock covers the entire smoke-test process. Lower is faster. Host CPU percentage estimates process CPU seconds divided by wall time, so 100% is approximately one CPU core. These are exploratory timing results, **not real-time FPS, instruction accuracy, latency or DMA fidelity measurements**.

| CPU | Video | Wall seconds | CPU % | Guest fields | Render errors | Dropped PCM | Musashi-relative throughput |
|---|---|---:|---:|---:|---:|---:|---:|
| t3 | pal | 13.567 | 94.46 | 3128 | 0 | 0 | 136.3% |
| t3 | ntsc-force | 13.277 | 93.46 | 3600 | 0 | 0 | 135.5% |
| rc1 | pal | 12.784 | 94.01 | 3128 | 0 | 0 | 144.7% |
| rc1 | ntsc-force | 12.920 | 92.90 | 3600 | 0 | 0 | 139.2% |
| musashi | pal | 18.494 | 96.15 | 3128 | 0 | 0 | 100.0% |
| musashi | ntsc-force | 17.989 | 94.76 | 3600 | 0 | 0 | 100.0% |
| moira | pal | 3.569 | 71.30 | 3128 | 0 | 0 | 518.2% |
| moira | ntsc-force | 4.041 | 65.29 | 3600 | 0 | 0 | 445.2% |

All 8 race smoke tests returned success, with game prompt and 31 input observations. The Moira 68000 results are valid smoke tests only: different PCM output hashes from the other engines mean the emulated streams are **not bit-identical**, and preclude claims of exact parity. The Moira and Musashi retired instruction count is not instrumented; a printed zero is not zero instructions.

Next gates: instruction/register/memory differential tracing against Musashi, framebuffer and audio parity investigation, repeated thermal-controlled benchmarking, real-time PAL/NTSC pacing, audible verification, physical Game Mode indicator ON/OFF tests and six-language manual refresh before any 0.41 Sparkle release. The released 0.40 and its signed feed remain unchanged.
