# Paula HD 1.0 RC3 — Audio Studio / Fusion IE08

14 December 2026. Independent private qualification candidate based on
Fusion IE08 / INT-04 (7e57354b77dc11ceb65fb2b35a930888a7247131).
AmigaRecompKit pin: 6a889d86fdefba22325da2f586fca20fdb43c280.
The RC2 live HRTF graph and RC1 capture API were reconciled with the
newest integration while preserving the original private build policy,
IE08 interface routing, display, CPU, input, and manual features.

## Operation

The ordinary application build is unchanged. For explicit private
qualification, build the shared Hybrid executable using the pinned
kit, Musashi 313ebf1, the existing private native profile and
qualification/ark-consumer/check-fusion.sh. The wrapper retains the
ARK_QUALIFICATION=1 and build/ark-fusion restriction. Do not package
or install this binary as a second application. Update channels are
disabled and settings use a separate qualification suite.

With the authorized private reference ADF:

    DYLD_FRAMEWORK_PATH=/path/to/Sparkle build/ark-fusion/InteractivePreviewHybrid --paula-studio-private --pal --windowed /private/reference.adf

In Audio, select Original Stereo (default) or Paula Spatial 3D while
paused. The latter requires explicit headphone intent, the shared
four-voice RAW4 monitor and a stereo host route. HRTF HQ is preferred,
with HRTF fallback if advertised. The positions are artistic chip
voice positions, not decoded cars or game-world objects.

Audio > Paula Audio Studio opens the modeless native SwiftUI panel.
The two stereo meters and 24-band spectrum use actual original guest
PCM, before EQ, HRTF, volume or physical-device effects. Analysis runs
on the existing worker with approximately 10 Hz guest-time publication;
no measurement is fabricated. A 1024-frame window feeds the existing
C++ Paula FFT; left and right spectra are calculated independently.
The graph is cleared on pause. Switch focus back to the game and use
Esc to resume. The panel does not change gameplay input or guest timing.

Pause before applying the three-band Digital HD EQ (bass 120 Hz,
middle 1 kHz, treble 8 kHz, +/-12 dB). The native AVAudioUnitEQ uses
conservative headroom for positive gains. The EQ is an alternative
to Original and spatial, not an additional effect in those modes.
Flat bypass and Original remain distinct selections. No true-peak,
post-effect or physical SPL measurement is claimed. Profile switches
are intentionally stopped/restarted, not seamless.

Arm capture while paused, then resume; recording stops on the next
pause, explicit Stop capture or the 30-second limit. Only accepted
pre-DSP signed 16-bit stereo frames at 48 kHz are retained in memory.
A malformed packet, core drop or emulation/render fault invalidates
an active recording. The existing playback buffer is independent.
No files are written during the race. Complete captures may be
exported while paused to a user-chosen private .flac file. Apple's
AVAudioFile encoder stages a new file, decodes and verifies every
sample before moving to the destination; existing files are not
overwritten. No libFLAC installation is required on the tested Mac.
Discard explicitly clears the capture. Capture is not persisted on
quit; export completed work first. This is not a soundtrack extractor,
isolated music recording, 24-bit export or recording of post-HRTF PCM.
Do not redistribute copyrighted game audio.

## Validation

Apple M1 Pro, macOS 27.3, native arm64 Hybrid build. The pinned
check-fusion.sh wrapper and all eight application self-test groups
passed, including IE08 exact Studio routes, input, backup, updates,
Metal and Original audio. The standalone kit test verified native
EQ attenuation (-5.999999884 dB for a 1 kHz -6 dB cut), real peak/RMS,
24-band FFT (997 Hz in band 12), bounded/invalid capture, no-overwrite,
and exact native FLAC roundtrip of 8192 synthetic stereo frames.

Muted automated game tests using the private reference fixture:

| Timing/profile | Guest fields | PCM frames | Spectrum readings | Captured frames | Drops/rejects/errors |
| --- | ---: | ---: | ---: | ---: | ---: |
| PAL Digital HD / EQ | 1120 | 1073473 | 222 | 766766 | 0/0/0 |
| NTSC Digital HD / EQ | 1300 | 1039057 | 216 | 639419 | 0/0/0 |
| PAL Spatial HRTF HQ | 1120 | 1073473 | n/a | n/a | 0/0/0 |

All three exits were zero. Pause/resume passed; captured in-memory
PCM matched the independent rolling hash and frame count, while the
spatial test checked every RAW4 packet against Original. These
tests do not establish listening quality, hardware surround, full
soundtrack mastering, physical latency or manual 1P/2P. The FLAC
encoder was tested with synthetic material; no original game audio
was exported or uploaded. Intentional pause flushes and final queued
frames are not claimed audibly played.

Reproduce muted tests with the private fixture using:
--studio-audio-smoke-test --pal, --studio-audio-smoke-test --ntsc-force,
and --spatial-audio-smoke-test --pal, each with --cpu-hybrid --windowed.
No accelerated gameplay is allowed in these live audio tests.
The private candidate retains the English guide here; multilingual
offline manual updates and visual/manual interaction qualification
are required before release. Stable branches, appcast, and installed
application are not changed.
