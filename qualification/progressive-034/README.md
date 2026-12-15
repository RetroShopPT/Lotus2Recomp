# Progressive 0.34 — Controller Dev 13 and D13 integration

Qualification candidate, 15 December 2026. Starts from [Progressive 0.33](https://github.com/RetroShopPT/Lotus2Recomp/commit/9c33f7edaaf6708523d4cadd8d6e8758d5b0fcac) and merges [the Dev13 integration](https://github.com/RetroShopPT/Lotus2Recomp/commit/8c6ef235edd7e1abe31c52cede7b48dd09c56e19). This is one progressive product, not another public edition. The installed app and the private update feed are not changed.

## Shared source and boundaries

- Controller Engine Dev13: exact 18 shared files from [a9b37ffd](https://github.com/RetroShopPT/AmigaRecompKit/tree/a9b37ffd2ba7596ec24ec455dee7655c7dbe2b0a/macos/ControllerEngine). Includes Dev11 Smart Assign and Dev12 Input Monitor. The host adapts the scoped panels and consumes digital inputs before the existing port swap. Calibration and assignment remain session-only. Restoring settings clears both. No proportional driving, force feedback or firmware write is enabled.
- Interface Engine 0.17.1 and Paula HD RC7: unchanged [cdb31c6](https://github.com/RetroShopPT/AmigaRecompKit/commit/cdb31c60023e05ea267723f8d0e64b96e6dcf3fe). All 23 shared UI files match. Retain the RC7 sample-clock and audio-retirement gates instead of the earlier Dev13 branch's RC6 adapter. D13 evidence does not bypass those gates.
- NEO68K Timing T3: unchanged [66ef6ea](https://github.com/RetroShopPT/AmigaRecompKit/commit/66ef6eafeb176867a41f04e2408c221c3776b43d), Musashi 313ebf1. Default T3, CPU picker, restart prompt, saved preferences and existing replay format retained. Recorded physical port values remain the replay boundary. This does not establish cross-release replay equivalence or complete serializable state.
- Display D13 adds measurement coverage and window diagnostics to the existing renderer. Later D14–D16 and new NeoChipset revisions are separate integration inputs, not included or qualified here.

## Reproduction

Use the unchanged [0.33 dependencies](../progressive-033/README.md) with the matching private 0.34 translations. Run in a fresh checkout. No disk or game-derived outputs belong in Git.

```sh
python3 qualification/progressive-034/check-controller-pin.py /path/to/AmigaRecompKit
make -j2 check neo68k-adapter-check pause-overlay-check preview-check
bash controller-tests/check-stick-calibration.sh
bash controller-tests/check-smart-assign.sh
bash controller-tests/check-input-monitor.sh
make display-d13-check
sh interface/validation/check_portable.sh .
python3 docs/manual/test_manual.py
bash qualification/progressive-034/stage-app.sh /path/to/verified-0.33.app
app="$PWD/build/Release034/Ultimate Lotus 2.app"
"$app/Contents/MacOS/InteractivePreview" --manual-reader-test
bash qualification/progressive-034/check-app.sh "$app" "$PRIVATE_ADF" "$PWD/build/races-034"
```

The manual is English-only in Git. Its five private translations are updated from the corresponding 0.33 and Dev13 chapters. Each catalogue entry binds its full 13-chapter source to the English revision and generated HTML hash. All six languages pass the catalogue and real WebKit loading, search and zoom tests. Human translation review remains separate.

## Native validation

Apple M1 Pro, macOS 27.3. All native and portable tests listed above passed through package/manual qualification, including 50/60 Hz two-player calibration, 64 paired Fire bindings, neutral rearming, AppKit panel lifecycle, synthetic HID input, T3/RC1 deadline and exception tests, D13 visibility and timestamp coverage, D12 Metal 29,491,200 channel comparisons (maximum linear error 0.0078125), offline PCM and settings backup. No physical controllers or wheel motor output tested. No sustained real 120 Hz, physical HDR, full chipset or sound-quality qualification. Existing SDK warnings remain.

The locally packaged build 34 retains the Progressive identity, existing signed-feed configuration and license notices, and contains no ADF/ROM. The package is ad hoc signed, not notarized. The Sparkle feed has not been changed and 0.34 has not been distributed. The prior packages remain available.

### Packaged accelerated regression

All eight cases passed (167.74 seconds for the entire local run, not a comparable speed benchmark). Each exercised the scripted five input bits, reported zero rendering errors and zero dropped PCM, and reproduced its previous PCM hash.

| Case | Fields | Valid images | Stereo samples (frames) | PCM hash |
| --- | ---: | ---: | ---: | --- |
| max-68010-pal | 3128 | 1984 | 2998058 | 62c6f95516df9293 |
| max-68010-ntsc | 3600 | 2233 | 2877389 | ef520531dfd4429d |
| max-68020-pal | 3128 | 2535 | 2998058 | 442419817343d53 |
| max-68020-ntsc | 3600 | 2900 | 2877389 | 640f85228364cc3b |
| default-pal | 3128 | 1997 | 2998058 | 551daf8fcc904c53 |
| default-ntsc | 3600 | 2254 | 2877389 | 683a5d13a90656c9 |
| rc1-pal | 3128 | 2005 | 2998058 | 9cc597dd54302633 |
| musashi-pal | 3128 | 2008 | 2998058 | 1d55728b099dbb93 |

No actual physical two-player controls, cross-release checkpoint recovery trial or Sparkle installation of 0.34 was performed. The signed private feed remains unchanged.
