# NC-29 compatibility experiment for the first PAL stage

29 December 2026. Based on Lotus AS-04
`c95f1394debd5d5e5c1d6afe76cc24442bab23c6`.
This opt-in experiment preserves the paired Copper fetch at the host's
existing deadlines and immediate area Blitter completion. It selects
the corresponding NC-28 headers for the control. For NC-29 it uses the
field and beam calculations, masked WAIT test including BFD, terminal
WAIT shortcut and Boolean word kernel from the pinned chipset. A
pending WAIT still reads both instruction words on every tick. Changes
to lists in RAM remain observable. MOVE and SKIP still use copper_issue.

The six original OCS headers plus the beam header are checked against
the existing host overlay byte for byte before the NC-specific copy is
created. Only the single Blitter word call in that private copy changes.
The full slotted DMA and sprite engines need a different host calendar
with CPU stalls, live register writes and raster ownership. They are
outside this comparison. The AS-04 raster experiment and ARK audio
bridge are the same in both variants. No new guest instructions,
game content, boot paths or gameplay inputs were added.

## Reproduction on a local Apple Silicon Mac

Use a fresh checkout. Follow [Faithful](../faithful/README.md) for
the validated private disk and pinned exports, including C14, the
779c208 Faithful checkout, NC13, the original ARK audio, Studio and
Musashi. Set ARK_AS04_SOURCE as in [AS-04](../as04/README.md). Provide
NC28_SOURCE and NC29_SOURCE as clean AmigaRecompKit checkouts at
`d6739f05318c303d8146c705fa0b450e5216f751` and
`03fc7c9b1f50102195c77169e85627af131e267f`. Keep the Mac unlocked,
the same screen visible and private outputs outside version control.
Do not use the installed application as the test target.

```sh
cc -std=c11 -O3 -Werror -Wall -Wextra -Ipreview -I"$NC29_SOURCE/hardware" \
   -I"$NC29_SOURCE/neo-chipset" qualification/nc29/compat.c -o ../nc-compat
../nc-compat
bash qualification/nc29/compare.sh /absolute/path/new-private-results
```

The script uses separate build-nc28 and build-nc29 trees. It runs the
existing first-stage regression with the same deterministic controller,
then an audio-clocked Metal run, then a synchronous offscreen run in
reverse order. The app packages use the experimental identifier and
exclude the private disk and Sparkle. Default C14 and Musashi paths,
the installed app and the release channel stay unchanged. Local raw
results contain timing, input fingerprints and checkpoint data. Do
not publish them.

## Timing conventions

- The windowed test requests 60 FPS, one queued frame, texture reuse
  and no motion smoothing or enhanced interpolation. The existing
  stage controller, result banner, 15,300 fields, audio
  accounting, instruction totals and cadence checks must pass. The
  timed driving window runs from field 2,260 to 14,783. FPS uses the
  first and last one-second records within that window. Rendered FPS
  counts completed draws including repeats. Removing repeat submissions
  still does not establish how many distinct images reached a screen.
- The worker timestamps the controller flags just before stepping.
  The first draw after upload samples the clock just before encoding.
  One field may replace another before a draw. Report observed counts.
  The separate drawable timestamp must be positive, finite and no
  earlier than the pre-encode timestamp. Require at least 95 percent
  valid timestamps to report a presentation estimate. Keep real long
  delays in the distribution. Neither proxy measures physical input
  hardware or panel response.
- The offscreen check uses the same Presenter in pixel mode at 960 by
  600, SDR, nearest scaling and synchronous Metal command completion.
  No window, audio device pacing or display refresh is involved. It
  reports field throughput including checks and the time from the
  controller step to RGBA readiness and command completion. GPU time
  uses Metal command start/end when available. Quantiles are nearest
  rank over the timed driving interval.

## Initial checks

