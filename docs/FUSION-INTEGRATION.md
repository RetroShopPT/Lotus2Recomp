# Ultimate Lotus 2 — Integration checkpoint INT-01 (14 December 2026)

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
