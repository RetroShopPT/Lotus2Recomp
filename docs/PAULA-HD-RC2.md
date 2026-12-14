# Paula HD 1.0 RC2 — live Fusion integration

14 December 2026. Independent experimental branch based on Fusion INT-05
`83e2582ff8018a329e50fce41ad5ef22eb95fb01`. Pin AmigaRecompKit
`948e622945d246a9bb8fe0ed9f4d7ef849932720` and Musashi 313ebf1.
The reusable Swift spatial graph lives in the kit; the Lotus adapter
owns emulation-worker alignment, audio output, session UI and lifecycle.
NEO68K remains a separate CPU engine.

## Operation

With the shared ARK build, pause the game, close Studio/other overlays,
and choose **Audio > Paula Spatial 3D — headphones (paused)**. Confirm
stereo headphones and resume with Esc. Original stereo is the default
on each launch. The alternative Original menu returns to the original
stereo output while paused. The application does not change the system
audio device or volume and does not infer a physical headphone route.
HRTF HQ is preferred, HRTF is the alternative if advertised by the graph.
The current device must report a stereo output; no discrete 5.1/7.1,
Atmos, head tracking or speaker-map qualification is claimed.

The four chip voices can contain both music and effects. The fixed
artistic positions are not actual vehicle or scene coordinates. The
worker starts a transient bounded RAW4 monitor at a drained block
boundary and compares each reconstructed stereo frame with the original
signed PCM. The original guest clock, stereo ring and default mode
are unchanged. Four mono player buffers share one scheduling ticket,
completed only after all four callbacks. Pause invalidates stale
tickets; playback restarts with a common future host timestamp. The
host explicitly discards the monitor when leaving the mode. It is not
a recording feature and writes no PCM or assets.

If capture alignment, graph construction, scheduling or route validity
fails, stop the spatial graph, discard the monitor and attempt to
restore Original. A failed Original restart is reported as unavailable.
The live dashboard exposes observed host renderer, RAW4 channel peak
levels, queue budget and fallback status. The new options are session
only. Profile changes interrupt playback by design; no seamless
crossfade or automatic device switching. The full Studio EQ/spectrum,
recording, native FLAC packaging and complete soundtrack mastering
remain pending. This English candidate guide does not alter the
multilingual offline manual catalogue; revise all translations before
a distributed release.

## Validation — M1 Pro, macOS 27.3

Both native ARM64 compatibility and Hybrid/AOT Fusion binaries built
against the pinned kit. The Hybrid passed all eight application self-test
groups (audio, Quick Settings, configuration, input, backup, updates,
HID, Metal). Non-ARK C core compilation and Swift HostPCMOutput typecheck
passed. Existing macOS 27 AVAudioEngine deprecation and linker warnings
remain. The original audio test rendered 4096 stereo frames with
unchanged channel ratio. No new application installed or packaged.

Private automated playback, muted by the application (not system
volume), pause/resume at field 800; each test verifies RAW4 alignment
at every packet. Exit 0 for each positive run:

| Core / timing | Fields | PCM frames | Core drops | Queue rejects |
| --- | ---: | ---: | ---: | ---: |
| Compatibility PAL Spatial | 1120 | 1073473 | 0 | 0 |
| Compatibility NTSC Spatial | 1300 | 1039057 | 0 | 0 |
| Compatibility PAL Original | 1120 | 1073473 | 0 | 0 |
| Hybrid PAL Spatial race | 3122 | 2992307 | 0 | 0 |
| Hybrid NTSC Spatial | 1300 | 1039057 | 0 | 0 |

All four spatial runs selected HRTF HQ. Pause intentionally flushed
queued audio, and frames still queued at shutdown are not claimed
audibly played. Compatibility spatial tests preceded the final
diagnostic-only PASS reporting/argument guard and modal recheck.
Hybrid PAL race: 2002 valid fields, input mask 31, 3680 presented
draws, 0 render errors; 48279153 native dispatches / 48279917 fetched
(not a speedup measure). Light 60 Hz render request, nearest, no motion:
58.245 draws/s and 49.361 guest fields/s in the recent window; existing
realtime criterion passed. No physical scanout/presentation timestamps
or 120 Hz qualification. Legacy sink plus requested spatial smoke
failed closed with the expected exit 5. The previous RC1 bitwise
capture validation remains documented separately.

Reproduce with authorized private resources, without publishing them:

    make build/InteractivePreviewHybridARK ARK_SOURCE=/path/to/kit MUSASHI=/path/to/musashi NATIVE_PROFILE=/private/profile.log
    DYLD_FRAMEWORK_PATH=/path/to/Sparkle build/InteractivePreviewHybridARK --spatial-audio-smoke-test --pal --windowed /private/reference.adf
    DYLD_FRAMEWORK_PATH=/path/to/Sparkle build/InteractivePreviewHybridARK --spatial-audio-smoke-test --realtime-race-test --pal --fps=60 --display-filter=nearest --no-smooth-motion --windowed /private/reference.adf

Only source and aggregate results belong in GitHub. No original audio,
ROM/ADF, native generated game code, private logs, or binaries included.

## Remaining release gates

Physical listening and route interruption tests, manual menu
activation/deactivation and 1P/2P, measured latency, Studio UI with EQ
and 24-band spectrum, recording/FLAC, authorized full soundtrack
mastering, iPadOS, consolidation with later Fusion and IE07 changes.
No appcast, stable branch, release or installed application change.