The Mac, Windows LLVM-MinGW and Linux GCC with AddressSanitizer and
UndefinedBehaviorSanitizer passed 521,720 synthetic Copper ticks and
65,536 Blitter comparisons on the same host-calendar adapter. These
checks cover changing WAIT pairs, the final WAIT, skipped instructions,
BFD, PAL/NTSC clocks, DMA disable, blocked reads and field wrap.
The GRID workers received only the source and synthetic tests.
Run `python3 -B qualification/nc29/test_analyse.py` for nine aggregation
and error-handling checks. A failed stage or wrong version rejects the
log. A final cadence failure emits diagnostic metrics and returns 8.
Use `--require-present` with the windowed analyser to return 9 when a
complete cadence-qualified run lacks reliable presentation timestamps.

Both private headless stages crossed the finish at 14,783 and retained
the finish banner for 305 fields. Each completed 15,300 fields, 13,956
valid frames, 219,024,896 retired instructions and zero core audio drops.
All 255 checkpoint rows matched. Headless wall time was 70.464 s for
NC-28 and 68.749 s for NC-29. These single runs include validation
overhead and overlapped other work. They do not predict display FPS.

## FPS investigation and isolated repeat

The first pair at `c32cfb5` ran with a locked console. Neither run
passed the combined cadence audit. No valid Metal presentation time
was observed in either run. These figures describe a diagnostic run
and must not be used to qualify the build or infer panel latency.

| Build | Draws/s | Guest Hz | Intervals below 50 draws/s | Longest pre-encode gap | Port to pre-encode p50 / p95 / p99 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| NC-28 | 57.16 | 48.30 | 2 of 255 | 146.86 ms | 13.88 / 24.81 / 54.70 |
| NC-29 | 54.48 | 46.40 | 40 of 263 | 1341.93 ms | 13.39 / 24.21 / 55.84 |

The longest gap measures spacing between pre-encode timestamps for
successive sampled fields. It is not the time taken to draw one frame.
Rendering and guest cadence fell together. Wall-clock pauses, worker
execution, audio pacing and the main queue all need separate checks.

This revision compares the latched Copper pair directly and skips
empty display/audio advances on NC-29 only. The quiet path updates
both active clocks and falls back at event equality or a backwards
audio clock. Both variants buffer timings in memory during the race
and export after audio retirement. The main thread records each
dispatch and acceptance. The worker records input sampling and packet
readiness. The analyser reports each span and the time until the next
dispatch, including maxima, worst field and counts over 50 ms. The
between-packet interval includes normal pacing. Dispatch to input
includes any early worker setup. No outlier rejection is applied.

The Mac, Windows and Linux workers ran the same three files by SHA-256.
Each passed the Copper and Blitter tests plus 131,072 clock cases.
Run `python3 -B -m unittest discover -s qualification/nc29` for nine
analysis tests and four watcher tests. The watcher tests use temporary
fixtures and mock launches.

### One visible pair after unlock

With both signed benchmark packages in the private results directory,
create `packages.json` there with keys `"28"` and `"29"` mapped to the
SHA-256 of each corresponding `Contents/MacOS/InteractivePreview`
executable. Use a fresh private directory for each pair. The monitor
checks the console, code signatures and manifest, waits for a stable
unlock, then runs the two windows sequentially. There is no login
item. The lock prevents concurrent monitors. Terminal states do not
restart. An interrupted or closed window stops the sequence.
Inspect `visible.json` for cadence, coverage, timing and errors.
Only report display estimates when the cadence audit and timestamp
coverage both pass.

```sh
python3 -B qualification/nc29/visible.py --check
python3 -B qualification/nc29/visible.py --directory "$out" --disk "$PRIVATE_ADF" --watch
```

## Metal timing and the second offscreen comparison

The NC-29 experiment now includes the display diagnostics from
`2693acc`. Recent timings use bounded rings and keep the peak until
reset. Setting `LOTUS_ADAPTIVE_DRAWABLES=1` opts into changing the
layer pool while the presenter is idle. The default is off. This
switch leaves the in-flight limit and emulated clocks unchanged.

The benchmark records drawable acquisition and command encoding
plus submission on the first submitted draw for a field. Both times
are host durations. They do not measure display latency. Builds before
this merge lack those two series. Keep them absent when reanalysing
older logs. The signed pair at `86eb877` can finish independently.

Report three coverage ratios for the timed driving window.

