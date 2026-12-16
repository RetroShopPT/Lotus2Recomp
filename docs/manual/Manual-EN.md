# Ultimate Lotus 2 — User manual

The Display page groups controls in cards for timing, scaling, Metal, SDR, HDR and display actions. Next Launch marks deferred effects.

Press Command-comma to open Settings. Design Studio · Auto follows the light or dark appearance of your Mac. Use Interface Theme to select any of the three earlier themes. Shift-Command-D opens Monica HD Engine.

**Manual edition:** 0.40 | 15 December 2026

Private test package 0.40: Monica HD Engine D16, IE17.1, Paula HD Engine RC7 and Controller Dev 13. Native macOS Apple Silicon application with default NEO68K 68000 Timing T3 and Musashi compatibility; private game-derived AOT code is not distributed. The initial private test ZIP can contain a separately supplied lawful reference.adf beside the app. It is validated and copied to Application Support on first normal launch. Future app-only updates do not contain game data.

The C14 CPU revision uses guarded micro-operation batches under the existing Timing T3/RC1 profiles. NC13 supplies the shared OCS Copper decoder, Blitter, CIA input and raster primitives. The original Lotus host calendar and Paula RC7 are retained; the NC13 slot DMA scheduler, AGA and SAGA are not active guest paths. Physical cycle accuracy remains unverified.

## 1. Getting started

Open **Help > User Manual…** for the built-in offline reader. Select a language, use the chapter index, search or zoom. Opening it during gameplay pauses the session; close it and press Esc to resume. GitHub hosts the official English manual. Complete translations are bundled privately in the application.

### Requirements and launch
- An Apple Silicon Mac running a macOS version supported by the build (see its Info.plist). Older systems and all models are not guaranteed compatible.
- Your own legitimate 901,120-byte CPY reference ADF. The app verifies the exact SHA-256 and rejects unsupported revisions. It does not write to the original ADF.
- A keyboard or compatible GameController/USB HID controller. Classic Amiga joysticks require an appropriate USB adapter.
1. Extract the private recovery package if necessary and open Ultimate Lotus 2.app.
2. Select the supported ADF when prompted. The app also checks for a validated `reference.adf` in `~/Library/Application Support/Ultimate Lotus 2 Recomp/`.
3. Wait for the original menu; press Fire (Space or Return) to proceed.
4. Open Settings with Command-comma to customise the game.

The qualification package has an ad hoc signature and is not notarised. Use only a trusted private package. Do not modify the ADF or disable validation.

## 2. Controls and shortcuts

| Key / action | Function |
|---|---|
| Arrows or WASD | Joystick directions |
| Space or Return | Fire |
| Esc | Pause / resume outside panels |
| F1 or Control-Command-O | Quick Settings OSD |
| Command-comma | Settings |
| Control-Command-F | Toggle full screen |
| Control-1 through Control-9 and Control-0 | Ten Studio pages |
| Help > User Manual… | Built-in manual |
| Command-Q | Quit |

F5/F9 for save and restore are planned, not available in 0.40. The original game's menus and driving rules still apply. Fire can be reassigned in the controller editor.

The new Demoscene pause overlay is shown over the frozen game image when Escape pauses the guest. PAUSING means the current worker request is still settling; wait for PAUSED before pressing Escape again. The overlay follows the shared UI language, consumes no input itself, and does not change guest timing. Audio is suspended, queued host PCM is flushed, and held controls are neutralized. Fresh Escape resumes only after the worker boundary. F1 and Studio retain their own input ownership.

## 3. Settings and Quick Settings

IE17.1 adaptive menu: in Play, choose Shared UI language and Open Menu. The ten-page launcher adapts to the available width. Use arrow keys, Tab/Shift-Tab, Return/Space or Escape; the opt-in controller navigation uses the same directional graph. The selected language applies to the launcher and shared Visual Studio labels, not every legacy control or game-specific description. Seven UI languages are available, including Japanese. The six offline manuals have independent language selection.

Opening Settings pauses gameplay when required. Closing the window resumes gameplay only if the window initiated the pause. Themes include Lotus Motorsport, Amiga Demoscene and Classic 1991.

| Page | Purpose |
|---|---|
| Play | Session and Showcase access |
| Display | Video, FPS, image and effects |
| CRT Studio | Phosphor masks and profiles |
| Audio | Volume, mute, Paula HD sound, output, latency and capture |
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

