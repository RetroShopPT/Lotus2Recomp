# Lotus 2 with selectable Faithful

Local Apple Silicon experiment based on D32 at eac2423d394b17e6513bd28328fc976a3878606e.
Open Settings with Command-comma and choose Processor, CPU, NEO68K Faithful F3.0 (Experimental), then Restart Now. Restart starts a new session. C14 Timing T3 remains the default. Choose it or Musashi 68000 to switch back. The equivalent flags are `--cpu-faithful`, `--cpu-t3` and `--cpu-musashi`.

The app has a separate bundle identifier and configuration suite. There is no updater or bundled disk. It can read the existing validated local game disk. Do not overwrite or distribute the stable app. The existing save location and replay format remain in use. Resume a checkpoint with its original engine. Cross-engine resume is unqualified.


## 29 December 2026 — experimental CPU pin refresh

Current Faithful pin: `779c208de8d43636b63fea4cd2e90d9bac1a8d1d`. Earlier game-local and application results below describe the previous candidate `693b70d47e5ee1af0ba6ecc14f47393333ca2751` and are **not** release or gameplay qualification of this new pin. ARK_SOURCE, NC13_SOURCE, C14, Musashi, the default CPU, application settings and update channel remain unchanged. The new Faithful revision contains the generic ARK bus/exception runtime changes; it is not silicon-qualified. Do not select the new CPU by default.

Source-only Linux-02 preflight, using verified input SHA-256 `51f489af777a5caaecd07aa41fd43fdf8066847abe90bf2dbd9ee772096d3e3c` and 36-header SHA-256 `d91de548230ccd500de602b9a18165179be7c2262d3ecfd5941194565850949e` (F30 C inputs unchanged from `f6cbfa2`): GCC 15.2 strict C11 O2 portable bridge, 400 fields each PAL/NTSC at caps 8 and 256, exact parity. PAL 6,294,043 retired and NTSC 5,296,799 retired; 200 IRQ acknowledgements and 600 stack writes each. Standalone ports test at cap 256: 1,024 input pairs per standard, 3,072 reads and 3,072 writes each, PAL 32,223,117 and NTSC 27,117,225 retired. A separate Clang ELF build using all eight Makefile CPU sources prefixed 70 symbols, rejected any unprefixed 68k reference, co-linked with an unprefixed archive of the same candidate and reproduced the 400-field results. This is a namespace preflight, **not** actual Apple Mach-O linking or a C14 comparison. No disk, game content, playback, GUI, or proprietary data used.

Mac was offline; native Apple Silicon packaging, actual dual-engine adapter checks, ARK/Metal/audio runtime compatibility and sustained presentation cadence remain required. Do not replace the stable app, publish, merge or claim Faithful 1.0; hardware evidence is pending. Reproduce the portable tests using the GRID commands below with `FAITHFUL_SOURCE` at the new exact pin (400 fields for preflight). Retain historical results separately.

## Build from the repository root

Use clean AmigaRecompKit worktrees. Set each variable to the corresponding absolute path.

| Variable | Required revision |
|---|---|
| ARK_SOURCE | cdb31c60023e05ea267723f8d0e64b96e6dcf3fe |
| NC13_SOURCE | bea4ef0d069e33c76cc5ca02e550b5ed821110f0 |
| NEO68K_SOURCE | a9891e4c56ec76bf8f63a132cddf22e505b86b35 |
| FAITHFUL_SOURCE | 779c208de8d43636b63fea4cd2e90d9bac1a8d1d |
| DESIGN_STUDIO_SOURCE | interface-engine/InterfaceDesignStudio.swift at 918a71fcac09885212e0566d9603e368e66fb10a |
| MUSASHI | built Musashi tree at 313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd |

Use a local output directory outside cloud sync for code signing. Set PRIVATE_ADF to the separately supplied reference disk. The script refuses an existing app destination.

