# MG-02 — Native host worker qualification (2026-12-14)

Base: Lotus2Recomp ff95c4ec7484f10896489046c70503e5941667ba (isolated worktree), Musashi 313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd. No modifications to active Lotus Fusion, Save Studio, kit integration, main or Sparkle.

## Real hardware test

Apple M1 Pro / arm64. Built original reference preview core and new worker with clang, including -std=c11 -O2 -Wall -Wextra -Werror -pedantic for the worker. Existing linker alignment warning remains. No game-specific generated AOT code used; the reference backend executes original instructions via Musashi.

Private authorised reference ADF, never copied into this repository. `python3 trilogy/worker_test.py build/lotus2-worker /private/reference.adf --batches 160`: exit 0. Invalid image rejected, out-of-range input rejected, two fresh processes each completed the same 160 requests (8 fields requested per batch). Each valid final raster and all drained PCM bytes plus frame/step/cycle counters participated in the trace hash.

| Measurement | Both runs |
| --- | ---: |
| Emulated fields | 1280 |
| CPU loop steps | 17377759 |
| Modeled cycles | 181309440 |
| Batches with valid final image | 109 |
| Stereo PCM frames drained | 1226827 |

Trace SHA-256: a00d9e8ea4ac8c9ec322cf243cb64c10b328630bc1cb506e93730b4b5a817926 (matching). This is same-backend restart reproducibility, not independent original-hardware or native CPU parity. Intermediate video frames are not transferred for multi-field steps. No gameplay, real-time pacing, physical audio, GPU, HID, 2P, NTSC, save-state, or inter-title switching qualification. No public binary release.

## Remaining

Wire an application host to the worker or a future reentrant backend; qualify complete session teardown and stale-event gating at actual GPU/audio and input boundaries. Compare one-field outputs and independent reference checkpoints, including 1P/2P. Keep the existing app stable. Create Lotus I reference adapter next. See [manual](MANUAL.md).

## Embedded manual — edition 0.1.1

The documentation policy is English-only on GitHub. All six complete translations are private build inputs; no localized text or bundles are committed. Swift/AppKit reader and packaging self-tests passed on Apple M1 Pro (arm64): seven bundled editions, eight chapters each, rendering, search, persisted manual language, missing/invalid/unsupported locale fallback, unchanged technical examples, and strict deep ad-hoc signature verification. The local development app is a manual-only shell, not a playable release. The diagnostic worker and its previous results are unchanged. Independent linguistic review and manual visual checks are pending. See [embedded manual build and integration](manual-reader/README.md).

## MG-03A — Collection host and manual edition 0.1.2

2026-12-14, Apple M1 Pro arm64. Separate worktree and branch based on b9411df. Native Swift/AppKit collection, one qualified resource specification for Lotus II and two unavailable research entries. The reference worker was rebuilt from the existing preview core with Musashi 313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd. Existing linker alignment warning only. A supported resource is validated by exact size and SHA-256, copied privately with read-only permissions, then passed to an isolated process. The collection serializes all worker operations; the generation gate rejects stale events. A failed drain prevents replacement. I/O and shutdown are bounded; the boot probe is bounded to 160 requests and a 30-second inter-request deadline. No native game CPU claim.

The local signed development bundle includes the real reference worker and seven full offline manuals; no original game resources or synthetic test fixture. Package and self-test exit 0. Verified seven locales × eight chapters, rendering/search/preferences/fallback and matching code examples; native initial collection controls, raster conversion, actual subprocess fixtures with 12 repeated switches, rejected size/hash/unavailable titles preserving the current session, fresh state, stale generations, idempotent shutdown, malformed metadata, truncated data, frame/start timeout, handshake rejection, recovery, and a synthetic blocked-shutdown fixture. The real bundled worker rejected invalid synthetic media. The independent read-only ADF inventory passed synthetic DOS signature, boot checksum, unknown digest and size rejection tests. Strict deep ad-hoc signature verification passed.

No new original game execution: the former Lotus II reference ADF is unavailable at the inspected local location, and no separate Lotus I reference ADF was found in the inspected directories. Historical MG-02 real-game result remains valid. Lotus I/III adapters, actual inter-title switching, full races, live input/PCM playback, Metal pacing, save states, independent visual/linguistic review and signed update distribution are not qualified. The existing stable Lotus II app/feed and external Amiga data remain untouched. See [reference research](collection/REFERENCE-RESEARCH.md) and [collection build instructions](manual-reader/README.md).

