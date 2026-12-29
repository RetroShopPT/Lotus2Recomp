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
`29745bfe0d07d33806bf7e0764e0ba2b4791ff3b`. Keep the Mac unlocked,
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
Run `python3 -B qualification/nc29/test_analyse.py` for five aggregation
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
