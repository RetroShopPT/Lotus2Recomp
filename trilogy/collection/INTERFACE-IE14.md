# IE14 — Big Picture and live-session visual profile integration

14 December 2026. Development qualification version 0.1.4, not a release.

## Integration

The collection merges Trilogy IE13 (2c4180ec85e62a1468be06024fa0dc77a3e193cc) with the D12 Metal collection (0802dd73c56641eaa16f4ffb4d15e5788f016e82). The shared interface sources are pinned to IE14 b71f5353215eb19d0f7e53b64944d14627dd13c0. The D12 preview renderer files remain unchanged from its source checkpoint. The Session Engine C source is checked against its qualified pin 9583669936d468c3d2a578cacb071ffdb8a35b2f.

Standard and Big Picture presentation preferences change the layout of the catalog and Visual Remote, not operating-system fullscreen or guest timing. The seven-language common vocabulary is used for shared controls. The paused Lotus II Metal session exposes 14 masks, four picture presets and six scaling filters. The host drains the GPU before opening the editor. Drafts, search and static mask A/B do not write renderer settings. Explicit Apply and profile recall validate the current host scope, resolve all requested choices and read back actual Presenter settings. Favorites and named visual selections are stored through the existing per-game library. Cancel discards unapplied drafts. Closing the studio reopens the display generation with the last raster, without resuming or replacing the worker. Fresh sessions reset to pixel-perfect/off/nearest; recalling a saved profile is explicit. No editor in the fallback renderer or unsupported title. IE13 import/export remains a separate idle-collection operation.

The keyboard/mouse route is connected to the focused Visual Remote; native profile name editing remains separate. Physical controller navigation, on-screen keyboard, full translated legacy UI and manual visual checks are pending. No new game adapter, live audio playback, save state, GPU shader or guest execution change.

## Qualification

Apple M1 Pro/macOS, ARM64. The native collection gate passed twice (including the new visual transaction in the second run). It reproduced four real 1280-field worker traces, identical per PAL/NTSC timing mode. PAL: 109 valid image batches, 1226827 drained PCM frames; NTSC: 100 valid image batches, 1023071 drained PCM frames. The native AppKit timer test booted to field 1280, paused at 1380 and resumed to 1400; 115015 PCM frames were drained, not played.

The actual paused Metal Presenter passed the IE14 editor exercise: real 14/4/6 catalogs, draft isolation, static A/B, favorite persistence, three settings applied and read back, named profile capture and recall, cancel, rejection of undrained settings changes, display reopen and last-raster completion without changing worker generation or field, stale raster rejection, and reset on fresh worker. These are programmatically exercised host routes, not a physical controller or human visual-quality test. The complete seven-language manual and existing collection/protocol/input guards also passed in the preceding gate. No stable release or replacement installation.

## Recovery

English canonical documentation stays in GitHub. All six full translated manual inputs, the private signed package, patch and revision manifest belong in the private project recovery archive. Each meaningful checkpoint must be preserved in both GitHub and the existing Google Drive project folder, with verification and explicit disclosure of any pending cloud synchronization.

Next: physically qualify keyboard/controller focus and visual appearance, then reuse the scoped editor with new title adapters. Preserve the published MG03B, D12, IE13 and single-game branches.
