# Progressive 0.36 — C14 and NC13 engine checkpoint

From a46f97427c32d5a386f235527d4aa7eb2904d703, preserve the 0.35 branch and package. This is a new experimental branch only. No Sparkle feed modifications.

## Integration boundary

- NEO68000 C14 pinned at a9891e4c56ec76bf8f63a132cddf22e505b86b35. The actual Lotus bus profiles use C14's guarded micro-operation batches, maximum eight, stopping on each bus callback, deadline or architectural retirement. Boundary and PRIME remain single-stepped: the first trial exposed a difference in the host boundary visit counter despite identical RAM, PCM and pixels. That counter is part of the restart replay mark; preserving it is mandatory. The standalone C14 device coordinator and detached XTREME/AOT path are not substituted for the current host calendar.
- NC13 pinned at bea4ef0d069e33c76cc5ca02e550b5ed821110f0. In the actual host, six shared hardware headers supply Copper issue, Blitter, CIA input, OCS snapshots and raster rendering. The small Copper adapter retains the previous paired-fetch cadence, PAL/NTSC field boundary and interrupts. The independent slot DMA scheduler, CIA timers, advanced AGA and SAGA rendering remain separate, not enabled on the guest. Keep the existing RC7 audio bridge, beam ABI and controller adapters.
- Manual EN plus five private translations updated. Display D16 and the existing progressive identity retained.

## Reproduce

Use the prior qualified 0.35 build (including its C objects and static libraries), the exact C14 and NC13 checkouts, and unchanged ARK_SOURCE/MUSASHI/SPARKLE_DIR pins. Set NEO68K_SOURCE to C14, NC13_SOURCE to NC13, and PRIVATE_ADF to the separately supplied private reference. No disk, RAM contents or private logs are committed.

```sh
make -j2 check neo68k-adapter-check neo68k-boot-check
bash qualification/progressive-036/check-parity.sh /path/to/lotus-progressive-035
make -j2 preview-check
python3 docs/manual/test_manual.py
bash qualification/progressive-036/stage-app.sh /path/to/verified-0.35.app
app="$PWD/build/Release036/Ultimate Lotus 2.app"
"$app/Contents/MacOS/InteractivePreview" --manual-reader-test
bash qualification/progressive-036/check-app.sh "$app" "$PRIVATE_ADF" "$PWD/build/races-036"
```

Local test data is read-only. Parity compares 600 fields in T3, RC1 and Musashi 68000, PAL and NTSC, at ten checkpoints each (RAM digest, CPU/beam counters, Blitter/valid frames, cumulative PCM and RGBA digests). Physical timing and full slot-DMA integration remain unqualified. Existing replay format unchanged; a cross-version replay trial is still required.

Native model, four adapter checks, T3 600-field stride parity and all six independent old/new cases passed (60 exact checkpoints). Six manual source catalogues and structure passed.

## Packaged host result

Source ce043883cfab5993c2cb8c1cc21071edad300152. Fresh M1 Pro native preview checks and six actual WebKit manuals passed. The ad hoc signed app-only candidate passed all eight accelerated regressions; no rendering errors or dropped PCM. Every hash matches 0.35.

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

Private Drive verified SHA-256: source and translations 55fe4e965c5c9e72b354df48e4dac58b46c58143c9ac2f811a329423b672f9e3; app-only ZIP 382ddcf4ca2ddf58cc40c7b1444043cb892cf8bdb0466838bc8a68a1c4f07ced. Existing production appcast unchanged (SHA-256 f18a71f4859d44496adc5676b63073b2cc857814886630e101d52511fdcb9ab3). Signed-feed and cross-version replay qualification remain open. No installation or release.
