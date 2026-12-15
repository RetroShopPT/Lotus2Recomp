# Interface Engine IE17.1 — Paula HD RC7 (0.17.1 candidate)

The [23 shared files](IE17.sha256) come from [AmigaRecompKit cdb31c6](https://github.com/RetroShopPT/AmigaRecompKit/commit/cdb31c60023e05ea267723f8d0e64b96e6dcf3fe).
The compact editor and Live Studio display the same guest clock readings.
The native host validates recording, session ownership and device state.
The UI exposes the highest sample offset and the number of faults across
the current guest session. A/V fault detection leaves the selected output,
CPU and display target alone.

Run `make interface-ie17-check INTERFACE_SOURCE=/path/to/AmigaRecompKit`
to compare local code with the pinned Git objects. See the [0.32 build and
validation record](../qualification/progressive-032/README.md).

---

# Interface Engine IE17 — shared Studio controls (0.17.0 candidate)

[Integration and validation](../docs/INTERFACE-IE17.md) · [Source checksums](IE17.sha256) · [AmigaRecompKit b78df30](https://github.com/RetroShopPT/AmigaRecompKit/commit/b78df3035f324c0bd3efddf5ecb3059da58d2653)

The Studio and Dashboard share the RC6 audio controls, a five-profile
setup wizard, a direct Max Performance review and a CPU picker. The host
keeps the existing page IDs, shortcuts and CPU preferences. Use
`make interface-ie17-check` to validate the 23 shared files. The earlier
integration notes below describe their respective historical branches.

---

# Interface Engine IE08 — INT-04 source consolidation (0.8.0)

The native dashboard and F1 overlay use the exact-action scoped IE08 host
contract. Both the original Hybrid and restricted shared Original audio
qualification build passed. See [IE08 qualification](../docs/INTERFACE-IE08.md).
The ARK mode is not the installed or distributed application.

---

# Interface Engine IE07 — consolidated Lotus II candidate (0.7.0)

The native F1 overlay and Engine Dashboard use IE07. Save Studio and offline
manual actions are exposed through session-scoped capability tickets.
See [IE07 integration and qualification](../docs/INTERFACE-IE07.md).

---

# Interface Engine IE06 — Lotus II qualification candidate (0.6.0)

The F1 overlay and Engine Dashboard now use the scoped IE06 host session adapter.
See the [user guide, architecture and validation](../docs/INTERFACE-IE06.md).
This candidate is based on INT-03 + Display D9; the previous interface releases
and other experimental branches remain unchanged.

---

# AmigaRecompKit Interface Engine 0.4.0 — Lotus II IE-04 / Quick Settings

14 December 2026. Experimental candidate derived from published IE-03 R2 `aed3123d5e26ebe66cee4492dc230cc6ac159307`. Compatibility and Hybrid executables built on Apple Silicon. Preserve stable main, IE-02/IE-03 branches, private media and update feeds. No new CPU, chipset, renderer, audio processing or HID protocol changes.

## Quick Settings OSD

Open in windowed or game-only fullscreen mode with F1 or Control-Command-O (View > Quick Settings). The host pauses the existing game, overlays a themed AppKit view without modifying the guest raster, and restores the original pause state on close. A scrollable list exposes ten host settings: picture preset, CRT intensity, shadow mask, 4:3 aspect, Soft Picture, experimental Smooth Motion, presentation target, FPS counter, master volume and mute. The value choices reuse the current game configuration. CPU selection, guest PAL/NTSC timing, ProMotion policy, controllers and update channels remain in Studio. No timing or firmware command is issued by the OSD.

- Use up/down (also W/S or Tab/Shift-Tab) to select, left/right (A/D) to adjust, Enter/Space to activate a toggle/choice or selected footer action. Mouse arrow and footer buttons use the same draft. Apply & Return commits once; Cancel, Esc, F1 or the shortcut discards. Percentage steps are five percentage points; untouched settings, including optional defaults and exact initial percentages, are preserved. No live preview or writes during editing. An outdated draft cannot overwrite newer configuration.
- If Controller navigation is enabled in the full Studio, D-pad/stick up/down and left/right, A/USB button 1 and B/USB button 2 also operate the overlay. It samples only the selected backend's first available device at 30 Hz while the overlay is active and focused. A fresh neutral sample is required on focus/reconnect; only directional keys repeat. The OSD must first be opened by the keyboard/menu; controller-only invocation is not yet implemented. No physical device testing is implied.
- Apply/Cancel releases the local keyboard monitor and timer, clears held input and arms the existing release gate before returning to gameplay. A game already paused stays paused. Closing the window or a guest/texture fault does not resume a paused game. The overlay closes on fullscreen transitions. Game keyboard auto-repeat cannot reintroduce a held key after focus/overlay change.
- `interface/InterfaceQuickMenu.swift` is game-independent Foundation code. `interface/InterfaceQuickOverlay.swift` is the reusable AppKit view; `preview/LotusQuickSettings.swift` restricts commits to the explicitly supported host settings. IE-04 has its own app identifier and preferences suite; update channels remain disabled.

## Validation

`./interface/validation/check_portable.sh .` passed on Linux: 58,044 new Quick Settings assertions and all inherited tests, plus 20 Swift syntax parses. On macOS 27.3 / Apple M1 Pro, both compatibility and Hybrid executable builds passed, and the complete `make preview-hybrid-check` passed with the existing private native-profile table (byte-identical to the previous worktree). The native Quick Settings test checks two synthetic window sizes, the draft, Apply/Cancel and idempotent close callbacks. See `interface/validation/VALIDATION-IE04.txt`. The original game data are not required for these tests. Real gameplay in fullscreen, manual visual review and physical controllers remain to be tested. No claim is made of a new game release or a merged version of other ongoing engines.

```sh
./interface/validation/check_portable.sh .
make preview-hybrid-check NATIVE_PROFILE=/path/to/local/native-profile.log
make preview-hybrid-app NATIVE_PROFILE=/path/to/local/native-profile.log PRIVATE_ADF=
```

The native profile and supported user-supplied game data remain private. A packaged experimental app must not replace the stable installation. The existing macOS 27.0 AVAudioEngine API deprecation warnings are unchanged.

---

# IE-03 and earlier — historical checkpoints

# AmigaRecompKit Interface Engine 0.3.0 — Lotus II IE-03

Experimental source candidate, not a compiled macOS application. Extends the published IE-02 branch at `cf85755575a9226c7babc9c79c976d5707aaf18f`. The source candidate retains IE-02 features and isolates its app identity and preferences. The stable main and release feeds are unchanged.

## Engine Dashboard
- The tenth page (Control-0) now provides the six-module Engine Dashboard and credits. Play has a direct shortcut; each card has a validated route to the relevant existing settings page. Chipset links to Display timing, not a new chipset control API.
- The generic Foundation-only dashboard model validates module IDs, page routes and reading labels. A game adapter supplies its own readings and destinations. Source capability states remain separate from observations and settings.
- Host observations are captured when Studio opens, before the pause routine clears the timing meter. The dashboard distinguishes **At entry**, **Setting** and **Not measured**. Render draws/s and guest fields/s use only an existing completed FPS sample no older than three seconds; absent, stale or invalid readings remain unavailable. Host render request is not measured scanout or actual game animation FPS. Counts are cumulative guest/host counters, not performance estimates. Native dispatch share uses the last successful packet with a nonzero fetched count and a valid native count; it is not a speedup measurement. The host audio queue and HID backend availability are also reported. There is no new GPU, CPU, guest or USB polling. The game is paused in Studio; telemetry is a snapshot, not live monitoring.
- Current configuration choices, including next-launch CPU and timing, are displayed separately. No newer CPU, SAGA, Display or PaulaHD research is integrated by this change. IE-03 has its own app identifier and preferences suite, with updates disabled.
- 17,534 dashboard assertions passed, alongside the full IE-02 portable suite and 17 Swift syntax parses. Native AppKit target/action test is added but not executed. Native build, visual layout and physical hardware remain pending.

## Recover this source candidate from the package
The cumulative `Interface-Engine-IE03.patch` applies to pinned upstream 0.26 `8fca5e4d5ae2a3c894ad887a386a1918c7032f95` using `apply_integration.py`. The incremental `Interface-Engine-IE03-from-IE02.patch` applies to the IE-02 source files; when using the published IE-02 branch, use the IE-03 branch instead for the updated repository tests/docs. Never apply both patches. `reusable/` duplicates the independent model/adapter source for inspection.

`check_portable.sh /path/to/checkout` runs all included portable tests; on macOS, validate `make preview-hybrid-check` and `make preview-hybrid-app`, using existing dependencies and private game data. Keep stable and experimental builds separate.

# IE-02 — inherited features and prior validation

14 December 2026 · experimental source patch, NOT a compiled macOS build.

## Base and scope
Combined patch against `RetroShopPT/Lotus2Recomp` main 0.26 commit `8fca5e4d5ae2a3c894ad887a386a1918c7032f95` (17 original blobs verified). Supersedes IE-01 as a separate source candidate; the cumulative patch applies to pinned 0.26. Retains UI-01, host high-refresh and raster telemetry from NEO68K 0.28, and five rebased GPA input/HID changes from `53d973e283cc3aa08aefcb0d51ff058405b57d25`.

- Ten Studio pages; Motorsport, Demoscene and Classic themes; IE-02-specific app identifier and preferences. Update channels disabled, including explicit Sparkle installation probes. No release-feed changes. No ROM/ADF, copyrighted scans, music, keys or binary game data included.
- The Game Archive now has Showcase, Press 1991, and Manual & Covers sections. Native PDFKit manual/review reader offers page number, previous/next, fit, zoom, single/facing/continuous pages, document-specific saved position. Cover reader uses ImageIO and zoomable local display, format/dimension/size guards. All user-supplied media remain local, separate from source, with explicit import and links; no automatic downloads.
- Showcase: original vector artwork, smooth moving starfield, road perspective and text scroller, four chapters over 24 seconds (title, credits, selected period press, technology). Play, pause, next; respects Reduce Motion, no background animation outside the active panel, no music.
- Real visual demo: explicitly select Capture gameplay, return to the game and play normally. Up to 12 seconds of valid existing RGBA guest frames are sampled at up to 8 samples/s, maximum 96 frames (23.44 MiB pixel data). Reopen the Showcase and play a silent looping preview of those real frames or erase it. No disk writes, synthetic inputs, savestate, automatic driving or guest clock manipulation. Frame sample rate is not the game's FPS; clips may be shorter when there are missed samples. Capture stops on pausing, opening settings, errors, or time limit. No prerecorded game footage is included; an external longplay reference is also provided.
- Press: twelve 1991 entries, original ratings and issue/page details from Lemon Amiga / Amiga Magazine Rack, without mixing re-releases or later reviews. Original scale preserved (ACE 790/1000). Each has archive/index navigation and a separate optional private PDF slot with native reading. Indexed archive references are not guaranteed to resolve; missing scan entries link to the index. No scan redistribution or claim of permission.
- CPU Turbo/Auto and 68010 research remain isolated; the CPU scheduler is not changed. The new SAGA/PaulaHD/CPU scheduler packages are NOT merged. GamerPro native USB diagnostics remain explicit and paused; physical hardware and motors not verified. Native gameplay mapping preserved. Studio controller navigation is opt-in and limited to the main panel; physical input, native reader/dialog navigation and controller-mapping editor navigation remain pending.

## Interface Engine 0.2.0

The new `interface/InterfaceEngine.swift` is Foundation-only and game-independent. It exposes validated UI profiles, stable page identifiers, ten Control-number shortcuts, navigation transitions, reusable palette tokens and theme preferences, and a typed source-capability catalogue. `preview/LotusInterfaceProfile.swift` supplies the Lotus name, page order, theme labels, and six engine descriptors. The AppKit configuration window now uses those models rather than defining its own page table or theme data. It still owns game-specific control rendering, archive, showcase and existing callbacks. The About screen lists NEO68K, Controller, Display, Audio, Chipset, and Interface Engine with explicit candidate/experimental/compatibility states. It does not imply newer SAGA, PaulaHD, Turbo or 68010 modules are merged. The header includes the Interface Engine version. Classic selected-state background was darkened slightly to meet 4.5:1 contrast for palette foregrounds. No change to the guest, timing, HID protocol, rendering, audio or archive implementation relative to INT-02. The new Foundation-only InterfaceInteraction.swift implements normalized commands, release-to-arm, direction-only repeat, focus/reconnect guards, release gate and bounded attract playlist. The AppKit adapter reads the first sample from the currently selected input backend at 30 Hz, only when enabled and when the main panel is focused, visible, and not modal. No new vendor commands are issued.

At IE-02, the portable suite in `interface/validation` was run. All 814,687 new assertions and the earlier 66,189 assertions passed in the recovered source snapshot; 17 Swift files parsed. This does not prove a second actual game has been ported or the macOS UI has been built.

## New IE-02 controls and attract loop
Enable Controller navigation in Play using mouse or keyboard once (saved in the isolated candidate defaults). The first sampled device controls the Studio: D-pad/stick up/down changes the selected page, A or raw HID button 1 enters page controls, up/down moves focus, left/right adjusts sliders in 5% increments and changes enabled popup/segment selections, A activates a focused button, B or raw HID button 2 goes back to pages or returns to the game. Theme selector is included in focus order. Focus is highlighted; dialogs/readers and the controller mapping editor still use their native navigation. Rebuilding a page clears the focused control to avoid stale index activation. There is no controller-only invocation from game-only fullscreen yet. Hold-to-repeat applies to directions only; chords, reconnect, focus changes and clock discontinuities require a neutral sample. The game input gate prevents still-held raw controller inputs being passed to gameplay until all sampled devices are neutral; keyboard gameplay remains independent. Controller hardware and actual focus/layout remain unverified.

Attract loop is explicitly started in Showcase. It alternates 24 seconds of original Demoscene, 24 seconds of all twelve press reviews (2 seconds each), then an optional silent local capture (up to 12 seconds). It loops in the visible panel only, respects Reduce Motion, and Next steps through intro scenes, press entries or captured frames manually. No automatic driving, guest clock changes, downloads or copyrighted assets are bundled. Playlist is cached in the host view. This is not an idle trigger for the entire game.

## Validate the experimental branch
Use a clean checkout of this branch. Existing build dependencies and private game data are required for native smoke tests.

```sh
./interface/validation/check_portable.sh .
make preview-hybrid-check
make preview-hybrid-app
```

The portable suite and syntax checks are not a macOS build. Native AppKit/PDFKit/ImageIO/Metal/IOKit validation, visual layout, pause/resume, real gameplay and physical controller tests remain pending. Preserve the stable application and update channels. No game assets or private scans are included.

## Historical references
- Review index and credits: https://www.lemonamiga.com/game/lotus-turbo-challenge-2
- Press cross-reference: https://retrodelights.co.uk/games/lotus-turbo-challenge-2/
- Review transcriptions: https://www.amigareviews.leveluphost.com/lotus2.htm
- Swedish review: https://vujeramiga.com/en/games/lotus-2
- Manual (42 pages, EN/DE/FR/IT): https://openretro.org/amiga/lotus-turbo-challenge-2/docs
- Front cover: https://www.gamesdatabase.org/media/commodore-amiga/artwork-box/lotus-turbo-challenge-2
- Back cover: https://www.gamesdatabase.org/media/commodore-amiga/artwork-box-back/lotus-turbo-challenge-2
- Longplay indexed by Lemon Amiga: https://www.youtube.com/watch?v=oLQiwjGrEjE

## Validation and provenance
Source candidate IE-02 was prepared in a partial recovery snapshot with the 17 exact upstream blobs. The cumulative source changes are based on upstream commit `8fca5e4d5ae2a3c894ad887a386a1918c7032f95`. See `VALIDATION.txt` under `interface/validation` for the recorded portable checks. This is not a native application release. No claim is made that the newer experimental CPU, audio or chipset research has been merged.
