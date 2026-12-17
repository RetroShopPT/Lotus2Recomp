# Monica HD D30 — guarded qualification dispatch and process-isolated audio starts

17 December 2026. **Experimental host diagnostic and startup safety fix; not a release or a proven repair for the AVFAudio exception.**

Parent: Lotus2Recomp D29 `5b88313`, branch `experimental/progressive-040-monica-d29-audio`.
The generic AmigaRecompKit D28 and other applications/motors are unchanged.

## Why

An earlier accidental launch of the candidate using the wrong `--manual-test`
argument reached normal interactive startup, where AVFAudio logged **"player did
not see an IO cycle"**. The D29 real-time PAL/NTSC lifecycle tests passed,
but all eight starts occurred in the same process, so they did not exercise
cold initialization in independent processes. The exception has not been
reproduced in a controlled test, and no engine-start order change is justified.

## Implementation

- Before constructing any AppKit, Metal or AVAudioEngine instances, the host
  now validates arguments ending in `-test` against the known supported test
  flags. Unknown options (including `--manual-test`) exit 2 with a diagnostic
  instead of unexpectedly falling through to normal startup.
- `display-tests/check-launch-options.sh` verifies the actual native host
  executable rejects two malformed test flags without entering application
  startup. `make preview-check` runs this regression automatically.
- `display-tests/AudioStartupTest.swift --isolated` launches eight fresh
  subprocesses (four PAL, four NTSC), each constructing a real, fully muted
  AVAudioEngine output and testing prefill, pause/resume and shutdown. A child
  crash or nonzero exit fails the parent rather than being hidden by later
  cycles. `display-tests/check-audio-startup.sh` also retains D29's original
  eight same-process lifecycle cycles.
- No ADF/ROM, audio capture, change to device selection, system volume,
  user defaults, installation, Sparkle, GPU pipeline or normal audio lifecycle.

## Verification

- `sh display-tests/check-audio-startup.sh`: **PASS**, 8 standard and
  8 isolated real-time PAL/NTSC cycles on the connected Apple Silicon Mac.
- Full native host `make -j2 SWIFTC='swiftc -j4' preview-check`
  with pinned ARK, NEO68K, Musashi, Interface Design Studio and Sparkle:
  **PASS, exit 0** on MacBook Pro M1 Pro. Includes native D30 malformed
  argument refusal, settings, controllers, GPU MetalFX/CRT D17–D18, SDR/EDR,
  offline AVAudioEngine and HID regressions.
- The first launch-option test was blocked by the test harness not supplying
  the dynamic Sparkle framework to the standalone native binary (dyld exit
  134). macOS may strip `DYLD_*` when invoking `/bin/sh`; the checker now
  receives the pinned framework path and sets it directly for each native
  subprocess. The check then passed and the full native suite passed. This
  was a **test harness dependency issue**, not evidence of an AVAudioEngine
  crash or a failure of the startup guard.
- Real gameplay, interactive startup with lawful ADF, physical device
  reconnection and the precise AVFAudio exception: **not validated**.
- Real-time constructor timings from these runs are diagnostic only. They
  measure device graph creation, **not input-to-audio latency**.

## Next

Qualify the native host CLI refusal with a full build, check all existing
regressions, isolate an interactive launch using a test-only guest-free
scenario if technically possible, and investigate device-route transitions
only if a reproducible fault is captured. Preserve the stable app and D29.
