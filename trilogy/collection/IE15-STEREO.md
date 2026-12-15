# Trilogy 0.1.6 — IE15 with Live Stereo

> Historical build instructions. For 0.1.9 use the [integrated build guide](../manual-reader/README.md) and its single kit revision.

15 December 2026. Apple Silicon development build 7, Copper variant. This is a separate test application with its own preferences. The two 0.1.5 parents remain available.

| Parent | Contribution |
| --- | --- |
| [IE15](https://github.com/RetroShopPT/Lotus2Recomp/commit/c2c67a18068198e2c50a66544d9af21b8f92a3d4) | Catalog and visual grid navigation, keyboard, visual profiles and notifications |
| [MG-03C](https://github.com/RetroShopPT/Lotus2Recomp/commit/431ff975ecfe44279d27cf7ce4cd63fdb224e177) | Live Stereo, output lifetime checks, clock correction and direct offline help |

## Use

1. Start a Lotus II reference session with your own supported disk. Optional Live Stereo is off for each new session. Check it before starting Live Preview. The diagnostic commands stay silent.
2. Press Escape, wait for the pause controls, then press V or click Visual Studio. The host requires a closed audio graph and a drained Metal presenter. Use Search or the keyboard row in Visual profiles. You can also type with the macOS input method. Choose Done to submit. Back cancels the keyboard edit.
3. Apply a mask, picture or scaling filter, or recall a saved profile. Closing the studio restores the raster while the worker remains paused. Escape resumes explicitly. With stereo enabled on an unchanged output, the host starts a fresh audio graph. If the route changes or the queue fails, check the device and enable stereo again while paused.
4. The first compatible extended gamepad can navigate the focused catalog, visual grid and keyboard. Release controls after changing focus. Native controls still use the keyboard or mouse. Menu input cannot drive either player.

To bring over profiles, export the title's visual library in the previous application. Import it in the new application with the reference session stopped. No preference store, installed application or update feed is migrated automatically.

## Build and verification

The shared Swift UI sources match AmigaRecompKit `790364ab2f6ed6552e940022592d3d4c81f6e57c`. Use `46b007d3f18397602141c44b578e6dfb76913715` for the session, pause overlay and Apple audio sources. Use the existing Musashi pin `313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd`. Both build paths compile the Swift module with whole-module optimization and two code-generation threads.

Set the following shell variables to your local paths. The manual directory must contain the seven private 0.1.6 editions for the full check. The package always uses the canonical English source from Git.

```sh
TRILOGY_IE15_RENDER=1 sh trilogy/collection/check-ark.sh "$ARK" "$MUSASHI" "$REFERENCE" "$MANUALS"
python3 trilogy/manual-reader/package.py --ark-source "$ARK" --musashi "$MUSASHI" \
  --localizations "$MANUALS" --output 'build/Ultimate Lotus Trilogy - 0.1.6 Copper.app'
```

Use the [interactive pause checks](PAUSE-OVERLAY.md) for both presentations. The [stereo clock test](LIVE-STEREO.md#check-host-clock-drift) remains available after the full check. The integrated offline test exercises the same editor callbacks as the sheet. It compares both channels before and after the edit, holds the worker field and the audio counters constant while editing, rejects a reused graph ticket, and verifies that the accepted settings survive resumed rendering. Only a physical check can assess actual output, audible latency and controller behavior.

See [the manual](../MANUAL.md), [IE15 behavior](INTERFACE-IE15.md) and [measured results](../VALIDATION.md). Keep translated manuals, local packages and UI captures private.
