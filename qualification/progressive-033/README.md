# Progressive 0.33 · Restart and race recovery

This release builds on [0.32](../progressive-032/README.md) at
[640a3ed](https://github.com/RetroShopPT/Lotus2Recomp/commit/640a3ed4bc9b4f25130e2785e4627a367e361451).
The shared UI, Paula HD and CPU dependencies retain the 0.32 pins.
The Lotus host owns the relaunch and the lifecycle of the paused machine.

## Restart flow

1. Open Interface Studio with Command-comma. Change CPU Engine or video timing.
2. Check the active and proposed profiles in the confirmation sheet.
   Later is the default keyboard action. It keeps the selection for the next launch.
   The footer offers another chance to restart while a change remains pending.
3. Restart Now verifies persisted settings, saves a local checkpoint if requested
   and verifies the settings backup. A failed save leaves the session open.
   The helper waits for the current PID to exit, then opens the same bundle.
   The selected engine starts at boot. An instant mid-race CPU swap is unsupported.
4. Save & Backup → Resume Race Checkpoint… starts the saved profile and rebuilds
   the race. Save an unrelated race before replacing it. The player can also
   choose Save Race Checkpoint manually in windowed mode.

A volume change must not prompt. Returning to the active CPU and timing cancels
the pending restart. Opening the panel or launching with a saved preference
must not cause a prompt loop. The engine choice is read back from the same
preferences suite as normal launches. The earlier stale preference observation
was not reproduced under controlled conditions.

## Recovery limits

The simulation worker stores two five-bit port values per step, in two bytes.
The bounded log stops accepting new steps at 216,000, about 72 minutes at
50 steps per second. Overflow disables saving that session. Existing files are
preserved. The local Race Checkpoints folder is inside the app's Application
Support directory. Leave the timestamp and UUID in the file name intact.

Only the original, hash-checked disk works. The payload includes no disk,
ROM, guest memory dump, raw keyboard events or audio. A SHA-256 envelope
detects damage. It cannot authenticate a third party. Use only your own files.
Restore uses the recorded engine and timing in a new process. It drains audio
without playback during replay and checks the full emulated memory digest,
PC, fields, cycles, steps, disk reads, blits and PCM count. Divergence stops
recovery. Press Esc after a successful recovery. The recovery time grows with
the length of the race. Hidden CPU and peripheral state are not serialized.
No equivalence across versions, processors or physical hardware is claimed.

## Reproduce

Use the dependency variables from 0.32. For the private package, supply the
six matching manuals and set OLD_ZIP to the original 0.32 archive. The private
test disk remains outside the repository. Tests run on a logged-in Mac and
may open temporary windows. Install tests target disposable copies only.

```sh
q=qualification/progressive-033
make -j2 check neo68k-adapter-check pause-overlay-check preview-check
sh interface/validation/check_portable.sh .
python3 docs/manual/test_manual.py
python3 "$q/test-decisions.py"
python3 "$q/test-restart.py"
bash "$q/stage-app.sh" "$OLD_ZIP"
app="$PWD/build/Release033/Ultimate Lotus 2.app"
"$app/Contents/MacOS/InteractivePreview" --configuration-test
bash "$q/check-app.sh" "$app" "$PRIVATE_ADF" "$PWD/build/races"
bash "$q/stage-sparkle.sh"
for n in 29 30 31 32; do
    bash "$q/check-sparkle.sh" "$UPDATES/Ultimate-Lotus2-0.$n-$n.zip"
done
```

The trial compiles the app delegate with an isolated entry point, suite,
checkpoint folder and backup folder. It disables update checks and drives
AppKit sheet responses. It uses the same linked CPU and audio libraries.
The optimized app is separately tested with the real Studio controls and
accelerated race scripts. Trial artifacts under build stay private.

## Signed artifacts

| File | SHA-256 |
| --- | --- |
| Ultimate-Lotus2-0.33-33.zip | `94f4a84782530adb7b5d48640041968b8a351498c2035db704cfbf7041d057cb` |
| appcast.xml | `f18a71f4859d44496adc5676b63073b2cc857814886630e101d52511fdcb9ab3` |

The private Apple Silicon app is ad hoc signed and has no notarization.
The independent signed channel requires both the ZIP and signed feed.

## Validation on Apple Silicon

- The native configuration, controller, audio, Metal, overlay, T3 adapter and
  portable regressions passed. The six manuals passed catalogue validation.
- The decision test checked 3,375 active/previous/target combinations and
  seven sets of strings. The AppKit trial ran Later, Restart Now, a boot
  with 68020 and a second relaunch with the original T3 checkpoint.
- Five independent replay trials reached field 3,122 and continued to 3,123
  after exact RAM and counter comparisons. The runs used T3 PAL, RC1 PAL,
  Musashi 68000 PAL, 68010 PAL and 68020 forced NTSC. Damaged payloads and
  a deliberately divergent input stream failed recovery as expected.
- All eight scripted CPU/timing race checks matched the previous audio
  hashes without render errors or dropped PCM. The signed local feed
  upgraded disposable builds 29, 30, 31 and 32. Each installed executable
  and manual directory matched the packaged build.

These checks use scripted input on a Mac. They do not measure original
hardware timing, physical two-player controls or subjective sound quality.

The first UI fixture used the application identifier as a separate preferences
suite and stopped before the first window. The five replay tests had already
completed. The fixture now uses a dedicated settings suffix and accepts only
an explicit checkpoint argument for recovery. The UI phase was repeated with
`python3 "$q/test-restart.py" --window-only`. This fixture is excluded from
the signed application.