## Shared Session Engine INT-06

See [native worker supervisor](session-supervisor/README.md) for actual process-level PAL/NTSC repeatability and fault recovery.

## INT-07 native collection host

See [ARK INT-07](collection/ARK-INT07.md) for shared supervisor integration, native real-worker restart qualification, package and manual self-tests.

## MG-03B — continuous reference preview and manual edition 0.1.3

2026-12-14. Isolated branch from the verified INT-07 host at 72d461a1cb6dbcba83d6c28cdb1a1967eead36ba, keeping the pinned shared ARK Session Engine and Musashi reference backend. The recovered private Lotus II ADF matches the original exact SHA-256. No original game data was committed or bundled.

LivePreview.swift implements a main-thread keyboard snapshot for two ports and one-outstanding-request nominal 50 fields/s PAL scheduling without a catch-up queue. Opposed directions cancel; pause/focus loss/help neutralize held keys, autorepeat cannot re-arm a neutralized key, and the worker serial queue and shared generation gate are retained. The collection shows the latest valid raster through AppKit; drains PCM without playback. The host preview is experimental, not a Metal renderer or a complete native recompilation.

Native M1 Pro qualification using check-ark.sh exited 0. Existing synthetic catalog/protocol/fault tests passed; the new live-control gate passed. Four actual reference sessions alternated PAL/NTSC twice, reproducing matching full payload/counter trace hashes within each mode (1280 fields each; PAL 109 valid image batches / 1226827 PCM frames, NTSC 100 / 1023071). The actual AppKit timer test reached boot field 1280, paused at 1380, resumed to 1400 and drained 115015 PCM frames during live requests; verified no field advancement while paused after the in-flight request drained, neutral keys, valid raster and clean worker stop. Keyboard state was programmatically exercised; no manual physical keyboard race or two-player race, display-rate measurement, audible audio or actual inter-title switch is claimed. Existing linker alignment warning only.

Seven complete eight-chapter manual editions updated to 0.1.3, retaining matching technical examples. English-only source documentation; private translated manuals are included at packaging. Lotus I and III remain pending authorized reference versions and adapters. Main, previous app builds, Sparkle and MiSTer storage untouched.

## IE13 — title-scoped visual library and adaptive collection (0.1.3)

See [IE13 qualification](collection/INTERFACE-IE13.md). Native package and seven-language manual self-tests, scoped archive import/export, Lotus II v2 visual-only extraction and existing subprocess regressions passed. The real packaged reference worker repeated the two matching 1280-field PAL traces from MG-02. No new playable title, live profile application, physical I/O or release.

## IE14 — D12 + title-scoped Visual Remote (0.1.4)

See [IE14 integration and qualification](collection/INTERFACE-IE14.md). The real collection gate passed four PAL/NTSC sessions, live pause/resume, drained Metal profile application, actual readback, preserved worker and field, last-raster redraw, stale generation rejection and fresh-session reset. No live audio or physical controller qualification.

## Demoscene pause OSD

See [pause overlay qualification](collection/PAUSE-OVERLAY.md) for the shared native overlay, generation-scoped Escape pause/resume and native test results.

## IE15 development build 0.1.5

15 December 2026 on an Apple Silicon Mac. [Setup and source pins](collection/INTERFACE-IE15.md).

- The shared kit regression suite passed, including Unicode limits, seven locales, one-shot search completion, controller rearming, notice priority and expiry. The eight shared render checks measure output dimensions only.
- The collection exercised two synthetic Apple extended-controller snapshots. Direction repeat, slow stick travel, chords, held confirm, page changes, disconnect, replacement, focus reset, catalog selection and keyboard focus passed. No physical gamepad was attached.
- The AppKit host rendered the keyboard, failed Apply and saved profile at 640x500 and 1040x720 points. A targeted review of Portuguese samples checked the keys and footer placement. This does not cover every language, font setting or physical display.
- Cancel preserved the prior query. Stale completions and out-of-date profile writes were rejected. A rejected display change produced an error with a persistent explanation. Real paused Metal readback passed for the mask, picture and filter. Profile capture via the keyboard, recall, favorites, cancel, raster restoration, unchanged worker and generation checks passed.
- Four independent 1,280-field runs matched within each mode. PAL produced 109 image batches and 1,226,827 drained PCM frames per run. NTSC produced 100 and 1,023,071. AppKit booted to field 1,280, paused at 1,380 and resumed to 1,400. Escape, neutral input, the pause overlay and clean stop passed. No sound was played.
- The arm64 development package passed strict deep ad-hoc signature verification, invalid-media rejection, seven offline manual tests and fallback checks. The linker warned about reducing common-section alignment from 32 to 16 KiB while linking the reference worker. Both worker checks and reference sessions passed with that warning.

