# Controller Engine Dev 11 · Smart Assign

This experiment builds on [Fusion D13](https://github.com/RetroShopPT/Lotus2Recomp/commit/e0df4cfbb5c49aba9cd451adc1c0e6d5b90e2d5e) and Progressive 0.29. The twelve Swift files under `controller-engine/` match [AmigaRecompKit 348e9c1](https://github.com/RetroShopPT/AmigaRecompKit/tree/348e9c1bfc9dda4fa65815d18a67151991248952/macos/ControllerEngine). The existing audio and CPU build pins stay separate.

## Using the selector

1. Open Controls, select the input backend and open Smart Assign.
2. Select P1 or P2. Release all inputs, then hold one button. If you want this button to replace both Fire bindings for the session, select the Fire option before choosing the player.
3. Check the live directions and Fire indicators. Repeat for the other player if needed. Release the controls, confirm and apply. Clear leaves a player empty. Automatic order followed by Apply restores the default order.
4. To refresh a saved mapping, select that device again. Reassign after reconnecting a controller or changing a pad behind an adapter. Changing the backend or restoring a settings backup returns to automatic order.

Both players use the selected backend. A confirmed single slot leaves the other empty. The keyboard still combines with P1 before the existing port swap. Menu navigation remains independent of player assignment. Indicators show physical binding sources before Hold, Toggle and AutoFire.

## Host contract

- The paused configuration sheet owns the draft. It disarms capture on loss of focus and stops polling on teardown. Apply requires a live host session, matching backend, attached selection sheet and no pending emulation work. A capture requires two neutral observations followed by two identical single-button observations. They are UI samples, not a measure of USB report rate.
- A manual session follows connection tokens, never names or list indexes. GameController object identities are retained through reconciliation and assigned monotonic tokens. The HID backend reuses descriptors until the connection token changes. Ignored element events exit before controller lookup. Digital events skip axis-range reads.
- For GPA / Bliss-Box, require fresh status on capture, review and paused resume. Compare adapter port, type, firmware and input-mode bits. Use reviewed digital defaults or a session Fire override. A model-wide map or a legacy key without mode flags cannot authorize an adapter-specific profile. Continuous gameplay performs no feature reads. A swap behind a connected adapter can go undetected until a paused check.
- No persistent profile migration, firmware changes, hardware effect requests or changes to guest input encoding. The public preview interface supplies digital directions and Fire. It provides no validated speed, surface, collision or proportional steering signal. No telemetry is inferred.

## Reproducing the checks

Use Apple Silicon with Xcode, Musashi at `313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd`, Paula RC6 at `ff52214cf538e20d31f537605d8788b360c00b58`, Classic RC1 at `c245f4f9f086287ee4381f3ec95a2f7396f21507` and Sparkle 2.10.1. Set the paths for `MUSASHI`, `ARK_SOURCE`, `NEO68K_RC1_SOURCE` and `SPARKLE_DIR` to those checkouts. Hybrid additionally needs the private expanded MOVEM profile as `NATIVE_PROFILE`. Keep that input and all generated dispatch code outside version control.

```sh
bash controller-tests/check-smart-assign.sh
make -j1 preview-check
make -j1 preview-hybrid-check
python3 docs/manual/test_manual.py
```

Set `LOTUS_MANUAL_TRANSLATIONS_DIR` to the matching private translation folder to test all six languages. Without it, the manual test covers English. See [the user manual](manual/Manual-EN.md) for the controls.

## 15 December 2026 results

| Check | Result |
| --- | --- |
| Compatibility with the pinned ARK build | 50 PASS lines. All eight executable checks repeated successfully. |
| Hybrid with the pinned ARK build | 8,725 AOT sites generated. All eight checks passed, 50 PASS lines. |
| AppKit | English and European Portuguese actions, P2-only selection, sheet launch, duplicate open, cancellation and close passed. |
| Runtime | All 64 paired button positions at each of 50 and 60 Hz passed. Covered held startup, swapped enumeration, independent Fire and direction masks, ignored extra input, loss and duplicate tokens. |
| Offline manual | Six languages, 13 chapters each. Checked navigation, tables, escaping, deterministic output and source digests. |

The initial shell wrapper stopped after the Compatibility tests when it attempted to set a reserved shell variable. The eight checks were rerun with exit checking before the successful Hybrid build. Non-fatal Apple SDK deprecation warnings remain. These results cover native builds, synthetic input, offline audio and display checks. No physical input latency measurement, race validation, motor output or distribution was performed.

Next, check two identical controllers on both backends, adapter swaps during pause, loss of focus and reconnection. Measure end-to-end response with a physical setup before claiming a latency improvement.
