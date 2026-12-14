# Interface Engine IE06 — Lotus II qualification candidate

14 December 2026. Lotus 0.27 remains the development sequence; Interface Engine is 0.6.0.
Base: Lotus D9 integration `fd64142682edcf09a051c51e9cd3107541ca7931`.
Shared core source: [AmigaRecompKit IE06](https://github.com/RetroShopPT/AmigaRecompKit/commit/0212907e1e21402c584d6ce8e2597b95c99defc9). The shared InterfaceEngine and InterfaceHostSession files are copied verbatim from that commit.

## User guide

- Open F1 Quick Settings in the game. Change picture preset, intensity, shadow mask, aspect ratio, Soft Picture, Smooth Motion, presentation target, FPS counter, volume or mute. Select Apply & Return to commit, or Cancel/Escape/F1 to discard. The game retains its previous pause ownership and the input return gate. No new firmware or guest commands.
- In Interface Studio, open Engine Dashboard (Control-0) to see the existing six engine cards and an additional IE06 section of nine host capability areas. Availability means this adapter exposes the feature; it is not evidence of hardware qualification. The new section captures host measurements at entry only, without additional polling.
- Display D7–D9 advanced settings remain on the existing Studio page; they apply at next launch. Original Paula audio remains in use. Dev 7 analog driving, Paula HD, Save Studio, complete save states, trainers, Trilogy and the offline multilingual manual reader are not integrated in this build. Their separate development branches are preserved.
- The IE06 candidate uses an isolated preferences suite. No release, installer replacement or updater feed change.

## Integration

The game creates the session after the guest is ready and invalidates it on close. The existing AppKit overlay owns the draft. The adapter validates the entire original game configuration plus session, configuration revision and unique draft ID before submitting. Only the changed host settings can be applied. After the actual applyConfiguration call normalizes the configuration, the coordinator receives the authoritative configuration readback. A cancelled or stale overlay cannot submit or close a newer one. Existing Studio navigation and keyboard/controller neutralization are preserved.

No renderer, CPU, guest timing, chipset, audio-device or input-protocol source changes. The coordinator and tests do not guarantee atomic hardware writes or physical performance. No game assets, generated native code, private profiles or executables are committed.

## Validation

- Portable: `sh interface/validation/check_portable.sh .` passed on Apple Silicon, including 66,189 navigation assertions, 17,534 dashboard assertions, 58,044 Quick Settings assertions, 814,687 interaction assertions and the real Lotus adapter's scoped apply/readback/replay tests.
- Native: `make preview-hybrid-check` with local Musashi 313ebf1, Sparkle 2.10.1 and private AOT profile. The native gate tests AppKit Studio, OSD, control routing, update policy, Metal D9, offline audio and HID parsers. See the final qualification record below.
- User-supplied reference game data remain local; no publication of private data.

Full live 1P/2P, physical HID/rumble, HDR, sustained 120 Hz, visual manual review and iPadOS remain unqualified. The separate INT-04, UI/demo, Save Studio, manual and Trilogy work must be reconciled in a subsequent integration branch. Do not treat this candidate as a complete merge or release.

### Final qualification record

Apple M1 Pro, macOS 27.3, native arm64 executable. Both the initial native gate (2,876 sites) and final native gate (8,725 sites; generated header byte-identical to the D9 base) exited 0. Final gate verified that the native dashboard renders all nine capability rows with explicit unavailable/read-only labels and an entry measurement. AppKit OSD layout, Apply/Cancel, single completion callback, real Lotus adapter readback, controller editor, Metal D9, 4,096-frame offline AVAudioEngine and HID parser tests all passed. Existing AVAudioEngine deprecation/linker warnings and synthetic invalid-PDF diagnostic remain.

The final build's accelerated PAL race smoke with the private supported reference ADF exited 0: 3,128 fields, 2,008 valid, 391 presentations, 0 render errors, input mask 31, 2,998,058 PCM frames, 2,283,572 nonzero frames, 0 drops, 48,369,142 native dispatches / 48,369,906 fetched. These observed counters match the D9-era qualification smoke. They are not a speedup benchmark, bitwise state proof or live physical 1P/2P validation. The automated race bypasses manual OSD interaction; native overlay and adapter tests cover the OSD separately.
