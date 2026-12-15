<!-- manual-version: 0.1.11 -->
<!-- locale: en -->
# Ultimate Lotus Trilogy
User and developer manual · Edition 0.1.11 · MG-03D / D12 / IE16 · 15 December 2026

## 1. About this edition
Ultimate Lotus Trilogy is an independent research project for running the three classic Amiga Lotus games in one Apple Silicon macOS application, using AmigaRecompKit. It is not an official release of the original games.

• Lotus Esprit Turbo Challenge (1990): planned; reference version and adapter still to be identified.
• Lotus Turbo Challenge II (1991): isolated reference worker implemented and tested on M1 Pro; uses Musashi.
• Lotus III: The Ultimate Challenge (1992): planned; its adapter and RECS track generation need qualification.

The current development app provides a three-title collection, embedded manual and experimental continuous Lotus II reference preview. Lotus I and III remain unavailable; the separate Ultimate Lotus II application is unchanged. Native ARM64 host execution does not imply a complete native translation of the original 68000 game.

## 2. Requirements and first test
To run the packaged app, use an Apple Silicon Mac and your own supported Lotus II reference ADF. The worker checks its size and SHA-256. No game, ADF, ROM, artwork or music is bundled. Building the worker requires Xcode Command Line Tools, Python 3 and Musashi at 313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd. Building the app also requires AmigaRecompKit at cb2ac46ffb338be8f88ef28038aa259451136512 and the six private translations.

From the repository root, with Musashi already built:
```sh
M=/path/to/musashi
make build/lotus_trilogy.o MUSASHI="$M"
clang -std=c11 -O2 -Wall -Wextra -Werror -pedantic trilogy/lotus2_worker.c build/lotus_trilogy.o "$M/m68kcpu.o" "$M/m68kops.o" "$M/m68kdasm.o" "$M/softfloat/softfloat.o" -o build/lotus2-worker
python3 trilogy/worker_test.py build/lotus2-worker /path/to/lotus2.adf
```
The diagnostic rejects invalid resources and commands, launches two independent sessions and compares their video, audio and execution results. It neither writes the ADF nor saves images or audio. A successful test is not a playable race.

## 3. Application and embedded help

IE14 adds a persistent Standard or Big Picture (TV-sized controls) preference for the adaptive collection and Visual Studio. This changes host interface layout, not fullscreen or guest timing. The seven shared UI languages and manual language remain independent. Choose a catalog card to inspect a title; it never launches a game. Lotus I and III remain unavailable for execution.

Open Help > User Manual in the development app. Use the language selector to read the complete bundled edition in English, Portuguese (Portugal), Spanish, French, German, Italian or Japanese. The manual works offline; the chosen language is saved independently of game settings. If a translation is missing or invalid, English is the fallback. No online manual, account or game resource is needed to read the help.

Select Lotus II, choose Select Reference ADF… and click Start Reference Session. The app verifies the file before replacing a running guest and uses a private read-only copy. Advance 8 Fields runs one request. Run Boot Probe runs up to 160 scripted batches from a fresh session. Both diagnostics are silent.

To hear the original mix, tick Live Stereo before starting or resuming Run Live Preview. Each new session starts muted. The app uses the Mac’s default stereo output and leaves system volume and device settings alone. Untick to mute at any time. Help > Live Stereo opens these instructions offline.

Run Live Preview requests one PAL field at a time, nominally 50 per second. Use the arrow keys and Space for port 1, and WASD and F for port 2 (physical key positions). Opposite directions cancel. Escape or Pause Live Preview freezes the preview, releases the keys and discards queued audio. The overlay shows the last image as the current request finishes. When paused, press Escape again or click Run Live Preview. Press the controls again after resuming. Opening Help or leaving the window also pauses playback. Returning to the window does not resume it. Use Stop Session before choosing another title.

Each session starts in Keyboard only. In an active Lotus II session, pause or wait before starting the preview. Choose Gamepads + Keys to use up to two extended gamepads recognized by macOS. Leave the D-pad, left stick and A button at rest until the port labels appear. Move with the D-pad or left stick. A is fire. The keyboard still works. Opposing directions cancel. Gamepads swapped exchanges the two pad assignments while keeping the keyboard on its usual ports. A single pad then controls port 2. Open Help > Gamepads or the question mark next to the selector to return here.

In the Copper pause panel, press ESC or click Resume to continue. With Metal, press V or click Visual Studio to change the picture. Closing the studio leaves the session paused. Narrow panels show only Resume. V still works when the editor is available.

