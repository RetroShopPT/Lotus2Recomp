# Paula HD Engine 1.0 RC4 — Fusion Studio

14 December 2026. Official subsystem name: **Paula HD Engine**.
Paula Studio is its mastering and capture module. This is a private,
source-only qualification candidate, based on the RC3 IE08 frontend
9983741ddfb5dab6e433d2896a64bac65866b95e with the reusable RC4 kit pin
8680dd5b0f19fe5591d01218c5cf11080b77929b (INT-05 based).
Existing guest timing, original audio path, CPU, display and controller
behavior are preserved. The frontend is not a full IE09/session-engine
migration. No stable branch, appcast or installed application change.

## Studio

Open Audio > Paula HD Engine — Studio in the private qualification
application. Original remains the default. The native pre-DSP
peak/RMS and 24-band spectrum are unchanged. Flat, Warm and Clarity
are editable EQ presets; Apply EQ requires a paused game. Digital HD
and HRTF are alternative playback profiles. These controls do not
alter the original captured PCM.

Arm capture while paused. Optionally select four chip voices as well.
Resume the game, then stop or pause to complete capture (30-second
maximum). RAW4 and stereo are retained in the same bounded memory
recording; every accepted RAW4 frame must reconstruct the corresponding
original stereo sample exactly. Missing or misaligned capture is
invalidated. A dedicated monitor is detached when recording completes;
the spatial playback monitor remains active if it owns the tap.
Profile changes are blocked while recording. No recording is written
to disk during gameplay.

While paused, export to a new private destination:

- Original: 48 kHz, 16-bit stereo, no mastering or dither.
- CD Audio: 44.1 kHz, 16-bit stereo.
- Hi-Res: 96 or 192 kHz, 24-bit stereo.
- Four discrete mono stems: 48 kHz, 24-bit, no mastering or dither.

Converted stereo uses the existing offline Sinc resampler and
deterministic TPDF dither. Optional Studio mastering uses EQ,
linked dynamics and sample-peak protection, not true-peak or LUFS
normalization. Offline peaking EQ frequencies differ from the live
shelf/parametric EQ. Native Apple FLAC checks the STREAMINFO format and
decodes every integer sample before moving the verified temporary
file to its destination. It rejects clipped integer output and
existing filenames; stems are committed as one verified directory.
The original chip voices are not isolated musical instruments or
a surround speaker layout. Upsampling cannot restore absent detail.
Only export authorized recordings to a private destination.

## Qualification

Apple M1 Pro, macOS 27.3, native arm64. The kit runtime passed 19/19
CTest groups, and the standalone Swift Studio/mastering tests passed:
four stereo output formats and four mono FLAC stems with verified
header and integer PCM decode. All source material for those export
tests was synthetic. Native libFLAC suite was not run; the Apple
encoder is a separate verified implementation.

The pinned check-fusion.sh build and all eight application self-test
groups passed, including IE08 routes, Original audio, backup, HID and
Metal. Private muted Hybrid game tests:

| Profile / timing | Guest fields | Processed PCM frames | Captured stereo frames | RAW4 samples | Core drops / queue rejects / render errors |
| --- | ---: | ---: | ---: | ---: | ---: |
| Digital HD PAL | 1120 | 1073473 | 766766 | 3067064 | 0/0/0 |
| Digital HD NTSC | 1300 | 1039057 | 639419 | 2557676 | 0/0/0 |
| Spatial HRTF HQ PAL | 1120 | 1073473 | n/a | n/a | 0/0/0 |

All three exit codes were zero. Capture stopped at pause; the stereo
hash matched the independently accumulated PCM hash, and all retained
RAW4 frames reconstructed stereo exactly. There were 222 PAL and 216
NTSC Studio readings. Pause/restart and HRTF regression passed.
Intentional pause flushes and final queued frames are not claimed
audibly played. No original game PCM was exported or published.

## Remaining release gates

Manual panel interaction and selected-file export with actual local
recordings; auditory evaluation, route interruption/device selection,
measured physical latency, multichannel hardware, full soundtrack
mastering, 1P/2P manual play and iPadOS. Update the English manual
and all private translations together before distribution. The
existing offline catalogue is unchanged in this candidate.

Reproduce with the pinned kit, Musashi 313ebf1, authorized private
native profile and reference fixture; use the existing private
check-fusion.sh wrapper. Launch with --paula-studio-private for manual
qualification or --studio-audio-smoke-test / --spatial-audio-smoke-test
for muted automated tests. No game resources in GitHub or backups.