```bash
export ARK_SOURCE NC13_SOURCE NEO68K_SOURCE FAITHFUL_SOURCE DESIGN_STUDIO_SOURCE MUSASHI PRIVATE_ADF
make -j2 neo68k-adapter-check interface-ie17-check build-faithful/InteractivePreviewARK
out=$(mktemp -d)
bash qualification/faithful/package.sh "$out"
app="$out/Ultimate Lotus 2 Faithful.app"
bin="$app/Contents/MacOS/InteractivePreview"
codesign --verify --deep --strict "$app"
for t in configuration backup quick-settings; do
    "$bin" "--$t-test" || exit 1
done
make faithful-race-check
for mode in pal ntsc-force; do
    "$bin" --realtime-race-test --full-race --cpu-faithful "--$mode" --windowed \
        --fps-trace --max-performance --fps=60 "$PRIVATE_ADF" >"$out/$mode.log" 2>&1 || exit 1
    python3 qualification/faithful/realtime.py "$out/$mode.log" || exit 1
done
(unset FAITHFUL_SOURCE && make neo68k-adapter-check)
```

With FAITHFUL_SOURCE unset the normal build keeps its original engines and update path. The opt-in build generates a prefix for the entire candidate symbol set and refuses unprefixed 68k references. C14 and Faithful each own a sequencer, queue and runtime. They share the pinned runtime and callback contracts. The host still provides the loader, NC13 calendar and audio. Each T3 driver stops on a bus observation, deadline or retirement, with single-step boundary and prime phases. Failure stops the run. There is no retry on a different engine.

This exercises the Faithful T3 bus path. It does not opt into an alternate ALU instruction-step helper, inject BERR into normal Lotus play, change XTREME, or validate slot DMA or physical MC68000 timing.

## First-stage PAL regression

This is a second scenario. The loss-by-timeout test and its input coverage stay intact. The qualifying run uses the ordinary one-player menu, manual gearbox and unmodified game clock. After the intro a controller reads the previous 320 × 200 guest image before Metal scaling. It estimates road position on rows 155–171 and pulses up to change gears while holding fire. A small sequence of lane preferences was chosen offline by measuring speed over 200-field driving segments. Only physical port inputs reach the running machine. The driver is specific to the first PAL stage.

A separate check fingerprints the light text mask of the visible LEVEL COMPLETED banner. The reference banner was confirmed visually, with two seconds left. The driver keeps running through the finish and fade. A missing banner, a short capture, a different CPU, a failed audio drain or a differing parity row fails qualification. No ROM, screenshots or memory are included in the repository.

Run the following with the same exports as above. Finish each build before starting another build in this directory. The audio dependency target can rebuild static libraries used by Swift.

```bash
make faithful-ports-check
make faithful-stage-check
"$bin" --realtime-race-test --finish-stage --cpu-faithful --pal --windowed \
  --fps-trace --max-performance --display-low-latency --display-reuse --fps=60 \
  "$PRIVATE_ADF" >"$out/stage.log" 2>&1
python3 qualification/faithful/realtime.py --require-stage "$out/stage.log"
```

Faithful and C14 independently produced the same control stream in two headless runs. Faithful then recorded a temporary tape of 15,300 joystick bytes. The harness requires an exact byte count and accepts only the 32 physical input combinations. It refuses to overwrite a tape. Empty, truncated, oversized, invalid-button and NTSC stage inputs were rejected. Use `build-faithful/faithful_race "$PRIVATE_ADF" pal faithful --stage-record "$out/inputs"` to save a fresh local tape, then use `pal t3 --stage-replay "$out/inputs"` or `pal musashi --stage-replay "$out/inputs"` on the same runner and disk. Each invocation starts a new process. A replay tests identical field-indexed controls, which need not produce the same race on differently timed engines.

The headless Faithful and C14 runs each showed the finish banner first at field 14,783 and for 305 fields in total. Both recorded 13,956 valid fields, 219,024,896 retired instructions, joystick checksum e8e03d28bfc2e6c and zero dropped PCM. All 255 rows compared byte for byte. The real-time auditor checks these counts, whole-run cadence, the driving interval from field 2,260 to 14,783 and the existing audio and presentation checks.

### PAL stage results at code commit 7d21f99

