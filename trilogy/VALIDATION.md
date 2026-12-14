# MG-02 — Native host worker qualification (2026-12-14)

Base: Lotus2Recomp ff95c4ec7484f10896489046c70503e5941667ba (isolated worktree), Musashi 313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd. No modifications to active Lotus Fusion, Save Studio, kit integration, main or Sparkle.

## Real hardware test

Apple M1 Pro / arm64. Built original reference preview core and new worker with clang, including -std=c11 -O2 -Wall -Wextra -Werror -pedantic for the worker. Existing linker alignment warning remains. No game-specific generated AOT code used; the reference backend executes original instructions via Musashi.

Private authorised reference ADF, never copied into this repository. `python3 trilogy/worker_test.py build/lotus2-worker /private/reference.adf --batches 160`: exit 0. Invalid image rejected, out-of-range input rejected, two fresh processes each completed the same 160 requests (8 fields requested per batch). Each valid final raster and all drained PCM bytes plus frame/step/cycle counters participated in the trace hash.

| Measurement | Both runs |
| --- | ---: |
| Emulated fields | 1280 |
| CPU loop steps | 17377759 |
| Modeled cycles | 181309440 |
| Batches with valid final image | 109 |
| Stereo PCM frames drained | 1226827 |

Trace SHA-256: a00d9e8ea4ac8c9ec322cf243cb64c10b328630bc1cb506e93730b4b5a817926 (matching). This is same-backend restart reproducibility, not independent original-hardware or native CPU parity. Intermediate video frames are not transferred for multi-field steps. No gameplay, real-time pacing, physical audio, GPU, HID, 2P, NTSC, save-state, or inter-title switching qualification. No public binary release.

## Remaining

Wire an application host to the worker or a future reentrant backend; qualify complete session teardown and stale-event gating at actual GPU/audio and input boundaries. Compare one-field outputs and independent reference checkpoints, including 1P/2P. Keep the existing app stable. Create Lotus I reference adapter next. See [manual](MANUAL.md).

## Embedded manual — edition 0.1.1

The documentation policy is English-only on GitHub. All six complete translations are private build inputs; no localized text or bundles are committed. Swift/AppKit reader and packaging self-tests passed on Apple M1 Pro (arm64): seven bundled editions, eight chapters each, rendering, search, persisted manual language, missing/invalid/unsupported locale fallback, unchanged technical examples, and strict deep ad-hoc signature verification. The local development app is a manual-only shell, not a playable release. The diagnostic worker and its previous results are unchanged. Independent linguistic review and manual visual checks are pending. See [embedded manual build and integration](manual-reader/README.md).

## INT-06 shared Session Engine qualification

See [native worker supervisor](session-supervisor/README.md) for the actual process-level PAL/NTSC repeatability, generation guards and fault recovery. This developer supplement does not modify the packaged multilingual manual or its translation manifest.
