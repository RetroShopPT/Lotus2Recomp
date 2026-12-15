# Live gamepads and Copper pause

The [0.1.8 host](LIVE-018.md) uses the [two-port gamepad implementation](https://github.com/RetroShopPT/Lotus2Recomp/commit/6041d797dafa5be251459b38e7d829266e5d04ec) with the interactive pause panel and IE16. The same kit revision supplies session, controller routing, audio and pause controls. A second worktree provides IE16. The live input selector is independent of the menu controller.

## Assign the two input ports

Start the Lotus II session, then choose a mode before starting the live preview or while paused. The selection applies to this session only. A new session starts with the keyboard. Use Help > Gamepads or the question mark alongside the selector to read chapter 3 in the chosen manual language.

| Mode | Port 1 | Port 2 |
| --- | --- | --- |
| Keyboard only | Arrow keys and Space | WASD and F |
| Gamepads + Keys | First gamepad and arrow keys with Space | Second gamepad and WASD with F |
| Gamepads swapped | Second gamepad and arrow keys with Space | First gamepad and WASD with F |

1. Connect the pads in macOS. The host samples only the extended profile exposed by GameController. It never prompts for pairing, changes firmware or requests rumble.
2. Return both D-pads and left sticks to the center and release A. Each port arms independently after two neutral samples. The port line shows Release controls until then. Keys means no pad is assigned to that port.
3. Steer with the D-pad or left stick. A sets the fire bit. The stick engages at 0.65 and releases below 0.31 for each axis. Opposing directions cancel after combining the pad and keyboard.
4. Press Escape once to pause. One outstanding request can still return its last raster. Its audio is excluded. Wait for the on-screen ESC key before resuming. Release the controls again after returning from Help, a pause or the visual editor.
5. The remaining pad keeps its port after a disconnect. If you connect a replacement, it must first return to neutral. Swap the two ports while paused if needed. Stop Session clears both routes.

## Test boundaries

The shared AmigaPlayerRouting implementation keeps existing connections in their slots when macOS changes enumeration order. The host supplies temporary connection tokens and queries the selected controls directly. No serial number, device assignment or play-mode preference is saved. The two ports refer to the worker protocol. The active game decides how to interpret them.

The [normal native check](../manual-reader/README.md) runs synthetic controller fixtures and a live worker test. The tests use local extended gamepad snapshots and AppKit key events. They do not generate system input. Both the visual editor and controller menu keep their original keyboard and pointer support. No audible signal is required.

```sh
TRILOGY_BIG_PICTURE=1 TRILOGY_IE16_RENDER=1 sh trilogy/collection/check-ark.sh \
  "$ARK" "$MUSASHI" "$REFERENCE" "$MANUALS" "$IE16"
```

Repeat with TRILOGY_BIG_PICTURE=0 for Standard. The private manuals directory must contain all seven 0.1.8 editions. The package uses the English master in Git. Consult the [validation record](../VALIDATION.md) for the actual checks and limitations.

## Separate silent output test

Run this only when it is appropriate to open the default output. It sends zeros through the same stereo graph, uses its own five-millisecond test timer and checks pause, restart and stale requests. It has no guest or media input. It never changes the default output or device volume. The executable is excluded from the application.

```sh
sh trilogy/collection/check-silent-output.sh "$ARK" --silent-output
```

For each graph, the pulled and discarded counts must add up to the number of frames sent. The test checks continuity separately. It exits with status 3 if the callback needed silence for any unavailable frames, even when accounting passes. Status 0 requires both checks to pass. The Gaps indicator exposes this count during live playback. A short silent test cannot establish audible quality or latency. Compare light load with sustained load before changing buffer limits or promoting this path.