Next, test a physical extended controller across focus changes and reconnects. Keep real gameplay input, audio output, other game adapters and release promotion separate.

## MG-03C — Live Stereo and manual edition 0.1.5

15 December 2026. Based on the [pause overlay](collection/PAUSE-OVERLAY.md) and [pinned kit sources](collection/LIVE-STEREO.md). The single-title app, main branch and update feed remain unchanged.

On Apple M1 Pro, the native test alternated PAL and NTSC twice and reproduced each mode's trace across fresh workers. Each pass covered 1,280 fields. PAL produced 109 image batches and 1,226,827 PCM frames. NTSC produced 100 image batches and 1,023,071 PCM frames.

The AppKit timer ran from field 1,280 to pause at 1,380 and resumed to 1,400. Two offline graphs reproduced 115,015 live stereo frames exactly in both channels, with zero padding, discarded or late frames in that run. Escape, neutral input, the Metal edit transaction, renderer retirement and stale generation checks passed. Another 15,360 synthetic stereo frames matched. Fault cases included queue exhaustion and an output change while filling.

A deterministic ten-minute timing model used 200 polls/s and a repeating 115,015 frames per 120 fields. At simulated consumption rates of 47,995, 48,000 and 48,005 frames/s, bounded host timing correction kept the queue between 1,637 and 2,875 frames after startup. The model consumed zero padding. With fixed 20 ms requests the same model needed 41,329, 44,329 and 47,328 padding frames respectively. This simulation assumes prompt worker replies. It cannot predict scheduling stalls, headphone latency or audible continuity on a Mac.

The arm64 development bundle passed deep strict ad-hoc signature verification. All seven private build inputs matched the bundled SHA-256 manifest and had eight chapters, offline search, direct stereo help and two matching technical examples. A stale edition, empty chapter and missing playback or recovery instructions failed the packaging check. The application contains no reference image or fixture. The Mac SDK reported deprecation warnings for existing audio APIs. The linker also reported the existing section alignment adjustment. No physical listening test, manual translation review by native speakers, physical controller validation or release was performed.

## Trilogy 0.1.6 — combined IE15 and MG-03C

15 December 2026 on an Apple Silicon Mac. [Sources, controls and reproducible checks](collection/IE15-STEREO.md).

- Both passes exercised four independent 1,280-field sessions. Repeated traces were identical within each timing mode. Each PAL run produced 109 image batches and 1,226,827 PCM frames. Each NTSC run produced 100 and 1,023,071.
- The separate AppKit boot probe is bounded by 160 eight-field batches or 30 seconds. On the first run it stopped at field 1,232 with a valid image. The test paused at 1,332, resumed through 1,352 and reached 1,372 after the editor. Offline output matched 134,185 stereo frames across three distinct audio graphs. The field count and audio comparison counter stayed fixed during the edit. The presenter retained the applied settings.
- The same binary repeated the test with no deadline change. Its probe reached field 1,280, paused at 1,380, resumed to 1,400 and reached 1,420 after the editor. All 134,184 stereo frames matched their live source. The two AppKit runs started live playback at different fields. Each comparison uses its own worker output.
- Independent offline fixtures matched 15,360 stereo frames and exercised stale tickets, simulated output changes, overflow, mute and recovery. Each ten-minute simulation at 47,995, 48,000 and 48,005 frames/s reported zero missing frames with clock correction enabled. These are synthetic timings.
- Apple controller snapshots, neutral gating, stale profile rejection, six offscreen editor views, visual readback, both pause and resume boundaries, clean restart and rejection of old frames passed. No physical gamepad, speaker, headphones or output switching was tested.
- All seven manuals passed chapter, search, language, fallback, stereo help and packaging checks. The ZIP was extracted into a fresh directory. Its arm64 app matched the original files, all seven manual hashes matched the private inputs, and strict signature verification plus the extracted app's self-test passed. The app is signed ad hoc for local testing.
- The macOS 27 SDK warned about deprecated AVFoundation calls in the pinned kit. The linker reduced common-section alignment from 32 to 16 KiB for the reference worker. Both warnings remain open.