- Observed fields divide fields with a callback by all 12,524 fields.
- Valid callbacks divide valid presentation timestamps by callbacks.
- Presented fields divide those valid timestamps by all 12,524 fields.

The presentation estimate requires the cadence audit and at least
95% valid callbacks. A single bound on callback quality cannot tell
how many guest fields were actually observed. Check all three ratios.
The analyser still reports pre-encode timings when cadence fails.

### Offscreen observations on Apple M1 Pro

Each row measures one complete PAL stage using the same scripted
input. All 255 checkpoint rows per run matched the headless reference.
Throughput covers 12,524 driving fields without the window or pacing.
The times run from command sampling to synchronous Metal completion.
The last column counts individual durations strictly above 20 ms.

| Lotus | Order | NC | Fields/s | Median ms | p95 ms | p99 ms | Peak ms | Over 20 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| c32cfb5 | 1 | 29 | 173.1820 | 4.993 | 6.750 | 9.736 | 34.672 | 17 |
| c32cfb5 | 2 | 28 | 178.1400 | 4.968 | 6.350 | 7.577 | 42.818 | 5 |
| 86eb877 | 1 | 28 | 177.8057 | 5.000 | 6.198 | 7.132 | 23.339 | 2 |
| 86eb877 | 2 | 29 | 179.7068 | 4.940 | 6.141 | 7.061 | 23.623 | 1 |

NC-29 was 2.78% behind in the first pair and 1.07% ahead in the
second. Both order and code changed. These runs cannot establish
causation or qualify on-screen pacing. Keep the stable build unchanged.

### Reproducible checks

Run `make display-nc29-check` on macOS with Metal. This runs D7–D11,
D13, 576 layer policy cases, 1,200 timing intervals and the Python
suite. The Mac, both Linux x86 hosts and a Raspberry Pi on AArch64
passed 13 tests. Windows passed all nine analyser tests. The other
four use POSIX locking. Independent arithmetic checks covered 25,048
cases at and just below the validity threshold. Hardware synthesis
was outside these host tests.

### Shared Metal policy

The Swift preview imports `UltimateMetalPacing` from
[`shared/metal_pacing`](../../shared/metal_pacing). The Makefile supplies
the import path. If compiling `DisplayD7.swift` directly, pass
`-I shared/metal_pacing` from the repository root.

To try the policy, set `LOTUS_ADAPTIVE_DRAWABLES=1` for one launch.
Unset it to return to the default. The layer can switch to three
drawables when display sync is active, both the screen maximum and
requested frame rate are at least 90 Hz, and the user has not selected
a fixed low-latency queue. Other valid rates use two. The presenter
must be idle. An unknown rate or an unchanged count leaves the layer
alone. PAL and NTSC clocks, the command queue and timing percentile
calculations remain unchanged.

Run `make display-shared-metal-check` on macOS with Metal for the C
policy and Swift layer checks. The full `make display-nc29-check` now
includes them. To test just the portable header on other hosts, run
the following commands from the repository root.

```sh
cc -std=c11 -O2 -Wall -Wextra -Werror -UNDEBUG shared/metal_pacing/test_ump.c -o build-ump-test
./build-ump-test
```

On Apple M1 Pro the shared tests passed 1,024 C depth decisions,
1,100 rank checks, median edge cases, 576 layer combinations, 12
invalid-rate cases and 1,200 synthetic intervals. The timing window
retained a 398 ms stall until reset and rejected a stale callback.
To assess live latency, compare matched visible runs with the option
off and on and require a passing cadence audit before interpreting
presentation times.

## Optional main-thread tick experiment

Set `LOTUS_NC29_STRICT_TICKS=1` for the NC-29 preview only. The original 2 ms Foundation timer remains the default. The experiment uses one strict dispatch timer on the main queue while the game window is key and playing. Pausing, minimising, losing focus or opening the manual or quick overlay restores the ordinary timer. The worker, audio budget, target field rate and guest clock are unchanged.

Run `make display-tick-check` for the transition and cancellation test, or `make display-nc29-check` for the complete display suite. Compare the same stage and input recording twice, with the variable unset and then enabled. Check field counts, audio underruns, tail intervals and energy consumption before considering a default change. The component tests alone do not measure stage throughput.
