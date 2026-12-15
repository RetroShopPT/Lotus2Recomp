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
