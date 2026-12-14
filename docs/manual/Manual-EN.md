# Ultimate Lotus 2 — User manual

**Manual edition:** 0.27 | 14 December 2026

**Platform:** macOS, Apple Silicon. Internal qualification build based on Fusion INT-06, Display D10, Save & Backup and IE12 Visual Studio.

Ultimate Lotus 2 is an experimental independent adaptation of Commodore Amiga's Lotus Turbo Challenge II and the reference game for integrating AmigaRecompKit. This is the manual for the modern application, not the original game booklet. The game and its copyrighted assets are not included.

> Important: 0.27 has been built and tested on an Apple M1 Pro. It is not a Sparkle release. Features still under development are identified explicitly.

## 1. Getting started

Open **Help > User Manual…** for the built-in offline reader. Select a language, use the chapter index, search or zoom. Opening it during gameplay pauses the session; close it and press Esc to resume. GitHub hosts the official English manual. Complete translations are bundled privately in the application.

### Requirements and launch
- An Apple Silicon Mac running a macOS version supported by the build (see its Info.plist). Older systems and all models are not guaranteed compatible.
- Your own legitimate 901,120-byte CPY reference ADF. The app verifies the exact SHA-256 and rejects unsupported revisions. It does not write to the original ADF.
- A keyboard or compatible GameController/USB HID controller. Classic Amiga joysticks require an appropriate USB adapter.
1. Extract the private recovery package if necessary and open Ultimate Lotus 2 — 0.27 Qualification.app.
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

F5/F9 for save and restore are planned, not available in 0.27. The original game's menus and driving rules still apply. Fire can be reassigned in the controller editor.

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
| NEO68K | CPU engine and diagnostics |
| Enhancements | Soft Picture, Smooth Motion and research options |
| Updates | Update information |
| Game Archive | Showcase, 1991 press, manual and covers |
| Engine Dashboard | Engine capabilities and observed readings |

### Quick Settings during play
Press F1 to adjust Picture preset, CRT intensity, Shadow mask, 4:3 aspect ratio, Soft Picture, Smooth Motion, Presentation target, FPS counter, Master volume or Mute. Apply commits the draft; Cancel discards it. CPU backend, guest video timing and controller profiles are not changed by the OSD.

Enable Controller navigation (opt-in) under Play to navigate the Studio with a controller. Use directions, confirm and back. Release held buttons and directions before returning to gameplay. Physical compatibility remains device-dependent.

IE06 validates the whole F1 draft against the current session and configuration revision, then acknowledges the actual applied settings. Cancel or Escape discards the draft. The Dashboard includes nine host capability areas; availability describes the adapter, not physical hardware qualification.

## 4. Picture and Display Engine D10

IE12 Visual Studio: open CRT Studio > Open Visual Studio… while paused. Browse the fourteen masks, four picture presets and six scaling filters; search and mark favorites. Compare A/B uses static magnified Display Engine mask swatches, not the live framebuffer; picture and scaling options do not yet have preview images. Apply sends the choice to the host and reads back the actual configuration. Cancel discards the draft, and Back closes the sheet. Apply or cancel before switching catalogs.

Visual profiles capture only the actual selected mask, picture mode and filter, and recall those selections together. The original complete CRT profiles remain separate. The visual library is stored in this candidate’s isolated preferences and is now included in schema 2 settings backups. No CPU, chipset, guest timing, audio or controller settings are changed.

### Video timing
- PAL: original nominal 50 Hz reference and recommended starting point.
- NTSC Force: experimental non-interlaced guest timing; may change gameplay.
- NTSC Enhanced: retains PAL guest timing while improving host presentation.
Changing guest timing requires a restart. Presentation target offers Auto and rates from 50 to 240 FPS, limited by the screen. Host refresh and interpolated frames are not original game simulation FPS.

### Image and CRT
Pixel Perfect favours sharp pixels. NeoGeo Scanlines, CRT Monitor (Classic) and NeoGeo CRT emulate display characteristics. Adjust CRT intensity, 4:3 aspect ratio, Integer scaling and Spatial filter. The CRT Studio has 14 mask modes, Mask intensity, Phosphor pitch and Brightness compensation. Save Current Profile, Load Profile and Delete Profile manage appearance without altering gameplay.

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

## 5. NEO68K and chipset

Hybrid uses ARM64 dispatch for qualified instructions and Musashi for compatibility. Musashi is the alternate research backend. Engine changes take effect at launch, not mid-race. Engine Dashboard distinguishes selected settings, build capabilities and observed readings; native dispatch share is neither speedup nor proof of full recompilation.

The active chipset is the research OCS model (Copper, Blitter, CIA, Paula). SAGA R4 is research, not a guest RTG driver for Lotus. NEO68K R9, Turbo and complete 68010 support remain in integration or research.

## 6. Audio

Use Audio or Quick Settings for Master volume and Mute. The current model outputs original Paula stereo PCM at 48 kHz through AVAudioEngine. Host volume does not modify the guest mix. Full Paula HD 0.8, advanced processing, spatial output, channel capture and route negotiation are pending, not enabled by this build. Offline audio tests do not establish audible quality on physical speakers or headphones.

