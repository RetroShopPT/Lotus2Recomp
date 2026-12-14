# Paula HD Engine 1.0 RC6 — adaptive audio buffer

14 December 2026. Private source-only qualification candidate based on
RC5 Fusion 9877bf63ad3779e52fabc2409f36f7f52f7610bf and engine pin
ff52214cf538e20d31f537605d8788b360c00b58. The separate Fusion INT-06
(D10/IE12) candidate remains unchanged; this is not its consolidation.

## Operation

Original/fixed remains the default. Audio > Paula HD Engine — Studio
offers Original/fixed, Adaptive, Low Latency and experimental Ultra
Low Latency. Select the buffer profile and apply output/buffer while
paused with no active recording. The profile is session-local.
Output and EQ rebuilds preserve the selected policy; an enhanced
route failure attempts the original fixed path on the system default.

The controller changes the scheduling target, not the hardware
buffer or guest clock. A current-generation completion leaving
zero pending frames increases the target toward the fixed reference.
A stable window of ten seconds of completed PCM can reduce it one
step toward the selected initial target. Pause resets the stability
window and intentionally flushes queued audio. Unique tickets prevent
duplicate and stale completions from affecting accounting.

At 48 kHz, initial PAL targets are 60/50/40/20 ms; NTSC targets
80/66.67/50/33.33 ms. These are queue scheduling thresholds, not
prefill durations or physical input-to-output latency. The existing
5760-frame limit remains. A submission can cross a target by one
guest block. Prefill is reported separately. An empty host queue
observation is a risk indicator rather than evidence of an audible
hardware underrun.

## Validation

M1 Pro / macOS 27.3. The reusable Swift policy test passed 20251
assertions. The Studio typechecked and the pinned native Hybrid
build passed all eight application self-test groups, including the
new duplicate/stale completion ticket checks and Original stereo
offline render.

Seven sequential muted private game runs passed, one per configuration.
Each included pause and resume. All exit codes zero; core drops,
queue rejections and render errors zero. These are single-run results
on the same Mac, not statistical guarantees.

| Timing / renderer | Buffer | Mean pending ms | Empty observations | Raises / reductions | Final target frames |
| --- | --- | ---: | ---: | ---: | ---: |
| PAL Digital HD | Fixed | 57.5874 | 0 | 0/0 | 2880 |
| PAL Digital HD | Adaptive | 42.8243 | 1 | 1/0 | 2880 |
| PAL Digital HD | Low | 38.1434 | 0 | 0/0 | 1920 |
| PAL Digital HD | Ultra | 44.0586 | 2 | 2/1 | 1920 |
| NTSC Digital HD | Fixed | 60.4941 | 0 | 0/0 | 3840 |
| NTSC Digital HD | Ultra | 37.1121 | 1 | 1/0 | 2400 |
| PAL HRTF HQ | Low | 43.9044 | 1 | 1/0 | 2880 |

The mean is the completion-frame-weighted pending host PCM after valid
callbacks. It is not a continuous queue-time average or measured
physical latency. PAL Digital HD Low had approximately 33.8% less
mean pending audio than Fixed, with no empty observations in this
run. Ultra adapted upward and is not recommended as a default.
NTSC Ultra reduced mean pending audio by approximately 38.7% but
recorded an empty observation. HRTF Low increased to the fixed
target after an empty observation.

Each PAL run processed 1073473 guest PCM frames; each NTSC run
1039057. Total 7445479 across seven independent runs. Six Digital
HD runs retained 4345902 stereo frames and 17383608 aligned RAW4
samples in memory, with exact PCM hash and frame reconstruction
checks. HRTF HQ retained RAW4 alignment. All route readbacks in the
Digital HD runs verified that the system default was unchanged.
No audio from the game was written or published. The pause flush
and pending frames at exit are not claimed audibly played.

## Remaining qualification

Repeated longer PAL/NTSC trials, HRTF and demanding two-player races,
physical loopback, listening and route disconnect/reconnect tests,
manual panel interaction, and consolidation with newer Fusion
INT-06. Original stays default. Ultra stays experimental.
Update the English manual and private translations before release.
No stable branch, appcast or installed application change.
