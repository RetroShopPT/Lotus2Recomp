# Display Engine D4 — spatial scaling (experimental)

D4 extends the verified D3 source checkpoint. The original guest raster, CPU,
chipset, audio, refresh and controller behavior are unchanged. No new rendering
mode is selected by default; `Legacy` exactly delegates to the existing Soft
Picture setting. All rendering changes are opt-in.

## Display → Spatial filter

| Stable ID | Mode | Sampling |
| --- | --- | --- |
| 0 | Legacy | Previous Soft Picture nearest/linear path |
| 1 | Nearest | Explicit nearest |
| 2 | Bilinear | Explicit hardware linear |
| 3 | Bicubic | Catmull–Rom, separable 4×4 support |
| 4 | Lanczos 2 | Windowed sinc, separable 4×4 support |
| 5 | Lanczos 3 | Windowed sinc, separable 6×6 support |

Advanced modes are magnification filters. If either viewport axis is smaller
than its source dimension they fall back to bilinear; this is not a proper
low-pass minifier. Their normalized weights preserve constant colors, sample
clamped borders, and clamp overshoot to [0,1] in encoded SDR. Negative lobes
can still cause ringing. Alpha is filtered like the RGB channels (no blending
or premultiplication is introduced). The output resolution and source timing
remain independent. Legacy sampling and the existing CRT spread term are
preserved. The filter is used for both current and previous/warped samples
in Smooth Motion. Higher tap counts increase GPU work; no FPS gain is claimed.
The RTG path shares the same spatial shader but remains independent and has
no guest mode driver or temporal interpolation. No live GPU readback.

The filter is stored in DisplayEngineOptions and in CRT appearance profiles.
Older or unknown filter IDs recover to Legacy; existing profile appearance,
queue, refresh, audio and input settings are not silently replaced. The GUI
control and Restore Display Enhancements preserve the legacy fallback.

## Tests

- `make display-engine-check`: portable Swift reference fixtures and previous
  D1–D3 tests (geometry, color, masks, timing, pacing, profile isolation), plus
  syntax-only parse of the UI/renderer sources.
- `make saga-r4-check`: existing host C/Swift SAGA regressions.
- `make display-rtg-metal-check`: native Metal parity harness for 57 additional
  synthetic filter cases, covering odd sizes, one-pixel sources, magnification,
  minification fallback and alpha; two 8-bit levels of tolerance. Nearest
  ties at exactly 2:1 reduction are not asserted; no game data required.
- On macOS, validate `make preview-hybrid-check` and 1P/2P replay before release.

Portable checks passed on Linux. Metal SDK typecheck, actual shader execution,
Apple Silicon timing and the installed app remain unqualified until native
checks succeed. No new custom NEON kernel, HDR output or texture pool is
introduced in this checkpoint. No ROMs, ADFs, proprietary assets, private
traces or binaries are included. Keep this branch experimental.
