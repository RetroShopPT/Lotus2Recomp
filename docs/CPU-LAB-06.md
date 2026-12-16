# CPU Lab 06 — Guest-cycle-scheduled IRQ3 sweep (synthetic 68000)

## Objective and provenance

Continue the opt-in CPU Lab 05 differential between a locally built Musashi
and a separately built **precise-timing** Moira (`MOIRA_PRECISE_TIMING=true`,
upstream commit `990e3d574a12bfed5d8c8a7868ca9afb371a2824`). The entire C06
fixture is original, generated 68000 code and does not require game content.
No version of the installed Lotus app or production NEO68000 is modified.

CPU Lab 05 raised IPL3 at a selected `execute(1)` **call index**, which was
not a reliable cross-engine notion of guest time. C06 adds a mode named
`irqcycle:<threshold>` that accumulates cycles returned by `m68k_execute(1)`
after the normalized initial PC/SR. When the elapsed cycles first reach or
exceed the selected threshold, the fixture asserts IPL3 on both emulators.
It logs the *actual* elapsed host cycles and CPU PC at the assertion, the
post-exception guest-cycle counter and saved PC, and then deasserts IPL3
once the stack frame has appeared. In this experiment, the sample program
uses a synthetic IRQ3 autovector with one increment and an RTE handler;
the intercepted 0xDFF096 address records original dummy DMACON writes.

Crucially, the threshold is rounded up to the **next available instruction
boundary**. It does NOT introduce a true asynchronous IRQ pin transition
within an instruction. Host cycles reflect the API's reported work and are
not a transistor-level or physical bus timing measurement.

## Reproduction

Use the existing external **precise** Moira build described in
[CPU Lab 05](CPU-LAB-05.md), and run:

```sh
make check
make cpu-lab-analyze-check
make cpu-lab-cycle-check \
  MUSASHI=/path/to/built/musashi \
  MOIRA_DIR=/path/to/Moira/Moira \
  MOIRA_PRECISE_LIB=/path/to/precise/libmoira.a
```

The new check first runs the C05 synthetic plain/IRQ regressions and then
runs **23 absolute guest-cycle thresholds**: 0 through 320 in steps of 16,
plus cycles 100 and 112. Each threshold is independently exercised under
Musashi and precise Moira. No ADF, ROM, external firmware, memory dump, PCM,
local filesystem path, or private Lotus trace is committed to this branch.

## Observed results — Apple Silicon, 16 December 2026

| Condition | Result |
| --- | --- |
| IPL3 requested at same *actual* host cycle and same PC | 23/23 thresholds |
| Final D0/D1 and synthetic MMIO write count/digest equal | 23/23 thresholds |
| 68000 exception frame saved PC differs across emulators | 23/23 thresholds |
| Reported IRQ entry at same cumulative host cycle | 17/23 thresholds |
| Maximum observed difference in reported IRQ entry | 16 CPU cycles |

For threshold 100, both assert at accumulated cycle 112 with PC `0x1016`.
Musashi reports IRQ entry in the next API call at cycle 160, saving
`0x1016`; Moira reports entry at the following call, also reaching cycle
160, but saves `0x1018`. Both finish the synthetic run with D0=`0x13`,
D1=`1` and 20 identical dummy MMIO writes (same FNV digest).

These are **integration-visible differences** in interrupt acceptance and
instruction-boundary grouping. The findings cannot prove which motor is
more physically faithful or that the Lotus frame-413 DMACON/Paula ordering
is caused by these differences. The CPU Lab 05 observation about fast Moira
returning zero cycles during exception processing remains relevant; the
current test uses precise Moira only.

## Checks and boundaries

- 23/23 synthetic guest-cycle IRQ sweep scenarios passed with the expected
  constraints (same request point, same final observable state, differing
  saved PC). The test intentionally *detects* a difference instead of
  declaring either CPU correct.
- C05 plain (80 matched instruction steps) and original IRQ regression
  passed against precise Moira.
- 10 existing Lotus hardware/model regressions and three synthetic trace
  parser/alignment tests were also exercised for this milestone.
- `research/cpu-lab-06` is an isolated branch; no production CPU, game
  assets, Sparkle release or installed application was altered.

## Next validation gates

1. Define a hardware-backed or independent 68000 oracle for IPL sampling,
   prefetch and exception PC; do not infer correctness by majority vote.
2. Add generated short instruction-stream variants with IRQ asserted at
   each eligible microcycle through a proper cycle-synchronized bus host.
3. Cross-reference the NEO68000 T3 interrupt scheduler with proven external
   vectors, then add a failing regression before changing Faithful.
4. Only after matching **observable** semantics, profile XTREME ARM64 on
   equivalent real workloads; never quote fast-mode Moira timings as a
   physically accurate performance baseline.
