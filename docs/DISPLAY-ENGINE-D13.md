# Display Engine D13 — visible-window diagnostics

D13 extends the Fusion D12 comparison on the Progressive 0.29 source
(`22fa8b550ba9adf2bb2fdc32607d36df792a36f8`). It measures a private
windowed run of the existing Metal host. It leaves normal gameplay,
quality policy, guest clock, application version and updater unchanged.
Direct EDR remains opt-in.

## Reproduce

Use the 0.29 Apple Silicon build environment with Sparkle 2.10.1,
prebuilt Musashi at `313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd`,
Paula HD RC6 at `ff52214cf538e20d31f537605d8788b360c00b58` and
Classic RC1 at `c245f4f9f086287ee4381f3ec95a2f7396f21507`.
Use a fresh build directory to avoid mixing CPU configurations.

```sh
python3 display-tests/test_display_evidence.py
make display-d13-check
make preview-check ARK_SOURCE="$PAULA_RC6" NEO68K_RC1_SOURCE="$CLASSIC_RC1" \
    MUSASHI="$MUSASHI" SPARKLE_DIR="$SPARKLE_DIR"
python3 display-tests/check-d12-realtime.py --evidence --cpu rc1 --fps 120 \
    --executable build/InteractivePreviewARK --reference "$PRIVATE_REFERENCE" \
    --sparkle-dir "$SPARKLE_DIR"
```

The Python unit tests use synthetic transcripts. The Swift tests run on
macOS without a game image. The last command requires the owner's local
reference and a working desktop with audio and Metal. It opens three
muted, nonactivating panels in sequence. Leave each panel visible and
the display configuration unchanged. The test never requests focus.
Choose `--fps 60` for the lower presentation target or `--cpu musashi`
for the compatibility control. Use `--reverse` to run direct EDR first
and SDR last. Each test records the one-minute host load average and
logical CPU count for context. Load does not change any threshold.
The separate Hybrid build requires its
own dependencies and supports `--cpu hybrid`. Omitting `--evidence` and
the optional CPU and FPS arguments preserves the D12 comparison command
for executables that accept it.

## Reading the evidence

- The standalone ARK executable accepts the explicit D13 matrix only
  with one local input, one CPU, one target and the fixed enhanced
  timing, nearest, reuse, telemetry and no-motion flags. Mixed tests,
  duplicate flags, extra paths and unrelated options are rejected.
- The script sets the same no-bloom and fixed-quality configuration in
  each process. It verifies the effective SDR, reference EDR and direct
  EDR path and counts actual completions. A fallback is reported as a
  mismatch. Results keep the executable exit code for each path.
- `D13_WINDOW` starts after the scripted pause at field 800 and ends
  at 1120. AppKit occlusion changes plus samples on draw and guest field
  callbacks detect hidden intervals, even when draws stop. Focused
  submissions are counted separately. AppKit visibility may be partial.
  A visible, unfocused panel is a valid visibility observation.
- A hidden interval, screen or drawable-size change, or a pacing
  generation reset invalidates comparison. D11 keeps callback ownership.
  Late callbacks from a previous generation cannot inflate coverage.
  A zero timestamp, a missing callback and an invalid time have separate
  counters. None establishes a dropped frame.
- D11 requires at least 150 submissions, 149 intervals and 95% valid
  timestamps. The runner checks the raw counters, positive finite
  percentiles, final visibility, effective dimensions across processes
  and explicit CPU. The p50 and p95 use the latest 240 valid intervals.
- `D13_GATES` preserves the existing runtime checks, including at least
  three recent samples and a guest rate strictly within 3 fields/s of
  7,093,790 / 141,648 Hz. Draw throughput must exceed 5 and stay within
  target + 5. The comparison also requires a zero workload exit, the
  correct output path and clean audio/render diagnostics. The matrix
  fails if any row fails. Failed attempts are retained.
- D10 draw, worker and handoff p90 timings use up to 120 recent samples
  even with the governor disabled. Draw time includes host work and
  drawable acquisition. Worker time includes guest execution and
  associated copies. Handoff is the wait for the main thread.
  These values are independent samples and their percentiles do not add.

The requested presentation rate, completed draws, guest fields and
Metal timestamps measure different things. No result here establishes
physical scanout frequency, panel luminance, input latency or a speedup.

## M1 Pro observation on 15 December 2026

Progressive 0.29, Classic RC1, Paula HD RC6 with ARK Original, request
120 then 60, SDR first. The first attempt on the standalone ARK build
returned exit 2 before measurement because the old command list did
not include this test. The fixed matrix was then added and tested.
Both complete comparisons returned 1. All completed rows used a 2138 × 990
drawable and reached field 1120. The comparison window starts at 800.

| Mode | Requested Hz | Window | Valid / submitted | Guest fields/s | Draws/s | p95 ms | Exit | Result |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: | --- |
| SDR | 120 | Visible | 753/758 | 50.28 | 118.37 | 8.333 | 0 | Passed |
| EDR reference | 120 | Visible | 647/652 | 28.04 | 54.58 | 100.000 | 8 | Cadence |
| EDR direct | 120 | Hidden | 0/690 | 16.49 | 34.65 | — | 8 | Cadence, visibility and coverage |
| SDR | 60 | Hidden | 0/343 | 4.86 | 4.83 | — | 8 | Cadence, visibility and coverage |
| EDR reference | 60 | Unknown | — | — | — | — | 124 | 90 s timeout |
| EDR direct | 60 | Unknown | — | — | — | — | 124 | 90 s timeout |

In the four completed runs, RC1 retired 17,174,306 instructions and
produced 1,073,473 PCM frames with 629,291 nonzero. Render errors, core
PCM drops and queue rejections were zero. There was no terminal audio
report for either timeout. The final analyzer was replayed on all three
transcripts, including the initial refusal. A timeout without an output
record now reports missing evidence and timeout. It cannot establish a
resolution change or output fallback. The original logs predate this
classification fix and the optional reverse order.

With visibility stable and focus reported on every measured submission,
SDR and reference EDR both returned over 99% valid timestamps. In the
two fully hidden windows the callbacks contained 688 and 342 zero
timestamps, with two and one unobserved, respectively. Loss of timestamps
also reproduced with SDR. Direct EDR still needs a visible sample.
Reference EDR missed guest cadence even with valid timestamps.

The machine was busy with other work. Its one-minute load average was
114.96 at the start of the 120 run and 137.19 at the start of the 60 run.
Across the three 120 rows, worker p90 was 3.83, 9.44 and 35.04 ms.
Main-thread handoff p90 was 0.05, 4.08 and 12.65 ms. The two hidden
runs and the variable host load prevent a fair ranking of output modes
or targets. Keep the existing defaults. Repeat with low host load and a
visible desktop, using both the default order and `--reverse`. Check
physical refresh and EDR separately.

## Regression checks

The Swift D13 tests and the Python transcript tests passed, including
the exact 95% boundary, an occlusion between draws, a stale generation,
an output fallback, a mixed command, a timeout and reversed order.
The native preview suite passed on the M1 Pro with existing SDK
warnings. The Metal comparison covered 29,491,200 channels across
six filters and four CRT modes with maximum linear error 0.0078125.
The separate display, D10, D11 and pause overlay checks passed.
The private reference hash was identical before and after the runs.
