# CPU Lab 03 — Custom register timing comparison

## Scope

The headless Lotus CPU Lab now builds a separate `cpu_lab_preview.o` with
`LOTUS_CPU_LAB`, preserving the normal preview and application. The optional
MMIO instrumentation captures **word** read/write events for custom chip
registers in frames 410 through 425; timestamps are the preview's
instruction-boundary `beam.cpu_cycles`, not true intra-instruction bus cycles.
It is limited to the custom range 0xDFF000–0xDFF1FF. It does not record
byte-only accesses, CIA activity, IRQ entry, physical DMA grant cycles,
or CPU internal prefetch. Output is written to stderr and should remain local.

## Reproduction

Build with `make cpu-lab MUSASHI=/path/to/built/musashi
MOIRA_DIR=/path/to/Moira/Moira MOIRA_LIB=/path/to/libmoira.a` (single shell
command); provide a local privately held, checksum-validated reference ADF
and run `build/cpu_lab_musashi /private/path/reference.adf 426` and
`build/cpu_lab_moira /private/path/reference.adf 426` with stderr redirected
to separate **private** diagnostic logs. The Moira source used for the
experiment is pinned upstream to
`990e3d574a12bfed5d8c8a7868ca9afb371a2824`. Nothing downloads it
implicitly and no proprietary game data or diagnostic trace is committed.

## Observations (Apple Silicon, single local run per engine)

| Item | Musashi | Moira |
| --- | ---: | ---: |
| Frames completed | 426 | 426 |
| Disk reads | 118 | 118 |
| PCM stereo sample frames | 408303 | 408303 |
| Logged MMIO word events, frames 410–425 | 408 | 404 |
| Executed preview iterations | 6525128 | 6485888 |
| Reported guest cycles | 60342054 | 60342048 |

The first **ordered MMIO event tuple** (frame, address, direction,
word value) differs at event index 79 (zero-based), frame 413.
Musashi writes value 0x0002 to DMACON (0xDFF096) at preview cycle
58616282; Moira's next event is a write of 0x0000 to AUD0VOL (0xDFF0A6)
at cycle 58615134. This is a divergence of the ordered traces,
**not evidence** that a register write is absent from either run. The two
engines already differ by 26 preview cycles near the start of frame 413;
therefore these instruction-boundary timestamps cannot isolate a CPU timing
fault or establish that either implementation is more accurate.

The existing CPU Lab 02 found the first different PCM *value* after
396673 identical stereo sample frames and first sampled-video mismatch
around frame 420. The MMIO comparison narrows a candidate interval but
does not establish causality or a safe NEO68000 correction.

## Next validation gates

1. Compare exact ordered MMIO **multisets** and first matching anchors
   around the frame-413 DMACON event, retaining relative cycles.
2. Record CPU PC/SR, IRQ level, CPU instruction and bus transaction timing
   for each engine without changing the existing preview's scheduler.
3. Add a cycle-level faithful bus adapter; compare against an independent
   specification or hardware traces before treating Moira's ordering as truth.
4. Once a minimal isolated repro exists, add a focused NEO68000 regression
   fixture **before** changing the faithful or XTREME production engines.

The application, normal Musashi preview, and stable NEO68000 remain unchanged.
