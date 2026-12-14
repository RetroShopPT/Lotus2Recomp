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
