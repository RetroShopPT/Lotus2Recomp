# Ultimate Lotus 2 — User manual

**Manual edition:** 0.29 | 15 December 2026

Private test package 0.29: Display D16, IE12, Paula HD Engine RC6 and Controller Dev 10. Native macOS Apple Silicon application with default NEO68K Classic RC1 and Musashi compatibility; private game-derived AOT code is not distributed. The initial private test ZIP can contain a separately supplied lawful reference.adf beside the app. It is validated and copied to Application Support on first normal launch. Future app-only updates do not contain game data.

## 1. Getting started

Open **Help > User Manual…** for the built-in offline reader. Select a language, use the chapter index, search or zoom. Opening it during gameplay pauses the session; close it and press Esc to resume. GitHub hosts the official English manual. Complete translations are bundled privately in the application.

### Requirements and launch
- An Apple Silicon Mac running a macOS version supported by the build (see its Info.plist). Older systems and all models are not guaranteed compatible.
- Your own legitimate 901,120-byte CPY reference ADF. The app verifies the exact SHA-256 and rejects unsupported revisions. It does not write to the original ADF.
- A keyboard or compatible GameController/USB HID controller. Classic Amiga joysticks require an appropriate USB adapter.
1. Extract the private recovery package if necessary and open Ultimate Lotus 2.app.
2. Select the supported ADF when prompted. The app also checks for a validated `reference.adf` in `~/Library/Application Support/Ultimate Lotus 2 Recomp/`.
3. Wait for the original menu; press Fire (Space or Return) to proceed.
4. Open Interface Studio with Command-comma to customise the game.

The qualification package has an ad hoc signature and is not notarised. Use only a trusted private package. Do not modify the ADF or disable validation.

## 2. Controls and shortcuts

| Key / action | Function |
|---|---|
| Arrows or WASD | Joystick directions |
| Space or Return | Fire |
| Esc | Pause / resume outside panels |
| F1 or Control-Command-O | Quick Settings OSD |
| Command-comma | Interface Studio |
| Control-Command-F | Toggle full screen |
| Control-1 through Control-9 and Control-0 | Ten Studio pages |
| Help > User Manual… | Built-in manual |
| Command-Q | Quit |

F5/F9 for save and restore are planned, not available in 0.29. The original game's menus and driving rules still apply. Fire can be reassigned in the controller editor.

The new Demoscene pause overlay is shown over the frozen game image when Escape pauses the guest. PAUSING means the current worker request is still settling; wait for PAUSED before pressing Escape again. The overlay follows the shared UI language, consumes no input itself, and does not change guest timing. Audio is suspended, queued host PCM is flushed, and held controls are neutralized. Fresh Escape resumes only after the worker boundary. F1 and Studio retain their own input ownership.

## 3. Ultimate Studio and Quick Settings

IE12 adaptive menu: in Play, choose Shared UI language and Open Menu. The ten-page launcher adapts to the available width. Use arrow keys, Tab/Shift-Tab, Return/Space or Escape; the opt-in controller navigation uses the same directional graph. The selected language applies to the launcher and shared Visual Studio labels, not every legacy control or game-specific description. Seven UI languages are available, including Japanese. The six offline manuals have independent language selection.

Studio pauses gameplay when required and resumes only if it owned the pause. Themes include Lotus Motorsport, Amiga Demoscene and Classic 1991.

| Page | Purpose |
|---|---|
| Play | Session and Showcase access |
| Display | Video, FPS, image and effects |
| CRT Studio | Phosphor masks and profiles |
| Audio | Volume and mute |
| Controllers | Input backend, ports and mapping |
| CPU Engine | CPU engine and diagnostics |
| Enhancements | Soft Picture, Smooth Motion and research options |
| Updates | Update information |
| Game Archive | Showcase, 1991 press, manual and covers |
| Engine Dashboard | Engine capabilities and observed readings |

### Quick Settings during play
Press F1 to adjust Picture preset, CRT intensity, Shadow mask, 4:3 aspect ratio, Soft Picture, Smooth Motion, Presentation target, FPS counter, Master volume or Mute. Apply commits the draft; Cancel discards it. CPU backend, guest video timing and controller profiles are not changed by the OSD.

