# ARK INT-03 — Lotus II audio consumer qualification

Development-only, source-level consumer of AmigaRecompKit 0.5. Base Lotus commit
`fd64142682edcf09a051c51e9cd3107541ca7931` (D9). Kit code pin
`281844a04542dc7dda62b56d5c1cce64b1c4f749`. Prebuilt Musashi
`313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd`.

The CMake qualification builds two executables from the actual Lotus
compatibility core. Reference retains its local research hardware headers and
original audio sink. Shared uses a generated include overlay containing the
kit's PAL/NTSC beam and Paula headers, and links `ark_runtime`. The ARK
Original-mode bridge pairs the chip taps with original stereo and returns
exactly representable signed 16-bit samples to the existing ring. It rejects
invalid or overflowing blocks, flushes before drain, and detaches at the
stopped qualification boundary. No app, updater, default Makefile build,
Hybrid CPU configuration or real device route is changed. The host still
owns the actual Lotus scheduler and MMIO. No complete game state or enhanced
audio profile is enabled.

## Reproduce

On Apple Silicon, use clean source checkouts and prebuilt pinned Musashi:

```sh
cmake -S qualification/ark-consumer -B build/ark-consumer \
  -DCMAKE_BUILD_TYPE=Release \
  -DARK_SOURCE=/absolute/path/to/AmigaRecompKit \
  -DMUSASHI=/absolute/path/to/musashi
cmake --build build/ark-consumer --parallel 2
sh qualification/ark-consumer/check.sh build/ark-consumer /private/reference.adf
```

The existing core verifies the exact authorized fixture itself. The script
does not copy it, write guest RAM/raster/PCM dumps, or package any game.
Generated logs are private. The summaries compare sample counts and hashes
of all emitted stereo PCM, sampled raster bytes, CPU/hardware checkpoints,
custom word/CIA byte access sequences, and final RAM SHA-256. Matching hashes
are evidence for these scripted runs, not proof of every pixel, every guest
state, general compatibility, or physical audio/display fidelity.

## Results — 14 December 2026

Apple M1 Pro, macOS 27.3, Apple clang 21.0.0. Both native ARM64 executables
compiled; the two clock-only self-tests passed. Four private runs completed
successfully (reference and shared, PAL and NTSC) at 3128 guest fields.
Within each mode, all four summary lines compared byte-for-byte, and the
shared bridge reported successful drain and detach.

| Mode | Guest cycles | Valid fields | PCM frames | Drops |
| --- | ---: | ---: | ---: | ---: |
| PAL | 443074950 | 2008 | 2998058 | 0 |
| NTSC | 372888880 | 1794 | 2500131 | 0 |

No physical HID, two-player manual play, Apple audio route, HRTF, HDR,
presentation pacing, or new production NEO68K CPU path was qualified here.
The existing linker alignment warning remains. The next step is controlled
integration of the same pinned runtime into the separate Fusion application
and real host/session lifecycle, retaining the validated original path.

## INT-04 continuation

See [Fusion qualification](FUSION-INT04.md) for the updated source pin, shared audio in the actual IE06 frontend, and PAL/NTSC tests. The earlier INT-03 results above are historical; the current CMake pin is INT-04.
