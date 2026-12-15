# Monica HD Engine · Progressive 0.36.1

15 December 2026. This is a local Apple Silicon integration build. Parent [Progressive 0.36](https://github.com/RetroShopPT/Lotus2Recomp/commit/88708f955c7c521250a84395b23581446a829816) already contains Display Studio D16. The shared editor and studio tests match [AmigaRecompKit 3f321b1759a76ed3f4b41645665968ec1ceb4888](https://github.com/RetroShopPT/AmigaRecompKit/commit/3f321b1759a76ed3f4b41645665968ec1ceb4888). The core and audio retain the [0.36 build inputs](../progressive-036/README.md).

## User interface

Choose **View → Monica HD Engine…** (Shift-Command-D) to open the existing paused Display Studio editor. The existing buttons on Display and CRT Studio still work. Command-G switches between picture controls and the six CRT monitors. After Apply or Cancel close Interface Studio to return to the game. A game already paused stays paused.

The CRT mark with a pixel M and RGB base is drawn in AppKit, at 24 points beside the preference control and 36 in the editor. Text labels remain accessible. Dashboard entries now identify NEO68K, NeoChipset, Monica HD Engine and Paula HD Engine while preserving the original navigation IDs. Controller Engine and Interface Engine keep their own titles.

The name acknowledges the display controller of Commodore's proposed AAA chipset. This change only touches host presentation, UI routing, documentation, tests and packaging. It does not add an AAA hardware model.

## Reproduce

Use the same pinned C14, NC13, IE17.1 with Paula RC7, Musashi and Sparkle trees as 0.36. Set NEO68K_SOURCE, NC13_SOURCE, ARK_SOURCE, MUSASHI and SPARKLE_DIR. Point LOTUS_MANUAL_TRANSLATIONS_DIR at the separate, matching 0.36.1 translation sources for packaging. The English manual is versioned here. All six languages are bundled privately.

```sh
make -j2 preview-check
make display-d16-check
sh interface/validation/check_portable.sh "$PWD"
python3 -B docs/manual/test_manual.py
bash qualification/monica-hd/stage-app.sh "/path/to/0.36/Ultimate Lotus 2.app"
app="$PWD/build/Release0361/Ultimate Lotus 2.app"
"$app/Contents/MacOS/InteractivePreview" --manual-reader-test
LOTUS_CHECK=display bash qualification/monica-hd/check-app.sh "$app" "$PRIVATE_ADF" "$PWD/build/qualification"
```

The packaged race tests require a user-supplied reference disk. The packaging script checks the identifier, signed update settings, six manuals and five license notices. It excludes guest data. Local marketing version 0.36.1 retains build number 36 to preserve the existing update sequence. This branch is ad hoc signed for local testing. No appcast changes or new rollout were made.

## Verification

- The native build passed menu and shortcut checks, dashboard routing, profile persistence, Metal and the host preview suite. Display Studio matched the shared renderer and passed optical and motion checks.
- Before adding the logo, two packaged T3 runs matched 0.36. PAL produced 3,128 fields with PCM digest `551daf8fcc904c53`. Forced NTSC produced 3,600 with `683a5d13a90656c9`. Both finished with zero reported errors and drops. An earlier NTSC attempt exited without a summary. The isolated windowed repeat passed.
- After adding the logo, the editor passed 1× and 2× raster checks. The host preview suite passed again. Display and CRT Studio each showed a single 24 pt image in Motorsport, Demoscene and Classic. All six offline manuals loaded in the packaged app. The final archive passed extraction, signature, tree and installed update and Metal checks. The installed 0.36.1 window launched successfully.
- The previous app was backed up and the 174 entries of its extracted tree were verified. No personal data, private recordings or game disk images belong in this repository.

The race checks are accelerated. A controller session, subjective audio quality and cross-version replay still require separate testing. The compiler continues to report existing SDK deprecations. Validate future release numbering and a signed feed before any distribution.
