# CPU Lab 05 — Synthetic 68000 MMIO/IRQ differential and precise Moira timing

## Scope

This version adds a small, **original** standalone 68000 synthetic fixture,
without any Lotus code, proprietary game image, ROM, Amiga binary or memory
dump. It exercises MOVE.W immediate/register writes to a synthetic DMACON
address (`0xDFF096`), a short branch loop, status register flags, and a
level-3 autovector handler with `ADDQ.W` and `RTE`. The memory model is
intentionally simplified to 64 KiB with intercepted DMACON writes; it is **not**
an Amiga bus simulation or a physical timing reference.

The fixture links separately to the existing locally built Musashi and the
Moira adapter. It normalizes the startup PC/SR after reset because Musashi's
first `execute(1)` call can consume reset setup, whereas Moira reset already
refills prefetch. The test scripts use **only generated synthetic instructions**.
No external game file is needed to reproduce this CPU-level differential.

## Important Moira configuration finding

The pinned Moira revision `990e3d574a12bfed5d8c8a7868ca9afb371a2824`
has `MOIRA_PRECISE_TIMING=false` by default (see upstream
`Moira/MoiraConfig.h`). In that build, an interrupt can change PC/SR/SP but
`execute()` return **zero elapsed cycles** for the entry itself. The Lotus
preview advances its host beam only for a strictly positive `execute(1)`
result. Therefore this Moira configuration is unsuitable as a faithful
headless timing comparator for the existing Lotus preview. This is a
**configuration/integration caveat**, not proof of a defect in the Moira core.

A separate external static library built with
`-DMOIRA_PRECISE_TIMING=true` was tested; the same macro is used to compile
its `native/moira_lotus.cpp` adapter. Both libraries coexist. The original
normal preview and fast-mode Moira target remain untouched.

Build the external precise library once (substitute local absolute paths):

```sh
cmake -S /path/to/Moira/Moira -B /private/build/moira-precise \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_STANDARD=20 \
  '-DCMAKE_CXX_FLAGS=-DMOIRA_PRECISE_TIMING=true'
cmake --build /private/build/moira-precise -j 6
```

Build and run synthetic tests:

```sh
make cpu-lab-synthetic-check \
  MUSASHI=/path/to/built/musashi \
  MOIRA_DIR=/path/to/Moira/Moira \
  MOIRA_PRECISE_LIB=/private/build/moira-precise/libmoira.a
```

Optionally build the **headless-only** real-Lotus precise reference executable:

```sh
make build/cpu_lab_moira_precise \
  MUSASHI=/path/to/built/musashi \
  MOIRA_DIR=/path/to/Moira/Moira \
  MOIRA_PRECISE_LIB=/private/build/moira-precise/libmoira.a
# A user-owned checksum-validated ADF stays OUTSIDE GitHub.
build/cpu_lab_moira_precise /private/path/reference.adf 426
```

## Confirmed synthetic results (80 calls per engine/scenario)

| Test | Result |
| --- | --- |
| No IRQ | Musashi and precise Moira: 80/80 identical PC/SR/D0/D1/SP, elapsed cycle count and MMIO writes after reset normalization |
| No IRQ final | 21 MMIO writes, matching FNV digest; D0 = 0x14, D1 = 0 |
| IRQ3 final | Both: 20 MMIO writes, same digest; D0 = 0x13, D1 = 1; RTE restored SP |
| IRQ3 entry grouping | Musashi: one `execute(1)` call with 48 cycles, including handler ADDQ; precise Moira: entry takes 44 cycles and next handler instruction 4 cycles |
| IRQ3 saved PC | Musashi: 0x1016; precise Moira: 0x1018 |

The host asserts IPL3 at **synthetic API iteration 8**. Musashi accepts at
that call, while precise Moira executes a NOP and then takes the IRQ at the
next call. The same 48 cycles across different grouping does not prove that
either engine's interrupt sampling reproduces physical 68000 timing. This is
an integration-visible difference in **when the interrupt is accepted**, not
an established NEO68K defect or a reason to alter instruction semantics.

## Headless Lotus A/B outcome (original game image kept private)

| Observed result, first 426 frames | Musashi | Moira fast | Moira precise |
| --- | ---: | ---: | ---: |
| Guest cycles | 60,342,054 | 60,342,048 | 60,342,054 |
| Disk reads | 118 | 118 | 118 |
| PCM stereo sample frames | 408,303 | 408,303 | 408,303 |
| Captured custom word-MMIO events, frames 410–425 | 408 | 404 | 404 |

The first MMIO semantic ordering divergence remains at event index 79,
frame 413, even with precise Moira. The precise build did not resolve the
observed image divergence. On the first 500 frames, the first unequal
stereo PCM **value** remains at zero-based sample index 396673; totals were
479,229 samples and 118 disk reads for both engines.

A longer precise-only run completed 3,122 frames with 120 disk reads and
2,992,307 PCM stereo frames; reported guest cycles: 442,225,070. The
experiment uses an instruction-boundary host chipset synchronizer, so the
peripheral interaction is still not cycle-accurate even though Moira can
emit precise memory-access timing callbacks. In particular, this adapter
has not converted Moira's per-cycle `sync()` callbacks to chipset updates.

## Checks and boundaries

- `make check`: 10 existing hardware/model tests passed.
- `make cpu-lab-analyze-check`: three synthetic parser/alignment tests passed.
- `make cpu-lab-synthetic-check`: both scenario checks passed.
- The precise Moira static library and separate executable built and ran
  on Apple Silicon without replacing the installed Lotus app.
- Raw private game-derived traces, PCM, images and ADFs remain local.
- The previous ~8.8x Moira-fast timing observation was **not a like-for-like
  precise-timing comparison** and must not be used to claim an NEO68000
  speedup or validated cycle-accurate performance.

## Next validation gates

1. Normalize IRQ **assertion time in absolute guest cycles**, not host
   `execute(1)` iteration. Compare saved PC and exception frame timing again.
2. Add 68000 exception/IRQ and bus-prefetch test vectors independent of Lotus.
3. Implement an experimental cycle-synchronized chipset callback for precise
   Moira in a separate branch, without touching the stable app.
4. Only transfer a proven regression/fix into NEO68000 Faithful; optimize
   XTREME ARM64 later using the same passing test vectors.
