# Paula HD Engine 1.0 RC5 — output routing in Fusion

14 December 2026. Private source-only qualification candidate, based
on the RC4 Fusion frontend b9b9bd3f47e5806641675f49433f92af3266f879
and pinned engine 28c7688975d06f1210d6b4435a0f081211b1162a.
The reusable route catalogue, latency diagnostics and device selection
remain in AmigaRecompKit. No changes to stable, guest timing, original
PCM, update channels or installed applications.

## Operation

Open Audio > Paula HD Engine — Studio. Refresh lists the current
Core Audio output devices. Select System default or a listed device,
pause the game and stop any active capture, then Apply. The host
rebuilds the stopped audio graph and verifies the selected route
before and after startup. The selection applies to this session only;
it never changes the system default or system volume. It preserves
the existing audio profile and the applied EQ (not an unapplied
draft). HRTF remains stereo-only and requires explicit headphone
intent. A reported channel count is not a verified speaker map.

On a failed enhanced or explicit-route restart, the host attempts
Original on the system default and reports failure if that also
fails. Route invalidation is detected through the engine configuration
notification. Pause or profile changes intentionally flush queued
audio; seamless switching is not claimed.

The panel reports actual route, format, buffer frames, device latency
frames, safety offset, I/O presentation latency, queue duration and
queue limit. Unknown properties remain unknown. Queue accounting is
based on scheduled guest PCM at 48 kHz. Reported latencies may overlap
and must not be added as a physical measurement.

## Validation

Native M1 Pro, macOS 27.3. Reusable route test passed: two output
devices enumerated, invalid ID rejected, explicit assignment of the
already-default device to a stopped private engine and readback
passed. System default unchanged. The stopped engine reported
48000 Hz stereo, 512 buffer frames, presentationLatency 1.458333 ms.
The 2880/5760-frame queue converts to 60/120 ms.

Pinned check-fusion.sh and all eight application self-test groups
passed. Private muted Hybrid game qualification:

| Mode | Guest fields | Processed PCM frames | Route readings | Core drops/rejects/errors |
| --- | ---: | ---: | ---: | ---: |
| Digital HD PAL | 1120 | 1073473 | 87 | 0/0/0 |
| Digital HD NTSC | 1300 | 1039057 | 83 | 0/0/0 |
| Spatial HRTF HQ PAL | 1120 | 1073473 | n/a | 0/0/0 |

PAL and NTSC Digital HD used explicit local selection of the existing
system default device; readback and unchanged default passed. Final
sampled queue durations 79.854167 and 66.604167 ms, limit 120 ms;
presentation latency report 1.458333 ms in both. Capture remained
exact: 766766 + 639419 stereo frames and 5624740 RAW4 samples in
total. HRTF RAW4 alignment and pause/resume passed. All exits zero.
Intentional pause flushes and final queued frames are not claimed
audibly played. The original fixture and audio stay private.

No different device was selected in the automated tests. Manual UI
interaction, actual route changes/unplugging, verified recovery
on physical hardware, loopback latency, listening tests and discrete
surround remain release gates. The 30-second capture, native FLAC
mastering, Original/Digital HD/HRTF and existing offline manuals
remain compatible; the multilingual catalogue requires revision
before release. No iPadOS or installed application change.