Before release, check the real output during editor transitions and device changes, and use a physical controller to verify focus on a TV. The two other title adapters are still unavailable.

## Copper pause panel, 15 December 2026

MG-03C, D12 and IE14 with [AmigaRecompKit 114ca5b](https://github.com/RetroShopPT/AmigaRecompKit/commit/114ca5b42d7f786a7df0377936c57d7fa2617c16). The shared interface suite passed including 224 native bitmap renders. Run the two [collection checks](collection/PAUSE-OVERLAY.md) on an Apple Silicon Mac with the pinned sources and private inputs.

The collection test intentionally pauses during a request. An additional Escape during that boundary and repeated key events must leave the session paused. The test checks the panel's position above the renderer, frame bounds, final submitted field, neutral controls on both ports, frozen counter, retired audio, explicit resume and replacement. The diagnostic uses local AppKit events with a temporary Portuguese preference domain.

| Presentation | Boot field | Paused field | Field after resume | Matched stereo frames | Late frames excluded |
| --- | ---: | ---: | ---: | ---: | ---: |
| Standard | 1104 | 1205 | 1225 | 115015 | 958 |
| Big Picture | 1280 | 1382 | 1402 | 115974 | 958 |

Field counts depend on host scheduling. Each run also passed four alternating 1,280-field PAL and NTSC reference sessions, the paused Metal settings transaction, stale raster rejection, worker restart and clean shutdown. The signed arm64 development package passed strict verification. All seven manual editions matched their SHA-256 manifest and passed the reader tests.

The build still emits the existing linker alignment and audio API deprecation warnings. Testing used offline PCM and local event objects. Physical keyboard delivery, listening, controllers and display latency remain unverified. Next, check a physical Escape key and the last visible frame on a TV with speakers. The installed application and update feed remain unchanged.

## Trilogy 0.1.7 (7) — IE16, Copper pause and MG-03C

15 December 2026 on an Apple M1 Pro, arm64, macOS 27.3. [Reproduction steps and revisions](collection/INTERFACE-IE16.md).

Both layouts passed the functional checks. Neither sample sustained the nominal 50 fields/s. Each run compared four independent 1,280-field sessions in alternating PAL and NTSC order. Repetitions matched within each mode. The test checks video, stereo PCM and execution results, then restarts the worker for the live window exercise.

| Layout | Live fields sampled | Fields/s | p95 gap (ms) | Gaps >30 ms | Progress refreshes | Boot field | Paused | Resumed | End field | Matched stereo frames |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Standard | 100 | 13.59 | 168.06 | 58 | 30 | 728 | 829 | 849 | 869 | 134184 |
| Big Picture | 100 | 27.35 | 106.60 | 25 | 16 | 1280 | 1381 | 1401 | 1421 | 134183 |

These short samples measure deliveries to the host on a shared development Mac. A snapshot taken between the Standard sample and the Big Picture sample showed seven Swift compiler processes and two reference workers on ten logical CPUs. These runs cannot establish a speedup or a cost difference between layouts. The boot probe is time bounded. The nominal request rate is 50 fields/s. The first live segment excludes pauses. Later columns show field counters through the rest of the exercise. The final column counts exact two-channel PCM frames over three offline audio graphs. Hardware audio latency, display refresh cadence and sustained performance remain unmeasured.

- Escape preserved the last valid field, ignored repeats and early resume attempts, cleared input and retired queued audio. Resume started a new graph. The drained Metal transaction preserved the worker and restored the last raster. Shutdown and restart rejected stale frames.
- Two synthetic Apple controllers covered navigation, held A/B, page changes, disconnects and reconnects. Save, rename, duplicate correction, stale callbacks, stale deletion, external library writes and a disappearing renderer all passed. The presenter read back a recalled three-setting profile after a cancelled duplicate.
- Eight AppKit captures covered search, failed apply, saved profile and duplicate entry at 640 × 500 and 1040 × 720 points. A visual check of the smaller profile and conflict screens found the action controls accessible.
- The synthetic audio clock tests at 47,995, 48,000 and 48,005 frames/s reported zero missing frames with adaptive correction. The package rejected swapped kit inputs. The local ad hoc signature and self-tests passed after ZIP extraction. Each of the seven manuals matched its SHA-256 digest.
- The linker reduced common-section alignment from 32,768 to 16,384 bytes. The SDK warned about deprecated AVFoundation connection and audio unit APIs. These warnings remain open. No physical gamepad, speaker, headphone or output-switch test was performed. No stable release, updater entry or installation was made.

## Trilogy 0.1.8 Live (8) — delivery timing and three-way integration

15 December 2026 on an Apple M1 Pro running macOS 27.3. [Source revisions, controls and reproducible comparison](collection/LIVE-018.md). The development identifier ends in `live018.qualification`. The app and its manuals are independent of other 0.1.8 builds.

The two short comparisons used the same optimized qualification executable. In Standard, the number of delivery gaps longer than 30 ms fell from 28 to 7. In Big Picture it fell from 17 to 3. Combined, 45 of 998 gaps exceeded 30 ms with polling and 10 of 998 did so with Dispatch. The longer Dispatch run averaged **47.27 fields/s**, below the nominal 50 fields/s. It had 110 long gaps out of 2,999. This remains an experimental build.

| Layout | Timer | Fields | Fields/s | Delivery p95, ms | Gaps >30 ms | Callbacks | Request p95, ms | Service p95, ms | Handoff p95, ms | Stereo frames matched |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Standard | dispatch | 500 | 49.99 | 22.52 | 7 | 501 | 20.68 | 7.83 | 0.13 | 517568 |
| Standard | polling | 500 | 49.51 | 30.45 | 28 | 836 | 29.53 | 7.47 | 0.12 | 517568 |
| Big Picture | polling | 500 | 49.90 | 29.44 | 17 | 886 | 29.54 | 6.78 | 0.08 | 517568 |
| Big Picture | dispatch | 500 | 50.11 | 22.57 | 3 | 501 | 20.28 | 9.08 | 0.16 | 517568 |
| Standard | dispatch | 3000 | 47.27 | 27.17 | 110 | 3001 | 23.41 | 16.77 | 0.24 | 2913713 |

The Mac was running other builds during parts of the sequence. A timing sample measures host delivery, which differs from display scanout. The test pauses as soon as the next request is outstanding after the target count. The stereo column includes two subsequent resume segments. The PCM verifier runs offline and drains samples on demand. No hardware route switch, listening test, physical controller or full race was qualified. Longer runs under controlled load are needed.

### Selection and regression checks

- A recheck of 0.1.7 IE16 in Standard reached 50.52 fields/s across 100 fields with a 29.63 ms p95. This was a shorter run under a different load than the earlier results. An intermediate one-shot AppKit timer delivered only 25.24 and 25.75 fields/s in the two layouts. That design was discarded. The final package uses the monotonic timer. The 5 ms comparison mode is restricted to the test executable.
- The five final runs each started four 1,280-field reference sessions. Alternating PAL and NTSC results matched within each mode. Two synthetic gamepads exercised the input selector, held controls, disconnection, replacement and the neutral return to play. Both pause actions, the attached studio sheet and the worker restart checks passed. The previous renderer and audio tickets could not affect the new session.
- The paused Metal test verified mask, preset, filter, duplicate correction and profile recall. Eight synthetic AppKit captures covered four editor states at two sizes. Stereo comparisons covered both channels across three graphs per run. Synthetic output clocks of 47,995, 48,000 and 48,005 frames/s reported no missing frames with clock correction enabled.
- Both mixed kit inputs and an obsolete manual edition were rejected. After ZIP extraction the ad hoc signature and the app self-test passed. The seven offline manuals matched their input SHA-256 values. The test-only polling selector was absent from the packaged executable.
- The linker reduced common-section alignment from 32,768 to 16,384 bytes. The SDK still warns about the shared audio connection and audio unit APIs. This checkpoint does not change the default branch, installed app or updater.

## 0.1.9 Live (9) · Paused checkpoint · 15 December 2026

Apple M1 Pro. The two display modes were exercised before the COLOR00 change. Their 3,000-field runs both returned only 2,159 complete rasters. Standard measured 50.01 fields/s with two delivery intervals over 30 ms. Big Picture measured 49.79 with seven. A fresh 0.1.8 Standard run measured 47.68 with 55. Machine load varied. The window visibility flag was clear throughout these longer image samples and many presentation callbacks returned zero. Do not infer sustained visible frame rates from those numbers.

| PAL capture over 3,000 fields | Prior path | With COLOR00 |
| --- | ---: | ---: |
| Complete images | 2,159 | 3,000 |
| Partial images | 753 | 0 |
| Empty images | 88 | 0 |
| Longest incomplete run | 841 | 0 |
| Rendered rows | 576,376 | 600,000 |

The standalone audit attributed the 23,624 missing rows to zero active planes. The new path filled exactly that many background rows. A paired run compared the signed 0.1.8 Live worker with the worker extracted from the 0.1.9 Live ZIP. All 2,159 existing live images were byte-identical and 841 more were available. PCM and timing metadata agreed through 1,280 boot fields and 3,000 live fields, including 2,875,375 stereo frames during the latter. The aggregate runs preceded the additional coverage assertion and comparison timeout. The final wrappers still need a clean rerun.

The C unit suite passed including COLOR00, palette changes, buffer bounds and DMA continuity. The arm64 app and worker passed strict ad hoc signature verification and the restored app passed 25 self-test checks. The seven manual files matched their inputs and hashes across 56 chapters. The checker rejected seven malformed variants per language. The ZIP SHA-256 is `a5cdb3766ed3268a06e96a1485bfd10409f96216023a3bf36f0df134c184c08b`.

The owner paused the final Standard window run after the renderer change. Final display timing, Big Picture, clock drift, silent output, audible listening and physical controllers remain open. No extended gamepads were detected. An isolated attempt to verify a patch against Integrated did not find the new object target in its extracted tree. Keep that patch out of the verified build. The linker alignment and audio SDK deprecation warnings remain. See [instructions](collection/LIVE-019.md).

## 0.1.9 Live · Resumed verification on 15 December 2026

The original 8f08f70 application and helper are unchanged. Standard and Big Picture first returned all 3,000 images each. The command-line host reported the window visibility flag absent for every field. The initial runs confirmed 809 and 2,439 presentations, respectively. A separate AppKit window probe reproduced a stale visibility flag. Servicing queued AppKit events updated the flag. The revised qualification host completes AppKit startup and dispatches framework events during its nested waits. No keyboard or mouse events are synthesized by this change.

### Repeat with the revised test host

| Layout | Host fields/s | Delivery p95, ms | Intervals over 30 ms | Visibility flag absent | Submitted | Presented | Zero timestamps | Matched stereo frames |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Standard | 49.09 | 25.06 | 74 | 307 | 3000 | 2687 | 313 | 2913713 |
| Big Picture | 47.38 | 26.14 | 99 | 159 | 3000 | 2836 | 164 | 2913713 |

The first revised Standard run had 313 zero timestamps, of which 307 corresponded to images delivered without the visibility flag. Big Picture had 164 zero timestamps, including 159 such images. The checker correctly rejected these samples for the strict visibility test. A further attempt stalled in the wait loop and was stopped without a score. A fully visible pair is still pending.

Each run supplied 3,000 complete images and passed pause, simulated two-port input, profile restoration, stale generation rejection and restart. Four 1,280-field PAL and NTSC runs preceded each sample. Host delivery, Metal timestamps and physical display latency are separate measurements. Load varied, including concurrent offline comparisons during Standard. Use [the coverage checker](collection/LIVE-019.md#verify-the-measurement-window) for the two logs. It rejected a prior 2,159-image log and the original visibility samples in strict mode.

### Renderer and compatibility

The final audit scripts reproduced 2,159 complete, 753 partial and 88 empty fields before the change. With the background path, all 600,000 rows rendered, including 23,624 COLOR00 rows. The paired signed workers preserved all 2,159 earlier images, recovered 841 and matched 2,875,375 live stereo frames. Timing metadata and PCM matched over 4,280 fields. The isolated patch applied to a detached checkout of Integrated a207957. The C unit suite passed and its collection object matched the Live object byte for byte. This check covers the shared renderer only. Integrated and main were left untouched.

### Audio continuity remains open

The ten-minute timing models at 47,995, 48,000 and 48,005 frames/s reported zero missing frames with clock correction. The separate default-device test used zero-valued stereo at 48 kHz. Each trial accounted for all 383,382 submitted frames across two graphs.

| Trial | Longest submission interval, ms | Padding, stereo frames | Total silence added, ms | Exit |
| --- | ---: | ---: | ---: | ---: |
| 1 | 68.97 | 3,508 | 73.08 | 3 |
| 2 | 64.92 | 5,150 | 107.29 | 3 |
| 3 | 30.31 | 0 | 0 | 0 |

Both continuity failures occurred during the first 300-field segment. The later 100-field segments had zero padding. These are aggregate durations, which may span multiple gaps. No physical gamepads were detected. An audible listening test and physical controller checks remain pending. Keep stereo opt-in. Repeat with timestamped queue depth and output callbacks before changing the buffering policy.
