# Instrumented PAL pair on 29 December 2026

NC-29 completed the first PAL stage at 56.44 rendered FPS and 47.54
guest Hz. It passed the cadence tolerance, with 14 of 256 driving
intervals below 50 FPS. NC-28 failed the cadence audit. Neither run
supplied enough usable Metal times for a presentation latency estimate.

The observed 17.86 FPS difference cannot establish a speedup. Host
load differed sharply between runs. NC-29 had previously reached
58.75 FPS with no intervals below 50 in the [original pair](PAL-PAIR.md).
The new dropouts merit investigation. These runs do not establish
a repeatable regression specific to NC-29.

## Conditions and coverage

The signed apps used Lotus `f703984`. The host source and Makefile
were unchanged at `25c9fbe`. The control used ARK `d6739f0` and the
candidate used `03fc7c9`. Both ran the same Faithful PAL stage, NC-28
first, with a 60 FPS target, one queued frame, texture reuse and
interpolation off. The experimental adaptive drawable pool was off.
Both apps exited successfully. The stage, input, instruction and audio
checks passed over 15,300 fields per run. Cadence was checked separately.

The 35% pre-launch CPU idle threshold was an experimental choice. The
samples were 56.65% and 45.47% before NC-28, then 60.99% and 61.30%
before NC-29. On the ten logical CPUs the one-minute load average was
over 200 during NC-28 and fell from 37.14 to 8.13 across spot checks
during NC-29. These readings describe different conditions. Initial
CPU availability did not guarantee comparable load during the stages.

The driving window covers fields 2,260 through 14,783. Rates use the
first and last complete counter samples within it. Callbacks arrived
for all measured first draws, but 7,509 NC-28 and 6,158 NC-29 timestamps
were zero. A callback count cannot establish how many distinct images
reached the display. The source of the zero timestamps is unresolved.

| Driving metric | NC-28 | NC-29 |
| --- | ---: | ---: |
| Rendered FPS including repeats | 38.5744 | 56.4376 |
| Draws/s without repeats | 28.4130 | 41.7706 |
| Guest Hz | 34.8644 | 47.5390 |
| Cadence | Failed | Passed |
| Intervals below 50 rendered FPS | 234/345 | 14/256 |
| Intervals below nominal PAL minus 3 Hz | 249/345 | 27/256 |
| First draws with a callback / driving fields | 10209 / 12,524 (81.52%) | 11006 / 12,524 (87.88%) |
| Missing callbacks after first draw | 0 | 0 |
| Valid presentation times / submitted first draws | 2700 / 10209 (26.45%) | 4848 / 11006 (44.05%) |
| Valid presentation times / all driving fields | 21.56% | 38.71% |

## Timings in milliseconds

Each cell gives the median, p95 and maximum. Draw metrics cover first
submissions per upload. The final row requires a passing cadence audit
and at least 95% valid presentation times among submitted first draws.

| Span | NC-28 | NC-29 |
| --- | ---: | ---: |
| Dispatch to input | 0.0235 / 0.5862 / 118.7678 | 0.0195 / 0.0462 / 10.8335 |
| Worker | 4.8517 / 23.1302 / 334.1817 | 4.2667 / 8.4263 / 120.8703 |
| Ready to main queue acceptance | 0.0262 / 1.0596 / 936.1153 | 0.0177 / 0.0405 / 957.3355 |
| Acceptance to next dispatch | 14.7365 / 67.5902 / 1287.6939 | 16.1646 / 28.8871 / 1059.7337 |
| Input to next input | 20.5338 / 108.3117 / 1413.3866 | 20.8317 / 33.3529 / 1064.0317 |
| Acceptance to draw | 8.5381 / 55.9839 / 402.1918 | 7.9518 / 16.0122 / 180.1298 |
| Drawable acquisition | 0.0436 / 0.1142 / 938.1762 | 0.0375 / 0.0719 / 1044.3015 |
| Encoding and submission on CPU | 0.0861 / 0.2050 / 67.5264 | 0.0673 / 0.1199 / 12.3615 |
| Input to pre-encode | 14.0733 / 94.8842 / 958.8086 | 12.8952 / 21.2855 / 1063.5505 |
| Input to Metal presentation | Unavailable | Unavailable |

## Where time accumulated

For each of 12,523 intervals from one input sample to the next, split
elapsed time into worker processing, handoff, waiting for the next
dispatch and dispatch to input. This excludes the first dispatch
and final worker. These are elapsed times, including any preemption.
The final rows intersect waits and acquisitions on the same clock.

| Metric | NC-28 | NC-29 |
| --- | ---: | ---: |
| Worker, s | 103.4192 | 62.6250 |
| Main queue handoff, s | 9.6541 | 3.4355 |
| Acceptance to next dispatch including pacing, s | 241.3519 | 196.8908 |
| Dispatch to input, s | 4.5179 | 0.4393 |
| Input gaps over 50 ms | 1556 | 60 |
| Input gaps over 100 ms | 743 | 24 |
| Gaps over 50 ms with wait for next dispatch as largest part | 1111 | 44 |
| Worker durations over 50 ms | 299 | 7 |
| Drawable acquisitions over 50 ms | 3 | 6 |
| Waits for next dispatch over 50 ms | 979 | 34 |
| Combined duration of those waits, s | 96.5558 | 9.1166 |
| Time in those waits overlapping measured acquisition, s | 1.5914 | 4.6736 |

Only 1.65% of NC-28's long wait time overlapped measured drawable
acquisition. For NC-29 the share was 51.26%. Both measures include
normal pacing in the wait. Acquisition covers the descriptor and
drawable requests on the host. It cannot identify GPU execution time
or the reason the host waited. Only first submissions are instrumented.

## What happened at each pre-encode peak

- NC-28 took 958.8086 ms. Handoff to the main queue took 936.1153 ms
  and drawable acquisition took 0.0541 ms on that same sample.
- NC-29 took 1,063.5505 ms. Drawable acquisition took 1,044.3015 ms,
  the worker took 4.1466 ms, handoff took 0.0155 ms and the delay
  between acceptance and draw was 15.0832 ms. The remainder before
  encoding was 0.0037 ms.

Neither peak measures time to presentation. The measurements isolate
where the main delay occurred on those samples. They do not support
a chipset change. For a qualified latency comparison, keep both
windows visible in turn under comparable sustained load and record
visibility changes alongside drawable acquisition on the same clock.
Preserve the stable application and the existing display defaults.

## Reproduction and tests

Run the following checks on the completed private session. The stage
auditor returns 1 for the failed NC-28 cadence. The pair audit returns
8 and withholds the latency difference. No app needs to be reopened.

```sh
python3 -B qualification/faithful/realtime.py --require-stage "$out/visible28.log" "$out/visible29.log"
python3 -B qualification/nc29/pair.py "$out"
```

The [diagnostic method](README.md#checking-cpu-load-and-matching-metal-events)
also applies to future instrumented pairs. Reanalysis of the original
pair preserved its results and omitted the unavailable draw breakdown.

The Mac passed `make display-nc29-check`, including 576 Metal layer
policy cases, 1,200 timing intervals and 23 Python tests. Two Linux
x86 nodes and a Raspberry Pi passed the same 23 Python tests. Windows
passed the 17 portable tests. An independent arithmetic check passed
25,048 coverage boundary cases. Only the Mac measured the windowed
Metal runs. All 104 files in the installed stable app matched the
existing checksum manifest.
