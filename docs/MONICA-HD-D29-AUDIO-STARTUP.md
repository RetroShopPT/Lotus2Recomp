# Monica HD D29 — isolated real-time AVAudioEngine startup qualification

16 December 2026. **Experimental, host-only diagnostic checkpoint, not a bug fix or release.**

Parent: Lotus2Recomp `experimental/progressive-040-monica-d28`
`2d031ba9df1e4ee5c691a43099111a880f73f656`. The generic
AmigaRecompKit remains at its separately qualified D28 checkpoint
`6aac618c3457671ba2c12ffc1e2720a0c79a79eb` and is not modified.

## Motivation

An earlier experimental D17 candidate was launched with an unintended
normal-start flag and logged the AVFAudio exception *"player did not see
an IO cycle"*. This incident has **not** been attributed to D17 or a
specific code defect. The host currently starts its AVAudioEngine graph
at `HostPCMOutput.init` before audio buffers are scheduled. This is a
possible area to investigate, **not** a confirmed root cause.

The D29 qualification adds a **standalone, real-time, explicitly opt-in**
macOS test compiled from the unmodified `preview/HostPCMOutput.swift`.
The script never creates or opens a Lotus game file and produces only
synthetic, fully muted PCM. It does not change system volume, output
selection, host preferences, the shipped app, Sparkle or any stable branch.

## Observed behavior and coverage

Run `make audio-realtime-startup-check`, or
`sh display-tests/check-audio-startup.sh` on an authorized Mac with an
audio device. It is intentionally excluded from `preview-check` and
headless CI since opening a real-time output graph requires local audio
hardware. The test checks, for each of four PAL and four NTSC cycles:

- AVAudioEngine reports running after constructing the host output.
- 48 kHz stereo; PAL prefill 1,920 frames = 40 ms, NTSC prefill 2,880
  frames = 60 ms. Scheduled synthetic buffers contain 960 frames each.
- Playback starts **only** after respectively two or three buffers are
  scheduled, with correct pending-frame accounting.
- Pause flushes the queue, resume re-enables scheduling and the same
  prefill behavior; shutdown makes the graph stopped.
- The compiler uses `-O`; the test is its own executable and cannot
  silently pass by falling back to an offline AVAudioEngine graph.

Two executions of all eight muted real-time graph cycles **passed**.
The second execution observed cold initialization at 98.413 ms,
median (8 starts) 11.647 ms and nearest-rank p90 98.413 ms. The first
execution observed a cold initialization at 103.227 ms. The sample
size is far too small for representative timing statistics; values
include main-thread graph initialization and device/environment noise.
These are **not** input-to-audio latency or gameplay performance data.

Context7's Apple AVFAudio docs confirm `engine.start()` and
`player.play()` are distinct operations, and that stopping the player
unschedules buffers. Wolfram confirmed the 48 kHz prefill arithmetic.
The isolated test records baseline behavior before attempting any
change to audio startup order. The earlier exception **did not
reproduce** in these eight-start tests. No production code change is
justified solely on these observations.

## Qualification gate and next action

Run full native `make display-engine-check preview-check`, with the
existing pinned ARK, NEO68K, Musashi, Interface Design Studio and
Sparkle prerequisites. The D29 real-time test is always a separate
opt-in command. If the intermittent exception recurs, capture a bounded
local stack trace and determine whether it originates from the audio
graph lifecycle, device/route selection, or the host's unexpected
normal-launch path before changing production behavior. A safe
subprocess reproduction comes before any refactor. Do not mask an
uncaught Objective-C exception with an unverified Swift `do/catch`.

No game audio listening, physical 1P/2P gameplay, device-reconnect
stress, arbitrary audio routes or application startup qualification is
claimed. User environment activity may affect all real-time timings.

## Current Mac re-qualification — 16 December 2026 17:52 UTC

On the connected MacBook Pro, `sh display-tests/check-audio-startup.sh` exited
0. All eight real-time, fully muted AVAudioEngine graph cycles passed (four
PAL and four NTSC), exercising prefill, pause/resume and shutdown without
opening any game content. A one-off cold creation took 239.873 ms; median
creation time over only eight runs was 11.899 ms and nearest-rank p90 was
239.873 ms. These measurements include audio device graph construction and
are **not audio output latency, jitter or gameplay performance data**. The
exception from the D17 accidental interactive launch did not reproduce.

The full native `make -j2 SWIFTC='swiftc -j4' display-engine-check preview-check`
completed with exit code 0 using the pinned development dependencies.
The existing D18 MetalFX/CRT GPU reference and offline PCM/HID tests passed.
No runtime code, audio sequencing, ROMs, settings, app installation or Sparkle
update feed was modified. Do not treat this diagnostic as a resolved audio
bug; reproduce real normal startup and device route changes separately.
