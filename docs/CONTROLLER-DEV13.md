# Controller Dev 13 · Stick calibration

This branch integrates [Controller Dev 12](https://github.com/RetroShopPT/Lotus2Recomp/commit/c806d59a852ea6a766f36bc757ad9c721e230777) and [Progressive 0.31](https://github.com/RetroShopPT/Lotus2Recomp/commit/78316b4105cdd30b69adb10f7b9f7bbfa7641a20) in [the integration commit](https://github.com/RetroShopPT/Lotus2Recomp/commit/7fc22540aef0d65920d52f6f3b6e16fa56a16160). The combined host retains D13, the Timing T3 default, the Paula HD RC6 live controls and the optional CPU choices. The 18 files under `controller-engine/` match [AmigaRecompKit Dev 13](https://github.com/RetroShopPT/AmigaRecompKit/tree/a9b37ffd2ba7596ec24ec455dee7655c7dbe2b0a/macos/ControllerEngine).

## Using the controls

Pause and open Controls > Calibrate Stick. Select P1 or P2 before swapping ports. Move both axes if X/Y is missing. GameController uses the left stick. Classic USB HID uses X and Y. For GPA or Bliss-Box, use Smart Assign first and repeat the assignment after changing the attached controller.

Release the stick and click Start. Keep it still until the center has been measured. Trace a slow circle along the outer edge until all eight sectors light up. Let the stick return to center. If the test stops, check the connection, return to the window and restart.

The white ring shows the raw reading. The colored dot previews the correction. Test the dead zone from 3% to 35% per axis. The initial setting is 10%. Release all controls and click Apply. Switching players or closing the window discards an unfinished test. Reset removes the selected player's correction immediately.

The correction affects digital directions for this session. The D-pad, Fire and saved mappings keep their existing behavior. Input Monitor continues to show raw input. Recalibrate after reconnecting, losing an axis, switching input systems, applying a new assignment or restoring a backup.

The kit includes a [standalone keyboard simulator](https://github.com/RetroShopPT/AmigaRecompKit/blob/a9b37ffd2ba7596ec24ec455dee7655c7dbe2b0a/macos/ControllerEngine/README.md) to practice with two virtual sticks. It runs independently of the host.

## Integration details

- The calibration sheet requires a paused session, the current host scope, a matching backend and a live, complete X/Y pair. Readings are taken at a nominal 30 Hz. Losing focus interrupts the draft.
- Apply checks the current connection, model, backend, buttons and directions. A corrected stick must also be at rest. Smart Assign rechecks any adapter identity while paused. GPA and Bliss-Box correction requires a matching, verified slot. A pad swap behind the same USB adapter can go undetected while playing. Pause and reassign after a swap.
- GameController reads the left thumbstick and D-pad separately. Classic USB HID uses a connection-checked snapshot of X, Y, hat and D-pad. This path uses no timing-history sorting or synchronous HID feature reads. Positive Y points up. Devices supplying only one axis can still use the Input Monitor.
- After calibration the host normalizes each half-axis separately, applies a linear dead zone and tests the digital threshold strictly beyond ±0.4. Physical hat and D-pad directions remain available. The mapping runtime resolves opposite directions, preserves the existing Fire bindings and waits for neutral before arming.
- The guest still receives digital controls. Keyboard and port swapping use the existing paths. Nothing is written to the controller, mapping files, backups or user defaults. The simulator and calibration sheet have no motor or firmware actions.

## Reproduction on Apple Silicon

Use the project's existing build setup and private prerequisites for the preview targets. The first three scripts run without a game image or attached controller.

```sh
bash controller-tests/check-stick-calibration.sh
bash controller-tests/check-smart-assign.sh
bash controller-tests/check-input-monitor.sh
make neo68k-adapter-check display-d13-check
make -j1 preview-check
make -j1 preview-hybrid-check
python3 docs/manual/test_manual.py
```

On 15 December 2026 both preview targets passed with 57 PASS lines each. The Hybrid build used the existing local profile with 8,725 AOT sites. The English and European Portuguese sheets passed native launch, duplicate-open, teardown, neutral Apply, focus, disconnect, rejection and reset tests. The production mapping tests at 50 and 60 Hz passed two calibrated sticks, reversed device order, held input before arming, Fire, D-pad conflicts, independent removal and fallback to raw input. The Classic HID fixture passed Clang AddressSanitizer and UndefinedBehaviorSanitizer. Timing T3, RC1, vector 3, IRQ and D13 checks passed. SDK deprecation warnings remain.

The [English manual](manual/Manual-EN.md) and five private translations passed revision, navigation, escaping and rendering checks with 13 chapters each. The development build and manuals are separate from installed applications and update channels.

## Hardware follow-up

There were no eligible Classic HID or GameController devices. Both live probes returned 3 without measurements. All positive controller results here used synthetic input. With hardware available, test two similar devices, reconnect one, change focus and verify the swapped ports. Repeat with a reviewed GPA configuration. Compare the raw monitor and the corrected response, then check the callback timing separately. Physical drift, polling, end-to-end delay, motor output and real two-player driving remain unverified.