Open Settings > Play > Max Performance… to review the Mac renderer and current display refresh limit. Select Apply Profile to use Auto refresh, a clean nearest-neighbour picture, reusable Metal textures, NEON comparison when supported, an adaptive queue and Realtime Protection. Smooth Motion is optional above 60 Hz. It adds interpolated frames and extra GPU work. Quit and reopen to finish applying the advanced options. The Amiga clock, CPU and audio stay unchanged. Display refresh is a target, not a measured game frame rate.

Settings > Play > Setup Wizard… also offers Max Performance alongside Optimal Performance (60 FPS presentation, sharp nearest pixels, no CRT mask/bloom/interpolation), Balanced (60 FPS, classic monitor, bilinear, subtle PVM grille), Authentic CRT (60 FPS, 4:3 classic monitor, Fine Slot mask, integer scaling, original motion) or Enhanced CRT (Auto presentation, bicubic, Fine Slot, half-resolution bloom and Smooth Motion). Balanced is the recommended starting profile. Review the description and press Apply Profile, or Cancel to leave settings untouched. All profiles enable bounded texture reuse and D10 protection; advanced launch-only effects require quitting and reopening. The wizard changes visual preferences only, preserving CPU, guest timing, volume, controllers and named profiles. These are deterministic starting points, not hardware benchmarks or promises of FPS.

## 4. Picture and Monica HD Engine D16

### Display Studio D16

Choose View → Monica HD Engine… or press Shift-Command-D during play. The game pauses and Display Studio D16 opens. Drag the divider to compare your picture with the draft. Press Command-G for the six CRT profiles. Apply or cancel, then close Settings to return to the game. If you had already paused, the game stays paused.

Pause and choose Open Display Studio… on the Display or CRT Studio page (Shift-Command-D). Choose Sunset or Test card and drag the divider to compare your settings on the left with the draft on the right. Use 2× or 4× to inspect the pixels. Try any of the six looks, then adjust the scanlines, mask, pitch or filter. Revert restores your starting settings. Cancel closes without saving. Apply updates only the picture.

MetalFX comparison shows nearest scaling against MetalFX Spatial on the calibration image. Turn it off to resume editing. The preview is SDR. The header shows the screen’s maximum refresh and EDR headroom.

At 2× and 4×, scroll or hold Option and drag to pan both halves together. Click the image to use the arrow keys. Double-click to return to the center.

Choose Display check (Command-I), then Auto, 60 Hz or Max. Run 4 s test measures a small Metal strip. Keep the window visible on the same display. Link shows the callback rate. Presented uses valid Metal timestamps. The p95 value is the interval that 95% of the recorded intervals do not exceed. The chart shows the longest interval in each group. If the sample is incomplete, repeat the test.

On a compatible screen, EDR highlights requests extra brightness for the last two steps. The strip stays within available headroom and caps the signal at twice reference white. The picture remains SDR. Select Picture controls to return to the draft. The test does not change game timing or screen settings.

### CRT monitors and motion

Choose CRT monitors… (Command-G). Try Broadcast, Home RGB, Triad TV, Arcade, VGA or Long glow. Each card sets the beam, mask and optics. Use Screen curvature to bend the picture. Red shift and Blue shift move the two channels horizontally relative to green, up to 1.5 source pixels in either direction. A positive value moves the channel to the right.

Choose Long glow and Motion test. Compare the bright points on the two sides of the divider. Phosphor half-life is the time in milliseconds for a fading highlight to lose half its linear brightness. Set it to zero to remove trails. Pause freezes the pattern. With Reduce Motion enabled, press Play to begin.

Zero effects clears the four optical controls and keeps the mask. The six quick looks below the picture also reset the optics. Choose Picture controls to fine-tune scanlines and mask pitch. Apply keeps the draft. Revert restores the original picture.

### Visual Studio IE17.1

IE17.1 Visual Studio: open CRT Studio > Open Visual Studio… while paused. Browse the eighteen masks, four picture presets and six scaling filters; search and mark favorites. Compare A/B uses static magnified Display Engine mask swatches, not the live framebuffer; picture and scaling options do not yet have preview images. Apply sends the choice to the host and reads back the actual configuration. Cancel discards the draft, and Back closes the sheet. Apply or cancel before switching catalogs.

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

Changing CPU or video timing offers Restart Now or Later. Later saves your choice and leaves the race running on the current profile when you return to play. Restart Now starts a new game. Leave the checkpoint box selected to keep the previous race. If saving fails, the app stays open.

