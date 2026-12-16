# CPU Lab 04 — Boundary PC/SR/IRQ and MMIO sequence alignment

## Scope and safety

This research branch adds diagnostic instruction-boundary context to the
existing **opt-in** Lotus CPU Lab, without changing the shipped app, normal
preview, or NEO68K faithful/XTREME engines. `LOTUS_CPU_LAB` enables logging
only in frames 410–425. The normal preview does not compile these calls.

For each custom **word** MMIO event the local trace records the 68000 PC,
SR, sampled IRQ line, guest step counter, preview cycle and register/value.
`IRQ` lines are emitted only when the *sampled level changes* in that window.
This does **not** capture interrupt acknowledgement, intra-instruction
register values, cycle-precise bus phase, DMA arbitration, or true 68000
interrupt acceptance timing. The emulator's scheduling model is unchanged.

`native/cpu_lab_compare.py` parses both the C03 and C04 formats and uses a
sequence alignment of `(frame, register offset, direction, value)` to
identify insertions/deletions/substitutions. A multiset comparison separates
extra events from reordered ones. Aligned preview cycle deltas are reported
as an approximate diagnostic only, never as physical bus timing. Its unit
tests use invented synthetic values, not game data.

## Reproduction

```sh
make check
make cpu-lab-analyze-check
make cpu-lab MUSASHI=/absolute/path/to/built/musashi \
  MOIRA_DIR=/absolute/path/to/Moira/Moira \
  MOIRA_LIB=/absolute/path/to/libmoira.a

# Provide the user's own checksum-validated reference ADF, kept outside Git.
build/cpu_lab_musashi /private/path/reference.adf 426 2> /private/path/musashi.log
build/cpu_lab_moira /private/path/reference.adf 426 2> /private/path/moira.log
python3 native/cpu_lab_compare.py /private/path/musashi.log /private/path/moira.log
```

Moira remains an external dependency, pinned for this investigation to
upstream `990e3d574a12bfed5d8c8a7868ca9afb371a2824`. No implicit fetch
occurs. **Do not commit the ADF, PCM, frame images, full log, memory dump, or
private host paths.**

## Verified results (Mac Apple Silicon, frames 410–425)

| Observation | Musashi | Moira |
| --- | ---: | ---: |
| Completed frames (total) | 426 | 426 |
| Disk reads (total) | 118 | 118 |
| PCM stereo sample frames (total) | 408303 | 408303 |
| Captured custom word-MMIO events | 408 | 404 |
| Captured changes of sampled IRQ level | 33 | 33 |

- 387 MMIO events align in identical semantic order and values.
- The multisets differ by 21 Musashi-only events and 17 Moira-only events
  when considering `(frame, register, direction, value)` including counts.
- The first aligned sequence gap begins at event index **79**, frame **413**:
  Musashi has four extra-in-order MMIO events before the next shared anchor.
  They include DMACON `0xDFF096` and audio channel 1 location (high/low) and length
  registers (`0xDFF0B0`, `0xDFF0B2`, `0xDFF0B4`). This is **not proof**
  that all these events are completely absent from Moira's entire run.
- The last four aligned MMIO records preceding the gap are emitted from
  the same boundary PC in both engines, with the same IRQ levels and semantic
  values. Their preview cycles differ by 26 cycles at those anchors.
- The first recorded IRQ-level transitions match in frame and level across
  both engines, but their times, PCs and some SR flags differ. The full
  sequence has 33 transitions in each run, so transition counts alone do
  **not** establish correct IRQ acceptance timing.
- On the aligned records, the minimum/maximum preview-cycle differences
  were -2140/+2210. These are aggregate instruction-boundary readings, not
  per-bus-cycle timing errors or a corrected CPU speed comparison.
- **No correction to NEO68K is justified yet.** The Moira-to-Musashi adapter
  and host synchronizer use different internal execution/prefetch models.

`make check` passed the 10 existing model tests, including Paula and
raster/bitplane tests; `make cpu-lab-analyze-check` passed three new synthetic
alignment/parser tests. Both CPU Lab binaries compiled and completed their
426-frame reference runs without a fatal error. The raw traces remain local.

## Next validation gates

1. Capture a *minimal synthetic instruction stream* that reproduces the first
   differing branch and DMACON write without using proprietary game code.
2. Compare IRQ acceptance and prefetch/pipeline state on the minimal stream,
   including CPU-side bus-access ordering and exception frames.
3. Cross-check against independent 68000 reference tests or physical traces.
4. Add a failing NEO68000 Faithful regression before making any CPU change;
   then benchmark XTREME separately with exactly equivalent behavior.