On either assigned gamepad, press Menu to pause. Release it and press Menu again to resume. While paused, X opens Visual Studio when Metal is available. Release the buttons after changing screens. The four new mask choices are RGB Slots, BGR Slots, Round Dots and Horizontal Lines.

Live Preview schedules the next field against the PAL clock. If the Mac falls behind, the app skips missed timer deadlines and keeps at most one request in progress. This avoids bursts of commands. If motion looks uneven, pause and let other builds finish before resuming.

Read the Host meter during Live Preview. After 50 intervals, it shows the average number of fields delivered per second and counts intervals longer than 30 ms in that sample. Each new sample replaces the previous one. Resuming starts a fresh measurement. The stereo Gaps counter measures audio separately. To check display timing, use the development test that reads Metal presentation timestamps.

The Images value counts how many of the 50 fields arrived with a complete image. When a field has no image, the last accepted picture stays on screen. Metal may also skip a submitted image. In this build, the fixed 320 × 200 display can use COLOR00 for background lines when all bitplanes are off. This keeps the rest of the picture visible through those transitions.

Design Studio follows the Mac’s light or dark appearance. Select a game using its card or the menu. Only Lotus II supports a reference session. Escape pauses playback and V opens Visual Studio during a session.

## 4. Game settings and personal data

The D12 Metal presenter now supports the real Visual Studio in a paused Lotus II reference session. Wait until the outstanding field request finishes, then open Visual Studio. The host drains the GPU before editing. Browse 18 shadow masks, four picture presets and six scaling filters; search, favorites and static mask A/B previews use the shared IE14 Visual Remote. Apply changes the actual presenter settings at the drained boundary and reads them back. Cancel or Back discards unapplied drafts. The Profiles page captures, renames, deletes and explicitly recalls named combinations of the three selections. Closing the studio reopens the display with its last raster; gameplay stays paused. A fresh worker starts with pixel-perfect, mask off and nearest sampling; explicitly recall a profile to reapply it. The fallback without Metal cannot edit these settings.

In IE16, select Search in Visual Studio to open the on-screen keyboard. Move with the arrows and select keys with Return. The macOS keyboard button also accepts direct typing and input methods. Done submits the text. Back or Escape cancels the edit and preserves the previous search.

In Visual profiles, choose Save current to store the three active display settings. Each tile shows a mask preview when available. Choose an existing tile to rename that profile. Done saves a unique name. If the name is already in use, correct it in place and try again. Cancel leaves the library unchanged. Use Apply to recall a profile, or Delete to remove one after confirmation. If the library changes elsewhere, close and reopen Visual Studio.

The catalog, visual grid, profile tiles and keyboard support experimental navigation with the first extended gamepad recognized by macOS. Move with the D-pad or left stick. A confirms and B goes back. Release the controls after changing screens, reconnecting or returning to the app. Use the mouse for tabs and the Apply and Delete menus. Physical controller testing is pending.

Visual libraries remain isolated for Lotus I, II and III. Stop the session before using Visual profiles to import or export a new .arkvisual archive; import requires confirmation and only replaces the selected title’s stored library. Lotus II accepts the validated visual field of an IE12 schema-2 .lotusbackup, not other settings. Imported profiles do not auto-apply. Invalid, stale or wrong-title data are rejected; archives contain neither race state nor game media and are not encrypted or authenticated.

Other planned enhancements:

• Display: original PAL by default; optional Enhanced presentation, CRT filters and shadow masks, HDR/EDR, 60/120 Hz and experimental NTSC when qualified. Presentation refresh must remain separate from guest simulation timing.
• The live preview uses the original stereo mix. Equalization, enhanced mixing and capture remain planned.
• Custom mapping, autofire and physical tests with Gamer-PRO Advanced and 4Play are pending. The app does not change firmware.
• Game Archive: per-title information, documentation, compatibility and local resources, subject to rights.
• Saves: separate settings, high scores and future save states by game and revision; incompatible states must be rejected without changing the session. Current MG-03D does not save or restore game states.

## 5. Updates and recovery
The intended collection has one progressive application version and one signed update identity. Sparkle must remain disabled until signature, installation, recovery and update-channel behavior are qualified. The existing Lotus II feed is untouched. Keep a known-good previous version and separate backups of personal data. Never overwrite or bundle the original ADF to make an update succeed.

The GitHub repository contains English documentation only. Localized complete manuals are stored privately and embedded as application resources at build time. The manual version and the program release are maintained together. The help does not require network access.