The signed experimental app on M1 Pro reproduced the headless finish and input checksum. It presented 18,066 images during the run, with zero render errors, audio clock faults, rejected samples or core drops. All 14,664,416 scheduled PCM frames were accounted for, including 6,708 discarded at pause or shutdown. The run did **not** sustain the required cadence. Of 264 sampled driving intervals, 76 fell below the lower bound. The app window was occluded at the final observation. The executable SHA-256 was 1483a40304e867deabe6e8787e0e5a082f037115c625ed87660f3580c12a218d.

| Interval | Guest Hz | Render FPS | Cadence |
|---|---:|---:|---|
| Entire sampled trace | 46.49 | 54.65 | Fail |
| Driving through the finish | 46.06 | 54.48 | Fail |
| Last five samples | 50.11 | 59.61 | Pass |

A second attempt with the same flags ended early with exit code zero. Its last sample was at field 12,540 and there was no final audio or display report. The auditor rejected it. Always run the auditor with --require-stage after the application. This additionally rejects a successful loss-by-timeout run as a substitute for the stage test.

Musashi replayed the same 15,300 joystick bytes with the same checksum but did not show the banner. With the identical tape, the two runs had 880 and 882 valid fields at field 1,800 (Faithful and Musashi respectively), and 1,269 and 1,279 at field 2,400. To isolate the eight-field difference in this interval, a separate local experiment removed eight neutral fields starting at offset 2,000 and appended eight neutral fields at the end. This also missed the banner, as did letting the same lane controller steer from the Musashi image. The three failures remain recorded. They do not establish an instruction defect. Investigate loading timing and the first gameplay divergence before using a common replay as a cross-engine gate.

## Local game qualification on M1 Pro

A single input sequence drives the menus, accelerates, steers in both directions, brakes and releases. Visual inspection confirmed countdown expiry, fade and the score table in both Faithful runs. This covers a loss by timeout. The PAL finish test above covers a separate route. A two-player session and an NTSC finish remain open. No RAM, captured frames, game data or logs belong in Git.

| Timing | Fields | Faithful / C14 valid | Musashi valid | Faithful / C14 retired | Matching rows |
|---|---:|---:|---:|---:|---:|
| PAL | 7,800 | 5,964 | 5,977 | 113,972,456 | 130/130 |
| NTSC Force | 9,000 | 6,912 | 6,925 | 108,638,533 | 150/150 |

Every 60 fields, compare the RAM digest, CPU/beam counters, PC, blits, valid frames and cumulative stereo PCM and pixel hashes. All six headless sessions finished with zero dropped PCM. Musashi ran separately as a compatibility check. Its counters differ. The app passed Settings, backup and Quick Settings tests. The packaged PAL accelerated race checks also passed at 3,128 fields with C14 and Musashi, with zero render errors and zero PCM drops. Seven dual-engine adapter checks and the four ordinary adapter checks passed, including vector 3 and IRQ3. The 23 shared IE17 sources matched the pin.

## Real-time interpretation

The original short test checks the final five samples. An initial concurrent PAL test requesting 120 Hz failed at 46.87 guest Hz. With Max Performance and a 60 Hz presentation request the short test passed at 49.53 guest Hz PAL and 59.05 guest Hz NTSC. These are final windows. The extended mode keeps the existing app checks and runs the same inputs as the headless test. The additional audit compares final counters with the headless reference and checks both the total sampled interval and the timed driving interval against the existing three-Hz tolerance. It reports slow sample counts. Presentation frames may repeat, and are not unique guest rasters.

### Extended measurements at code commit 16bd805

Apple M1 Pro, windowed, original audio with automatic pause/resume, Max Performance at 60 requested presentation FPS. All runs reached the expected CPU, field and valid-frame counts with zero core audio drops, zero rejected audio, zero sample-clock errors, zero rendering errors and an empty retired queue. Flushed samples at pause and shutdown are accounted for separately. The packaged executable SHA-256 was 6672c155f93f75437db71075cdc3d71f3c6e39af4097797d5e5d30c395bab3bc.