Enable Controller navigation (opt-in) under Play to navigate the Studio with a controller. Use directions, confirm and back. Release held buttons and directions before returning to gameplay. Physical compatibility remains device-dependent.

IE06 validates the whole F1 draft against the current session and configuration revision, then acknowledges the actual applied settings. Cancel or Escape discards the draft. The Dashboard includes nine host capability areas; availability describes the adapter, not physical hardware qualification.

Setup Wizard: open Interface Studio > Play > Optimize & Configure…. Select Optimal Performance (60 FPS presentation, sharp nearest pixels, no CRT mask/bloom/interpolation), Balanced (60 FPS, classic monitor, bilinear, subtle PVM grille), Authentic CRT (60 FPS, 4:3 classic monitor, Fine Slot mask, integer scaling, original motion) or Enhanced CRT (Auto presentation, bicubic, Fine Slot, half-resolution bloom and Smooth Motion). Balanced is the recommended starting profile. Review the description and press Apply Profile, or Cancel to leave settings untouched. All profiles enable bounded texture reuse and D10 protection; advanced launch-only effects require quitting and reopening. The wizard changes visual preferences only, preserving CPU, guest timing, volume, controllers and named profiles. These are deterministic starting points, not hardware benchmarks or promises of FPS.

## 4. Picture and Display Engine D16

### Display Studio D16

Pause and choose Open Display Studio… on the Display or CRT Studio page (Shift-Command-D). Choose Sunset or Test card and drag the divider to compare your settings on the left with the draft on the right. Use 2× or 4× to inspect the pixels. Try any of the six looks, then adjust the scanlines, mask, pitch or filter. Revert restores your starting settings. Cancel closes without saving. Apply updates only the picture.

MetalFX comparison shows nearest scaling against MetalFX Spatial on the calibration image. Turn it off to resume editing. The preview is SDR. The header shows the screen’s maximum refresh and EDR headroom.

At 2× and 4×, scroll or hold Option and drag to pan both halves together. Click the image to use the arrow keys. Double-click to return to the center.

Choose Display check (Command-I), then Auto, 60 Hz or Max. Run 4 s test measures a small Metal strip. Keep the window visible on the same display. Link shows the callback rate. Presented uses valid Metal timestamps. The p95 value is the interval that 95% of the recorded intervals do not exceed. The chart shows the longest interval in each group. If the sample is incomplete, repeat the test.

On a compatible screen, EDR highlights requests extra brightness for the last two steps. The strip stays within available headroom and caps the signal at twice reference white. The picture remains SDR. Select Picture controls to return to the draft. The test does not change game timing or screen settings.

### CRT monitors and motion

Choose CRT monitors… (Command-G). Try Broadcast, Home RGB, Triad TV, Arcade, VGA or Long glow. Each card sets the beam, mask and optics. Use Screen curvature to bend the picture. Red shift and Blue shift move the two channels horizontally relative to green, up to 1.5 source pixels in either direction. A positive value moves the channel to the right.

Choose Long glow and Motion test. Compare the bright points on the two sides of the divider. Phosphor half-life is the time in milliseconds for a fading highlight to lose half its linear brightness. Set it to zero to remove trails. Pause freezes the pattern. With Reduce Motion enabled, press Play to begin.

Zero effects clears the four optical controls and keeps the mask. The six quick looks below the picture also reset the optics. Choose Picture controls to fine-tune scanlines and mask pitch. Apply keeps the draft. Revert restores the original picture.

### Visual Studio IE12

IE12 Visual Studio: open CRT Studio > Open Visual Studio… while paused. Browse the eighteen masks, four picture presets and six scaling filters; search and mark favorites. Compare A/B uses static magnified Display Engine mask swatches, not the live framebuffer; picture and scaling options do not yet have preview images. Apply sends the choice to the host and reads back the actual configuration. Cancel discards the draft, and Back closes the sheet. Apply or cancel before switching catalogs.