## 6. Technical architecture
AmigaRecompKit provides reusable CPU (NEO68K), chipset, display, audio (Paula HD), controller and interface components. Each game has a separate adapter, loader, memory map, timing, CPU/MMIO/IRQ dependencies, resources and reference tests. No game-specific code, generated guest binaries or original assets are included in the shared kit.

The existing Lotus II core uses global state and cannot close and reopen in the same process. MG-02 uses one guest per isolated worker process, not a hardened security sandbox. Its private stdin/stdout protocol is version 1; diagnostic logs use stderr.
```text
READY 1 320 200 48000
STEP p1 p2 frames
FRAME rc frame steps cycles rgba_bytes pcm_frames
QUIT
BYE
ERR
```
Input bits range from 0 to 31 per player, and a request advances 1 to 8 fields. A FRAME header is followed by 0 or 256000 RGBA8888 bytes and up to 16384 signed little-endian 16-bit stereo PCM frames (4 bytes/frame). rc 0 reaches the requested field boundary; rc 1 indicates a bounded slice ended. Intermediate fields in a batch may not be transferred. ERR terminates the worker. Validate lengths, timeouts and complete payloads. The final host must neutralize input, drain GPU/audio, reject stale events and reset per-session history. The current diagnostic client is not yet a full host.

ARK Session Engine tracks transitions and rejects stale generations. The host allows one outstanding request and shows the latest valid image through D12 Metal when available. Each live audio graph has its own identifier. Paula HD RC6 provides the fixed PAL settings. The 48 kHz queue starts at 1,920 frames, targets 2,880 and holds up to 5,760. Small timing corrections affect only the next host request. Pausing closes the graph. Resuming fills a new queue. A failed shutdown blocks replacement.

INT-11 brings T4.2, NC-05, D16, IE17.1, Dev 13 and RC7 into the shared kit. This collection still uses the reference Musashi worker, D12 presentation and original stereo transport; the new research and standalone Studio tools are not activated in gameplay. No physical certification is claimed.

## 7. Adding another game
1. Identify the exact authorized original version, record hashes locally and inventory hardware dependencies and private resources.
2. Establish independent reference traces for startup, menus, gameplay, 1P/2P, image, sound and input.
3. Build a title-specific adapter. Do not copy Lotus II memory addresses or loader assumptions without evidence.
4. Connect shared hardware and explicit reference fallback for unvalidated translated CPU instructions.
5. Compare CPU, RAM, IRQ/MMIO, raster, PCM and input before promoting optimizations.
6. Register the title, then qualify launch, play, exit, switch, return and failure recovery. Preserve the existing working path.
7. Update the English manual, test record and changelog in the same development cycle. Update every bundled translation to the same edition before packaging.

## 8. Troubleshooting, validation and rights
• ERR OPEN 1: check access and exact ADF size. Do not change the original.
• ERR OPEN 2: unsupported reference version; do not bypass the SHA-256 check.
• ERR COMMAND: check the protocol and bounds.
• ERR GUEST: close the session and investigate compatibility using non-proprietary diagnostics.
• Timeout or unexpected EOF: terminate the worker; never reuse a desynchronized stream.
• No initial image: valid raster output can take time.
• If Live Stereo is silent, check that Run Live Preview is running. Advance 8 Fields and Run Boot Probe always stay silent. If the output changes or the queue fills, pause, check the Mac’s output, tick Live Stereo again and resume. If you see Retry Stop Session, click Stop Session before restarting.

• If you see Release controls, let go of A and center the left stick and D-pad. A disconnected port falls back to Keys. Reconnect the controller, pause and check the mode. Try Gamepads swapped if the wrong port responds. The other connected pad keeps its assignment.
• Gaps counts stereo frames that the output filled with silence in this run. Pause, let heavy tasks finish and resume. If the count keeps growing, switch off Live Stereo. This counter measures an empty software queue. Device latency and audible continuity need separate tests.

MG-03D combines the IE16 menus, Copper pause and live input. The tests use macOS controller snapshots and compare both PCM channels offline. The separate device check sends silence. Physical play, listening, sustained timing, complete races, saves and update recovery still need verification. Lotus I and III require their own adapters. See VALIDATION.md and collection/REFERENCE-RESEARCH.md.

Original games: Magnetic Fields / Gremlin. Trademarks and original game content belong to their respective owners. The project is independent; keep applicable source and third-party licenses, including Musashi. Do not distribute original game data or derived binaries without sufficient rights.
