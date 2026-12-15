# Visual profiles, Copper pause and Live Stereo

> Historical build instructions. For 0.1.8 use the [integrated build guide](../manual-reader/README.md) and its single kit revision.

Ultimate Lotus Trilogy 0.1.7 (7) for Apple Silicon • 15 December 2026

[User manual](../MANUAL.md) · [Build the app](../manual-reader/README.md) · [Results and limits](../VALIDATION.md)

## Source revisions

The integration preserves both lines of work. Development builds use a separate bundle identifier, so preferences are isolated. Export visual profiles from a previous build and import them while the new session is stopped.

| Input | Revision | Purpose |
| --- | --- | --- |
| [Trilogy 0.1.6](https://github.com/RetroShopPT/Lotus2Recomp/commit/3e1ef8e767f0465fa75eb9c58f8a2945d1366c1a) | `3e1ef8e` | D12 presenter, keyboard, controller routing and Live Stereo |
| [Copper pause](https://github.com/RetroShopPT/Lotus2Recomp/commit/22c3fc2562a474f4517c1deaaa04c9311982b8c5) | `22c3fc2` | Final field, repeat filtering and pause presentation |
| [AmigaRecompKit](https://github.com/RetroShopPT/AmigaRecompKit/commit/114ca5b42d7f786a7df0377936c57d7fa2617c16) | `114ca5b` | Runtime, stereo and Copper overlay |
| [Interface Engine](https://github.com/RetroShopPT/AmigaRecompKit/commit/be90e01c1a950780127900b6df06620b5024fd06) | `be90e01` | IE16 profile editor, menu, keyboard and localization |
| Musashi | `313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd` | Prebuilt CPU dependency |

Keep two clean kit worktrees. Both the package and the native test check the shared source revisions before compilation. The sources under `trilogy/interface` supply the local BackupEngine and the list of existing interface filenames. The build obtains the corresponding interface implementations and two new profile editor files from the IE16 checkout. It links the overlay from the runtime checkout. The kit source stays in its own repository.

## Using the editor

1. Start a private Lotus II reference session. Pause Live Preview with Escape and let any outstanding field finish. The ESC prompt indicates that resuming is safe.
2. Open Visual Studio after the Metal queue drains. Select Visual profiles. Save current captures the active mask, picture preset and scale filter. Selecting a saved tile opens its name for editing. A preview is shown only when the corresponding mask is available.
3. Enter a name on screen or use the macOS input dialog. Done commits the name. Names differing only in case or diacritics conflict. The keyboard preserves a conflicting name so it can be corrected. Back cancels the edit.
4. Use the Apply menu to recall a compatible profile. The current combination and unavailable choices are disabled. The Delete menu requests confirmation. Closing the studio restores the raster and leaves playback paused.

The first extended gamepad can move through the profile tiles with the D-pad or left stick. A opens the focused tile. B cancels typing or leaves the editor. Release controls after each transition. Use the mouse for tabs and the Apply and Delete menus. The gamepad remains scoped to host menus.

## State and timing

The host checks the active paused renderer and dispatches each input into the shared editor with the current catalog and session. A save or rename must read back the same archive before the local library changes. Replayed keyboard completions, obsolete confirmation dialogs and old menu scopes cannot modify a newer page. After an external edit or a lost renderer, reopen Visual Studio. Saving a name leaves the renderer untouched. Only an explicit recall can apply a stored combination.

The live window limits routine progress updates to one every 200 ms. Pause, resume, stop, audio state changes and errors retain immediate handling. Every live field still reaches the image and audio paths before the status check. The timer, single outstanding request limit and guest data are unchanged.

The native test samples the first uninterrupted segment of at least 100 live host deliveries. It reports the mean rate, nearest-rank 95th percentile of successive gaps, gaps above 30 ms and routine progress refresh count. This measures delivery to the host. A display refresh benchmark and sustained hardware audio measurements require separate tests.

## Reproduce the checks

Use an Apple Silicon Mac, the revisions above and the [seven matching manuals](../manual-reader/README.md). Run from the repository root. Start with an empty preview directory.

```sh
ARK=/path/to/AmigaRecompKit
IE16=/path/to/AmigaRecompKit-IE16
MUSASHI=/path/to/musashi
ADF=/private/lotus2.adf
MANUALS=/private/manuals/0.1.7-IE16
mkdir -p build
PREVIEWS=$(mktemp -d "$PWD/build/IE16.XXXXXX")
TRILOGY_IE16_RENDER=1 TRILOGY_IE16_PREVIEW_DIR="$PREVIEWS" \
  sh trilogy/collection/check-ark.sh "$ARK" "$MUSASHI" "$ADF" "$MANUALS" "$IE16"
OUT=build/ark-stereo-qualification
TRILOGY_BIG_PICTURE=1 "$OUT/collection-qualification" "$MANUALS" \
  "$OUT/protocol-fixture" "$OUT/lotus2-worker" "$ADF"
```

The optional AppKit image checks require macOS 13 or later. They render only synthetic editor states. The test uses an isolated preferences domain, Apple snapshot controllers, local AppKit events and offline stereo verification. The [clock model](LIVE-STEREO.md) is a separate test. Keep game media, translations, generated previews and local packages outside GitHub. This branch is experimental and has no updater feed.
