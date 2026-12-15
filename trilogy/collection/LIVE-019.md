# Live Preview in Ultimate Lotus Trilogy 0.1.9

15 December 2026 · Development build 9 for Apple Silicon

[User manual](../MANUAL.md) · [Build guide](../manual-reader/README.md) · [Test results](../VALIDATION.md) · [0.1.8 controls](LIVE-018.md)

## Reading the display

Start a Lotus II reference session and choose Run Live Preview. The status bar shows **Host measuring** until there are 51 arrivals. Each subsequent sample covers 50 consecutive intervals. The final arrival of each sample starts the next one.

| Indicator | What it tells you |
| --- | --- |
| Host | Fields delivered per second, calculated as 50 divided by the duration of the last complete sample |
| >30 ms | Number of intervals longer than 30 ms in that sample. A steady 50 fields/s average can still include a long interval. |
| Images | Fields with complete images among the last 50 deliveries. The host retains the last accepted image when a field has none. |
| PCM | Total stereo frames received from the worker |
| Gaps | Silence inserted by the optional live audio path, counted in stereo frames |

Press Escape to pause. Wait for the Copper controls and press Escape again to resume. The Host measurement starts over so time spent in the menu does not affect the sample. The status text refreshes at most five times per second under normal conditions. The app retains the [gamepad controls](LIVE-GAMEPADS.md), [Live Stereo](LIVE-STEREO.md) and [paused Visual Studio](PAUSE-OVERLAY.md) from 0.1.8. The separate app identifier keeps earlier preferences intact. The reference adapter currently supports Lotus II only.

## Changes in the host

- A serial user-initiated queue services the active session. One field can be outstanding. When it finishes late, the next timer can fire immediately on a new turn of the main queue. Advancing the deadline still skips expired slots. The guest clock, stereo correction and pause safeguards are unchanged.
- The worker reader reuses a 4 KiB scratch area for headers. It preserves any payload prefix read with a header. Remaining bytes go straight into the final image or audio buffer under a single deadline per payload. Size limits stay at 256,000 bytes for the image and 16,384 stereo frames. The fixture checks fragmented headers, payload boundaries, zero-length components, truncation of either component, timeouts and recovery.
- The development test records preparation, queue wait, the complete worker round trip and return to the main queue through image upload. The round trip includes pipe I/O and processing in both processes. Percentiles for different stages can occur on different fields.

## Background coverage

The reference renderer accepts a full 320 × 200 capture only after all 200 lines have been rendered. For the supported window with DMA enabled, a low-resolution line with zero bitplanes now uses COLOR00 without advancing the bitplane pointers. See the [Amiga Hardware Reference Manual, table 3-5](https://www.ikod.se/wp-content/uploads/2020/08/Amiga_Hardware_Reference_Manual_1986.pdf#page=50). The collection has its own object file. The single-title build retains its previous behavior. Sprites and changes within one scanline remain outside this check.

After setting the paths below, run `sh trilogy/collection/check-raster.sh "$MUSASHI" "$REFERENCE"`. Compare two built workers with `python3 trilogy/collection/compare-raster.py "$OLD_WORKER" "$NEW_WORKER" "$REFERENCE"`. Each worker is the executable inside its app under Contents/Helpers/lotus2-worker.

## Measuring Metal presentation

The qualification build observes the source sequence chosen by the presenter just before submission. Each accepted upload has to belong to the same display session and sample. The test attaches a presentation callback to each eligible drawable, reads Metal’s presented time and forwards only that timestamp to the main queue. The regular application omits this observer.

| Count | Definition |
| --- | --- |
| Host | Consecutive field deliveries in the uninterrupted live segment |
| Uploaded | Distinct field numbers accepted by the Metal view |
| Submitted | Distinct uploaded fields used in a direct drawable submission. Coalesced redraws can skip fields. |
| Presented | Distinct submitted fields with a finite, positive Metal presentation time |
| Redraws | Additional valid timestamps for an already counted field. The earliest timestamp is retained. |
| Zero timestamps | Unpresented or skipped drawable callbacks. The occlusion count records the window flag at host delivery. |
| Invalid or pending | Callbacks without a usable time, or callbacks still missing when the sample closes |

The test stops adding fields when pause is requested, allows the in-flight field to settle and pumps the run loop for another 200 ms. It excludes the settling field and any blended submissions. Duplicate callbacks cannot increment the totals twice. The reported span runs from the first to the last valid time. The interval statistics cover that span only. The 95th percentile uses the nearest rank. A passed accounting check establishes consistent counts even when there are fewer presentations than uploads. Neither field identity nor a presentation timestamp establishes unique pixel content, physical panel timing or input latency.

## Reproduce the checks

Use a supported private reference disk and the matching seven manuals. The window appears briefly for the interactive checks. Keep it visible throughout a sample. Use these pins with the build guide above.

| Source | Revision |
| --- | --- |
| Session, pause, input and stereo | `46b007d3f18397602141c44b578e6dfb76913715` |
| IE16 | `be90e01c1a950780127900b6df06620b5024fd06` |
| Musashi | `313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd` |

```sh
set -eu
ARK=/path/to/AmigaRecompKit
IE16=/path/to/AmigaRecompKit-IE16
MUSASHI=/path/to/musashi
REFERENCE=/private/lotus2.adf
MANUALS=/private/manuals/0.1.9-Live
mkdir -p build
PREVIEWS=$(mktemp -d "$PWD/build/IE16.XXXXXX")
export TRILOGY_POLLING=0
TRILOGY_TIMING_FIELDS=500 TRILOGY_BIG_PICTURE=0 TRILOGY_IE16_RENDER=1 \
  TRILOGY_IE16_PREVIEW_DIR="$PREVIEWS" sh trilogy/collection/check-ark.sh \
  "$ARK" "$MUSASHI" "$REFERENCE" "$MANUALS" "$IE16"
OUT=build/ark-stereo-qualification
for layout in 0 1
do
  TRILOGY_BIG_PICTURE="$layout" TRILOGY_TIMING_FIELDS=3000 \
    "$OUT/collection-qualification" "$MANUALS" "$OUT/protocol-fixture" \
    "$OUT/lotus2-worker" "$REFERENCE" > "$PREVIEWS/layout$layout.log"
done
python3 trilogy/collection/check-coverage.py --require-visible \
  "$PREVIEWS/layout0.log" "$PREVIEWS/layout1.log"
```

Each invocation checks deterministic PAL and NTSC runs before the live sample. Layout 0 uses Standard and 1 uses Big Picture. The sample size defaults to 100 and accepts 100 through 3,000 fields. The test uses simulated controllers and compares both audio channels offline. Listen to the speakers and headphones separately during hardware validation.

### Verify the measurement window

The command-line qualification host completes AppKit startup and services up to 16 AppKit-defined events on each pass through the nested run loop. A timer-only loop left window visibility notifications queued even for an ordered window. The diagnostic only dispatches framework events. The regular application already uses the normal AppKit event loop.

The checker requires an uninterrupted run of at least 3,000 fields per layout, complete source and upload counts, coherent Metal counters and a clean restart. The optional visibility check also requires the window visibility flag at every delivery and at least one valid presentation timestamp per layout. Leave the test window unobstructed. If a separate desktop or another window hides it, repeat the test. Omit the option for a raster-only check. A visible window can still have skipped submissions. Always inspect the reported numerator and denominator before interpreting display performance.
