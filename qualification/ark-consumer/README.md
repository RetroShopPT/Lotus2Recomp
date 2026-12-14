# ARK INT-03 — Lotus II audio consumer qualification

Development-only, source-level consumer of AmigaRecompKit 0.5. Base Lotus commit
`fd64142682edcf09a051c51e9cd3107541ca7931` (D9). Original INT-03 kit code pin (historical)
`281844a04542dc7dda62b56d5c1cce64b1c4f749`; use RC1 pin below for this revision. Prebuilt Musashi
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

## Paula HD 1.0 RC1 — four-voice capture and Apple render qualification

Kit code pin: `2ab502be34e08140c9e0e0a5b7120575a839f44f` (INT-03 plus
Paula HD 0.9 and explicit runtime capture lifecycle). The previous INT-03
consumer remains unchanged on its own branch. This target adds an opt-in
RAW4 capture queue to the shared Original-mode run. Every captured frame
is compared with the corresponding signed 16-bit stereo sample from the
existing audio ring. A capture overflow, mismatch or incomplete drain
fails the qualification; it does not silently alter Original playback.

The first contiguous 8192-frame window beginning at nonzero chip PCM is
also processed privately in memory by the Studio mixer and resampler
(44.1 kHz and 96 kHz) and the Apple manual offline graph with four chip
sources and HRTF HQ. Each voice is independently queued, the artistic
positions are not inferred game-world coordinates, and the original
four Paula channels may contain music and effects. No claim of isolated
instruments, a complete soundtrack remaster, or perceptual improvement.

Results, Apple M1 Pro / macOS 27.3, native arm64 Release, 3128 fields per
run, same pinned Musashi objects:

| Mode | Original stereo frames matched by RAW4 | Capture drops | Original timing/state/PCM hash comparison |
| --- | ---: | ---: | --- |
| PAL | 2,998,058 | 0 | PASS |
| NTSC | 2,500,131 | 0 | PASS |

All four original chip voices had nonzero samples somewhere during
each run. Both in-memory windows yielded 7526 stereo frames at 44.1 kHz,
16384 at 96 kHz, and 8192 stereo frames via Apple HRTF HQ with no
underruns, nonfinite output or sample clipping in the measured window.
The output energy was nonzero. No asset, game PCM, fixture, guest memory
or raster payload is written or distributed. Only source and aggregate
qualification results are retained. The CMake target and README
instructions above now use the RC1 kit code pin.

The production Fusion application, physical headphone/surround devices,
route switching, two-player manual play, native FLAC packaging and
complete soundtrack mastering remain separate integration tasks. No
release, appcast or default game configuration is modified.
