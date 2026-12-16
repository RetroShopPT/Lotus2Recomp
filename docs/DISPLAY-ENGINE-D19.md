# Monica HD Engine D19 — ARM64 NEON and Accelerate CPU research

16 December 2026. **Experimental CPU-side conversion and qualification only.**

Parent branches: AmigaRecompKit `integration/monica-hd-d18` at
`06e8272ef439381e31b27b33393fa09b7f2ed422` and Lotus2Recomp
`experimental/progressive-040-monica-d18` at
`ede1520902a290367c924c6dc0d4d997e88db184`.

## Why

The existing host already uses ARM64 NEON to compare identical frame data
(`display_equal_bytes`) when source-texture reuse and NEON comparison are
explicitly enabled. Converting 8-bit RGBA to BGRA is a separate task useful
for future CPU readback, export formats and software-backed image adapters.
No format conversion is needed in the current OCS/Metal path; adding it there
without need would cost CPU and memory bandwidth. **This D19 milestone does
not change the game presentation, guest CPU/NeoChipset or audio path.**

## API

`display_rgba_to_bgra_bytes(dst,src,pixels)` uses an ARM64 NEON 16-pixel
interleaved load/store on Apple Silicon and a scalar tail. On other builds it
uses `display_rgba_to_bgra_scalar`. Both preserve all four channels and support
unaligned input/output, and exact in-place conversion; partial source/output
overlap is unsupported. Zero pixels succeed even for null buffers; nonzero
null buffers and impossible pixel counts fail without touching memory.

The conversion has no allocations, shaders, synchronization or new runtime
configuration fields. It is not a proposed replacement for MetalFX or Metal.

The independent `rgba_convert_test.c` validates 8,192 unaligned cases,
canaries and identity in-place. Mac-only tests also compare every pixel against
`vImagePermuteChannels_ARGB8888` with byte permutation `[2,1,0,3]` from
Apple Accelerate. Portable build scripts run the scalar/NEON tests on every
platform; Accelerate remains a test-only dependency on macOS.

## Observed single-run timings — MacBook Pro M1 Pro

| Pixels | NEON (ms) | Accelerate vImage (ms) |
|---|---:|---:|
| 320 × 200 | 0.0057 | 0.0055 |
| 640 × 480 | 0.0268 | 0.0263 |
| 1920 × 1080 | 0.1880 | 0.1853 |
| 3840 × 2160 | 0.9726 | 0.5356 |

A native optimized scalar implementation is also benchmarked, and can be as
fast as explicit NEON for some sizes. All times exclude source generation,
full game rendering, Metal uploads and scanout. CPU scheduling, compilation,
thermal state and memory-cache effects alter results. These are exploratory
measurements, not claims of a universal speedup or a validated production
backend. For large host-owned CPU images, vImage is a promising reference;
measure an actual workload before switching implementations.

## Run

From the kit root:

```sh
sh display-engine/check.sh
DISPLAY_METAL=1 DISPLAY_D7=1 DISPLAY_D8=1 DISPLAY_D9=1 DISPLAY_D10=1 DISPLAY_D11=1 sh display-engine/check.sh
```

From Lotus2Recomp:

```sh
sh display-tests/check-display.sh
make display-engine-check preview-check
```

Keep D16, D17 and D18 branches and stable app untouched. No private ADFs,
ROMs, data derived from games, signing material or personal logs are committed.
The host D19 branch is a research integration, not an installed application
or Sparkle update. The earlier unresolved normal interactive audio exception
still needs separate qualification.
