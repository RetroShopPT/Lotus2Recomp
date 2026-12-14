<!-- manual-version: 0.1.3 -->
<!-- locale: en -->
# Ultimate Lotus Trilogy
User and developer manual · Edition 0.1.3 · MG-03A / IE13 · 14 December 2026

## 1. About this edition
Ultimate Lotus Trilogy is an independent research project for running the three classic Amiga Lotus games in one Apple Silicon macOS application, using AmigaRecompKit. It is not an official release of the original games.

• Lotus Esprit Turbo Challenge (1990): planned; reference version and adapter still to be identified.
• Lotus Turbo Challenge II (1991): isolated reference worker implemented and tested on M1 Pro; uses Musashi.
• Lotus III: The Ultimate Challenge (1992): planned; its adapter and RECS track generation need qualification.

The current development app provides a three-title collection, the embedded manual and the experimental Lotus II reference diagnostic. Lotus I and III remain unavailable; the separate Ultimate Lotus II application is unchanged. Native ARM64 host execution does not imply a complete native translation of the original 68000 game.

## 2. Requirements and first test
Use an Apple Silicon Mac with Xcode Command Line Tools, Python 3 and the separately built Musashi revision 313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd. Supply your own lawful Lotus II reference ADF. The worker checks its exact size and SHA-256; other editions are not currently supported. The source and reference-diagnostic app do not include original games, ADFs, ROMs, graphics or music.

From the repository root, with Musashi already built:
```sh
M=/path/to/musashi
make build/lotus_preview.o MUSASHI="$M"
clang -std=c11 -O2 -Wall -Wextra -Werror -pedantic trilogy/lotus2_worker.c build/lotus_preview.o "$M/m68kcpu.o" "$M/m68kops.o" "$M/m68kdasm.o" "$M/softfloat/softfloat.o" -o build/lotus2-worker
python3 trilogy/worker_test.py build/lotus2-worker /path/to/lotus2.adf
```
The diagnostic rejects invalid resources and commands, launches two independent sessions and compares their video, audio and execution results. It neither writes the ADF nor saves images or audio. A successful test is not a playable race.

## 3. Application and embedded help

IE13 adds Browse Games (Game Library), an adaptive three-title catalog. Set the shared interface language independently of the manual. Use arrows, Tab/Shift-Tab, Return/Space, Escape or the mouse in the focused catalog. A card selects a title for inspection only; it never starts a guest. Unqualified game adapters remain unavailable.
Open Help > User Manual in the development app. Use the language selector to read the complete bundled edition in English, Portuguese (Portugal), Spanish, French, German, Italian or Japanese. The manual works offline; the chosen language is saved independently of game settings. If a translation is missing or invalid, English is the fallback. No online manual, account or game resource is needed to read the help.

Choose a title in the collection. For Lotus II, select your lawful reference ADF, then choose Start Reference Session. The app checks size and SHA-256 before stopping any active guest, and uses a private temporary read-only copy. Advance 8 Fields runs one bounded request; Run Boot Probe runs up to 160 scripted batches from a fresh session and shows the latest valid image and PCM counters. PCM is drained but not played. Stop Session terminates the worker; Collection > Show Collection returns to the catalog. Only one guest is allowed at a time; a failed shutdown blocks replacement. Unsupported titles remain disabled. Fullscreen play, live keyboard/controllers, audio playback and one-/two-player racing remain pending.

## 4. Game settings and personal data

Visual profiles are stored independently for Lotus I, II and III. Stop the reference session before opening Visual profiles. Export creates a new .arkvisual file, and Import requires confirmation before replacing only the selected title’s library. The archive must match the game ID; corrupt, oversized, stale or incompatible data are rejected. For Lotus II, an IE12 schema 2 .lotusbackup can be imported: only its validated visual library is extracted, never other settings. The diagnostic renderer does not apply the stored masks, favorites or profiles. These archives contain no game data or race progress. They are not encrypted or authenticated.
The following are planned Trilogy integrations, not available in the current reference-diagnostic application.

• Display: original PAL by default; optional Enhanced presentation, CRT filters and shadow masks, HDR/EDR, 60/120 Hz and experimental NTSC when qualified. Presentation refresh must remain separate from guest simulation timing.
• Sound: original mix by default; Paula HD, equalization, enhanced audio and capture after qualification. The current worker returns PCM and does not play audio.
• Controllers: keyboard, USB controllers, individual player assignment, mapping and autofire; Gamer-PRO Advanced and 4Play require physical testing. No automatic firmware changes.
• Game Archive: per-title information, documentation, compatibility and local resources, subject to rights.
• Saves: separate settings, high scores and future save states by game and revision; incompatible states must be rejected without changing the session. Current MG-02 does not save or restore game states.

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

The new collection supervisor serializes worker operations, validates payload lengths and monotonic counters, rejects obsolete session generations, and bounds I/O and shutdown. Invalid resources preserve an active session. The current native collection can display a diagnostic raster but has no real-time audio, Metal pacing or gameplay input.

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
• No audible sound in the diagnostic: PCM is returned, not sent to speakers.

MG-01 established a synthetic lifecycle. MG-02 previously reproduced identical Lotus II reference traces on Apple Silicon (1280 fields each). MG-03A builds a native collection shell and reference worker; synthetic subprocess tests qualify preflight, independent sessions, generation tokens, bounded protocol failures and shutdown recovery. The original Lotus II ADF was not available at this checkpoint, so no new game trace or real inter-title switch is claimed. Actual Lotus I/III adapters, full races, physical input and audio, GPU pacing, saves and recoverable updates remain release gates. See VALIDATION.md and collection/REFERENCE-RESEARCH.md.

Original games: Magnetic Fields / Gremlin. Trademarks and original game content belong to their respective owners. The project is independent; keep applicable source and third-party licenses, including Musashi. Do not distribute original game data or derived binaries without sufficient rights.