Visual profiles capture only the actual selected mask, picture mode and filter, and recall those selections together. The original complete CRT profiles remain separate. The visual library is stored in this candidate’s isolated preferences and is now included in schema 2 settings backups. No CPU, chipset, guest timing, audio or controller settings are changed.

### Video timing
- PAL: original nominal 50 Hz reference and recommended starting point.
- NTSC Force: experimental non-interlaced guest timing; may change gameplay.
- NTSC Enhanced: retains PAL guest timing while improving host presentation.
Changing guest timing requires a restart. Presentation target offers Auto and rates from 50 to 240 FPS, limited by the screen. Host refresh and interpolated frames are not original game simulation FPS.

### Image and CRT
Pixel Perfect favours sharp pixels. NeoGeo Scanlines, CRT Monitor (Classic) and NeoGeo CRT emulate display characteristics. Adjust CRT intensity, 4:3 aspect ratio, Integer scaling and Spatial filter. The CRT Studio has 18 mask modes, Mask intensity, Phosphor pitch and Brightness compensation. Save Current Profile, Load Profile and Delete Profile manage appearance without altering gameplay.

Adaptive spatial quality, Separable spatial shader, Metal texture pool and NEON exact compare are experimental; start with defaults and change one option at a time. NEON exact compare requires Exact texture reuse. Phosphor glow (SDR) simulates phosphor light spread.

### D7 / D8 / D9 / D10 output — restart to apply
- HDR / EDR (experimental): requests extended range, with SDR fallback.
- CRT Bloom (experimental): glow intensity.
- Bloom radius: 1 to 4 pixels.
- D7 motion shader (experimental): motion processing with existing Smooth Motion settings.
- Drawable pacing telemetry: measures presentation intervals, not input latency.
- Half-resolution Bloom: lighter processing, not identical to full resolution.
- Reuse HDR/Bloom scratch textures: bounded temporary resource reuse.
Compatible external masks can be supplied via `LOTUS_D8_MASK` at launch. No file picker is available yet; invalid files fall back to the procedural mask. Reset Display Enhancements resets advanced settings; D7/D8 output changes apply after restart. Disable Smooth Motion for original motion. Synthetic D8 presentation tests passed; physical HDR and sustained 120 Hz gameplay remain unqualified.

Adaptive Bloom (GPU budget): D9 can temporarily reduce full bloom to half resolution or off, then recover within the selected quality ceiling. It uses measured GPU completion durations, not physical scanout latency. This is optional and applies at next launch; use nonzero CRT Bloom. No sustained 120 Hz gameplay guarantee.

Realtime Protection (guest cadence): D10 is an optional host-only setting, off by default, applied after restart. Enable it under Display > D7 / D8 / D9 / D10 OUTPUT, or set LOTUS_D10_REALTIME_PROTECTION=1 before launch. It monitors delivered guest fields, not display refresh alone. Two consecutive windows below 90% of the nominal guest field rate reduce one tier; twelve healthy windows between 97% and 110% recover one tier. Requested uses your saved settings; Efficient caps host presentation at 60 Hz and advanced filters at bicubic, uses frame blending and half-resolution bloom; Protect uses at most 60 Hz, bilinear or lighter filters, the latest field, no bloom and SDR. Quality never exceeds the saved request. The independent spatial and bloom governors yield to D10 while it is enabled. The queue policy stays separate. Pausing reanchors measurement without changing the saved preferences. Guest timing and audio format are unchanged. The Dashboard reports the effective tier and recent draw, worker and handoff p90 times; these are not physical input latency. Sustained 120 Hz, physical HDR and live degradation under stress are not guaranteed.

Direct EDR (no bloom) is a new D12 launch-only option, default off. It uses a direct render path only when EDR is effective and bloom is zero; otherwise the reference path remains. D11 adds guarded quality recovery and presentation timestamp coverage. Missing timestamps are unavailable evidence, not measured drops. D12 heavy and realtime diagnostics are not a guarantee of sustained 120 Hz.

## 5. CPU Engine