NEO68K 68000 Timing T3 is the experimental default in 0.40. A first-time upgrade from before 0.30 selects T3 once. If you have already run 0.30, your CPU preference is kept. T3 models the order and timing of 68000 memory accesses, prefetch, interrupts and address exceptions. The Lotus chipset still uses approximate timing. Accuracy against a physical Amiga remains unverified.

Musashi 68010 and Musashi 68020 are experimental guest CPU options. They use the existing 24-bit board mapping, chipset and PAL/NTSC clocks. Instruction timing can change the pace of the game. Neither emulates an entire A1200. Use Timing T3 for the default 68000 experience. The launch flags are `--cpu-68010` and `--cpu-68020`.

In Settings > CPU Engine, check the active CPU and the selection for the next launch. Choose Classic 1.0 RC1 for the previous profile or Musashi for compatibility. The app stops on a CPU fault without replaying the instruction. To recover, launch with `--cpu-musashi` and save your preferred CPU in the menu. `--cpu-rc1` and `--cpu-t3` are also available. Hybrid/AOT remains separate and unavailable in this build. The ADF stays on your Mac.

### Moira 68000 research (0.41, not released)

The 0.41 experimental build additionally offers Moira 68000 in Settings > CPU Engine, or `--cpu-moira` for local tests. It reuses the same 24-bit memory bus, Amiga chipset and PAL/NTSC selection, but instruction-level timing and physical hardware equivalence are not yet established. Changing engine requires a restart. If a race fails, restart with `--cpu-musashi` or Timing T3. The 0.41 research build keeps preferences separate from the released 0.40 and never publishes to the Sparkle update feed during qualification.

macOS Game Mode is controlled by the operating system. The application is classified under Games and uses native full screen; check the macOS Game Mode indicator to confirm activation. The built-in CPU Benchmark Report displays offline comparative graphics and cannot infer Game Mode state, audio quality or cycle accuracy from accelerated runs.

## 6. Audio

In IE17.1, Engine Dashboard opens Paula HD, CPU Engine, Setup Wizard and Max Performance directly. The RC7 A/V readout compares the generated audio with the emulated clock. It shows the maximum offset in samples and the number of faults, including any packet or field mismatch. A fault invalidates an active recording. The values do not measure headphone latency. Use Original with the fixed buffer as a starting point.

Press Command-comma in a window or full screen, then choose Audio. Opening Settings pauses the game. Select Sound for Original stereo or experimental headphone Spatial 3D. For Digital HD, click Flat, Warm or Clarity or adjust Bass, Mid and Treble (±12 dB), then click Apply Digital HD. Applying EQ replaces Spatial. Use Output & latency to choose the device and buffer and apply both together. Use Capture to arm a recording, return to the game and pause to finish. Choose Live Studio… for the separate live spectrum and meters. A game paused before opening Studio remains paused on return.

Use Master volume and Mute in Audio or Quick Settings. ARK Original stereo PCM at 48 kHz is the default. Audio > Paula HD Engine — Studio… offers optional Digital HD EQ, Spatial 3D for headphones, output device selection and RC7 buffer profiles. Pause the game and stop capture before applying EQ, output or buffer changes; resume with Esc. Original/fixed is recommended. Adaptive, Low Latency and experimental Ultra Low Latency adjust host scheduling, not the guest clock. Device and buffer settings are session-local; failures attempt Original on the system default. Capture can record up to 30 seconds; export completed private stereo FLAC or four RAW4 chip-voice stems while paused, not music-only stems. Do not redistribute captured game audio. Physical route changes, listening and latency need further tests.

## 7. Controllers

1. Connect the controller or adapter.
2. In Controllers, select Automatic (default), GameController for modern devices recognised by macOS, or Classic USB HID for compatible adapters. Automatic prefers detected Raphnet and Bliss-Box adapters, otherwise selects an available GameController or falls back to USB HID. The backends are mutually exclusive; assign the active port with Smart Assign.
3. Open Define Joystick Buttons, select a device, assign directions and Fire, save and test.
4. Use Swap controller ports if the wrong player responds.

The editor supports primary/alternate bindings, pressure modes, Hold, Toggle and Classic AutoFire as supported by the profile. Devices sharing a model identity can share a profile.

Use Classic USB HID for Gamer-PRO Advanced and Bliss-Box. Status, pressure and finite rumble tests are explicit paused diagnostics; availability depends on firmware and controller. A USB acknowledgement does not prove motor movement. Firmware updates are not required to play.

