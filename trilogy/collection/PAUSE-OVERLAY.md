# Native pause overlay — Trilogy qualification

14 December 2026. Based on the existing IE14/D12 collection commit `f2cacbb`. The shared Interface Engine source is pinned to AmigaRecompKit `d66c0e9dc7a2ff13098c8f9953564289e49985ef`.

## Behavior

- Escape pauses the running preview and displays the Demoscene pause OSD above the existing Metal presentation. The last visible raster remains underneath. A static Copper-inspired stripe, pause symbol and localized resume instruction do not modify guest pixels or renderer settings.
- If a single guest request is outstanding, show PAUSING until that request completes. No further guest requests are issued. A new Escape after the boundary resumes; a repeated key event or an Escape during settling never queues a resume.
- The host owns the actual pause, input neutralization, worker, presentation and audio lifecycle. The overlay is passive. It is not a guest pause patch, a timer, an input monitor, or an audio driver. Native sheets and text editing retain Escape ownership.
- Closing, stopping or replacing the worker clears the session-scoped overlay. Opening Help or losing focus pauses and neutralizes the keys without automatic resume.

## Qualification

Apple M1 Pro. Shared AppKit component: 28 native bitmap renders (seven languages, paused/settling, two sizes), passive hit-test and session/settling/resume guards. The existing native Interface Engine regression and IE14 offscreen renderer suite passed.

The actual collection qualification passed four PAL/NTSC reference restarts and the AppKit timer preview: boot field 1280, pause field 1380, resume to 1400. The host Escape handler, autorepeat guard, frozen field count, neutral input, overlay visibility, resumed state and final cleanup passed. Existing D12 GPU drain/restart and IE14 visual transaction checks passed. This is scripted host/worker qualification, not a physical keyboard race or subjective visual audit.

The seven complete existing offline manual editions remain 0.1.4. The manual's existing pause/neutralization instructions continue to apply; this supplement documents the new Escape resume behavior. No installed app, update feed or original game data is changed. Physical playback and other game adapters remain separate gates.

The internal local package passed strict deep ad-hoc signature verification and all seven existing manual self-tests.
