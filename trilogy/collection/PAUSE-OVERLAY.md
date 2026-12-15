# Native pause overlay — Trilogy qualification

## Copper pause panel, 15 December 2026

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
