# Paula HD 1.0 RC7 on the progressive 0.29 host

15 December 2026. Experimental qualification only. The existing packaged
0.29 still uses RC6. No app, updater, feed, system volume, global device,
guest clock, or saved preferences were changed by the qualification.

## Sources

- Lotus host 22fa8b550ba9adf2bb2fdc32607d36df792a36f8 with D12, IE12, controller Dev 10 and the native pause overlay.
- [Paula HD RC7](https://github.com/RetroShopPT/AmigaRecompKit/commit/11fc718555ab8a90bcdd3ebda7979d61b7198e12) from the INT-09 kit with session tests.
- Classic RC1 source c245f4f9f086287ee4381f3ec95a2f7396f21507 and prebuilt Musashi 313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd. No generated game code is needed.

## Behavior

Original stereo with fixed scheduling remains the default. Studio shows
the maximum guest sample error and fault count. The check compares
absolute beam time, field index, cumulative PCM and drained frames at
every accepted packet. Resume uses the settled beam time to exclude
audio abandoned at a pause. A mismatch invalidates an active recording
and fails the automated audio run. Scheduling continues for interactive
use. There is no automatic clock change or resampling.

Audio queue tickets carry an owner identity as well as an epoch and
serial. A replacement graph rejects a receipt from an older graph even
if the numbers are the same. The four HRTF peaks come from the same
validated pass as the mono buffers. The host refreshes peak strings at
most four times per second.

The muted terminal tests close the tap and guest bridge on the worker,
stop the graph and require an empty host queue with every accepted
stereo frame accounted for. Explicit discards on pause and exit are
reported separately from playback completions. The single-game host
uses the retirement check at test shutdown. The multi-session C
coordinator is qualified in the kit's separate offline fixture.

## Reproduction on a private Apple Silicon host

Provide clean source checkouts in ARK_SOURCE and NEO68K_RC1_SOURCE, the
prebuilt Musashi directory in MUSASHI, the local Sparkle 2.10.1 directory
in SPARKLE_DIR and an authorized reference disk path in PRIVATE_ADF.

```sh
make -j2 preview-check BUILD=build/paula-rc7 \
  ARK_SOURCE="$ARK_SOURCE" NEO68K_RC1_SOURCE="$NEO68K_RC1_SOURCE" \
  MUSASHI="$MUSASHI" SPARKLE_DIR="$SPARKLE_DIR"
DYLD_FRAMEWORK_PATH="$SPARKLE_DIR" python3 qualification/ark-consumer/check-paula-rc7.py \
  build/paula-rc7/InteractivePreviewARK "$PRIVATE_ADF"
python3 qualification/ark-consumer/test-paula-rc7.py
python3 docs/manual/test_manual.py
```

Choose `--suite ntsc` for repeated short Digital HD trials or
`--suite races` for the longer scripted real-time display and audio checks.
`--suite spatial` runs two additional short HRTF checks. The default
suite runs the six NTSC trials and all three races. It runs each selected
case independently and reports failure if any case fails.
Never include logs, game media or captured PCM in source control.

## RC1 qualification results

The eight native preview self-test groups passed on the M1 Pro. The
offline Original test rendered 4096 stereo frames with zero channel
ratio error. Independent Studio checks passed EQ, capture, exact
FLAC decoding at 44.1, 48, 96 and 192 kHz and four aligned mono
stems. The offline manual catalogue passed source binding, navigation,
escaping and deterministic output checks across 13 chapters in six
languages. The English manual is canonical. Translations stay private.

### First NTSC Force comparison under concurrent load

Runs were muted and windowed. Each reached 1300 guest fields with
1039057 stereo frames, 16830703 retired RC1 instructions, one pause
and resume, no guest drops, zero rejected queue frames, zero render
errors and zero maximum sample error. Peak host pending was 3997
frames against the 5760 limit. All six final audio ledgers balanced,
with 6191980 completed and 42362 explicitly discarded frames out of
6234342 scheduled. The private in-memory checks verified 3836514 stereo
capture frames and 15346056 aligned voice samples. No game audio was saved.

| Run | Profile | Mean pending ms | Empty observations | Final target frames |
| ---: | --- | ---: | ---: | ---: |
| 1 | Fixed | 45.817 | 15 | 3840 |
| 2 | Low | 45.682 | 18 | 3840 |
| 3 | Low | 42.957 | 24 | 3840 |
| 4 | Fixed | 46.108 | 16 | 3840 |
| 5 | Fixed | 53.228 | 7 | 3840 |
| 6 | Low | 54.275 | 5 | 3840 |

The per-run mean weights pending frames after each current completion
by its completed frame count. The median of those means was 46.108 ms
for Fixed and 45.682 ms for Low. All three Low runs raised the target
twice, from 2400 to 3200 to 3840 frames. Low recorded 47 empty
observations versus 38 for Fixed. Other builds were active throughout
the trials. With this workload and sample size the small difference
does not establish an advantage. Keep Original / fixed as the default.
Neither empty observations nor internal sample agreement can certify
physical playback quality, acoustic latency or smooth frame delivery.

### Exploratory display runs

The first longer Digital HD NTSC run reached 3600 fields with no core
drops or rejected frames. Its final displayed field rate was 47.35 Hz.
The first HRTF HQ PAL race reached 3122 fields with no core drops or
rejected frames and measured 30.93 Hz. Both failed the real-time
display check. A preliminary HRTF NTSC race exceeded the original
150-second wall limit. Separate short HRTF HQ tests passed with exact
RAW4 alignment in PAL and NTSC, with 4 and 16 empty observations.

The original test exited as soon as the display cadence check failed.
The revised runner retains the same cadence tolerance, completes the
audio ledger independently, and still returns status 8 for a display
failure. The race watchdog is now 240 seconds so a slow run has time
to report its diagnostics. That timeout does not determine success.
The runner also records the one-minute host load average at launch.
Display rate uses the last available window of up to five FPS samples.
A score inside that window alone cannot guarantee sustained playback.

## Source recovery checks

The direct DMA check uses the pinned live hardware headers and a silent
synthetic chip. It advances the beam by 200000 fields per standard with
varying instruction offsets and compares the sample counter to the integer
formula used in Studio. Run it from the host checkout with assertions on.

```sh
cc -std=c11 -O3 -Wall -Wextra -Wpedantic -Werror -I "$ARK_SOURCE/hardware" \
   qualification/ark-consumer/paula_clock_check.c -o build/paula_clock_check
build/paula_clock_check
```

The M1 Pro and Linux x86-64 runs both matched 191691719 PAL and
159854953 NTSC stereo frames exactly. This verifies the model's sample
schedule against its implementation. It establishes no hardware accuracy.

In the extracted source tree, ten portable C++ test groups passed on
Linux in both the regular and forced scalar configurations. AddressSanitizer
and UndefinedBehaviorSanitizer passed those ten groups and the C session,
stereo queue and Paula bridge tests. LeakSanitizer could not run under
the traced Linux executor and was disabled for that pass. Native Swift
tests remained separate on the Mac. The synthetic Python runner checks
also passed 103 combinations of markers, modes, timeout and status.