| Mode and queue | Guest Hz over trace | Guest Hz driving | Render FPS driving | Slow driving intervals | Final five guest Hz | Extended check |
|---|---:|---:|---:|---:|---:|---|
| PAL adaptive | 46.37 | 46.18 | 54.13 | 24/72 | 49.76 | Fail |
| PAL depth one | 48.49 | 49.15 | 57.96 | 7/68 | 47.28 | Pass |
| NTSC Force adaptive | 58.65 | 58.93 | 55.14 | 5/60 | 59.72 | Pass |

In Settings, select Max Performance, 60 FPS and Metal queue → Low latency · 1 frame for the passing PAL configuration. For PAL depth one, add `--display-low-latency --display-reuse` to the real-time command. Max Performance already enables exact texture reuse. Only the queue policy changed deliberately. Host load also changed and the first PAL window was occluded at the final sample. The repeat establishes a passing configuration on this machine. A controlled comparison under matched load is still needed. The aggregate tolerance does not guarantee every interval met target. Keep the failed trace in the results.

## Oracle and Matrix GRID

Only the portable bridge and synthetic workload run on the workers. Use the same candidate and the six native sources selected by `scripts/neo68k_f30_grid.py` at this pin. Build from the Lotus root, using Clang on WINDOWS-01 and Linux-02 and GCC on Linux-01.

```bash
n="$FAITHFUL_SOURCE/native"
"${CC:-clang}" -std=c11 -O3 -Wall -Wextra -Wpedantic -Werror -UNDEBUG \
  -Ipreview -I"$n" qualification/faithful/grid.c preview/faithful_bridge.c \
  "$n"/neo68k_{exception,runtime,memory_bridge,bus_prefetch,bus_exception,bus_cpu}.c -o bridge
./bridge pal 8 7800
./bridge ntsc 8 9000
```

| Worker | Second batch cap | PAL seconds at cap 8 | NTSC seconds at cap 8 |
|---|---:|---:|---:|
| WINDOWS-01 | 7 | 58.735 | 53.625 |
| Linux-01 | 1 | 40.606 | 39.487 |
| Linux-02 | 256 | 36.712 | 37.785 |

Each worker repeated the run with its second cap. All six runs per timing matched. PAL retired 122,733,865 instructions with 3,900 IRQ3 acknowledgements. NTSC retired 119,177,999 with 4,500. Both returned through RTE. On Linux-01, rebuilding with GCC -O1 -g -fno-omit-frame-pointer -fsanitize=address,undefined -fno-sanitize-recover=all and repeating 400 fields per timing at cap 8 matched the optimized binary without sanitizer errors. These wall times measure a CPU loop with field deadlines, without the game, Metal or audio.

### Two-port interrupt regression

The `ports.c` test runs a small independent guest routine. An IRQ3 handler reads both JOY registers as words and the odd-address CIA-A port as a byte, then executes RTE. The test checks the captured direction and active-low fire state of each port, untouched CIA bits, the access order and stack recovery after each pair. The two ports span every combination of their five bits, including simultaneous switches. This is a bus test, separate from a two-player race.

Build with the same flags and six Faithful sources as the synthetic loop above. Substitute `qualification/faithful/ports.c` for `grid.c`, include `build-faithful/ark-consumer/shared-headers` for NC13 cia_input.h and joystick_model.h, and pass only the timing and cap as arguments. Run both PAL and NTSC.

| Per timing | Input pairs | MMIO reads | Stack writes | Retired | Guest ticks |
|---|---:|---:|---:|---:|---:|
| PAL | 1,024 | 3,072 | 3,072 | 32,223,117 | 1,160,380,416 |
| NTSC | 1,024 | 3,072 | 3,072 | 27,117,225 | 976,568,320 |

The Mac used cap 8. WINDOWS-01 used LLVM-MinGW Clang at cap 7, Linux-01 GCC at cap 1 and Linux-02 Clang at cap 256. All matched. Linux-01 repeated the entire matrix at cap 8 under ASan and UBSan without diagnostics. Workers received source and synthetic tests only.

## AS-04 research

See [AS-04 experimental integration](../as04/README.md) for the opt-in policy and palette benchmark.