NEO68K Classic 1.0 RC1 is the default CPU from 0.29. The first normal launch migrates the CPU preference to RC1 once, including upgrades from 0.28; all other preferences are preserved. CPU Engine in Interface Studio shows the actual active backend and the selection for the next launch. RC1 is an experimental native ARM64 implementation of the Motorola 68000, using explicit bus execution, the restricted Lotus OCS model and a guarded loader-service adapter. Scripted PAL and NTSC gameplay passed, but timing, image and audio may differ from Musashi. Musashi (Compatibility) remains selectable; quit and reopen to apply a change. Your later choice is respected. No automatic fallback during an instruction. Hybrid/AOT is a separate unavailable backend in this distributed build. If the RC1 has a fault, restart with Musashi; the command-line option `--cpu-musashi` is also available for recovery. The ADF remains local.

## 6. Audio

Use Master volume and Mute in Audio or Quick Settings. ARK Original stereo PCM at 48 kHz is the default. Audio > Paula HD Engine — Studio… offers optional Digital HD EQ, Spatial 3D for headphones, output device selection and RC6 buffer profiles. Pause the game and stop capture before applying EQ, output or buffer changes; resume with Esc. Original/fixed is recommended. Adaptive, Low Latency and experimental Ultra Low Latency adjust host scheduling, not the guest clock. Device and buffer settings are session-local; failures attempt Original on the system default. Capture can record up to 30 seconds; export completed private stereo FLAC or four RAW4 chip-voice stems while paused, not music-only stems. Do not redistribute captured game audio. Physical route changes, listening and latency need further tests.

## 7. Controllers

1. Connect the controller or adapter.
2. In Controllers, select GameController for modern devices recognised by macOS, or Classic USB HID for compatible adapters.
3. Open Define Joystick Buttons, select a device, assign directions and Fire, save and test.
4. Use Swap controller ports if the wrong player responds.

The editor supports primary/alternate bindings, pressure modes, Hold, Toggle and Classic AutoFire as supported by the profile. Devices sharing a model identity can share a profile. Advanced per-device routing from Controller Engine Dev 5 is not yet integrated.

Use Classic USB HID for Gamer-PRO Advanced and Bliss-Box. Status, pressure and finite rumble tests are explicit paused diagnostics; availability depends on firmware and controller. A USB acknowledgement does not prove motor movement. Firmware updates are not required to play.

Controller Dev 10 Feedback Review is available in Controls, with independent P1/P2 and clear unsupported reasons. Only Original/off may be reviewed; no live wheel torque, dynamic rumble or analog driving is enabled by this panel.

## 8. Game Archive and Showcase

Game Archive has Showcase, Press 1991 and Manual & Covers. Open references or import your own PDFs/images to private storage. The reader offers page navigation and zoom. Original scans and covers are not bundled.

Capture gameplay records up to 12 seconds of real game images, at up to eight samples per second, for silent local viewing. It is not a complete video, a save state or a way to resume racing.

## 9. Backup Engine and Save States

Schema 2 includes visual favorites, named visual profiles and the shared UI language. Restoring a schema 1 backup leaves those newer preferences unchanged. A missing, malformed or unsupported schema 2 library is rejected before any preferences are written. A corrupt current library blocks capture and the pre-restore safety backup; preserve the data and seek recovery rather than overwriting it. The outer .lotusbackup integrity envelope is unchanged. The archive is not a game save state.

The shared Backup Engine belongs to AmigaRecompKit. Save & Backup uses a Lotus-specific settings adapter.

### Create a settings backup
- Select Save & Backup > Create Settings Backup. The session pauses.
- Each backup has a unique name, date, producer version and SHA-256 checksum. Older copies are not overwritten.
- Includes game configuration (video, audio, CRT profiles), controller profiles, theme, SAGA preferences and controller navigation.
- Excludes ADF, ROMs, race state, scores, imported scans, external mask files and credentials. The archive is not encrypted; store it privately.

### Restore a settings backup
- Choose Save & Backup > Restore Settings Backup… and a `.lotusbackup` file.
- Format, game identity, size and integrity are checked before confirmation.
- On confirmation, a verified recovery copy of current settings is created first. If it fails, restoration does not begin.
- Restored settings leave the game paused. Press Esc to resume; restart for CPU/timing and other launch-only changes.
- SHA-256 detects corruption but does not authenticate the file's origin. Import only trusted files.

