# Monica HD Engine D20 — safe, optional CPU conversion dispatcher

16 December 2026. **Experimental CPU-only research, not live renderer or installed app code.**

Parent branches: AmigaRecompKit `integration/monica-hd-d19` at
`574dd9d6c42354f25387b46f9e28e7465a786e09` and Lotus2Recomp
`experimental/progressive-040-monica-d19` at
`aef98f7786d0f7fdd7e6a133a7744bd1ef9e1b46`.

## Why

D19 tested byte-identical single-buffer RGBA8 to BGRA8 conversion using
scalar, NEON and Apple vImage. D20 adds a rectangular, padded-row dispatcher
for future CPU-host-owned assets or offline exports. It does *not* insert a
conversion into the existing Metal draw path (where it would be unnecessary),
change guest timing, enable temporal MetalFX, or alter audio and input.

## API

`monica_rgba_to_bgra_rect(dst, src, width, height, dst_stride, src_stride,
requested, actual)` is a separate, optional source module. Backends:

- `MONICA_CONVERT_NEON`: D19 vector converter; automatically scalar on
  non-NEON hosts and the residual pixels. It supports exact in-place buffers.
- `MONICA_CONVERT_VIMAGE`: Apple's `vImagePermuteChannels_ARGB8888`
  with channel order `[2,1,0,3]` when available. It falls back to
  the compiled D19 path if unavailable or rejected by vImage.
- `MONICA_CONVERT_AUTO`: deterministic conservative policy. For distinct
  source/destination and at least 4,194,304 pixels, attempt vImage on macOS;
  otherwise use D19's compiled NEON/scalar converter. Exact in-place always
  stays with the vector/scalar backend.

No background profiling or dynamic device-speed claims. `actual` reports the
backend that actually ran. API validates width*4, row strides, rectangular
address-size arithmetic, invalid mode and null data. Zero area succeeds,
including null buffers. It does not know the *allocated length* of the caller
buffers; the caller must supply enough storage for its declared strides.
Partial overlap, except exact in-place with matching strides, is unsupported.

Builds that use the optional helper must link Apple's Accelerate framework
on macOS, but the normal host application does not link this new helper yet.
The header and C file are byte-identical in the kit and Lotus2Recomp.

## Testing

- 2,912 geometry/offset/padding fixtures per run; each test exercises three
  requested modes and a separate in-place conversion (11,648 conversions).
- Results compared byte-for-byte against the D19 scalar reference; padding
  and a tail canary remain untouched. Both normal ARM64 NEON and
  `DISPLAY_FORCE_SCALAR` variants pass in both repositories.
- Explicit invalid dimensions/strides/overflow/null inputs and zero area
  are covered. 4K row-packed and 1080p padded scenarios are covered.
- Native M1 Pro single-run benchmark for 3840 × 2160: explicitly requested
  NEON about **1.092 ms**; explicitly requested vImage about **0.603 ms**;
  Auto/vImage about **0.539 ms**. No user-facing FPS or latency claim.
  The actual benefit varies with workload, CPU caches and load. A fixed
  threshold is a conservative research hypothesis, not a proven universal
  optimum.

To reproduce, run `sh display-engine/check.sh` in AmigaRecompKit or
`sh display-tests/check-display.sh` in Lotus2Recomp; on macOS both scripts
link the isolated test against Accelerate. The full D7–D11 kit and host
`make preview-check` regressions must also pass before merging elsewhere.

Keep D16–D19 branches intact, preserve the existing updater and installed
app, and do not bundle game data, ADF/ROMs, personal logs or credentials.

## Validation checkpoint — 16 December 2026

- Normal ARM64 NEON and forced scalar variants passed 2,912 geometry fixtures
  each (three backend selections and in-place checks per fixture), in both
  AmigaRecompKit and Lotus2Recomp.
- Full native AmigaRecompKit D7–D11 GPU/Metal, portability, mask and NEON
  regressions passed with exit status 0.
- Lotus2Recomp `display-engine-check` and full native linked `preview-check`
  passed with exit status 0, including controller, interface, update, and
  offline PCM tests. The new optional helper is not linked into that app.
- No interactive game/AVAudioEngine stress or physical HDR-panel test was
  performed. The D17 interactive audio exception remains unqualified.
- No migration, automatic update-feed change, installation or main-branch
  integration was performed. D19 remains an independently recoverable branch.
