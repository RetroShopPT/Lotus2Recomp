# Progressive 0.35 — D16 integration checkpoint

Development branch from 804abba063fac4dc48f9232d1f5ee1dd6dfa84e7, merging the independently tested Display D16 host 63052f91d0c446609af2825cbfa85024c138dbd9. No release or Sparkle feed change.

- Display Studio D16: six monitor presets, four new masks (18 total), calibrated A/B optical controls, independent phosphor histories, MetalFX Spatial calibration and display diagnostics. Six exact shared sources match kit b917bbc21bb17cc9fa5b21c5fda8677c811993aa. Legacy optics bypass remains the default.
- Preserve IE17.1, Paula RC7, Controller Dev13, Timing T3 and Musashi, the restart prompt and checkpoint format from 0.34. Do not equate replay with complete machine state.
- The English manual and private translations contain all 13 chapters and D16 controls in six languages. No proprietary disk, ROM, private log or translation is tracked.
- Isolated D16 Metal checks passed: six distinct previews, legacy bypass, RGB shifts, phosphor decay at 30/60/120 Hz, independent histories, gallery controls, three signals at two backing scales. D13 visibility and timestamp checks passed. Manual catalogue and structural tests passed.
- Future-engine preflight: exact C14 a9891e4c56ec76bf8f63a132cddf22e505b86b35 linked against the existing adapter and passed T3, RC1, odd-access and IRQ tests; the NC13 bea4ef0d069e33c76cc5ca02e550b5ed821110f0 standalone C suite passed, including 140 configurations and 700 lines. These are isolated tests, not runtime adoption. C14's coordinator is not used by the Lotus host; replacing the runtime requires event projection parity. NC13's advanced indexed line API is not the existing Lotus OCS scheduler. Do not claim physical accuracy or expose unsupported options.
- Full host/package regression passed; private-feed qualification is still required before rollout. Physical controller, sustained real-time display, and cross-release replay tests remain open.

## Reproduce

Use the dependency pins and environment described in the 0.34 qualification, with private translations for edition 0.35. In the new checkout:

```sh
python3 qualification/progressive-035/check-engine-pins.py /path/to/AmigaRecompKit
make -j2 check neo68k-adapter-check pause-overlay-check preview-check display-d16-check display-d13-check
bash qualification/progressive-035/preflight-next-engines.sh /path/to/AmigaRecompKit
python3 docs/manual/test_manual.py
bash qualification/progressive-035/stage-app.sh /path/to/verified-0.34.app
app="$PWD/build/Release035/Ultimate Lotus 2.app"
"$app/Contents/MacOS/InteractivePreview" --manual-reader-test
bash qualification/progressive-035/check-app.sh "$app" "$PRIVATE_ADF" "$PWD/build/races-035"
```

## Packaged regression results

Source checkpoint 647f7ac624e81e2d50b84a47caaa18c5c4b95f05. Apple M1 Pro on macOS 27.3. Native host, portable interface, controller pin and simulated 50/60 Hz tests passed. D16 OCS reference/direct EDR comparison: 1,228,800 channels, maximum linear error 0.0029296875, history released. App signed ad hoc and checked without disk assets; all six actual WebKit manuals loaded, found text and reset zoom.

All eight accelerated races matched 0.34 PCM hashes, with zero dropped PCM and rendering errors.

| Case | Fields | Valid images | PCM hash |
| --- | ---: | ---: | --- |
| default-ntsc | 3600 | 2254 | 683a5d13a90656c9 |
| default-pal | 3128 | 1997 | 551daf8fcc904c53 |
| max-68010-ntsc | 3600 | 2233 | ef520531dfd4429d |
| max-68010-pal | 3128 | 1984 | 62c6f95516df9293 |
| max-68020-ntsc | 3600 | 2900 | 640f85228364cc3b |
| max-68020-pal | 3128 | 2535 | 442419817343d53 |
| musashi-pal | 3128 | 2008 | 1d55728b099dbb93 |
| rc1-pal | 3128 | 2005 | 9cc597dd54302633 |

The private backup contains the exact source checkpoint, app-only ZIP and five translations. Local and remote archive SHA-256 matched: 6d17194ea1d857d5ec4bcf40a38cfe7fd21f08bca0a7586573d084ad7109993b. No original media, logs or credentials included. Production appcast SHA-256 remained f18a71f4859d44496adc5676b63073b2cc857814886630e101d52511fdcb9ab3. No new signed feed or installation test performed.
