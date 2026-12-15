# Ultimate Lotus 2 — Integration checkpoint INT-01 (14 December 2026)

[RC7 reset diagnosis and final 600 fields](PAULA-HD-RC7-RECHECK.md#reset-diagnosis) · 15 December 2026. Compare the host image-validity flag with pacing resets and independent field timing.

[RC7 post-resume visibility and Metal timing](PAULA-HD-RC7-RECHECK.md#post-resume-evidence) · 15 December 2026. A visible final sample can hide earlier occlusion.

[Paula HD RC7 race recheck](PAULA-HD-RC7-RECHECK.md) · 15 December 2026. Compare the muted 0.29 and 0.35 runs with RC1, including cadence, window visibility and queue accounting. Experimental only.

Ultimate Lotus 2 is the integration application for the reusable AmigaRecompKit engines. The term Fusion here is a working branch label, not a product rename or a release. Preserve main 0.26 and the independently maintained engine branches. No generated game code, ROMs, ADFs, proprietary assets, profiles, binaries, or private logs may be published.

## Pinned baseline and incoming candidates

| Component | Source checkpoint | Integration state |
| --- | --- | --- |
| Lotus 0.26 stable | `8fca5e4d5ae2a3c894ad887a386a1918c7032f95` | Unchanged |
| Display Engine D5 | `1815d4aab25e713ab7a87dfb64576cf2c94d7f0e` | Baseline, includes D1–D5, INT-01, SAGA R4 experiments and GPA source |
| GPA Lotus branch | `53d973e283cc3aa08aefcb0d51ff058405b57d25` | Rebased source in baseline; physical device unqualified |
| Interface Engine IE03 | `aed3123d5e26ebe66cee4492dc230cc6ac159307` | Incoming, not merged |
| AmigaRecompKit NEO68K research | `8d114e788fd4473a542f7b1bc4f3a5befde418da` | Incoming; current hybrid remains guarded Musashi/AOT |
| AmigaRecompKit Controller Engine Dev 5 | `a482879fce7e1122c3cc5ede0fe27a0968afb17c` | Incoming, not merged |
| AmigaRecompKit Paula HD 0.8 | `3c96a19b10efda2743b478de88fde76930aa1ac2` | Incoming, not merged |

## Native qualification

On Apple M1 Pro, macOS 27.3 and Xcode macOS 27.2 SDK: `make display-engine-check` passed including 49,248 ARM64 NEON comparison cases; `make display-rtg-metal-check` passed after using the Swift Metal `parent` property (the Objective-C `parentTexture` spelling is unavailable). Includes 57 D4 GPU cases, D5 overlapping RTG pool tests and 10 RTG Metal cases. Full `make preview-hybrid-check` passed with pinned Musashi 313ebf1, the existing private expanded MOVEM profile, and existing Sparkle 2.10.1. The configuration test initially trapped because its expected update count omitted the reset callback; counts corrected to fourteen edits plus reset, then full reset (40 total). All six synthetic test modes pass, including the native AppKit editor, display pool (24 frames/two allocations), offline AVAudioEngine, GPA/HID report parsing and update policy. No actual gameplay, sound fidelity, physical HID, new CPU/Paula integration or full native recompilation is implied. macOS 27 AVAudioEngine deprecation and linker alignment warnings remain.

## Next merge gates

IE03 and D5 both descend from 0.26; a merge-tree dry run identified conflicts in Makefile, CRTDisplay.swift, ConfigurationWindow.swift, GameArchive.swift, GameConfiguration.swift, Info-Hybrid.plist and InteractivePreview.swift. Reconcile both implementations rather than replacing either: preserve display controls and telemetry, reader/showcase, controller navigation, isolated preferences and disabled experimental update channels. Validate both portable suites and native AppKit/Metal. Then wire the Controller Dev 5 host identity/policy, Paula HD with original PCM bypass and route negotiation, and NEO68K with guarded CPU/timing comparisons. Require separate real-game 1P/2P, controller and audio tests before release. Do not equate render refresh with guest FPS, experimental SAGA/RTG with a guest driver, or compiled kernels with performance improvements. Keep stable updater feed unchanged.

## INT-02 — Interface Engine IE03 + D5, 14 December 2026

Merged IE03 `aed3123d5e26ebe66cee4492dc230cc6ac159307` into the native-qualified INT-01 `81c26908d1bc372030ac36b7060a50f8c742b9cb`. Reconciled all seven conflicts. Preserve D5 renderer/lease management, CRT profiles, SAGA R4 research settings, GPA, high refresh, diagnostics and the native test assertions. Adopt IE03 reusable interface, six-module entry-snapshot dashboard, controller navigation/release gate, Showcase, private gameplay capture, press archive, native PDF/ImageIO reader and themes. Compile both source sets and ImageIO; link the D5 comparison kernel. Use an isolated INT-02 app/preferences identity, leave updates disabled, stable 0.26 and INT-01 intact. The dashboard distinguishes supported source features from active OCS; no new CPU scheduler, Paula HD or Controller Dev 5 integration implied.

Fixed an independent Makefile cache defect: switching NATIVE_PROFILE to an older-mtime file previously reused an incompatible cached native_generated.h. Atomic temporary generation with byte comparison avoids stale AOT and unnecessary recompiles. Verified private old→expanded→unchanged→old profile transitions and mtime preservation for identical output. Source candidate produces 8,725 private AOT sites for the expanded MOVEM reference profile; generated code is excluded from Git.

### Native validation on Apple M1 Pro

- `sh interface/validation/check_portable.sh .` PASS: 66,189 interface, 17,534 dashboard, 814,687 interaction assertions; archive reader, showcase, GPA, high-refresh, timeline and combined D5/IE03 configuration also passed.
- `make display-engine-check display-rtg-metal-check` PASS: 49,248 ARM64 NEON comparison cases, 24,000 D5 pool operations, D4 GPU parity, RTG and SAGA GPU test path.
- `make preview-hybrid-check` PASS before and after the profile correction: native AppKit pages, controller navigation, PDFKit/ImageIO, configuration, updates, input, Metal, audio and HID. Existing macOS 27 audio API deprecation/linker warnings and an invalid-PDF fixture diagnostic are not failures.
- Packaged and ad-hoc code-signature verified local app `build/Ultimate Lotus 2 — Interface Studio INT-02.app`, bundle ID `com.retroshoppt.ultimatelotus2.studio.int02`. No ADF bundled or binary published. Private game data selected at runtime.
- Actual private reference ADF scripted race smoke passed twice. Expanded profile final: frame 3128, valid 2008, presented 391, render errors 0, all five input bits, PCM 2998058/nonzero 2283572/drops 0, native 48369142 / fetched 48369906 (~99.9984% dynamic dispatch share for this trace). Previous 667-site build: identical observed frame/presentation/PCM counters, native 7157188 / 48369906. No bitwise equivalence of final memory or sound asserted, no benchmark or complete manual race, no physical USB/rumble or audible quality claim. The 8725-site build passed exit 0. Separate real 1P/2P, sustained pacing and physical validation remain required.

Next: inspect and reconcile newly available Display D6 (`5030c53`), then Controller Engine Dev 5, Paula HD and NEO68K candidates with the current integration branch. Keep each subsequent integration atomic and qualified. Latest engine branches may change independently; pin and verify before merging. Do not publish private assets, generated game code or app.

## Distribution decision — single progressive version to 1.0 (14 December 2026)

One distributed Ultimate Lotus 2 application, one monotonically increasing version/build sequence (0.26 → 0.27 → 0.28 → … → 1.0), one application identity/preferences domain and one signed private Sparkle appcast. No parallel Stable/Experimental/Development channels. INT-xx and engine branches are internal integration/qualification checkpoints only, not separate distributed editions. Retain prior commits and private recovery archives; do not delete the previous working build.

Sparkle 2.10.1 is linked; INT-02 still deliberately disables updating and has an isolated identity. The private Updates folder contains earlier 0.23/0.24 packages and appcast; the current local appcast could not be read, and current end-to-end download/install is not verified. Do not promote INT-02 or alter the active feed until identity and signature compatibility, preferences migration, signed Ed25519 archive, actual download and installation-on-quit have passed. Respect user update preferences and never interrupt a race. Keep binaries, ADFs, ROMs, generated game code and private resources out of public GitHub.

Resume from qualified INT-02 commit `25b2d2853a31c0bdd8f4eb510b69a24683879bfb`. Integrate latest pinned Display D6, Controller Dev 5, Paula HD and NEO68K, validate 1P/2P, sustained pacing and physical controllers/audio, then consolidate the single updater for the next qualified numbered build. No new application build, release or feed change is made by this documentation-only checkpoint.

## INT-03 — 0.27 qualification, Interface IE04 + Display D7 (14 December 2026)

Integrate IE04 `ea4ab1efb53fa305ab60338e2836f26d628633cf` and Display D7 `2fd30fa269bf8581824e94c092aedbac2fba9f99` (including D6) over INT-02 `6e15ac8c98f99b79d099466ebd97e965d3cf9e4a`. Preserve IE03 dashboard/archive/showcase, controller mapping, SAGA R4 research, D5 texture leases and corrected AOT generation. Reconcile all merge conflicts, both source lists, native callback counts and portable test dependencies. Add IE04 transactional F1 Quick Settings with pause ownership, Apply/Cancel and release gate. D6 adaptive spatial quality, separable filtering and SDR phosphor glow; D7 optional EDR, postprocess bloom, motion shader and drawable pacing. Add five persistent launch-only D7 controls in Studio, tolerant decoding, safe off defaults and profile isolation. Restart required to apply these settings, and launch environment overrides remain available for testing; no live drawable-format toggling. The 0.27/27 package uses isolated internal qualification identity `com.retroshoppt.ultimatelotus2.studio.int03`; this is not a second distributed edition. Sparkle and stable release feed remain disabled/unchanged until single-app identity, signing, migration, downloads and installation are qualified. No ADF or ROM bundled.

### Native validation

Apple M1 Pro / macOS 27.3: `preview-hybrid-check` PASS both before and after the persistent settings addition, including the native IE04 overlay Apply/Cancel, the expected total of 48 configuration callbacks at the final reset, PDFKit/ImageIO, AVAudioEngine, HID and Metal. `display-engine-check` and portable IE suite PASS after final settings; 49,248 ARM64 NEON comparison cases, 61,740 adaptive quality decisions, 43,320 D6 filter cases, 58,044 IE04 quick-settings assertions, legacy/malformed preference and CRT-profile isolation checks. `display-ocs-metal-check`, `display-d7-check`, `display-rtg-metal-check` PASS on merged source before the preferences-only addition: 82,944 D7 channel comparisons (SDR max channel error 1, EDR 0.002108), 48,384/48,384 motion midpoint pixels, 114 D4/D6 GPU filter cases, 10 RTG Metal cases. Prior D7 drawable probe did not qualify stable 120 Hz; no physical HDR or game FPS claim. Final build motion synthetic median GPU times reference/deferred in ms: bicubic 0.7146/0.4014, Lanczos2 0.8146/0.4766, Lanczos3 1.2325/0.6463. Not a game benchmark. Existing macOS 27 audio/linker warnings and invalid PDF fixture diagnostic remain.

Final local app `build/Ultimate Lotus 2 — 0.27 Qualification.app`, version 0.27 build 27, ad-hoc signature verified. Three private reference ADF scripted race smokes exit 0: classic; D7 environment requesting EDR, Bloom 0.45, radius 2, motion and pacing; D7 plus PAL-accurate NTSC Enhanced and explicit Smooth Motion. All report frame 3128, valid 2008, presented 391, errors 0, input flags 31, PCM 2998058/nonzero 2283572/drops 0, native 48369142 / fetched 48369906 (~99.9984% dynamic dispatch share of this sequence). These are accelerated scripted checks, not bitwise RAM/audio equivalence, sustained frame pacing, measured physical EDR, a completed manual race or 2P/device validation. Newer NEO68K, Paula HD 0.8 and Controller Dev 5 remain separate candidates. Next: integrate and qualify those engines, test real 1P/2P, controller and audio, then migrate to the single distributed app identity/updater and publish only a qualified numbered build. No updater feed or public release changed.

## INT-03 + Display D8 — isolated qualification (14 December 2026)

Based on INT-03 f62e79ff9c4a615b5fad5286d5cd31f9f29300f1 and Display D8
9697846416f91663f7dc752ec2fc2d16049f3622; reusable AmigaRecompKit D8
821fc22f407ae5422b8636e19b15bdb5132be661. Reconciled two conflicts:
shared DisplayD7.swift matches D8 exactly, and host launch settings retain
INT-03's persistent D7 values plus D8 half-bloom/scratch-reuse booleans.
New Studio controls default off, apply next launch, preserve CRT profiles
and existing F1 IE04 transactional semantics. Internal isolated
preferences namespace only; still the 0.27 qualification sequence.
No new distributed version, install, updater feed or changes to main/INT-03.

M1 Pro: display-engine-check and preview-hybrid-check PASS (including
IE04 native overlay, AppKit editor, input, Metal, audio offline, HID and
update policy). D7/D8 preferences migration/malformed decoding, isolation
and reset with 50 callbacks at final defaults PASS. D8 actual Presenter
SDR/EDR/mask regression PASS. Standalone D8 and reusable kit native
checks pass; see DISPLAY-ENGINE-D8.md for precise benchmark results.
Existing private 8725-site AOT profile and Sparkle 2.10.1 used; generated
files, ROM/ADF and private logs excluded. Audio API and linker warnings
and expected invalid PDF diagnostic unchanged.

Private accelerated race smoke with EDR requested, Bloom 0.45, radius 2,
D7 motion/pacing, D8 half-resolution bloom and scratch reuse, NTSC
Enhanced, Smooth Motion, adaptive queue, exact reuse, requested 120 Hz:
exit 0; frame 3128, valid 2008, presented 391, render errors 0,
all five input bits, PCM 2998058/nonzero 2283572/drops 0,
native 48369142 / fetched 48369906. Counters match prior INT-03
smokes, not proof of bitwise equivalence or sustained scanout cadence.
Synthetic real display pacing met p95 8.33 ms at all three queue
depths, but no sustained live gameplay, physical HDR or 2P qualification.
Use depth 2 as initial evaluation, no automatic policy change.

Next: bring newer NEO68K, Paula HD and Controller Engine candidates into
the same integration line, independently pinned and qualified. User-owned
MiSTer mask path remains explicit (no persistent file picker or bundled
assets); iPadOS, sustained adaptive quality/pacing, real 1P/2P, physical
HID/audio and final single-app release gates remain pending.

## Save & Backup Engine / Trainer Engine / Manual — 14 December 2026

Integration candidate based on qualified D8/IE04 checkpoint `ff95c4ec7484f10896489046c70503e5941667ba`, isolated from a concurrently modified checkout. Canonical reusable modules are maintained in AmigaRecompKit (`a2cb72f4da61c8c4858178bea7489590da609f91`); the Lotus adapter consumes a pinned identical BackupEngine.swift source until the shared dependency is consolidated. The Save & Backup menu supports manual settings backups, validated restore with pre-restore recovery copy, local history and best-effort changed-settings backup on normal exit. No guest RAM save state, cloud sync, actual game trainer or profile addresses yet. The kit trainer transaction is tested only on synthetic guest RAM. Backups exclude ADFs, ROMs, imported media and unrelated preferences; SHA-256 is integrity, not authentication/encryption.

At the original Save Studio checkpoint, the initial Portuguese manual was bundled as offline HTML and opened in the default browser. That policy and implementation are superseded by the English-only GitHub source and built-in multilingual reader described below. Keep historical checkpoints intact.

Full `preview-hybrid-check` passed twice on M1 Pro with expanded private AOT profile, including new backup roundtrip/integrity/size/schema/symlink/restore tests, D8 Metal, IE04 quick settings, controller mapping, offline audio and HID. Manual HTML generated and bundled; app ad hoc signature and absence of bundled ADF verified. Manual UI click/visual appearance, actual interactive restore, shutdown backup, physical controls and new race validation remain untested. Existing SDK warnings remain. No release published.

## English-only GitHub manual and private multilingual app reader — 14 December 2026

User decision: GitHub contains only the official English manual and English documentation. Complete translations are private application build inputs, not committed to the repository. The active integration tree replaces the previous Portuguese source with `docs/manual/Manual-EN.md`; historical Git commits and branches are preserved. Source-only builds include English. Private packages include English, Portuguese (Portugal), Spanish, French, Italian and German, each with all 13 chapters and three reference tables. The translation manifest binds each source hash to the English revision. Packaging checks complete chapter sequence and key operational topics, and generates a SHA-256 verified offline catalogue. Translation drafts were authored during this integration; they have not received an independent linguistic review.

`Help > User Manual…` opens a native AppKit window with a local WebKit reader, remembered language, chapter index, text search and bounded zoom. No Internet is required; JavaScript and remote resource loading are disabled. Deliberate clicks on known GitHub references may open the browser. The game remains paused while the reader is open, and manual resume requires Esc; input is reset at the return boundary. The reader does not depend on original game artwork or scans.

Apple M1 Pro qualification: English-only and six-language Python generation and integrity tests PASS, full `preview-hybrid-check` PASS, app package and ad hoc signature verified, no ADF bundled. Actual WebKit load, search for the external-mask setting, zoom and reset passed in all six languages via `--manual-reader-test`. No new full race, physical device, human translation review or manual interactive UX qualification is claimed. Sparkle and stable release remain unchanged; race save states and real-game trainers are still unavailable. Keep English and every private translation aligned whenever user-facing features change.

## INT-03 + Display D9 — adaptive bloom and session boundary (14 December 2026)

Based on INT-03 + D8 ff95c4ec7484f10896489046c70503e5941667ba,
Lotus D9 95a0d2beb2c9f725218c9c89b25588cec4c100f6, reusable kit D9
0bea664eb3898fa202258866ec438ffe6585de91. Independent qualification
branch; no changes to the ongoing INT-04, main, distributed release or
Sparkle feed. Studio adds a persistent launch-only adaptive bloom
toggle, off by default, preserving D7/D8 preferences and CRT profiles.
See DISPLAY-ENGINE-D9.md for generation-safe session contract and
GPU-budget policy. The host must still wire the contract into the
Trilogy adapter coordinator; no actual multigame transition tested.

Native M1 Pro: display-engine-check, display-d9-check and the full
preview-hybrid-check passed, including 51 final reset callbacks,
native IE04 overlay, OCS black reset/new generation, input, audio,
HID, NEON and previous Metal regressions. Reusable kit D7/D8/D9
and RTG suite passed. Final diagnostic-only wording change distinguishes
zero presentation timestamps from confirmed dropped frames; D7/D9
tests rerun on the standalone source. No physics or guest timing change.

Realtime tests on private reference ADF, existing Hybrid/AOT and
muted host audio. Heavy profile: enhanced timing, requested 120 Hz,
Lanczos3, EDR, full bloom 0.45, adaptive bloom and spatial/queue policies,
smooth motion and reuse. Reached frame 3122, valid 2002, input flags 31,
6614 completed draws, render/core PCM errors 0, rejected 0. D9 governor
recorded 53 windows, two downgrades to off, no recovery/scratch failure;
last GPU p90 4.71 ms, scratch 6603 hits/12 allocations/0 refused.
Final recent render rate 69.86/s, guest fields 34.54/s; 2388 zero
presentation timestamps, zero valid intervals; no physical p95 available.
Exit 8: realtime field-rate criterion NOT met.

Light diagnostic (different duration and settings, not controlled A/B):
enhanced, 120 Hz requested, nearest, no motion/EDR/bloom/adaptive.
Reached frame 1120, 2428 completed draws, errors/core drops/rejected 0;
recent render 106.27/s, fields 49.36/s. Presentation p50 8.33 ms,
p95 16.67 ms, 89 late gaps / 684 measured intervals, zero missing
timestamps. Exit 0: existing realtime display/audio test passed,
but sustained 120 Hz scanout is NOT qualified. GPU budget control alone
is insufficient to guarantee guest scheduling. Do not equate the zero
timestamps in the heavy run with measured dropped frames.

Next: instrument main-thread draw/submission and guest/audio scheduling,
repeat controlled same-length workload pairs, coordinate the separate
spatial and bloom governors and consider explicit low-cost motion/fallback
policy; preserve guest timing and input/audio. Then qualify actual 1P/2P,
physical EDR and multigame lifecycle. No new release.

## Fusion INT-05 — D9, IE06, shared Original audio and multilingual application

14 December 2026. Consolidated the existing multilingual/Save Studio checkpoint 35434c8, D9 and ARK qualification ac024f15ff40f95437858ee1e5af8715a4ce1686, and IE06 b844f4a93ed2abb89deffd8098ff346cce5a8610. Preserve all earlier branches, the previous multilingual preferences suite and a single progressive distributed application. No release or update feed change. The new IE06 capability rows identify the settings backup and offline manual as available, race save states/trainers as unavailable, and actual PCM backend as an observed entry snapshot.

The actual Hybrid application now optionally links the shared Original-mode audio bridge from the qualified AmigaRecompKit source pin 281844a04542dc7dda62b56d5c1cce64b1c4f749. The ordinary source build still uses its existing compatibility sink. When built with the pinned kit, the same executable defaults to ARK Original and accepts LOTUS_LEGACY_PAULA=1 before launch for compatibility diagnostics. Both paths use the shared qualified clock headers in that executable. A flush failure reaches the host fault path; the accelerated race tests drain and detach the shared bridge on its owning worker. Production process-lifetime shutdown, physical route selection, enhanced profiles, HRTF, multichannel audio and recording remain separate gates. The older engine card describes advanced Paula HD as a separate module; use the observed Original PCM backend row for the actual runtime.

Build with a clean checkout of the exact ARK source pin, the pinned Musashi objects, the expanded private AOT profile and the private translations directory:

    make preview-hybrid-check preview-hybrid-app ARK_SOURCE=/path/to/pinned-kit MUSASHI=/path/to/musashi NATIVE_PROFILE=/private/profile.log PRIVATE_ADF=

Set LOTUS_MANUAL_TRANSLATIONS_DIR to the private INT-05 revision to package all six languages. Source-only builds without that variable contain English only. The canonical English manual and all five private translations have been updated together for D9, IE06 and the Original bridge. The 13 chapters and three tables per language remain intact; translation revision binding verified. Prior private translation revision preserved. No translations, ADF, ROM, generated AOT source or game binary are published in GitHub.

Native M1 Pro qualification: preview-hybrid-check passed before and after the final dashboard changes; D9 renderer/session boundary, IE06 scoped settings/readback and nine capability rows, settings backup, controller/editor, offline audio, update policy and HID passed. Final ad hoc signed app has all six offline manuals; actual WebKit load/search/zoom/reset passed in every language. No game data bundled. Existing audio API deprecation and linker alignment warnings remain.

Four accelerated private race smokes of the actual linked Hybrid executable compared both Original backends with qualification/ark-consumer/check-preview.py. In PAL: 3128 fields, 2008 valid, 391 presentations, 2998058 stereo PCM frames, 2283572 nonzero frames, zero errors/drops, 48369142 native dispatches / 48369906 fetched; both paths PCM FNV-1a 64-bit hash 1d55728b099dbb93. In NTSC Force: 3600 fields, 2266 valid, 450 presentations, 2877389 PCM frames, 2228220 nonzero frames, zero errors/drops, 46248738 native / 46249614 fetched; both paths hash 9de910c35001987b. Shared drain and detach verified in both runs. These are hash/counter matches for the tested sequences, not exhaustive bitwise state proof, a measured speedup, stable 120 Hz, physical sound quality or manual 1P/2P qualification. Final dashboard-only revision rebuilt and passed native and packaged reader checks; the parity runs preceded that label/metric change.

Next: qualify the current kit CPU and Controller Dev 7, advanced Paula HD 0.9 route and processing in this same application, consolidate Demoscene UI, save-state/trainer adapters and single updater identity. Low disk headroom (approximately 1.8 GiB at packaging) limits additional concurrent builds. Preserve private recovery copies and do not touch other active worktrees.

## INT-03 + Display D10 — coordinated realtime protection (14 December 2026)

Based on INT-03 + D9 fd64142682edcf09a051c51e9cd3107541ca7931,
Lotus D10 d0c6bd57ad75f257b27bfb1d34318d8d0534f341 and reusable kit D10
9e5f5df8eb0f6fa5339c3ec78ce016c94d83df07. This isolated reference
branch is intentionally not INT-05 or the newer Interface qualification
branches. Reconciled host settings and capture hook, preserving IE04,
D7/D8/D9 controls and profiles. New launch-only Realtime Protection
option defaults off; its governor coordinates host presentation effects
and requested refresh without changing guest timing. See
DISPLAY-ENGINE-D10.md for tier policies. No installed version or feed change.

M1 Pro native: D10 policy suite, display-engine-check (including 49,248
NEON cases and preference migration/isolation), preview-hybrid-check
(Studio with 52 final reset callbacks, Quick Settings, update policy,
Metal, audio offline and HID) and reusable kit D7/D8/D9/D10 plus RTG
Metal regressions PASS. Offscreen tests retain original quality.
Existing Musashi/AOT profile and Sparkle 2.10.1 used.

Private realtime race, same requested settings and sequence as previous
D9 heavy test: enhanced, Lanczos3, EDR, full bloom 0.45, motion, adaptive
queue/spatial/bloom flags, reuse, requested 120 Hz and D10 protection.
Exit 0. Frame 3122, valid 2002, input flags 31, 7109 completed draws,
render/core PCM errors/rejections 0, PCM 2992307, native 48279153 /
fetched 48279917. Recent draw rate 114.26/s, fields 48.71/s; governor
last field sample 49.72/s, 62 windows, zero tier changes, requested
and effective 120 Hz throughout. Main draw p90 5.16 ms, worker p90
3.14 ms, handoff p90 0.04 ms (120 recent samples each). Recent valid
presentation p50/p95 8.33/8.33 ms, 35 late gaps, 937 zero timestamps,
1670 measured intervals. Zero timestamps are unavailable evidence,
not measured drops. Scratch 7109 hits, 2 allocations, 0 refused.
Motion pairs 488. Prior D9 heavy run had 69.86 draws/s and 34.54
fields/s with exit 8. Different runs, not a simultaneous controlled
benchmark; do not attribute the entire improvement to D10.
The governor did not need to exercise live degradation in this race;
degradation/recovery is covered by policy tests, not yet live stress
qualification. Physical sustained 120 Hz, HDR, manual 1P/2P, Trilogy
transition, iPadOS and integration into the latest INT-05 remain open.
Do not promote this isolated candidate to a separate release.

## Fusion INT-06 — IE12 Visual Studio and D10 realtime protection

14 December 2026. Consolidated the existing INT-05 descendant IE12 at a4e209de50d9e17c73c89b7ee8a005599050e635 and D10 application integration 597f01a. Preserve the IE12 visual library, schema 2 backups, adaptive menu with seven shared UI languages, six complete private manuals, and the Original ARK audio bridge. The IE12 preferences domain and qualification bundle identity remain unchanged. The English manual is canonical; all five private translations add the D10 behavior and restart-only controls. No separate distributed edition.

The D10 option remains off by default. It coordinates host refresh, motion, spatial quality and bloom based on observed guest cadence, without mutating saved quality, guest timing or audio format. The visual adapter regression and backup round-trip tests explicitly preserve the D10 preference. Shared kit source pin beffb9dd39a9e358ecddec8a1fb5ff1c72ac48b4. Do not mix the independent RC5 enhanced audio sources with this pinned build: the RC5 merge preview identifies twelve conflicting files requiring explicit reconciliation. Newer CPU, controller and collection branches remain separate.

Native M1 Pro qualification: initial preview-hybrid-check, display-d10-check and display-engine-check passed, including 49,248 NEON comparisons, D10 hysteresis, eight refresh targets, and migration/isolation. Final preview-hybrid-check, packaged six-language manual reader load/search/zoom/reset, ad hoc signature and absence of bundled ADF passed. The English and private six-language catalogue structural tests passed. No independent human translation review or manual UI inspection. Existing SDK warnings remain.

First private realtime test: requested 120 Hz, NTSC Enhanced, Lanczos3, EDR, full bloom 0.45, motion, adaptive queue/spatial/bloom flags and D10 protection. D10 transitioned requested -> efficient -> protect -> efficient; observed last guest sample 50.76 fields/s and recent 50.015 fields/s, effective 60 Hz with recent render 58.51/s. Frame 3122, 2002 valid, 3700 completed draws, 2992307 PCM frames, zero render errors/core drops/rejections, native 48279153 / fetched 48279917. The existing smoke gate incorrectly required optical-flow pairs when the selected reduced tier intentionally disables compensation; exit 8. This run is recorded as a failed overall gate, not a fully qualified degradation test.

Corrected the smoke criterion without weakening cadence, queue, render, input or PCM requirements: original compensation remains required when the requested tier is active; a reduced tier requires observed successful reduced drawable completions (more than 20), a recorded downgrade and zero effective-policy violations. Counters inspect completed render choices for efficient/protect rather than merely trusting the tier label. Positive and negative fixtures passed. This is diagnostic evidence, not proof of physical scanout.

Final packaged application rerun with the same requested workload: exit 0. Frame 3122, valid 2002, input mask 31, 7078 completed draws, 2992307 PCM frames, zero render errors/core drops/rejections, native 48279153 / fetched 48279917. Recent draw rate 115.284/s, guest fields 49.840/s, governor final sample 50.70/s, 62 windows, zero tier changes, requested/effective 120 Hz. Draw/worker/handoff p90 7.52/3.17/2.22 ms. Recent valid presentation p50/p95 8.33/8.34 ms, 92 late gaps, zero missing timestamps, 2593 measured intervals. Flow pairs 487, reduced draws 0, policy violations 0; motion gate passed on original flow. Actual degraded-tier completion counters still need a forced or naturally stressed repeat; the first run demonstrates tier transitions, but preceded the new counters. Not a controlled performance comparison, guarantee of sustained 120 Hz or physical HDR. Manual 1P/2P, physical audio/controllers, enhanced Paula HD RC5, real save states/trainers, current NEO68K, Sparkle single feed and iPadOS remain unqualified. Stable and installed apps unchanged.

Build from the pinned IE12 kit with ARK_SOURCE, pinned Musashi and the private expanded profile; use LOTUS_MANUAL_TRANSLATIONS_DIR for the private INT-06 translations. No game data or generated AOT code committed.

## INT-06 + Display D12 — consolidated output-path qualification (14 December 2026)

Based on INT-06 9ab3bb13a7913f0c6934a3a4af6242973c08d93d,
with Display D12 67c246e6d6e68bda99276a09156372ca67fb770f
and reusable kit D12 20e4bf7deab97666b87a511c3354877c7663ed38.
Preserve IE12, INT-06's strict reduced-tier rendering gate, ARK Original
audio, visual recovery and offline manuals. Integrate D11 guarded recovery
and timestamp coverage and D12 direct EDR. Direct EDR is an experimental
launch-only Studio setting, default off, effective only on EDR output with
no bloom and a compatible clear. Output path changes reset the presentation
measurement generation. Track completed SDR/reference/direct work
separately. No guest timing change, installed application or release.

Native M1 Pro: display-engine-check, display-d10-check, display-d11-check
and full preview-hybrid-check PASS (including IE12 configuration,
53 final reset callbacks, backup, F1, input, audio, HID, Metal and
29,491,200 direct EDR channel comparisons, max linear error 0.0078125).
ARK pin beffb9dd39a9e358ecddec8a1fb5ff1c72ac48b4, Musashi 313ebf1,
existing private AOT profile. Existing SDK warnings remain.
Integrated paired offscreen medians reference/direct: 960x600
0.1767/0.1323 ms; 1920x1200 0.4020/0.6207 ms. The latter is slower,
unlike previous standalone measurements. No general speedup claim.

Reproduce the sequential same-workload diagnostic using
display-tests/check-d12-realtime.py with the linked executable, private
reference path and Sparkle directory. Requested 120 Hz, nearest, no bloom,
no smooth motion, no protection governor, exact reuse and ARK Original.
All three runs reached field 1120, PCM 1073473/nonzero 629292, native
17196684/fetched 17196698, zero render errors/core PCM drops/rejections.
All three exited 8: the existing guest-rate gate failed. The script
correctly exits 1. Do not waive this gate or claim full qualification.

| Mode | Completed draws | Recent draws/s | Recent fields/s | Final valid timestamp coverage | Recent p95 |
|---|---:|---:|---:|---:|---:|
| SDR | 2528 | 101.99 | 44.84 | 726/730 (99.5%) | 16.67 ms |
| EDR reference | 2445 | 103.82 | 46.58 | 713/716 (99.6%) | 16.67 ms |
| EDR direct | 2475 | 102.75 | 44.26 | 0/749 (0%) | unavailable |

Final output path confirmed in each run, drawable 1920x990. SDR and
reference reported a visible window; direct reported nonvisible at the
final sample. It had 748 zero timestamps and one unobserved callback.
This is a confound, not proof that direct EDR causes or fixes missing
timestamps. Short standalone probes had 100% coverage in all paths.
Repeat with verified foreground visibility, controlled machine load,
and physical display/EDR measurement. Do not infer dropped frames from
zero timestamps. Keep D12 opt-in. No new release or manual packaging
claimed; the existing English and translated manuals remain intact.

Trilogy's pinned D12 Metal integration 0802dd73c56641eaa16f4ffb4d15e5788f016e82
remains independent. The newer collection INT-09 uses a different owner;
reconcile the display session contract with that line before claiming
a unified collection release. Physical 1P/2P, Lotus I/III, iPadOS remain
open.

### Checkpoint retention convention

At every meaningful development checkpoint, commit the source, tests
and English technical documentation to GitHub, verify the remote
commit, and save a private recovery archive and continuity record in
Google Drive. Preserve previous commits and stable releases. Do not
publish private game data, generated proprietary code, credentials or
private logs. Verify archives and report separately whether remote
Drive synchronization has been confirmed; a local synchronized folder
alone is not proof of cloud availability. Record failures as well as
passes and never advance release qualification merely because a build
compiled.

## Save & Backup Engine / Trainer Engine / Manual — 14 December 2026

Integration candidate based on qualified D8/IE04 checkpoint `ff95c4ec7484f10896489046c70503e5941667ba`, isolated from a concurrently modified checkout. Canonical reusable modules are maintained in AmigaRecompKit (`a2cb72f4da61c8c4858178bea7489590da609f91`); the Lotus adapter consumes a pinned identical BackupEngine.swift source until the shared dependency is consolidated. The Save & Backup menu supports manual settings backups, validated restore with pre-restore recovery copy, local history and best-effort changed-settings backup on normal exit. No guest RAM save state, cloud sync, actual game trainer or profile addresses yet. The kit trainer transaction is tested only on synthetic guest RAM. Backups exclude ADFs, ROMs, imported media and unrelated preferences; SHA-256 is integrity, not authentication/encryption.

At the original Save Studio checkpoint, the initial Portuguese manual was bundled as offline HTML and opened in the default browser. That policy and implementation are superseded by the English-only GitHub source and built-in multilingual reader described below. Keep historical checkpoints intact.

Full `preview-hybrid-check` passed twice on M1 Pro with expanded private AOT profile, including new backup roundtrip/integrity/size/schema/symlink/restore tests, D8 Metal, IE04 quick settings, controller mapping, offline audio and HID. Manual HTML generated and bundled; app ad hoc signature and absence of bundled ADF verified. Manual UI click/visual appearance, actual interactive restore, shutdown backup, physical controls and new race validation remain untested. Existing SDK warnings remain. No release published.

## English-only GitHub manual and private multilingual app reader — 14 December 2026

User decision: GitHub contains only the official English manual and English documentation. Complete translations are private application build inputs, not committed to the repository. The active integration tree replaces the previous Portuguese source with `docs/manual/Manual-EN.md`; historical Git commits and branches are preserved. Source-only builds include English. Private packages include English, Portuguese (Portugal), Spanish, French, Italian and German, each with all 13 chapters and three reference tables. The translation manifest binds each source hash to the English revision. Packaging checks complete chapter sequence and key operational topics, and generates a SHA-256 verified offline catalogue. Translation drafts were authored during this integration; they have not received an independent linguistic review.

`Help > User Manual…` opens a native AppKit window with a local WebKit reader, remembered language, chapter index, text search and bounded zoom. No Internet is required; JavaScript and remote resource loading are disabled. Deliberate clicks on known GitHub references may open the browser. The game remains paused while the reader is open, and manual resume requires Esc; input is reset at the return boundary. The reader does not depend on original game artwork or scans.

Apple M1 Pro qualification: English-only and six-language Python generation and integrity tests PASS, full `preview-hybrid-check` PASS, app package and ad hoc signature verified, no ADF bundled. Actual WebKit load, search for the external-mask setting, zoom and reset passed in all six languages via `--manual-reader-test`. No new full race, physical device, human translation review or manual interactive UX qualification is claimed. Sparkle and stable release remain unchanged; race save states and real-game trainers are still unavailable. Keep English and every private translation aligned whenever user-facing features change.

## IE07 — native Studio consolidation (14 December 2026)

See [IE07 integration and validation](INTERFACE-IE07.md). IE06, D9, Save Studio and the offline multilingual manual now share one qualification candidate. No release or INT-04 merge.

## IE08 — ARK INT-04 and Studio consolidation (14 December 2026)

See [IE08 integration and validation](INTERFACE-IE08.md). Exact action routes, Save Studio and the multilingual manual are preserved in both native qualification paths. PAL/NTSC accelerated race counters matched; the shared Original bridge drained and detached. No enhanced audio, Dev 8 guest binding or release.

## Paula HD 1.0 RC2 — live spatial candidate

See [PAULA-HD-RC2.md](PAULA-HD-RC2.md) for the opt-in Fusion INT-05
integration, pinned reusable kit graph, PAL/NTSC live muted tests and
remaining physical listening and release gates.

## Paula HD 1.0 RC3 — IE08 Audio Studio candidate

See [PAULA-HD-RC3.md](PAULA-HD-RC3.md) for the reconciled INT-04/IE08
private build, native EQ, actual PCM spectrum, bounded private capture,
verified native FLAC export and muted PAL/NTSC Digital HD and HRTF
regression results. The separate production build and update policy
remain unchanged.

## Paula HD Engine 1.0 RC4 — native mastering and RAW4 capture

See [RC4](PAULA-HD-ENGINE-RC4.md) for the official subsystem name,
pinned INT-05 kit, CD/Hi-Res export and synchronized four-voice
capture qualification in the private IE08 frontend.

## Paula HD Engine 1.0 RC5 — output route diagnostics

See [RC5](PAULA-HD-ENGINE-RC5.md) for private session-local device
selection, route readback and reported versus measured latency.

## Paula HD Engine 1.0 RC6 — adaptive buffer

See [RC6](PAULA-HD-ENGINE-RC6.md) for the four session-local
scheduling policies, completion-ticket guards, and seven private
muted PAL/NTSC Digital HD / HRTF qualification runs.

## Progressive 0.27 private tester — 14 December 2026

Consolidate INT-06, Display D12 c8742dee619dc9275d245b5bd633ab3fa3085770, IE12, Controller Dev 10 98d265423b75c3f47b6fd18a55dcc801092ebb03, Paula HD Engine RC6 1b2ccb1bd200b65245d36383b380c6db43c2c22a and Save Studio. The actual tester uses the ordinary Musashi compatibility core compiled for ARM64, not generated game-derived AOT code. Runtime pin ff52214cf538e20d31f537605d8788b360c00b58. The separate private Hybrid research build and earlier releases are preserved. Dev 10 feedback is a capability review only. Race save states and real-game trainers are unavailable.

Resolved the RC6 merge while retaining scoped IE12 visual and menu actions, backup schema 2, D12 quality settings and legacy Original audio fallback. Corrected the dashboard self-test: backup and help actions are unavailable until the resources are confirmed, then available. The final native preview-check passed, including the 29,491,200-channel direct EDR regression (max error 0.0078125), IE12/IE08 routes, Dev10 panel, backup, F1, input, offline stereo and HID. Six-language offline manual reader load, search and zoom/reset passed in the signed packaged application. English is the sole public manual source; private translation revision 0.27-progressive contains five translations. A new original racing app icon is included.

Actual packaged non-AOT tester accelerated race diagnostics passed PAL (3128 fields, 2008 valid, 391 presentations, 2998058 PCM frames, zero errors/drops, FNV-1a 1d55728b099dbb93) and NTSC Force (3600 fields, 2266 valid, 450 presentations, 2877389 PCM frames, zero errors/drops, FNV-1a 9de910c35001987b). Both shared Original bridges drained/detached. Enhanced audio physical route, 1P/2P manual play, sustained 120 Hz, physical HDR and the earlier D12 realtime cadence failures remain qualification gates. RC6 advanced audio tests were on its separate candidate; do not imply every enhanced feature has passed in this final package.

One progressive identity com.retroshoppt.ultimatelotus2.progressive, version 0.27/build 27, one private signed Sparkle feed. The previous signing key could not be located in the default Keychain account; a fresh key was created under ultimatelotus2-progressive. Private key stays in Keychain, never Git or Drive. Old feed and packages remain archival. The application allows choosing the private locally synchronized Updates-Progressive folder. Feed and archive signatures verified, relative enclosure URL resolves against the randomized loopback server. A disposable same-identity copy labelled 26 found 27, downloaded, installed on quit, and verified as signed build 27. This was an isolated same-machine test, not a remote device/cloud-sync qualification. Initial and subsequent app packages are ad hoc signed, not notarized, with actual minimum macOS 27.3. No public binary release.

Private initial tester ZIP contains the authorized user-supplied reference.adf beside the app (never in Git or the update archive); startup validates and persists it locally for future app-only updates. Keep access restricted to authorized testers with rights to use the game. The initial ZIP is outside the feed. Private Drive folder Updates-Progressive contains the signed appcast and app-only archive. Never publish original game data or generated AOT code.

Rebuild with ARK_SOURCE set to the pinned kit, MUSASHI to the pinned compatibility checkout, and LOTUS_MANUAL_TRANSLATIONS_DIR to the private 0.27-progressive sources. Run make preview-check preview-app PRIVATE_ADF= (no private native profile). The test package includes Lotus, ARK, Musashi, SoftFloat and Sparkle notices, the icon, six manual resources and the signed app. The distribution staging copy adds the authorized reference.adf and private testing instructions. Preserve all earlier recovery points and do not release further versions until their actual tests pass.

## Progressive 0.28 — Classic RC1 and Demoscene pause OSD (14 December 2026)

Based on 0.27 0b4ec2fd3ba6ee170c77bbaf12735de0dd12b525. Integrated reusable InterfacePauseOverlay from kit integration/0.5 75b037226912f610f1f7ce156a0d0e4808f67a51, including native bitmap test. The host stops issuing work, neutralizes controls, suspends and flushes host audio, and settles the outstanding worker packet before permitting a fresh Escape resume. Modal input owners retain control. Faults do not show a misleading resumable overlay. Seven shared UI languages, 28 native renders and the actual RC1 audio smoke pause/frozen field/resume test passed.

Optional NEO68K Classic 1.0 RC1 uses exact source pin c245f4f9f086287ee4381f3ec95a2f7396f21507 and a restricted explicit-bus Lotus adapter (see qualification/neo68k-rc1). Actual packaged app accelerated tests: RC1 PAL 3128 fields, 2005 valid, 391 presentations, game prompt 978, input mask31, 48172120 retired, PCM2998058/nonzero2283437, hash9cc597dd54302633; RC1 NTSC Force 3600 fields,2262 valid,450 presentations, game prompt1116, inputs31,46082650 retired, PCM2877389/nonzero2227298, hash6ba11df185fd8591. Both exit0, zero rendering errors/core drops, drained/detached. Musashi PAL regression exact previous hash1d55728b099dbb93 and counters. RC1 real-time muted pause/audio smoke exit0:1120 fields,1124 presentations,17174306 retired,1073473 PCM, zero render errors/drops/rejections, queue flushed and guest frozen during pause. Full native preview-check passed, all six packaged manual WebKit tests passed, app signature verified. RC1 is not Hybrid/AOT, does not claim cycle-exact equivalence, hardware TAS/RESET, full chipset support, or equal image/audio hashes. It is selectable at restart; existing compatibility preferences are preserved. No new physical hardware, manual 2P, sustained 120 Hz, enhanced RC6 mode or trainer/save state qualification.

Single progressive identity and signing key unchanged. Actual unmodified 0.27 application clone discovered signed 0.28, downloaded and installed on quit; installed executable matched and signature verified. App-only archive SHA256 8e9a24dc201dc9d81bcdca401f3f48889aa4a5b7acebaf0a35b52be6775111e1, signed appcast SHA256 a7490a5abcf0b452a450d00fad4177e115f4b49a4fc34eda69565f289ad93acc. No ADF or generated game code. Existing private ADF preserved. Remote Drive activation must be verified separately. Requirements remain Apple Silicon, macOS 27.3+, ad hoc signature not notarized. English manual only in Git, all six complete offline manuals updated to 0.28 and verified. Do not edit signing keys or share private archives publicly.

## Progressive 0.29 — default Classic RC1 and Setup Wizard

CPU Engine replaces the previous NEO68K page label. The linked Classic RC1 is the default on clean installation and a one-time migration of existing preferences, preserving other settings. Later explicit Musashi choices are respected, including compatibility recovery via --cpu-musashi. No in-flight CPU fallback. RC1 is still experimental, not physically cycle-exact or the earlier private Hybrid/AOT backend. Existing CPU/audio pins remain unchanged.

Setup Wizard in Play > Optimize & Configure offers four deterministic host visual presets: Optimal Performance, Balanced (recommended), Authentic CRT and Enhanced CRT. A native sheet reviews the selection and only commits after Apply with unchanged configuration revision. Cancel does not change settings. All presets preserve CPU, guest timing, volume, controller settings and saved named profiles; the visual baseline intentionally replaces current picture/advanced display settings. Launch-only D7-D12 options require a restart. No hardware benchmark, measured optimum or guaranteed frame rate is claimed. Native preset isolation, idempotence, picker/readout, RC1 migration, full preview-check and pause-overlay-check passed. Updated English canonical manual and six complete offline manual resources, all passed packaged WebKit tests.

Actual packaged default-CPU (no --cpu flag) PAL and NTSC Force scripted races passed with RC1: 3128/3600 fields, 48172120/46082650 retired instructions, zero render errors and core PCM drops, hashes 9cc597dd54302633 and 6ba11df185fd8591. Explicit Musashi PAL compatibility regression preserved previous hash 1d55728b099dbb93. No new physical or full manual gameplay tests. Previous application and settings backups preserved. Sparkle update from original 0.28 to 0.29 was discovered, downloaded and installed on quit in an isolated app copy, installed signature and executable verified. Same identity and Keychain signing account, signed app-only archive SHA256 07a68812f6d6895f7610a6e9c04cc40fc8373ad9a0abfa59fc3d7a57fb1b8730; appcast SHA256 4369c67fa675897ced7bd0fe16ed2cd4bad71f3154e5c45c75cc12f493403825. No ADF or game-derived AOT data in updates. Google Drive publication checked independently. Apple Silicon/macOS 27.3+, ad hoc signature; no notarization. Source-only build retains the existing optional-engine design. Private translations are external build inputs.

## 15 December 2026 · Progressive 0.32

[IE17.1 and RC7](https://github.com/RetroShopPT/AmigaRecompKit/commit/cdb31c60023e05ea267723f8d0e64b96e6dcf3fe) provide the shared controls, guest audio timeline,
four-voice peak packing and graph retirement checks. The host keeps the
Timing T3 and Musashi pins from 0.31. The compact panel shares the RC7 model
with Live Studio. It reports sample error independently of display cadence.
The scoped CPU picker, five visual presets and settings migration stay intact.
See the [0.32 verification procedure](../qualification/progressive-032/README.md)
for build inputs, synthetic checks and signed update trials.

## Fusion Display D13 on Progressive 0.29 — 15 December 2026

[Reproduction, measurements and limits](DISPLAY-ENGINE-D13.md) cover
the opt-in visible-window comparison on Classic RC1 and Paula HD RC6.
D13 separates cadence, window visibility, callback coverage and timeouts.
The signed update feed, public defaults, private input and CPU pins are
unchanged. No package or installation was produced.

The SDR 120 request passed. Visible reference EDR missed guest cadence.
Hidden direct EDR at 120 and hidden SDR at 60 both produced zero valid
timestamps. The two 60 EDR runs timed out. Both matrices failed overall.
Keep Direct EDR off by default. Repeat under light load with a visible
window, starting once with direct EDR to check for order effects.

## 15 December 2026 · Progressive 0.34

[Qualification record](../qualification/progressive-034/README.md) combines
Dev13/D13 with the 0.33 host, maintaining IE17.1, RC7 and Timing T3 pins and
restart/recovery semantics. Exact shared source checks, native tests, six
manuals and eight packaged race regressions pass. Later engines remain
separate inputs. No installed app or update-feed change.

## 15 December 2026 — Display Studio D14

The [D14 display candidate](DISPLAY-ENGINE-D14.md) starts at D13 `e0df4cfbb5c49aba9cd451adc1c0e6d5b90e2d5e` and pins the [reusable kit](https://github.com/RetroShopPT/AmigaRecompKit/commit/9d7f0672b154ed8a2a1e45b14fed8d67cea6fc57) on `feature/display-engine-d14`. Both repositories use the same mask catalogue, AppKit panel, renderer and test source. The standalone sample and host checks passed on Apple M1 Pro. The two preview regions matched pixel for pixel. Keep MetalFX Spatial confined to calibration. The D13 timing comparison on an idle Mac and tests on a second physical display remain open. No release or updater change.

## 15 December 2026 — Display Studio D15

The [D15 integration and measurement table](DISPLAY-ENGINE-D15.md) starts at D14 `1e09fd73fb0f743a5a436df02a0db365afafdef0` and pins [the shared engine](https://github.com/RetroShopPT/AmigaRecompKit/commit/3c8eb99a5971b872cc45b245027ebe40d366ce42) on `feature/display-engine-d15`. Command-I opens the display check. The Metal strip reported 119.75 Hz at Max with EDR. The integration passed 6/6 checks at the 120 Hz target and 6/9 at 60 Hz. Two 60 Hz windows were hidden and one visible reference EDR run missed guest cadence. The retry passed the two previously failing paths. All audio gates passed. Keep the existing defaults. Repeat with an unobstructed window and less host load, then verify a physical monitor switch. No installed release or feed changed.

## 15 December 2026 — Display Studio D16

The [D16 integration and checks](DISPLAY-ENGINE-D16.md) start at D15 `7c840783944df68af85837b1ded4c5a90589f9c5` and pin [the reusable engine](https://github.com/RetroShopPT/AmigaRecompKit/commit/b917bbc21bb17cc9fa5b21c5fda8677c811993aa). Command-G opens six monitor presets and four optical adjustments. The moving A/B pattern uses independent time-based decay. Existing profiles keep the bypass. The studio, OCS/EDR, preview and manual tests passed on an M1 Pro. The presentation strip measured 60.13, 119.75 and 119.01 Hz with a 25 ms p95 interval on the 60 Hz run. Check pacing on an external fixed-refresh display next. No release or installer change.
