# Live Preview in Ultimate Lotus Trilogy 0.1.8

> Historical 0.1.8 runbook. See [0.1.9 Integrated](../manual-reader/README.md) for the combined kit and latest tests.

15 December 2026 • Development build 8 for Apple Silicon

[User manual](../MANUAL.md) · [Build guide](../manual-reader/README.md) · [Measured results](../VALIDATION.md)

## What is connected

| Source | Contribution |
| --- | --- |
| [IE16](https://github.com/RetroShopPT/Lotus2Recomp/commit/74d17339afacf57605d1e96945e9a1dfd11158a1) | Visual profile keyboard, previews, duplicate recovery and paused Metal changes |
| [MG-03D](https://github.com/RetroShopPT/Lotus2Recomp/commit/6041d797dafa5be251459b38e7d829266e5d04ec) | Two independent gameplay ports, asynchronous output checks, Gaps counter and direct help |
| [Copper controls](https://github.com/RetroShopPT/Lotus2Recomp/commit/79a457d52f31a50ca773bd760bfcfa8dce3c6225) | Resume and Visual Studio actions on the pause panel |

The three branches share the same two earlier parents. This integration combines their changes in a separate development build. Previous installations and preferences stay in their own domains. Use the visual profile export and import controls while stopped to transfer any profiles you want to keep.

1. Select Lotus II and open your own supported reference disk. The initial setting is Keyboard only. Use [Gamepads + Keys or Gamepads swapped](LIVE-GAMEPADS.md) before running the preview or while paused. Release all controls until the port labels appear.
2. Live Stereo starts off. Enable it before starting or resuming. [Live Stereo](LIVE-STEREO.md) describes the software queue and what Gaps means.
3. Press Escape and wait for the [Copper controls](PAUSE-OVERLAY.md). A request already in progress may provide one last image. Late audio is excluded. On Metal, press V or choose Visual Studio. Apply changes or name a profile. Closing the studio leaves the preview paused.
4. Resume with Escape or Resume. Held gamepad input stays neutral until release. The gamepad that controls a menu is independent of the two gameplay assignments.

## Timing

The host uses a monotonic Dispatch timer on the main queue. A deadline targets the next PAL field. The stereo queue can adjust the target by up to 0.25 ms. After a stall the gate skips expired deadlines, leaving the guest to process one request at a time. While a request is outstanding, an active audio route gets a 250 ms watchdog. A muted session can leave the timer idle until completion. Pause cancels the source. A callback has to match the currently owned timer before it can request a field.

The reference worker, shader choices, keyboard mapping and PCM conversion are unchanged. Routine UI status updates remain limited to five per second. The timer only changes host scheduling. Image delivery, panel refresh and perceived motion are different measurements.

## Repeat the comparison

Use two clean checkouts of the private kit. Set ARK to `46b007d3f18397602141c44b578e6dfb76913715` and IE16 to `be90e01c1a950780127900b6df06620b5024fd06`. The former supplies the pause controls, controller routing, session and audio sources. Use Musashi at `313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd` and the matching seven manuals. The tests temporarily display an AppKit window. Leave it undisturbed through the pause and resume checks.

```sh
set -eu
ARK=/path/to/AmigaRecompKit
IE16=/path/to/AmigaRecompKit-IE16
MUSASHI=/path/to/musashi
REFERENCE=/private/lotus2.adf
MANUALS=/private/manuals/0.1.8-Live
mkdir -p build
PREVIEWS=$(mktemp -d "$PWD/build/IE16.XXXXXX")
export TRILOGY_TIMING_FIELDS=500
TRILOGY_POLLING=0 TRILOGY_BIG_PICTURE=0 TRILOGY_IE16_RENDER=1 \
  TRILOGY_IE16_PREVIEW_DIR="$PREVIEWS" sh trilogy/collection/check-ark.sh \
  "$ARK" "$MUSASHI" "$REFERENCE" "$MANUALS" "$IE16"
OUT=build/ark-stereo-qualification
compare_preview() {
  TRILOGY_BIG_PICTURE="$1" TRILOGY_POLLING="$2" \
    "$OUT/collection-qualification" "$MANUALS" "$OUT/protocol-fixture" \
    "$OUT/lotus2-worker" "$REFERENCE"
}
compare_preview 0 1
compare_preview 1 1
compare_preview 1 0
```

Only the qualification executable includes the old 5 ms polling option. It is restricted to the offline test. Both paths use the same request gate, two simulated controllers and the same audio verifier. Each invocation checks four alternating PAL and NTSC sessions first. The live sample starts at the first returned field and ends when the next request is in flight after at least the requested count. For the longer check set `TRILOGY_TIMING_FIELDS=3000` and run `compare_preview 0 0` again. The default is 100 fields. The supported test range is 100 to 3,000.

| Metric | Measurement |
| --- | --- |
| Fields/s | Number of consecutive delivery intervals divided by elapsed time |
| Delivery p95 | Nearest-rank 95th percentile of intervals between field deliveries to the host |
| Request p95 | Same statistic between request starts |
| Service p95 | From host request through input sampling, the worker queue and the protocol response |
| Handoff p95 | From worker completion to the main thread after offering the image, before audio processing |
| Timer callbacks | Live timer invocations through the outstanding request that triggers pause |
| Long gaps | Number of consecutive host deliveries more than 30 ms apart |

The stage percentiles are separate distributions. They cannot be added to recover the delivery percentile. The test stops short of physical display scanout and audible playback. Run the longer comparison on an idle Mac and repeat under load before drawing conclusions about play quality. Keep screenshots, private media paths, manuals in other languages and application bundles out of Git.