In the private Fusion build, ARK Original is the default shared AmigaRecompKit audio bridge. The compatibility sink remains available for diagnostics by setting LOTUS_LEGACY_PAULA=1 before launch. The actual Hybrid executable passed matching drained PCM hashes and guest counters for both backends in PAL (3,128 fields; 2,998,058 stereo frames) and NTSC Force (3,600 fields; 2,877,389 stereo frames), with zero core drops. This qualifies Original mode only. Enhanced Paula HD profiles, HRTF, multichannel output, recording and physical audio routes are still pending.

## 7. Controllers

1. Connect the controller or adapter.
2. In Controllers, select GameController for modern devices recognised by macOS, or Classic USB HID for compatible adapters.
3. Open Define Joystick Buttons, select a device, assign directions and Fire, save and test.
4. Use Swap controller ports if the wrong player responds.

The editor supports primary/alternate bindings, pressure modes, Hold, Toggle and Classic AutoFire as supported by the profile. Devices sharing a model identity can share a profile. Advanced per-device routing from Controller Engine Dev 5 is not yet integrated.

Use Classic USB HID for Gamer-PRO Advanced and Bliss-Box. Status, pressure and finite rumble tests are explicit paused diagnostics; availability depends on firmware and controller. A USB acknowledgement does not prove motor movement. Firmware updates are not required to play.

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
Show Backup Folder… opens `~/Library/Application Support/Ultimate Lotus 2 Recomp/Backups/Qualification-IE12-Visual`. Normal exit attempts a backup of changed settings. Recent valid duplicates are skipped. No automatic deletion; a crash may prevent the exit backup. For a second copy, manually copy backups to a private Google Drive folder and verify sync before deleting any local copy. Automatic cloud sync, conflict handling, retention and full personal-data export are pending.

### Save States — in development
Race Save States is disabled. Neither settings backups nor Showcase captures restore a race. Planned: F5/F9, save slots with thumbnails, autosave, last-session resume and rewind. A full state requires consistent CPU, RAM, chipset, timing, audio and input, plus game/engine compatibility and trainer metadata. Replay-based checkpoints are being researched: they reconstruct the machine from boot and recorded inputs, validating a state fingerprint; not an instant snapshot and not available in this build. **Do not use F5/F9 to save progress in 0.27.**

## 10. Trainer Engine — in development

The reusable Trainer Engine lives in AmigaRecompKit. Each game needs verified profiles for its exact revision. Infinite lives/time, level unlocks and practice modes are possibilities, not currently available Lotus cheats. For Lotus 2, unlimited time, track selection, collision penalties and practice modes are research targets. Generic guarded, reversible patches have been tested only on synthetic guest RAM, not the live game. Trainers default off; assisted sessions and saves must be labelled and scores kept separate.

## 11. Updates

One progressive application, from 0.27 onward to 1.0; internal integration checkpoints are not separate distributed editions. Sparkle 2.10.1 is linked but disabled in this qualification build. The planned single feed uses private Updates, a signed appcast/archive and installation on quit. Identity, preference migration, signature verification, download and actual installation still require qualification. Keep a previous private recovery copy; do not install untrusted or incompatible packages.

## 12. Troubleshooting

| Situation | What to do |
|---|---|
| ADF rejected | Check exact supported CPY revision and integrity; do not modify it. |
| Incorrect image after an effect | Disable experimental options, reset Display Enhancements and restart if required. |
| Uneven motion | Start with PAL, Auto, no interpolation and lighter filters; inspect readings, not only target FPS. |
| No audio | Check macOS output, Master volume and Mute; restart if the device disconnects. |
| Controller not responding | Check backend, USB connection, Fire assignment and port swap; release controls after Studio. |
| Backup rejected | Use a trusted .lotusbackup from this game; it stores settings, not racing progress. |
| No update | Sparkle is disabled in this qualification build. |
| Game fault | Do not force continuation. Record version, engine, options and message; keep the prior working build. |

## 13. Qualification and manual maintenance

Native interface, Metal D8, NEON, RTG, offline audio, synthetic HID and settings-backup tests passed on M1 Pro. Accelerated private race smoke checks observed 3,128 emulated frames, zero render errors and zero core PCM drops, with 99.9984% native dispatch in the tested trace. This is not a full manual race, two-player/hardware qualification, physical HDR proof or measured speedup. Save states and game trainers are not implemented in the released interface.

The canonical English source is `docs/manual/Manual-EN.md`. Each build renders the matching manual; translated manuals remain outside GitHub and are bundled with the private multilingual package. Update all translations together with user-facing features. The versioned manual describes actual capabilities and clearly identifies research items. Technical engine documentation belongs in AmigaRecompKit.

Fusion INT-05 merges D9, IE06, settings backups and the six-language offline manual. The shared ARK Original bridge uses the qualified kit pin 281844a04542dc7dda62b56d5c1cce64b1c4f749. Accelerated private PAL/NTSC audio parity passed in the actual Hybrid executable. No save-state restoration, trainers, stable 120 Hz, physical device or new production NEO68K path is qualified.

References:
- D8 and Save & Backup baseline: https://github.com/RetroShopPT/Lotus2Recomp/tree/150f9d0e17d3fc0ba49b1b58bc214173e0a7d88a
- Integration notes: https://github.com/RetroShopPT/Lotus2Recomp/blob/150f9d0e17d3fc0ba49b1b58bc214173e0a7d88a/docs/FUSION-INTEGRATION.md
- AmigaRecompKit: https://github.com/RetroShopPT/AmigaRecompKit
