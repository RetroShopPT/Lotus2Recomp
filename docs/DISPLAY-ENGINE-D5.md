# Display Engine D5 — safe texture reuse and exact comparison (experimental)

D5 is a source checkpoint on the verified D4 branches, not a released game.
It does not modify the guest raster, CPU, chipset, audio, input, timing,
refresh settings or existing CRT and spatial filter defaults. No game assets.

## Optional performance controls

- **Metal texture pool** (off by default): OCS tracks at most 12 RGBA source
  textures / 3 MiB logical pixel bytes. The current frame, previous frame,
  enhanced-motion history and GPU completion each retain a lease; a texture
  cannot be recycled until the last token is released. Allocation descriptors
  are created only on misses. Pool exhaustion uses ordinary unpooled allocation,
  not a GPU wait or dropped guest frame. Disabling purges idle resources and
  retires active resources from the old generation on release. The budget is
  for pooled resources only, not a hard cap on Metal/driver or fallback memory.
- **NEON exact compare** (off by default): used only with Exact texture reuse
  and a compiled ARM64 NEON path. The C kernel compares four 16-byte vectors per
  block, then handles remaining vectors and scalar tails. No probabilistic hash,
  no overread and no mutation. If unavailable, existing Foundation Data equality
  remains in effect. The C scalar reference is provided for standalone tests.
  No assertion that this is faster than Apple's tuned comparison routines.
- Identical texture pairs can skip the extra spatial sample in Smooth Motion
  only when Exact texture reuse is enabled. Presentation diagnostics continue
  to use the original phase. No change to motion-search logic or guest time.
- Performance options persist independently; CRT appearance profiles do not
  overwrite them. Telemetry distinguishes pooled allocations/hits, active/idle,
  logical bytes and bypasses from the existing upload counters. New fields
  default off for previous or malformed preferences.

## RTG opt-in API

`RTGPresenter.encodeUploaded(command,data:layout:target:profile:pooled:)`
combines a validated CPU RGBA upload and render on a caller-owned uncommitted
command buffer. `pooled` defaults to false. It never hands the recyclable
source texture to external callers; the completion token retains it until
Metal finishes, including error completion. The caller must commit or discard
its buffer, and not reuse a failed partially encoded command. Existing raw
`upload` / `encode`, including SAGA GPU sources, remain unchanged. The RTG
pool tracks at most six resources / 96 MiB logical source bytes, evicts idle
entries across sizes and exposes `purgeIdleTextures`. Padding is used for
upload stride but not included in the tight texture cost. No RTG guest driver.

## Qualification

- `make display-engine-check` (Lotus) / `sh display-engine/check.sh` (kit):
  existing portable suites plus 24,000 deterministic/concurrent pool operations,
  257 Swift equality fixtures, preference/profile isolation, and 49,248 C
  equality fixtures (alignment, lengths, tails, mismatch locations).
- `DISPLAY_COMPARE_BENCH=1 make display-engine-check` or
  `DISPLAY_COMPARE_BENCH=1 sh display-engine/check.sh`: optional microbenchmark
  for the compiled C kernel vs libc memcmp (equal, first/last mismatch, four
  buffer sizes, two warmups and eleven batches, median/p90 per comparison).
  On Linux x86_64 the C kernel is scalar; timings are diagnostic only. This
  does not measure Swift Data or GPU presentation and never selects a backend.
- Cross-compile ARM64 Mach-O/ELF and scalar fallback; inspect NEON XOR/OR and
  vector reduction in assembly. Linux ASan/UBSan tests check scalar memory safety.
- `make display-rtg-metal-check` / `DISPLAY_METAL=1 sh display-engine/check.sh`:
  native D3/D4 parity and new RTG overlapping commands, different contents,
  padding, recycling and purge. `make preview-hybrid-check` also includes 24
  changing OCS frames, pool reuse, and AppKit option bindings. No ROM required
  for synthetic tests. Private 1P/2P replay and real pacing remain required.

Portable checks and cross-build passed; Mac offline during D5. Apple Metal
SDK typecheck, execution, GPU memory savings, native NEON speed/parity and
real frame rates remain pending. D5 does not introduce HDR or modify the D4
advanced filter kernels. Keep the experimental branch separate from main.
