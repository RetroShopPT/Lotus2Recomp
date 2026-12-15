# Ultimate Lotus 2 · Progressive 0.38 (38)

This single-title build starts from the [Monica HD 0.36.1 integration](../monica-hd/README.md). Keep its engine, audio, CPU and updater dependencies. Set DESIGN_STUDIO_SOURCE to interface-engine/InterfaceDesignStudio.swift from [AmigaRecompKit DS01](https://github.com/RetroShopPT/AmigaRecompKit/commit/cb2ac46ffb338be8f88ef28038aa259451136512). The expected SHA-256 is 207ac7ab00eb5f8f4dc09817924cd64bb4c24f87e9c9b6cdd35c927c64ee4bf3.

The default Interface Studio appearance uses a static landscape strip, native adaptive surfaces and semantic sidebar icons. The earlier palette selection remains available to other panels and the three explicit themes. The host can set LOTUS_OPEN_STUDIO=1 on a windowed launch to open Display once the game is ready. This does not edit the saved fullscreen setting. Command-comma opens the panel during normal use.

## Local verification

Use the private 0.38 translation source folder, the previous signed app, the authorized development keychain and a local reference disk. Keep all private inputs and generated packages out of source control.

```sh
mkdir -p build/prefs
LOTUS_MONICA_PROOF_DIR="$PWD/build/prefs" make -j3 SWIFTC="swiftc -j8" preview-check
python3 -B docs/manual/test_manual.py
sh interface/validation/check_portable.sh "$PWD"
bash qualification/design-studio/stage-app.sh "$PREVIOUS_APP"
app="$PWD/build/Release038/Ultimate Lotus 2.app"
"$app/Contents/MacOS/InteractivePreview" --manual-reader-test
LOTUS_CHECK=display bash qualification/design-studio/check-app.sh "$app" "$PRIVATE_ADF" "$PWD/build/races"
bash qualification/design-studio/stage-sparkle.sh
bash qualification/design-studio/check-sparkle.sh "$PREVIOUS_ZIP"
```

The staging scripts use fresh directories. Installation tests use disposable copies. Verify the archive in the destination before switching the private Progressive appcast. Preserve the previous feed, keep old archives and check the new feed signature. Sparkle signs the feed and archive. The app itself uses local ad hoc signing.

## Previous 0.37 qualification · 15 December 2026

The optimized preview suite passed with 66 PASS records. Aqua and Dark Aqua captures include a lightness assertion on the working surface. Tests covered ten pages, three legacy themes and the Monica mark. Portable checks and six manual builds passed. The packaged T3 race ran 3128 PAL fields and 3600 forced NTSC fields, with zero reported errors and drops. PCM digests were 551daf8fcc904c53 and 683a5d13a90656c9 respectively.

Sparkle found 37 and installed it on quit from disposable copies of both 0.33 and 0.36.1. The updated executables and manuals matched staging. No physical controller test or notarization was performed. Existing AVFoundation deprecation warnings remain.

## 0.38 preference groups

Display uses six cards. CRT, playback, input, setup, processor, enhancements and updates also group related controls. The dashboard and archive keep their existing layouts. The embedded Paula editor remains a direct child to preserve its lifecycle. The two native appearance checks assert six non-overlapping Display cards and inspect the background lightness. All 66 preview PASS records and six offline manuals were verified. A disposable 0.37 copy found build 38 and installed it on quit. The executable and manuals matched staging after strict signature verification.

The 0.38 T3 race checks matched the previous PCM digests across 3128 PAL and 3600 forced NTSC fields with zero reported errors and drops.
