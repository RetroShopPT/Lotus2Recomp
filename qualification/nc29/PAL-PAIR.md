# PAL windowed comparison on 29 December 2026

NC-29 completed the first PAL stage at 58.75 rendered FPS and 49.79
guest Hz. The earlier NC-29 FPS drop did not recur in this pair. NC-28
failed the full cadence audit and supplied no valid presentation times
during driving. The observed difference of 4.78 draws/s is descriptive.
There is no qualified speedup or presentation latency difference.

## Scope

The signed apps used Lotus `86eb877`, ARK `d6739f0` for NC-28 and
`03fc7c9` for NC-29. The local watcher ran NC-28 first, then NC-29.
Both used Faithful, the 60 FPS target, one queued frame, texture reuse
and no interpolation. Both passed finish, input, instruction and audio
accounting checks over 15,300 fields. Both returned success from the
app. The independent audit also checks the entire trace and driving
interval. The later analysis at `f703984` does not change the binaries.

| Driving metric | NC-28 | NC-29 |
| --- | ---: | ---: |
| Rendered FPS including repeats | 53.9724 | 58.7521 |
| Draws/s excluding repeats | 37.7249 | 43.8754 |
| Simulation Hz | 46.0446 | 49.7870 |
| Full cadence audit | Failed | Passed |
| Intervals under 50 rendered FPS | 49/266 | 0/248 |
| Intervals below nominal guest rate minus 3 Hz | 109/266 | 3/248 |
| Observed callbacks / 12,524 driving fields | 10,262 (81.94%) | 11,036 (88.12%) |
| Valid presentation times / observed callbacks | 0% | 100% |
| Valid presentation times / all driving fields | 0% | 88.12% |

FPS uses consecutive approximately one-second counters within fields
2,260 through 14,783. For NC-28 all 10,262 driving callbacks had zero
presentation time. Its 141 valid intro timestamps are excluded.
The recordings do not establish why timestamps disappeared.

## Timing in milliseconds

Each cell gives the median, p95 and maximum for that metric.
The first four metrics include all driving packets, with one fewer
interval between packets. The remaining metrics use observed callbacks.

| Span | NC-28 | NC-29 |
| --- | ---: | ---: |
| Dispatch to input sampling | 0.023 / 0.234 / 156.057 | 0.022 / 0.040 / 14.492 |
| Worker from input to packet ready | 4.955 / 15.079 / 532.758 | 6.451 / 8.548 / 33.122 |
| Ready to main queue acceptance | 0.020 / 0.152 / 235.659 | 0.019 / 0.034 / 4.863 |
| Acceptance to next dispatch, including pacing | 14.156 / 31.247 / 482.650 | 14.585 / 27.547 / 112.528 |
| Input to pre-encode | 13.581 / 31.850 / 534.652 | 13.399 / 22.512 / 57.312 |
| Input to Metal presentation | Unavailable | 33.257 / 42.974 / 83.404 |

NC-29 had a higher worker median but fewer long stalls. Worker spans
above 50 ms fell from 51 to zero. Between-packet intervals above 50 ms
fell from 168 to five. These intervals include normal pacing and cannot
be assigned solely to the main queue or GPU.

At the NC-28 pre-encode peak, the worker took 532.758 ms of 534.652 ms.
At the NC-29 presentation peak, the same sample spent 13.793 ms in the
worker, 0.051 ms awaiting acceptance, 42.816 ms between acceptance and
pre-encode, and 26.745 ms until Metal presentation. The last two spans
include scheduling. The acquisition and encoding split added later is
unavailable in these binaries. Metal presentation excludes hardware
input delay and physical panel response.

## Separate offscreen control

A further reverse-order offscreen pair built during the `f703984`
integration matched all 255 checkpoint rows. It ran NC-29 first at
143.29 fields/s and NC-28 second at 175.46 fields/s. Their synchronous
command completion p95 values were 12.20 and 6.46 ms. Compilation was
observed during the first run. This pair used a different harness and
uncontrolled load. Keep it separate from the windowed results and
the [earlier offscreen runs](README.md#offscreen-observations-on-apple-m1-pro).
The direction varies across runs. No reproducible NC-29 engine fault
has been isolated. Keep the stable application unchanged.

## Read-only reproduction

Run the following command against the completed private session folder.

```sh
python3 -B qualification/nc29/pair.py "$out"
```

The audit checks the saved summary against both logs, matches worker
and display clocks by field, and splits each peak on its own sample.
It emits aggregates only. Exit 8 flags failed cadence, as in this
pair. Exit 9 flags insufficient presentation coverage after passing
cadence. Neither condition permits a latency delta. A future paired
qualification needs both runs under comparable load with valid
presentation coverage. No gameplay or timing settings were changed.