Controller Dev 10 Feedback Review is available in Controls, with independent P1/P2 and clear unsupported reasons. Only Original/off may be reviewed; no live wheel torque, dynamic rumble or analog driving is enabled by this panel.

### Smart Assign (Dev 11)

In Controls, open Smart Assign and choose P1 or P2. Release all controls, then hold a single button on the intended controller. The card lights up for mapped directions and Fire. To use the identification button as the only Fire button for that player, tick the Fire option before choosing the player. Repeat for the other controller if needed.

Check the cards, release the buttons, confirm and click Apply. The assignment lasts for this session. Clear leaves a slot empty. Automatic order and Apply restore device order. Cancel discards your changes. The keyboard still controls P1 before the existing port swap. Changing the backend or restoring a backup resets the assignment. After editing a saved mapping, select that controller again to load the new profile.

On Classic USB HID, GPA and Bliss-Box require a matching status report on identification, Apply and resume. They start with a digital mapping scoped to the adapter report. A saved model-wide mapping is ignored for these adapters. Pause and reassign after changing the original pad behind an adapter. If one device disappears the other keeps its player number.

### Input Monitor (Dev 12)

In Controls, open Input Monitor. P1 and P2 follow the current selection before port swapping. Check directions, pressed button numbers and the X/Y plot while paused. GameController shows the left stick. Classic USB HID shows the latest valid X and Y values, with positive Y pointing up. A dash means no value has been observed. Moving a stick here does not enable proportional steering.

With Classic USB HID, play for a while, then reopen the monitor. P50 is the median, P95 is the 95th percentile and Max is the largest delay among the last 128 digital state changes sampled during play. The measurement starts when the Mac processes the change and ends when the host samples it. USB transport, game response and display time are excluded. GameController has no equivalent measurement here.

Superseded counts changes replaced before a sample. Discarded counts interrupted or invalid measurements. Reset HID timing clears the timing history for all connected HID devices. It leaves mappings and settings intact.

### Calibrate Stick (Dev 13)

Pause and open Controls > Calibrate Stick. Select P1 or P2 before swapping ports. Move both axes if X/Y is missing. GameController uses the left stick. Classic USB HID uses X and Y. For GPA or Bliss-Box, use Smart Assign first and repeat the assignment after changing the attached controller.

Release the stick and click Start. Keep it still until the center has been measured. Trace a slow circle along the outer edge until all eight sectors light up. Let the stick return to center. If the test stops, check the connection, return to the window and restart.

The white ring shows the raw reading. The colored dot previews the correction. Test the dead zone from 3% to 35% per axis. The initial setting is 10%. Release all controls and click Apply. Switching players or closing the window discards an unfinished test. Reset removes the selected player's correction immediately.

The correction affects digital directions for this session. The D-pad, Fire and saved mappings keep their existing behavior. Input Monitor continues to show raw input. Recalibrate after reconnecting, losing an axis, switching input systems, applying a new assignment or restoring a backup.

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

### Race Checkpoints

Use Save & Backup > Save Race Checkpoint or Resume Race Checkpoint… in windowed mode. Select a local `.lotusreplay` in its original folder. Recovery replaces the current race. It replays both ports with the original CPU, video timing and disk, then checks RAM and execution counters before pausing. Press Esc to continue. Up to 216,000 steps per session. Long races take time to reconstruct. No instant save states or F5/F9 shortcuts.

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

Automated tests cover CPU selection, transitions between versions, bus events and scripted PAL and NTSC runs. They do not measure performance on physical Amiga hardware, validate a complete two-player race or certify HDR. Race saves and trainers remain unavailable.

The canonical English source is `docs/manual/Manual-EN.md`. Each build renders the matching manual; translated manuals remain outside GitHub and are bundled with the private multilingual package. Update all translations together with user-facing features. The versioned manual describes actual capabilities and clearly identifies research items. Technical engine documentation belongs in AmigaRecompKit.


References:
- D8 and Save & Backup baseline: https://github.com/RetroShopPT/Lotus2Recomp/tree/150f9d0e17d3fc0ba49b1b58bc214173e0a7d88a
- Integration notes: https://github.com/RetroShopPT/Lotus2Recomp/blob/150f9d0e17d3fc0ba49b1b58bc214173e0a7d88a/docs/FUSION-INTEGRATION.md
- AmigaRecompKit: https://github.com/RetroShopPT/AmigaRecompKit