### History and recovery
Show Backup Folder… opens `~/Library/Application Support/Ultimate Lotus 2 Recomp/Backups/Qualification-027`. Normal exit attempts a backup of changed settings. Recent valid duplicates are skipped. No automatic deletion; a crash may prevent the exit backup. For a second copy, manually copy backups to a private Google Drive folder and verify sync before deleting any local copy. Automatic cloud sync, conflict handling, retention and full personal-data export are pending.

### Save States — in development
Race Save States is disabled. Neither settings backups nor Showcase captures restore a race. Planned: F5/F9, save slots with thumbnails, autosave, last-session resume and rewind. A full state requires consistent CPU, RAM, chipset, timing, audio and input, plus game/engine compatibility and trainer metadata. Replay-based checkpoints are being researched: they reconstruct the machine from boot and recorded inputs, validating a state fingerprint; not an instant snapshot and not available in this build. **Do not use F5/F9 to save progress in 0.29.**

## 10. Trainer Engine — in development

The reusable Trainer Engine lives in AmigaRecompKit. Each game needs verified profiles for its exact revision. Infinite lives/time, level unlocks and practice modes are possibilities, not currently available Lotus cheats. For Lotus 2, unlimited time, track selection, collision penalties and practice modes are research targets. Generic guarded, reversible patches have been tested only on synthetic guest RAM, not the live game. Trainers default off; assisted sessions and saves must be labelled and scores kept separate.

## 11. Updates

Sparkle 2.10.1 is enabled for one progressive version sequence. In Google Drive for desktop, make the shared private Updates-Progressive folder available offline. In Ultimate Lotus 2, choose Ultimate Lotus 2 > Choose Updates Folder… and select that folder containing appcast.xml; then Check for Updates…. Automatically Check for Updates and Install Updates on Quit control checks and verified downloads. Signed feed and archive verification are required. The initial package is ad hoc signed, not notarized. Keep an earlier recovery copy. The old signing identity/feed is archival; future builds use the new progressive identity. Do not publish the ADF.

## 12. Troubleshooting

| Situation | What to do |
|---|---|
| ADF rejected | Check exact supported CPY revision and integrity; do not modify it. |
| Incorrect image after an effect | Disable experimental options, reset Display Enhancements and restart if required. |
| Uneven motion | Start with PAL, Auto, no interpolation and lighter filters; inspect readings, not only target FPS. |
| No audio | Check macOS output, Master volume and Mute; restart if the device disconnects. |
| Controller not responding | Check backend, USB connection, Fire assignment and port swap; release controls after Studio. |
| Backup rejected | Use a trusted .lotusbackup from this game; it stores settings, not racing progress. |
| No update | Updates-Progressive / appcast.xml; Check for Updates… |
| Game fault | Do not force continuation. Record version, engine, options and message; keep the prior working build. |

## 13. Qualification and manual maintenance

Native interface, Metal D8, NEON, RTG, offline audio, synthetic HID and settings-backup tests passed on M1 Pro. Accelerated private race smoke checks observed 3,128 emulated frames, zero render errors and zero core PCM drops, with 99.9984% native dispatch in the tested trace. This is not a full manual race, two-player/hardware qualification, physical HDR proof or measured speedup. Save states and game trainers are not implemented in the released interface.

The canonical English source is `docs/manual/Manual-EN.md`. Each build renders the matching manual; translated manuals remain outside GitHub and are bundled with the private multilingual package. Update all translations together with user-facing features. The versioned manual describes actual capabilities and clearly identifies research items. Technical engine documentation belongs in AmigaRecompKit.


References:
- D8 and Save & Backup baseline: https://github.com/RetroShopPT/Lotus2Recomp/tree/150f9d0e17d3fc0ba49b1b58bc214173e0a7d88a
- Integration notes: https://github.com/RetroShopPT/Lotus2Recomp/blob/150f9d0e17d3fc0ba49b1b58bc214173e0a7d88a/docs/FUSION-INTEGRATION.md
- AmigaRecompKit: https://github.com/RetroShopPT/AmigaRecompKit
