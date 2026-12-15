# Controller Dev 12 · Input Monitor

This experiment combines [D13 and Controller Dev 11](https://github.com/RetroShopPT/Lotus2Recomp/commit/9814b416989f33d3f32db3c6def189a9a81225a5) with [Progressive 0.30](https://github.com/RetroShopPT/Lotus2Recomp/commit/26b392f685977a9e545c7ebdcaa5c13b830c5667). The [merge](https://github.com/RetroShopPT/Lotus2Recomp/commit/84aa4335ddf74f06628d7f954bdfb55d6ec9842b) retains the T3 compiler flags and the D13 qualification source. All 15 files under `controller-engine/` match [AmigaRecompKit Dev 12](https://github.com/RetroShopPT/AmigaRecompKit/tree/1a49eedf36cfa22a07c9e56a3eebbb44b9818aae/macos/ControllerEngine).

## Read the data

Open Controls and select Input Monitor. The cards follow [Smart Assign](CONTROLLER-DEV11.md) or automatic order, before the existing port swap. Both use the selected backend. Each card displays current button numbers and directions. A single observed axis produces one line. Both axes produce a point. Missing or invalid data is unavailable. Positive Y points up. These values have no effect on the guest.

Classic USB HID measures time from the processed digital change in the main-loop callback to host input sampling. Both timestamps use the same uptime clock. The measurement ends before mapping and emulation. Only the two selected gameplay sources can accumulate samples. Inputs in the paused panel update at up to 15 Hz and never populate the timing window. GameController provides live left-stick and digital values without a comparable time measurement.

Each live HID connection has a fixed window of 128 accepted measurements. The panel reports sample count, median, nearest-rank p95 and maximum. Pause and loss of focus keep prior results and invalidate unfinished observations. The first resumed sample establishes a baseline. Superseded counts changes replaced before a sample. Discarded counts rejected or interrupted samples, including delays above one second. A press released between samples does not count as a measured hit. Reset clears timing for all active HID connections. Reassignment resets the window. A replacement device starts empty.

The figures exclude USB transport, game execution, rendering and display response. Do not infer polling frequency or physical latency. No speed, surface or collision data was invented. No proportional guest input, firmware transfer or motor output is enabled by the monitor.

## Local checks

Use Apple Silicon and the Progressive 0.30 pins. Export `MUSASHI` at `313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd`, `ARK_SOURCE` at Paula RC6 `ff52214cf538e20d31f537605d8788b360c00b58`, `NEO68K_SOURCE` at Timing T3 `66ef6eafeb176867a41f04e2408c221c3776b43d` and `SPARKLE_DIR` at Sparkle 2.10.1. The Hybrid check uses a private expanded MOVEM profile at `NATIVE_PROFILE`. Keep that input and derived code out of source control.

```sh
make -j2 neo68k-adapter-check display-d13-check
bash controller-tests/check-smart-assign.sh
bash controller-tests/check-input-monitor.sh
make -j1 preview-check
make -j1 preview-hybrid-check
python3 docs/manual/test_manual.py
```

For a physical check without a game, connect one or two HID pads and run `bash controller-tests/check-input-monitor.sh --live-50` or `--live-60`. Press and release buttons for ten seconds. These are host sample targets. The probe opens a non-exclusive manager, uses the first two connection tokens and prints aggregate counts and delays only. Exit 2 means the manager failed, 3 means no device and 4 means a missing device or insufficient changes. Run again after reconnecting. The probe and the in-game path have different scheduling conditions.

## 15 December 2026 qualification

| Check | Result |
| --- | --- |
| Merged branch | T3 deadline, Classic RC1, odd address, IRQ, Display D13 and paired 50/60 Hz assignments passed. |
| Compatibility and Hybrid | Eight executable checks and 53 PASS lines each. Hybrid generated 8,725 sites locally. |
| UI and HID | Native sheet, duplicate-open guard, teardown, EN/PT-PT, invalid ranges, independent axes and reset passed. Synthetic HID tests also passed under ASan and UBSan on macOS. |
| Manuals | Six offline languages with 13 chapters each passed navigation, escaping, content integrity and reproducibility checks. The public source contains English only. |
| Physical probe | No HID endpoints detected. The 50 Hz probe exited 3 without a timing result. No controller was visible through GameController either. |

Next, repeat on real devices, including two identical pads, a paused GPA swap, focus loss and reconnection. Compare the selected players and the two sampling targets. Physical response requires an independent reference. SDK deprecation and linker alignment warnings were observed. No application install, gameplay benchmark or update feed change was made.
