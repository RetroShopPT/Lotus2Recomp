# Interface Engine IE08 — INT-04 qualification

14 December 2026. Lotus remains on the progressive 0.27 qualification sequence; Interface Engine 0.8.0. No release or installation.

## Consolidated sources

- Previous Lotus IE07: `2f7300f10d983d73af7d8b304aa8d68f67cd0eaa`.
- ARK Fusion INT-04: `b929606d7247306c128b6595c94ed315b4dc2323` (shared Paula HD 0.9 Original audio qualification).
- Shared [AmigaRecompKit IE08](https://github.com/RetroShopPT/AmigaRecompKit/commit/8a475e8b506d64266ec7569fb0699d6d839c8872) reconciles INT-04 R13/Paula HD 0.9 with Controller Dev 8 and exact action routing.
- The two shared interface source files match the kit byte-for-byte; the hardware/runtime/native/audio source pin matches `2e80ca8fe863de18372a0c2839ec409ed650b7e7`.

The default app retains the existing Hybrid dispatcher, D9 renderer and Original Paula route. The separate ARK executable qualifies the shared Original-mode audio bridge, not enhanced audio effects or the R13 research executor. The Controller Dev 8 analog and dynamic-feedback sources are in the kit but not bound to Lotus gameplay. Do not enable haptics, HRTF, game-state restore or trainers on the basis of this merge.

## Interface and manual

Engine Dashboard now offers seven direct actions when supported: Display, Audio and Controllers settings, create/restore settings backup, backup folder and user manual. A route ticket binds the exact action identifier to its feature, session and configuration revision. A create ticket cannot authorize restore. Existing in-Studio page navigation does not change pause ownership. Modal tools retain the paused state. F1 retains its draft and neutral-input guards. The candidate uses separate preferences, bundle identity and backup folder (Qualification-IE08).

The reusable action contract is suitable for a later multi-game adapter. It does not implement a Trilogy selector or a safe runtime switch by itself. The separate INT-04 working tree and Trilogy are unchanged.

English is the canonical public source; the private packaged build includes EN, PT-PT, ES, FR, IT and DE complete 13-chapter manuals, updated for IE08. The app contains no ADF and was signed ad hoc. The ARK qualification target cannot be packaged as an application.

## Observed qualification

Apple M1 Pro, macOS 27.3. Native arm64. Musashi 313ebf1; Sparkle 2.10.1 (update policy disabled); private 8,725-site AOT profile. Shared kit targeted interface gate passed; no new full kit/Dev 8 hardware gate. Lotus portable suite, default and ARK `preview-hybrid-check`, native dashboard routing, settings backup, F1 AppKit overlay, D9, offline stereo audio, HID parsers and update policy passed. Both CMake ARK consumer targets compiled; the standalone C hash comparison was not rerun here. Manual generation and native WebKit reading/search/zoom/reset passed in all six languages. Package signature and absence of ADF verified.

Four accelerated private race smoke tests completed with exit 0. Normal and ARK GUI counter lines matched exactly within each timing mode. The shared Original audio bridge drained and detached in each ARK run.

| Timing | Fields | Valid | Presented | Render errors | PCM frames | Drops | Native / fetched |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| PAL | 3128 | 2008 | 391 | 0 | 2998058 | 0 | 48369142 / 48369906 |
| NTSC Force | 3600 | 2266 | 450 | 0 | 2877389 | 0 | 46248738 / 46249614 |

Input mask 31 in all four tests. These are identical observed counters, not a byte-for-byte proof of all Hybrid state, a speedup benchmark, manual live interface use, physical audio fidelity, live 1P/2P, sustained 120 Hz, HDR, iPadOS, or release qualification. Existing AVAudioEngine/linker warnings remain.

Next: actual modal and gameplay input qualification, verified integration of enhanced Paula and Dev 8 into game adapters, visual refinements and Trilogy lifecycle. Keep unsupported features unavailable and preserve the original fallback.
