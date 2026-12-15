# Native pause overlay — Trilogy qualification

## Integrated pause in 0.1.9

| Action | Keyboard | Mouse | Assigned extended pad |
| --- | --- | --- | --- |
| Pause an active preview | Escape | Pause Live Preview | Menu |
| Continue from the confirmed pause | Escape | Resume | Menu |
| Open Visual Studio while paused with Metal | V | Visual Studio when visible | X |

Release the control before pressing it again. The last outstanding field can still arrive after Escape. The host excludes its audio and waits for the worker before enabling the buttons. Both Standard and Big Picture preserve the last valid image when the Studio closes. Continuing is always explicit.

Gamepad controls require a live assignment established in Gamepads + Keys or Gamepads swapped. Only the two assigned controllers can operate the panel. The port line shows Menu = ESC and, when available, X = V with the localized Studio title. Simultaneous Menu presses produce one transition. During pause a separate 30 Hz timer polls only panel actions. It runs no guest steps. It stops while a sheet owns input, on resume and at shutdown. The host requires a fresh release on return and discards a disconnected controller’s token.

The [native checks](LIVE-GAMEPADS.md) cover both layouts, a real attached sheet, stale and held controls, gamepad snapshots and a four-graph offline stereo comparison. See the [shared kit rendering notes](https://github.com/RetroShopPT/AmigaRecompKit/blob/b0c907534e54d579d559f05115b99623b34ede59/docs/PAUSE-OVERLAY.md).

## Historical qualification

Use the original branch for each historical build and command below.

## Interactive pause in 0.1.6 Copper, build 7

This experimental build joins the [IE15 and stereo host](https://github.com/RetroShopPT/Lotus2Recomp/commit/3e1ef8e767f0465fa75eb9c58f8a2945d1366c1a) with the [Copper pause boundary](https://github.com/RetroShopPT/Lotus2Recomp/commit/22c3fc2562a474f4517c1deaaa04c9311982b8c5). The [interactive controls](https://github.com/RetroShopPT/AmigaRecompKit/commit/46b007d3f18397602141c44b578e6dfb76913715) are optional for other hosts. See the [build and test instructions](IE15-STEREO.md) and [validation record](../VALIDATION.md).

| Action | Keyboard | Mouse |
| --- | --- | --- |
| Pause Live Preview | Escape | Pause Live Preview |
| Continue from the confirmed pause | Escape | Resume or Run Live Preview |
| Edit the image while paused on Metal | V | Visual Studio |
| Return from the studio | Use the editor's Back or Done action | Close the editor |

The host draws the last valid image when a pending request completes and never plays late audio from that request. Only the settled pause accepts actions. Every button callback checks the current worker generation, audio state and sheet ownership. A detached studio returns to the same field and leaves the audio graph stopped. A fresh resume opens a new graph when Live Stereo was armed. Text editors and modal sheets keep their own shortcuts.

Buttons are localized in seven languages. On narrow panels only Resume appears. V still works if Visual Studio is available. If Metal is unavailable the visual editor cannot open. No new controller mapping is installed. IE15 continues to handle supported controller inputs inside the menus.

Run the shared collection gate in both modes. The qualification uses the mouse action in Big Picture and the V key in Standard. It opens the native sheet, checks isolation, closes it and verifies explicit resume. Use the same binary for the second pass.

```sh
TRILOGY_BIG_PICTURE=1 sh trilogy/collection/check-ark.sh "$ARK" "$MUSASHI" "$REFERENCE" "$MANUALS"
b=build/ark-stereo-qualification
TRILOGY_BIG_PICTURE=0 "$b/collection-qualification" "$MANUALS" "$b/protocol-fixture" "$b/lotus2-worker" "$REFERENCE"
```

## Previous Copper pause panel, 15 December 2026

Trilogy 0.1.7 combines the [original Copper pause build](https://github.com/RetroShopPT/Lotus2Recomp/commit/22c3fc2562a474f4517c1deaaa04c9311982b8c5) with IE15, Live Stereo and [two gamepad ports](LIVE-GAMEPADS.md). The panel uses [AmigaRecompKit 114ca5b](https://github.com/RetroShopPT/AmigaRecompKit/commit/114ca5b42d7f786a7df0377936c57d7fa2617c16). The Standard and Big Picture layouts share a static Copper sky, chrome lettering and a localized ESC key prompt. The panel is drawn above Metal and accepts no clicks. The existing Run Live Preview button also resumes play.

Press Escape in Live Preview. If a field is pending, the host stops scheduling requests and retires the audio graph. It accepts a final valid image from that same session and discards late audio. The wait message changes to the pause title and ESC key when the request finishes. A fresh key press then restarts the timer with neutral controls and a new audio ticket. Holding Escape or a gameplay key cannot trigger an unintended restart. A failed audio shutdown hides the resume instruction until recovery.

See the [user manual](../MANUAL.md), [build instructions](../manual-reader/README.md) and [test results](../VALIDATION.md). For 0.1.7, set IE16 to the pinned interface worktree as well. Both checks use a private local reference. No original media is included.

```sh
sh trilogy/collection/check-ark.sh "$ARK" "$MUSASHI" "$ADF" "$MANUALS" "$IE16"
TRILOGY_BIG_PICTURE=1 sh trilogy/collection/check-ark.sh "$ARK" "$MUSASHI" "$ADF" "$MANUALS" "$IE16"
```

The test creates a temporary Portuguese preference domain, routes AppKit events to the window's gameplay handler and checks the frame submitted at pause. The input monitor's focus, physical key delivery, speakers and external controllers still require hands-on testing.

## Initial build

14 December 2026. Based on the existing IE14/D12 collection commit `f2cacbb`. The shared Interface Engine source is pinned to AmigaRecompKit `d66c0e9dc7a2ff13098c8f9953564289e49985ef`.

### Original behavior

- Escape pauses the running preview and displays the Demoscene pause OSD above the existing Metal presentation. The last visible raster remains underneath. A static Copper-inspired stripe, pause symbol and localized resume instruction do not modify guest pixels or renderer settings.
- If a single guest request is outstanding, show PAUSING until that request completes. No further guest requests are issued. A new Escape after the boundary resumes; a repeated key event or an Escape during settling never queues a resume.
- The host owns the actual pause, input neutralization, worker, presentation and audio lifecycle. The overlay is passive. It is not a guest pause patch, a timer, an input monitor, or an audio driver. Native sheets and text editing retain Escape ownership.
- Closing, stopping or replacing the worker clears the session-scoped overlay. Opening Help or losing focus pauses and neutralizes the keys without automatic resume.

### Initial qualification

Apple M1 Pro. Shared AppKit component: 28 native bitmap renders (seven languages, paused/settling, two sizes), passive hit-test and session/settling/resume guards. The existing native Interface Engine regression and IE14 offscreen renderer suite passed.

The actual collection qualification passed four PAL/NTSC reference restarts and the AppKit timer preview: boot field 1280, pause field 1380, resume to 1400. The host Escape handler, autorepeat guard, frozen field count, neutral input, overlay visibility, resumed state and final cleanup passed. Existing D12 GPU drain/restart and IE14 visual transaction checks passed. This is scripted host/worker qualification, not a physical keyboard race or subjective visual audit.

The seven complete existing offline manual editions remain 0.1.4. The manual's existing pause/neutralization instructions continue to apply; this supplement documents the new Escape resume behavior. No installed app, update feed or original game data is changed. Physical playback and other game adapters remain separate gates.

The internal local package passed strict deep ad-hoc signature verification and all seven existing manual self-tests.
