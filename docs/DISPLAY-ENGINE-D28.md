# Monica HD Engine D28 — offscreen compute shader qualification

16 December 2026. **Experimental test-only milestone**, following D27.
Parent commits: AmigaRecompKit `1e9a763833c732c0fa0faa09164478c19c593f6e`;
Lotus2Recomp `6a15677f5fcdab1bad48c0cfdbfd40048f08d9f2`.

## Contract

The standalone Objective-C fixture converts a synthetic RGBA8 surface with the
checked CPU adapter, uploads BGRA8Unorm, then executes a real MSL compute
kernel into a private RGBA8Unorm texture. The kernel inverts RGB and preserves
alpha. A subsequent blit reads back to a shared buffer with 256-byte-aligned
rows. The independent integer reference checks every input, CPU and GPU
channel and all padding canaries. Invalid source length is rejected before
any upload and preserves the destination and backend status.

Uniform 8x8 groups round up at the texture boundary; the kernel checks bounds
before reading/writing. The four sizes are 1x1, 17x11, 320x200 and 2048x2048.
Each has two source capacities and three requested backends, giving 24 valid
shader readbacks and 24 invalid descriptions per binary. The existing
D19–D27 fixtures remain unchanged. No production renderer or converter
changes, no game assets or installed application changes.

## Reproduction

Run `MONICA_D22_SANITIZE=1 sh display-engine/check-compute.sh` (kit) or
`MONICA_D22_SANITIZE=1 sh display-tests/check-compute.sh` (host).
Both run native and forced-scalar CPU variants and, with the option,
ASan/UBSan builds of both. Metal and successful shader compilation are
required. Set `MONICA_D28_TIMING=1` for diagnostic stage times in ms:
CPU malloc, checked conversion, Metal allocations, upload, and command
encoding/submission/wait including compute and readback. Pipeline creation
is recorded separately. Test input preparation, canary initialization,
reference validation and teardown are excluded. Allocation timings do not
measure all committed memory costs. This is not GPU-only timing or an
end-to-end application latency measurement.

## Observed qualification — MacBook Pro Apple Silicon, 16 December 2026

Both compute scripts exited zero in all four variants: 96 correct shader
readbacks and 96 rejected descriptions per repository (192 of each total).
Both D27 offscreen scripts and the existing D19–D26 CPU/portable regression
scripts exited zero with MONICA_D22_SANITIZE=1. The source fixture is
byte-identical in both repositories. Context7 checked Metal's uniform
threadgroup boundary contract; Wolfram checked the rounded grid sizes,
24-case count and mathematical 8-bit inversion reference.

Illustrative single observations from the first optimized native kit run
for 2048x2048, full source stride: requested NEON / vImage / AUTO conversion
0.502 / 0.349 / 0.300 ms; upload 2.090 / 2.255 / 2.259 ms; command wait
2.195 / 2.146 / 2.154 ms. These are one observation per mode on a shared,
active Mac, not controlled benchmark statistics, and establish no backend
ranking or gameplay FPS claim.

## Limits and next step

The inversion kernel is a synthetic qualification, not CRT/MetalFX or a
production render path. CPU sanitizers cannot instrument proprietary GPU
and Accelerate implementations. Physical presentation, audio, live game
and full application checks were not rerun. No stable branch, release,
Sparkle or installed app was changed. Next: measure warmed-up repeat
distributions and resource reuse in isolation; compare direct RGBA upload
against CPU conversion only when the consumer's required pixel format
makes the comparison meaningful. Preserve existing defaults.
