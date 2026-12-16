# CPU Lab 07 — Moira MUSASHI compatibility mode versus IRQ acceptance

## Research purpose

CPU Lab C06 demonstrated that asserting 68000 level-3 IRQ at identical
**host instruction-boundary guest-cycle thresholds** yields equal final
synthetic registers and dummy MMIO write sequences under Musashi and precise
Moira, but different exception-frame saved PCs. Before modifying the emulator
or the host scheduler, C07 tests an upstream Moira compile-time option:
`MOIRA_COMPATIBILITY=MUSASHI`. This option is described in the pinned Moira
`Moira/MoiraTypes.h` as adopting certain Musashi timing decisions. It is
**not** an IRQ-delivery compatibility layer or hardware correctness oracle.

This research branch adds no vendored source or game content, modifies no
production CPU and never replaces an installed Lotus app or its existing
CPU libraries. It operates in distinct local static builds.

## Build precise Moira with an additional compatibility variant

The existing C05/C06 precise Moira library is compiled with
`MOIRA_PRECISE_TIMING=true`, the upstream default `MOIRA_COMPATIBILITY=DEFAULT`,
and Moira revision `990e3d574a12bfed5d8c8a7868ca9afb371a2824`.
Build a **second** isolated library using the same pinned upstream source:

```sh
cmake -S /path/to/Moira/Moira -B /private/build/moira-precise-musashi \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_STANDARD=20 \
  '-DCMAKE_CXX_FLAGS=-DMOIRA_PRECISE_TIMING=true -DMOIRA_COMPATIBILITY=MUSASHI'
cmake --build /private/build/moira-precise-musashi -j 6
```

The adapter must use **the same C++ compile-time flags** as its library;
otherwise the public header/compiler ABI configuration may not match.
To build and test both precise variants, with a pre-built local Musashi:

```sh
make check
make cpu-lab-analyze-check
make cpu-lab-compat-check \
  MUSASHI=/path/to/built/musashi \
  MOIRA_DIR=/path/to/Moira/Moira \
  MOIRA_PRECISE_LIB=/private/build/moira-precise/libmoira.a \
  MOIRA_PRECISE_MUSASHI_LIB=/private/build/moira-precise-musashi/libmoira.a
```

`cpu-lab-compat-check` includes both existing C05 synthetic tests and the
C06 23-threshold IRQ cycle sweep, then compares the full line-by-line output
of **25 separate synthetic scenarios** (plain + IRQ + 23 IPL3 guest-cycle
thresholds), from Moira DEFAULT-precise versus Moira MUSASHI-precise. The
script also checks the final synthetic CPU/MMIO hash against Musashi and
requires the previously demonstrated saved-PC discrepancy to be present in
all 23 cycle-scheduled IRQ cases. No original-game file is needed to run it.

## Verified synthetic results

| Check | Result |
| --- | --- |
| 25 full Moira precise DEFAULT vs MUSASHI compatibility traces | **25/25 byte-identical** |
| Scheduled guest-cycle IRQ assertion PC/time, all three engines | 23/23 same |
| Final synthetic register/MMIO-write digest, all three engines | 25/25 same |
| Saved exception PC discrepancy against real Musashi | Remains in 23/23 IRQ thresholds |
| Prior C05/C06 tests | Passed |

This proves only that `MOIRA_COMPATIBILITY=MUSASHI` does not change the
observable behavior of **this small synthetic fixture**. It does not show
that the option has no effect on other instructions or 68000 timing cases.
The saved-PC result is still an API/host-level observation rather than a
physical interrupt sampling measurement.

## Headless Lotus-only follow-up (private ADF retained locally)

| Observation, first 426 frames | Musashi | Moira precise DEFAULT | Moira precise MUSASHI |
| --- | ---: | ---: | ---: |
| Total guest cycles | 60,342,054 | 60,342,054 | 60,342,056 |
| Disk reads | 118 | 118 | 118 |
| PCM stereo sample frames | 408,303 | 408,303 | 408,303 |
| Logged custom word-MMIO events, frames 410–425 | 408 | 404 | 404 |
| Same aligned custom MMIO event sequence versus Musashi | Reference | 387 | 387 |
| First semantic MMIO sequence divergence versus Musashi | — | Frame 413, event 79 | Frame 413, event 79 |

The compile-time MUSASHI variant changes certain long-run guest-cycle and
audio-hash details versus DEFAULT, but **does not restore the MMIO order**
that differs in the Lotus CPU Lab. We do not infer which emulator is right.
The tested Lotus preview still synchronizes external Copper/Paula hardware
at instruction boundaries rather than Moira's per-access cycle callbacks.
The private ADF, PCM and full traces are **not in GitHub or Drive**.

## Validation and decisions

- 10 baseline Lotus hardware/model regressions (`make check`) passed.
- Three parser/alignment tests (`make cpu-lab-analyze-check`) passed.
- Both C05 synthetic cases and 23 C06 guest-cycle IRQ threshold cases passed.
- All 25 new compatibility-check cases passed with identical Moira traces.
- Separate headless 426-frame Lotus compatibility executable built and ran.
- **Decision:** retain default and MUSASHI-compatible precise Moira as research
  alternatives. Do not select either as the production NEO68000 oracle solely
  from these tests. No faithful/XTREME CPU modification is justified.

## Next validation gates

1. Compare IRQ acceptance and prefetch against independent 68000 test vectors
   or physical reference traces, not just against another software engine.
2. Add cycle-level IPL transitions and bus access callbacks to a separate
   headless test host; the existing `execute(1)` API boundary is insufficient.
3. Reproduce the Lotus frame-413 divergence using *newly written synthetic*
   instructions without embedding or publishing extracted game opcodes.
4. Add a NEO68000 Faithful regression first if a genuine accuracy defect is
   independently established, then benchmark equivalent XTREME ARM64 behavior.
