# Monica HD Engine D27 — experimental offscreen GPU readback

16 December 2026. **Experimental test-only integration.**
Parents: AmigaRecompKit D26 `30c1436f86240495f4310ad3c452de7f95c35b1c`; Lotus2Recomp D26 `0778031cf4f1b5d28495afe6688411199927881d`.

## Contract

A standalone Objective-C caller uses the existing checked RGBA8-to-BGRA8 converter, uploads its full-stride destination to a shared BGRA8 Metal texture, blits to a private texture and copies the result to a shared buffer with 256-byte-aligned rows. The caller waits for successful command completion before readback. The fixture checks every source, CPU-output and GPU-output channel against an independent synthetic pattern, plus source, destination and GPU-buffer padding canaries. Invalid one-byte-short source descriptions are rejected without changing the destination or backend status; no upload occurs for that rejected call.

Four shapes (1x1, 17x11, 320x200, 2048x2048), two actual source capacities (complete stride and active extent only), and three requested backends yield 24 GPU readbacks and 24 rejected descriptions per binary. Different source and destination strides are deliberate. The complete destination allocation is always available to Metal. The threshold and all production source files are unchanged.

## Reproduction

Run `MONICA_D22_SANITIZE=1 sh display-engine/check-offscreen.sh` in AmigaRecompKit or `MONICA_D22_SANITIZE=1 sh display-tests/check-offscreen.sh` in Lotus2Recomp. These standalone macOS-only scripts run normal, forced-scalar, ASan/UBSan and forced-scalar ASan/UBSan variants (the option enables the latter two); they do not install anything. Metal absence is a failure, not a pass. Existing D19–D26 CPU regression scripts remain separate.

## Limitations and next step

The GPU operation is an exact texture blit, not a shader or production render pipeline. CPU instrumentation does not instrument the proprietary Metal/Accelerate implementations. This validates a synthetic offscreen caller on the tested device, not physical display fidelity, live game rendering, presentation timing or an FPS gain. Next: qualify an opt-in offscreen shader/render caller and measure dispatch overhead before proposing production changes.

## Observed qualification (16 December 2026)

MacBook Pro, Apple Silicon: both offscreen scripts passed with all four variants (96 successful GPU readbacks and 96 rejected descriptions per repository; 192 of each across both). Both existing CPU/portable regression scripts passed with the sanitizer option, including D19–D26. All four scripts exited zero. Dedicated Metal D7–D11 and full application integration suites were not rerun in this checkpoint.
