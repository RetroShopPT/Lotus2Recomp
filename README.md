# Ultimate Lotus 2 — Amiga recompilation research

## Lotus 2 Studio

[Studio 0.4](Studio/README.md) is a standalone launcher for the game already installed on your Mac. The menu follows a red Lotus Esprit Turbo SE on a coastal road with two rivals ahead. In the experimental game window, use **ⓘ** or **View → Technical Details** for the build, processor and filter. The game remembers this separately from the launcher.

**ProMotion** · **Pixel** · **CRT**

Press **Space** to pause the preview and **1**, **2** or **3** to compare profiles in the same scene. In [Sparkle-enabled Studio builds](StudioSparkle/README.md), press **⌘U** in Studio to check for launcher updates. The first such build needs a manual install. The game has its own update settings.

**Private updates on macOS** · In builds with Sparkle enabled, open **Choose Updates Folder…** and select the locally synchronized folder with `appcast.xml` and its packages. Lotus reads the catalogue in the background. If a package is missing or incomplete, make the folder available offline and try again. Your previous selection stays in place. If Sparkle is already connected, a new selection takes effect when you next open the app so current downloads can finish.

Select **Include Beta Updates** to receive previews alongside regular updates. Clear the checkmark to stop receiving new beta offers. This does not roll back an installed update. Faithful and NC-29 test builds keep updates disabled.

Developers can run `make private-updates-check` with `SPARKLE_DIR` pointing to the folder containing Sparkle.framework. To inspect a local catalogue without launching the game or installing a package, run `DYLD_FRAMEWORK_PATH="$SPARKLE_DIR" build/private-updates-test "/path/to/updates"`. This checks the primary package names, sizes and signature format. Sparkle authenticates signatures during its own update process.

The [experimental NC-29 timer](qualification/nc29/README.md#optional-main-thread-tick-experiment) is available for macOS testing. Leave it off for normal play.

**[NC-29 compatibility experiment](qualification/nc29/README.md)** uses the Copper WAIT and Blitter word kernels with the existing Lotus calendar. Both builds buffer per-field timings to separate simulation, main-thread delays and Metal presentation. [The offscreen pairs](qualification/nc29/README.md#offscreen-observations-on-apple-m1-pro) matched all 255 checkpoints. The first locked-console measurements failed the cadence audit. A single visible pair can run after unlock.

**[Shared Metal policy](qualification/nc29/README.md#shared-metal-policy)** · NC-29 can adapt the drawable pool to the requested refresh rate. The option is off by default. Run `make display-shared-metal-check` on a Mac with Metal to check the policy without game data.

**[First PAL stage completed](qualification/faithful/README.md#first-stage-pal-regression)** · Faithful and C14 crossed the finish line at the same guest field with two seconds left. The regression checks the on-screen finish banner and all 255 parity samples. The same field-indexed recording did not finish on Musashi.

**[Local Faithful experiment](qualification/faithful/README.md)** · Select NEO68K Faithful F3.0 in Settings → Processor and restart. C14 Timing T3 remains the default. Musashi is still available. Includes an extended PAL/NTSC test and a separate cadence check over the driving interval. No rollout.

**[Ultimate Lotus 2 · Progressive 0.39](qualification/design-studio/README.md)** · Command-comma opens Settings in the single-title app. The workspace groups settings in cards and retains the Monica HD Engine preferences, the three earlier themes and the existing private Sparkle channel.

**[Monica HD Engine · local 0.36.1](qualification/monica-hd/README.md)** · Open Display Studio D16 with Shift-Command-D. Look for the small CRT mark on Display and CRT Studio. The [English manual](docs/manual/Manual-EN.md) covers the editor.

**[Progressive 0.36 engine checkpoint](qualification/progressive-036/README.md)** · C14 guarded CPU batching and NC13 OCS primitives in the existing host calendar. No rollout.

**[Progressive 0.35 development checkpoint](qualification/progressive-035/README.md)** · Display Studio D16 merged with 0.34. Six-language manual revision, future CPU/chipset preflight and staged qualification. No rollout.

**[Progressive 0.34 qualification](qualification/progressive-034/README.md)** · Combines the 0.33 restart/checkpoint flow with Controller Dev13, Smart Assign, Input Monitor and Display D13. The existing RC7, IE17.1 and Timing T3 pins are retained. The [English manual](docs/manual/Manual-EN.md) and five private translations describe all three new controller panels. No new rollout is implied.

**[Progressive 0.33](qualification/progressive-033/README.md)** · CPU and video timing changes now offer Restart Now or Later in Interface Studio. Save & Backup can keep a local experimental race checkpoint before restarting. Recovery replays both players with the original CPU and timing and pauses after verification. [Release notes](qualification/progressive-033/release-notes.md).

**[Progressive 0.32](qualification/progressive-032/README.md)** · Build 32 shipped with Interface Engine 0.17.1 and Paula HD RC7. Open Interface Studio with Command-comma. The Audio page reports the maximum sample offset and fault count. Engine Dashboard opens the shared sound editor, CPU picker, Setup Wizard and Max Performance review. A new profile keeps NEO68K 68000 Timing T3 and Original stereo. Existing CPU selections persist.

**[IE17 baseline](docs/INTERFACE-IE17.md)** · The previous [0.31 integration branch](https://github.com/RetroShopPT/Lotus2Recomp/commit/ba623d6e8537be510cf73028698914cae51f6e38) introduced the shared editor and shortcuts with RC6.

**Controller Dev 13 experiment · 15 December 2026.** [Stick calibration](docs/CONTROLLER-DEV13.md) adds an optional correction for each player on Progressive 0.31 with Display D13. In Controls, choose Calibrate Stick to compare raw and corrected input. The [manual](docs/manual/Manual-EN.md) explains how to apply or reset it. Qualification used simulated controllers.

**Controller Dev 12 experiment · 15 December 2026.** [Input Monitor](docs/CONTROLLER-DEV12.md) shows live axes, directions and buttons for both players. Classic HID records callback-to-sample time during play. The [manual](docs/manual/Manual-EN.md) covers the displays and reset behavior. That checkpoint combines D13, Smart Assign and the Progressive 0.30 Timing T3 host.

**Controller Dev 11 experiment · 15 December 2026.** On the Fusion D13 branch line, Controls now offers [Smart Assign](docs/CONTROLLER-DEV11.md) for session-only P1/P2 selection. Automatic order remains the default. The [manual](docs/manual/Manual-EN.md) covers assignment, Fire and reconnect behavior. This checkpoint does not change installed builds or update channels.

**[Progressive 0.31](qualification/progressive-031/README.md)** · Open Interface Studio with Command-comma in a window or full screen. Audio now controls the active Paula HD RC6 session. The standalone Live Studio remains available for metering. Play → Max Performance reviews the display, Metal and NEON settings. CPU Engine includes optional Musashi 68010 and 68020 profiles. NEO68K 68000 Timing T3 remains the default.

An independent Apple Silicon/macOS project exploring a game-specific native port of **Lotus Turbo Challenge II** (1991, Magnetic Fields / Gremlin). The Amiga version comes first.

**Research prototype, not a playable native recompilation.** The current CPU probes execute original 68000 instructions through Musashi. Interactive Preview 0.3 has a MetalKit window, input and Paula playback. The separate locally built 0.11 Hybrid preview executes a validated subset of original 68000 instructions through generated ARM64 code with Musashi fallback; no complete native runtime, cycle-accurate emulator or native release is present. The separate historical Swift launcher uses FS-UAE, not native recompilation.

## Display Studio D16 on Progressive 0.29

[Compare six CRT monitor presets](docs/DISPLAY-ENGINE-D16.md) from Display Studio with Command-G. Select Long glow and Motion test to see phosphor persistence. Adjust curvature and red or blue convergence, then return to Picture controls to fine-tune scanlines and mask pitch.

## Display Studio D15 on Progressive 0.29

[Inspect the picture and check display cadence](docs/DISPLAY-ENGINE-D15.md) from Display or CRT Studio while paused. Use Command-I for the four-second display check. At 2× and 4×, scroll or Option-drag to pan the comparison. Run `make display-d15-check` to exercise the generated signals without game data.

## Display Studio D14 on Progressive 0.29

[Open Display Studio](docs/DISPLAY-ENGINE-D14.md) from Display or CRT Studio while paused. Drag the divider to compare six looks, scanlines, 18 mask choices and six filters on two generated signals. The separate MetalFX Spatial comparison is for calibration only. Run `make display-d14-check` on macOS to exercise this view without game data.

## Display diagnostics on Progressive 0.29

[Display Engine D13](docs/DISPLAY-ENGINE-D13.md) adds an opt-in comparison
of SDR and both EDR paths. It checks visibility during the measurement
window, timestamp coverage, guest cadence and audio independently.
Use `make display-d13-check` for the synthetic checks. The real comparison
requires the private input and an explicit CPU selection.

## Research milestone — 12 December 2026

| Component | Evidence and limitations |
| --- | --- |
| Loader and decompression | Four reproduced handoffs; original 117-read baseline |
| PAL timing, Copper, IRQ | Approximate timing and actual level-3 handler execution; initial CPU status remains a hypothesis |
| CIA-A | Scripted Fire and digital JOYxDAT controls reach the menu and race; acceleration, steering and braking observed in paired diagnostic captures; no complete CIA or live controller runtime |
| OCS graphics | Original title, credits and Elan SE information reconstructed as static memory snapshots, 320×200 |
| ARM64 NEON and Metal | CPU scalar, NEON, independent Python and Metal compute agree on two real 64,000-pixel snapshots; no measured FPS gain |
| Blitter | 256 Boolean minterms tested; 320,585 operations in a bounded race-start trace; synchronous area-mode model only |
| Audio | Experimental four-channel Paula PCM and bounded AVAudioEngine playback; accuracy not verified |
| AOT 68000 translation | 5,743 candidate sites; 31,205,894 native dispatches (64.64% of fetched instructions in one bounded trace), matching reference CPU/MMIO checkpoint digest, RAM SHA-256, images and PCM |

The generalized area Blitter resolved the black post-intro transition. A 60M-step attract-mode trace produced the original race demonstration and high-score screens (72,751 Blitter operations, 125 disk requests). A separate 85M-step trace reached the original player configuration menu via scripted Fire. A 100M-step trace selected GAME via a third Fire, reached the starting grid and GO, and continued into the race with neutral controls (320,585 Blitter operations, 122 disk requests). A subsequent 100M-step drive trace tests directional input through JOY1DAT and Fire through CIA-A: 323,733 blits, 35 mph with Fire versus 9 mph neutral. A matched Fire-only trace establishes steering differences and stronger deceleration with down input. A scanline-sampled renderer follows Copper palette changes and advancing bitplane pointers: 41 complete 320x200 captures, blue sky and road markings restored, while all 43 legacy captures and the final diagnostic memory dump match the previous trace exactly. It is not cycle-accurate; unsupported lines, mid-line changes, sprites and DMA timing remain limitations. The research trace returning exit 3 is incomplete, not successful interactive gameplay.

See [continuity notes](docs/CONTINUITY.md) for milestones, limitations and the next investigation, and [October loader research](docs/RESEARCH-20261031.md) for the initial handoffs.

## Repository layout

- `research/`: original research probes, hardware models, synthetic tests, diagnostic inspectors, NEON decoder and Swift/Metal compute test. Version-suffixed sources and headers are archived intermediate snapshots; the Makefile builds current versions only. Early trace sources are for historical inspection, not recommended for execution.
- `launcher/`: preserved Swift FS-UAE launcher, original icon generator and MOD-to-WAV helper. This is separate from the research runtime. External emulator, libxmp, resources and game data are not included. No packaged release is provided.
- `native/`: restricted AOT emitter, optional profiler/shadow observer and differential tests. Generated game-specific output is local and ignored.
- `docs/`: sanitized engineering continuity and historical loader notes.
- `inspect_adf.py`: read-only inventory of user-supplied ADFs.

## Build and test

On macOS Apple Silicon with Xcode Command Line Tools:

```sh
make check
make metal
```

The synthetic unit tests do not need an ADF, ROM or proprietary material. NEON parity is tested on ARM64. The Metal tool requires a supported Metal device and user-generated local inputs.

For the interpreted research probes, obtain Musashi separately (retain its license):

```sh
git clone https://github.com/kstenerud/Musashi.git ../musashi
git -C ../musashi checkout 313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd
make -C ../musashi -j1
make probes check-probe inspect MUSASHI=../musashi
```

The probes are restricted to the observed CPY boot path. The historical baseline uses a specific 880 KiB ADF (SHA-256 recorded in the continuity notes). Use your own lawful copy and a fresh output directory. Do not feed arbitrary or untrusted inputs; these are experimental, local research tools, not hardened general-purpose emulators.

```sh
mkdir -p private
python3 inspect_adf.py /path/to/your/adfs --output private/inventory.json
build/probe_beam /path/to/your/reference.adf private/beam.bin --trace-beam
build/probe_input /path/to/your/reference.adf private/fire.bin --trace-input-fire
build/probe_frames /path/to/your/reference.adf private/frames.bin --trace-frames
build/probe_blitter /path/to/your/reference.adf private/blitter.bin --trace-blitter
build/probe_blitter_area /path/to/your/reference.adf private/area.bin --trace-blitter
build/probe_blitter_area /path/to/your/reference.adf private/menu.bin --trace-menu
build/probe_blitter_area /path/to/your/reference.adf private/race.bin --trace-game
build/probe_drive /path/to/your/reference.adf private/drive.bin --trace-drive
build/probe_drive /path/to/your/reference.adf private/fire-only.bin --trace-drive-fire
build/probe_raster /path/to/your/reference.adf private/raster.bin --trace-raster
build/snapshot_from_dump private/fire.bin private/snapshot.ppm
```

These create private, game-derived dumps and images. Exit 3 is the expected bounded/incomplete trace outcome, not a playable result. No input file is included. The old emulation launcher source is archived independently; external dependencies are required to package it.

## Next steps

1. Manually validate the existing 0.3 frontend, physical controllers and audible playback.
2. Validate scanline sampling, Blitter latches and raster/DMA timing against reference hardware/emulation; refine mid-line and unsupported graphics modes.
3. Refine Paula and remaining CIA behavior against reference.
4. Expand the validated AOT subset and recover basic blocks; extend the opt-in hybrid CPU regression to more input paths, exceptions and longer races. Preserve the original gameplay before optimizing.

## Credits and licensing

Original game: Magnetic Fields / Gremlin. Independent research, not affiliated with or endorsed by the original authors.

- [Musashi](https://github.com/kstenerud/Musashi), Karl Stenerud and contributors, external CPU interpreter used for analysis.
- [WHDLoad Lotus 2 installer](https://www.whdload.de/games/Lotus2.html), Wepl, Mr.Larmer, StingRay and JOTD, technical reference only.
- [James Pond 2 RoboCod recompilation](https://github.com/griches/JamesPond2RobocodRecomp), inspiration, not a generic ADF converter.
- [FS-UAE](https://fs-uae.net/) and [libxmp](https://github.com/libxmp/libxmp), separately obtained historical launcher dependencies.

Original project source and documentation are covered by the repository's [MIT license](LICENSE); that license does not apply to the original game or external dependencies. **No ADFs, Kickstart ROMs, extracted game code, assets, music, screenshots, memory dumps, third-party binaries or proprietary data are included.** Keep generated material under `private/` or outside the repository. Do not publish it.

## Interactive Preview 0.1 (experimental)

The separate Swift/MetalKit application uses an ARM64 frontend and the current interpreted Musashi research engine through a serialized C frame/input API. It does not contain game code or assets. It is not a native recompilation.

```sh
make preview-check MUSASHI=../musashi
make preview-app MUSASHI=../musashi
open -a "build/Ultimate Lotus 2 — Interactive Preview 0.3.app"
```

Select the exact supported CPY reference ADF (880 KiB, SHA-256 `82dc1faf56823653cd3b0b299e179932c1fae117b03cae220e121d96ae8b3a06`). Other images are rejected. Normal operation uses keyboard arrows/WASD, Space/Enter for Fire and Escape to pause. GameController extended gamepads map D-pad/stick and A/X/right trigger; physical devices have not been tested yet. Version 0.1 had no audio; later versions add experimental playback below. Raster modes and timing remain incomplete. Builds target the local Xcode toolchain; the package records the actual minimum OS version.

Regression tests: six sampled images match the earlier raster trace exactly; synthetic input map and all 307,200 output pixels in the Metal offscreen test passed. An accelerated GUI smoke test reached the menu and presented 141 frames with zero Metal errors. For a local test with your private ADF, run `build/InteractivePreview --smoke-test /path/to/reference.adf`. It exits automatically; ordinary launch is manual. Prior applications and diagnostic probes remain independent.

### Experimental Paula PCM foundation

The optional C audio API models four OCS DMA voices and produces signed stereo PCM at 48 kHz, without audio IRQ injection. This diagnostic foundation is connected to Swift playback in version 0.2 and later. Nine synthetic groups pass. A private game trace produced 2,992,307 stereo frames, with all four channels active, no ring drops or out-of-bounds reads; six raster comparisons and CPU steps matched the previous silent reference. This is diagnostic evidence, not proof of accurate or audible music. The installed Interactive Preview 0.1 remains unchanged.

```sh
make check preview-audio MUSASHI=../musashi
build/preview_audio_test /path/to/private/reference.adf /path/to/private/raster-prefix
```

The generic OCS, input, Paula and Metal components are also maintained as a separate reusable kit. Game-specific loaders, scripts and original data remain separate.

### Interactive Preview 0.2

AVAudioEngine connects the observational Paula PCM model to macOS output, with bounded queueing, initial prefill and generation-safe pause/flush. Synthetic AVAudioEngine and muted real-output GUI tests passed. Audio fidelity and exact synchronization remain unverified. The previously installed 0.1 and 0.2 apps are preserved.

### Interactive Preview 0.3

Four GPU display modes: Pixel Perfect, Scanlines, CRT Monitor, CRT Arcade. Adjustable intensity, optional 4:3 aspect, nearest pixel sampling, RGB aperture grille and mild horizontal spread. The separate USB HID classic mode matches joystick/gamepad devices, supports axes, hats and button usages; use Fire selection and port swap where needed. A legacy DE-9 controller must use a compatible USB HID adapter. Physical controller compatibility is not yet verified.

```sh
make preview-check preview-app MUSASHI=../musashi
open -a "build/Ultimate Lotus 2 — Interactive Preview 0.3.app"
```

Select the exact supported reference ADF. Keyboard arrows/WASD, Space/Enter and modern GameController support remain. Automated diagnostic tests (private ADF required):

```sh
build/InteractivePreview --race-smoke-test /path/to/reference.adf
build/InteractivePreview --audio-smoke-test /path/to/reference.adf
```

The accelerated race smoke exercised all five input bits, reached modeled frame 3128, presented 392 frames and generated 2,998,058 stereo PCM frames without a core drop or Metal error. The muted audio-output test reached frame 1120, presented 1120 frames and scheduled 1,073,473 PCM frames without queue rejection or core drop. These do not establish a completed manual race, physical controller validation, sound fidelity, or a native 68000 recompilation. The CPU still uses Musashi.

Reusable CRT, HID and audio components: AmigaRecompKit commit ccdbb34493645751ff82e05606bc97123d4f753b. No game data is included.

## Initial 68000 → ARM64 AOT validation

See [native research workflow](native/README.md). The shadow build executes generated native functions on copied state. A separate experimental hybrid build now applies their results to the live CPU inside the pinned Musashi dispatch loop, with fallback for all other instructions. Normal 0.3 build remains unchanged. Game-specific generated source and profile logs are excluded from GitHub.

## Interactive Preview 0.4 Hybrid (local build only)

The expanded AOT subset now supports register MOVE, CLR/NEG/NOT/SWAP/EXT, register OR/AND/EOR/ADD/SUB/CMP, AS/LS/RO/ROX register shifts and guarded short/word branches, in addition to the initial families. 2,899 synthetic sites × 300 states passed both semantic and dispatch tests. The original-game shadow and live hybrid regressions match the earlier six images, PCM, CPU/MMIO checkpoint digest and final RAM SHA-256 exactly. 23,567,795 of 48,274,780 fetched instructions used generated ARM64 functions in the reference run. Other instructions remain interpreted.

```sh
# Generate a fresh private profile first; see native/README.md.
make preview-hybrid-check preview-hybrid-app MUSASHI=../musashi NATIVE_PROFILE=private/native-profile.log
open -a "build/Ultimate Lotus 2 — Interactive Preview 0.4 Hybrid.app"
```

The title and status identify the hybrid build and show the actual native dispatch ratio. Normal 0.3 builds and existing installed applications are separate. A local accelerated race smoke and a muted audio-output smoke passed (zero Metal errors and core audio drops). Physical play, audible fidelity, full CPU and chipset accuracy and actual race completion remain unverified. No measured sustained performance gain or percentage of project completion is implied. The hybrid binary contains locally generated game-derived functions; keep it private, and do not distribute the binary or generated header. No ADF or ROM is bundled. The generic emitter and synthetic tests are also maintained in AmigaRecompKit, commit c8118b7e17a7c2e7e0ab0414870a0490e13a47da.

## Interactive Preview 0.5 Hybrid (local build only)

The effective-address extension adds supported MOVE/MOVEA register and RAM operands, LEA, ADDQ/SUBQ to address registers, and selected ADDA/SUBA/CMPA register forms. The synthetic suite now checks D0–D7, A0–A7, SR, PC, cycles and staged destination data in 1,291,800 cases per mode. The full original-game reference run validates 31,205,894 native dispatches out of 48,274,780 fetched instructions (64.64%); 880,305 candidate executions fail RAM/alignment guards and remain interpreted. All six images, PCM, 3,122 CPU/MMIO checkpoint digest and final 16 MiB RAM SHA-256 match. The local profile contains 5,743 candidate sites; it is not static program coverage.

Build with a fresh private profile using native/README.md, then run:

```sh
make preview-hybrid-check preview-hybrid-app MUSASHI=../musashi NATIVE_PROFILE=private/native-profile.log
open -a "build/Ultimate Lotus 2 — Interactive Preview 0.5 Hybrid.app"
```

Local 0.5 app passed accelerated race and muted audio smoke tests. Previous installed apps remain unchanged. No fused basic blocks or full native CPU, no verified manual race or audio fidelity, and no sustained performance claim. Keep game-derived AOT output and hybrid binary private.

## Interactive Preview 0.6 Hybrid (local build only)

The guarded one-extension ALU subset adds memory TST and OR/AND/ADD/SUB/CMP from effective addresses, plus staged RAM-destination OR/AND/ADD/SUB/EOR. Register flags, byte/word/long widths, address updates and pinned Musashi cycle accounting are checked. Memory-mapped I/O, unaligned accesses, multi-extension encodings and unsupported operations still fall back. The synthetic suite passed 1,618,200 comparisons and live dispatches in each mode; two explicit rejected RMW destinations fall back exactly once. The real-game profile identified 36,388,116 eligible executions; shadow validated 35,507,811 with zero mismatches, including 4,301,917 additional ALU executions. Live native dispatch was 35,507,811 / 48,274,780 (73.55%), with the previous six raster comparisons, PCM hash, 3,122-checkpoint digest and final RAM SHA-256 identical. This is bounded-trajectory evidence, not static program coverage, a complete native port, or a performance claim.

## Interactive Preview 0.7 Hybrid (local build only)

The extension-key representation supports up to four ordered 16-bit words, long immediate operands and absolute-long addressing, including distinct source and destination MOVE/MOVEA extensions. The dispatcher checks the entire opcode span in plain RAM, retains Musashi's real 16/32-bit fetch behavior and falls back on a changed word or unsafe data address. 5,855 synthetic sites × 300 states passed both semantic and live dispatch tests; four independent extension-mutation tests passed. The observer now explicitly skips the initial reset-only invocation instead of comparing reset cycles to an unfetched instruction. On the bounded reference trajectory, 35,847,686 / 48,274,780 instructions used generated ARM64 code (74.26%), zero shadow mismatches, with identical six images, PCM, CPU/MMIO checkpoint digest and final RAM SHA-256. There were 1,627,470 guard fallbacks and 558 live lookup misses. No sustained performance or complete native-port claim.

## Interactive Preview 0.8 Hybrid (local build only)

The guarded AOT subset now supports ORI/ANDI/SUBI/ADDI/EORI/CMPI to data registers and ordinary RAM, additional ADDA/SUBA/CMPA effective-address sources, and memory CLR/NEG/NOT/ADDQ/SUBQ. Special CCR/SR encodings and invalid addressing forms remain interpreted. 8,234 synthetic sites × 300 states passed both semantic and live dispatch tests. The private reference run validated 38,563,845 native dispatches of 48,274,780 fetched (79.88%), zero shadow mismatches, exact six raster samples, PCM, 3,122-checkpoint digest and final RAM SHA-256. Unsupported-opcode counts are an observational private profiling diagnostic, not static coverage. The generic semantics are also maintained in AmigaRecompKit (f254a2783415196391154dd464bfa769bb063779). No measured sustained performance gain or complete native-port claim.

## Interactive Preview 0.9 Hybrid (local build only)

The guarded AOT subset now implements ADDX/SUBX with registers and guarded predecrement memory operands, NEGX with legal register/memory operands, and NOP. Extend input and cumulative Z behavior, width-correct flags and source-first predecrement order are validated, including aliasing and A7. The synthetic suites passed 9,078 sites x 300 states = 2,723,400 comparisons in each reference and live dispatcher mode, plus nine hardware groups. The private reference run used 45,223,414 native dispatches of 48,274,780 fetched (93.68%), including 3,796,529 extend arithmetic and 2,863,040 NOP dispatches. Shadow mismatches zero; six raster images, complete PCM and channel stats, 3,122 CPU/MMIO checkpoint digest and final RAM SHA-256 match. The generic kit is updated at 1a710aed2b571b5e6802baac7d8e4a5d5d0a7b71. This execution ratio includes NOPs and is not static instruction coverage, project completion or a measured speedup. Stack/control flow, additional instruction families, basic blocks, multiple trajectories and real play validation remain future work.

## Interactive Preview 0.10 Hybrid (local build only)

Guarded RTS/JMP/JSR/BSR and BTST/BCHG/BCLR/BSET extend the native subset.
10,149 synthetic sites x 300 states passed (3,044,700 each in the semantic
and dispatcher tests). Four additional unsafe-stack/self-JMP fallbacks
were verified. On the existing private 3,122-checkpoint reference trace,
46,144,777 of 48,274,780 fetched opcodes ran natively (95.59%);
shadow mismatches: zero. All six raster checks, PCM/channel statistics,
checkpoint digest and final RAM SHA-256 matched the earlier baseline.
The 2,130,003 remaining interpreter dispatches include 1,665,777 guards
and 558 site misses. This is coverage of one trace, not completion of the
game or a measured performance gain. Original media and generated code
remain private. Previous local previews are retained.

## Interactive Preview 0.11 Hybrid (local build only)

MULU/MULS, all eight word-sized memory shifts/rotates and user CCR
operations extend the qualified native subset. Signed multiply timing
matches the pinned Musashi reference, including its positive-operand
loop behavior; no physical CPU cycle-accuracy claim. 10,916 synthetic
sites x 300 states = 3,274,800 comparisons passed per test mode.
On the existing private 3,122-checkpoint trace, 46,390,059 of 48,274,780
fetched opcodes executed natively (96.10%); zero shadow mismatches.
All six raster checks, complete PCM/channel statistics, CPU/MMIO checkpoint
digest and final RAM SHA-256 matched the earlier baseline. Original
ADF hash unchanged. The remaining 1,884,721 interpreter dispatches
include 1,665,777 guards and 558 site misses.

Presentation now defaults to NeoGeo CRT at 100%, matching the shared
Metal Slug/Neo Drift Out scanline attenuation (18%), RGB mask (6%)
and vignette (10%) formula. NeoGeo Scanlines, Pixel Perfect and the
previous classic CRT Monitor remain selectable. The viewport-aware
Metal port passed 2,464,000 pixel comparisons at 2x/2.5x/3x, within
one 8-bit channel value of the independent reference. See
[NeoGeo presentation compatibility](preview/NEOGEO-CRT.md).
Presentation does not modify the original framebuffer or timing.
Prior installed builds are preserved. Native coverage is trace-specific,
not a completion or speed claim.

## Interactive Preview 0.12 Hybrid — common configuration

The original AppKit configuration panel provides Game, Display, Sound and Controls,
with per-title saved settings, live CRT preview, volume/mute, controller backend,
port swap, HID fire selection, diagnostics, fullscreen and restore defaults.
Open via Configuration or Command-comma. The panel pauses gameplay and resumes
the previous pause state. CPU preference is applied at next launch: Hybrid
(default) or Musashi Compatibility. The active engine is displayed separately.
Native-only and save states are not implemented. Shared configuration source:
AmigaRecompKit commit 8cbef506fb2804babc12a64dc7b20fa0db4dcba0.

Validation (Apple M1 Pro, 2026-12-13):
- Preference persistence, invalid-data fallback and AppKit control actions on
  all four pages passed; Metal CRT 2,464,000 pixel comparisons passed.
- 3,274,800 generated native instruction comparisons passed; synthetic bypass
  test confirms that disabling translation executes the original handler.
- Same 48,274,780 fetched instructions in both modes. Hybrid: 46,390,059
  translated (96.10% of this trace); compatibility: zero translated.
  Both match the baseline exactly for six raster samples, PCM statistics,
  CPU/MMIO checkpoint digest and final RAM SHA-256.
- Automated GUI race smoke: both modes reached frame 3128 with 2008 valid
  frames, 392 presented frames, zero render errors and zero PCM drops.
  Hybrid 46,475,506 native of 48,369,906 fetched; Musashi zero native.
  These are scripted tests, not a manual complete-race playthrough or an
  assertion of full game compatibility, physical Amiga timing or speedup.

## Interactive Preview 0.13 Hybrid — further CPU coverage

MOVEM, DIVU/DIVS, EXG, CMPM, Scc, guarded supervisor RTE and word/long
ADD/SUB/CMP with address-register sources. MOVEM stages up to sixteen ordered
stores after checking all ranges. Divide by zero and exceptional RTE transitions
remain interpreter fallbacks. Division timing follows the pinned reference.
The generic implementation and decoder audit are in AmigaRecompKit
ea11f44b04dbb6dcb3635befa8907c56b24598cf.

12,763 generated sites x 300 inputs, excluding 4,113 divide-by-zero
fallback inputs, passed 3,824,787 comparisons per synthetic mode. Nine
hardware test groups passed. Decoder C/Python agreement: 65,536 opcodes
x 9 extension candidates (589,824 cases), zero mismatches; 42,424 accepted
opcodes. This is not a full-ISA or physical hardware accuracy assertion.

Reference trace: 8,722 generated sites, 46,533,141 native of 48,274,780
fetched (96.39%), 1,741,639 interpreted, 1,738,364 guards, 3,273 misses.
Shadow comparison zero mismatches. Six raster comparisons, all PCM/channel
statistics, 3,122 CPU/MMIO checkpoint digest and final RAM SHA-256 match
the earlier baseline. Original ADF unchanged. Only two fetched opcodes
were outside the implemented decoder (TRAP #0); other fallbacks are
guarded paths and site misses. The largest guard categories are MOVE.W/L
memory paths, including MMIO, and RTE interrupt transitions. Do not remove
guards just to increase dispatch coverage. Next: explicitly modeled bus
operations, exception paths, reusable basic blocks and controlled timing
benchmarks. No performance improvement or native-only claim.
Menus and the NeoGeo CRT profiles remain unchanged from 0.12.

## Interactive Preview 0.14 Hybrid — guarded custom-chip MOVE transfers

The generic MOVE semantic now accepts an explicit, optional data-bus
permission separate from the ordinary RAM guard. The Lotus adapter
permits aligned word/long transfers wholly within the modeled custom
register window. Both operands are preflighted; two device operands,
a device read with a remaining destination extension fetch, unaligned
accesses, CIA and other mappings remain rejected. Writes are staged and
committed via the original bus callbacks. RMW, stack, control and
instruction fetch permissions are unchanged. The shadow model remains
plain-RAM-only; MMIO is qualified by live comparison, not by reading raw
memory in shadow mode. Shared code: AmigaRecompKit
02eaf98562b5fb1385b106cc1a6f6a2961c2726b.

Independent preflight/staging tests, 589,824 decoder audit cases and
3,824,787 reference comparisons passed. On the existing private trace,
Hybrid dispatched 48,160,597/48,274,780 native (99.76%), including
1,627,456 permitted bus MOVE executions. 114,183 interpreted:
110,908 guards, 3,273 misses and two unsupported TRAP instructions.
Both CPU engines matched all prior reference diagnostics and the new
ordered custom word-bus digest: 2,009,931 events, hash 224a632fbd274726.
Six raster checks, PCM/channel counts, 3,122 CPU/MMIO checkpoint digest
and final RAM SHA-256 are identical. This is coverage of one trace,
not a native-only or complete game claim.

Exploratory paired timing of the instrumented regression binary, with
the user's separate 0.13 GUI running, low process priority and one run
per mode: 18.14 s Musashi, 17.29 s Hybrid (wall clock); user CPU time
10.30/11.34 s. This is not a controlled benchmark or sustained speedup.
The 0.13 application was left running undisturbed for manual testing.
Next: guarded bit operations, RTE interrupt handling and native basic
blocks with controlled benchmarks and broader trajectories.

## Interactive Preview 0.15 Hybrid — read-only bus bits and RTE IRQ transitions

BTST can use an optional pure byte-read bus permission after all address
and fetch guards have succeeded. The Lotus adapter allows the modeled
custom window and CIA-A port A; bit-changing operations still require RAM.
Guarded supervisor RTE can restore a frame that unmasks a pending IRQ
when the adapter explicitly supports the original exception commit.
PC/SP/SR restoration precedes the existing interrupt path and RTE cycle
charge. User/trace returns and unsafe stack/target addresses remain
fallbacks. Shared semantic contracts: AmigaRecompKit
20bf7b03b54f3c45a8994e2d1499a2193223b67c.

3,824,787 synthetic differential comparisons per mode, decoder audit
589,824 candidates, independent BTST/RTE capability tests, and six
explicit interrupt-level transitions (1–6, state, frame, cycles) passed.
On the existing private trace, Hybrid dispatched 48,270,363/48,274,780
native (99.9909%), including 1,627,456 MOVE bus, 37,179 BTST bus and
72,587 RTE IRQ-transition executions. 4,417 interpreted: 1,142 guards,
3,273 misses, two unsupported TRAP instructions.
Both engines match all prior reference diagnostics and the new ordered
custom/CIA byte-bus digest: 4,057,049 events, hash d9bc052a6bda7b86.
Ordered custom word-bus digest: 2,009,931 events, hash 224a632fbd274726.
Six raster checks, complete PCM/channel counts, 3,122 CPU/MMIO checkpoint
digest and final RAM SHA-256 are identical.
This is one bounded trace, not full game or independent native CPU
coverage. RTE still invokes the pinned interrupt machinery.

Exploratory paired timing (one run per mode, low process priority, other
qualification builds active): 16.34 s Musashi, 17.83 s Hybrid wall time,
10.14/11.59 s user CPU. No controlled performance advantage demonstrated.
Next: guard-safe CLR/MOVE byte operations, miss classification, efficient
native blocks, independent exception engine and broader trajectories.

## Interactive Preview 0.16 Hybrid — compact AOT lookup and profile completion

The generated lookup now uses a dense immutable table and a bounded
open-addressed index, deduplicating identical specialized function bodies.
Exact PC, opcode and extension matching is retained. The dispatcher
precomputes decoder metadata for all 65,536 opcodes. Optional write-only
CLR bus permission is separate from RMW; the pinned reference does not
read the CLR operand. The adapter also allows byte MOVE in the modeled
custom window and explicit CIA-A input/DDRA directions. No general MMIO
or exception guard was removed. Bounded miss diagnostics recovered three
actually fetched sites; a validated private profile merge adds those
keys without publishing game-specific data. Shared kit
e79bcdc7630682612d8c1f6955dd5d2d3fd21cb1.

3,824,787 differential comparisons per mode, decoder audit 589,824
candidates, CLR/MOVE/BTST/RTE contract checks passed. Reference trace:
8,725 sites; 48,274,763/48,274,780 native (99.99996%), 17 interpreted,
15 guard fallbacks, two unsupported TRAP instructions, zero lookup misses.
1,125 CLR bus and 1,627,458 MOVE bus executions. Six raster samples,
PCM/channel counts, CPU/MMIO checkpoint digest, RAM SHA-256, ordered
custom word-bus and custom/CIA byte-bus digests match the reference.
This is one bounded trace, not full game coverage or an independent CPU.

Two sequential paired rounds (old Hybrid, new Hybrid, Musashi; reversed
order in round two, no competing qualification builds or GUI detected):
0.15 wall 16.99/17.39 s, median 17.19 s; 0.16 16.51/16.72 s,
median 16.615 s; Musashi 15.53/15.77 s, median 15.65 s.
All six diagnostics matched. The instrumented regression executable
decreased from 2,371,392 to 1,627,888 bytes (31.35%). Wall time decreased
3.35% relative to 0.15 but remains 6.17% above Musashi in this limited
benchmark. Not a game frame-pacing or sustained speedup claim.
Next: reduce per-instruction scheduling/dispatch overhead with guarded
blocks and independent exception handling; expand trajectories.

## Interactive Preview 0.17 Hybrid — direct register paths and ARM64 ASM

AArch64 ADDS/SUBS and CSET implement 32-bit arithmetic/condition flags,
with portable fallback; 2,000,162 deterministic differential cases passed.
After exact AOT key validation, direct register handlers avoid full state
staging for NOP, MOVEQ, TST, MOVE Dn, DBRA, Bcc, ADDQ/SUBQ.L and
ADD/SUB/CMP.L. Instruction boundaries, bus guards and IRQ semantics remain.
Shared kit: 3960c50e9455cd6756a89bb8820da5938388ecd4.

Reference trace 48,274,763/48,274,780 native (99.99996%); 18,219,446 direct
register fast executions, 17 fallbacks, zero lookup misses. All six rasters,
PCM/channel counts, CPU/MMIO checkpoint digest, RAM SHA-256 and ordered
word/byte bus digests match reference. 3,824,787 synthetic differential
comparisons, 589,824 decoder candidates, hardware, host and ASM tests pass.

GUI scripted driving: Hybrid and Musashi each reach frame 3128 with 2008
valid frames, 392 presented frames, 31 scripted inputs, zero render errors,
2,998,058 PCM frames, zero drops. Hybrid 48,369,142/48,369,906 fetched
instructions native. Muted real-time audio smoke reaches frame 1120,
1120 presentations, 1,073,473 PCM frames, 1,069,639 completed, zero
core drops/rejections, intentional pause flush 1,917 frames.

One sequential timed regression round (no competing GUI/builds detected):
0.16 16.49 s, 0.17 15.97 s, Musashi 15.22 s.
All three diagnostics match. Single-round measurement is not a
sustained speedup claim. Full manual gameplay, independent CPU scheduler,
exception engine and guarded native blocks remain future work.

## Interactive Preview 0.18 Hybrid — guarded direct single-step

Expanded register-only fast paths and a guarded direct entry before
the pinned execute(1) loop avoid repeated full interpreter setup.
No emulated instruction boundary is skipped: the machine scheduler
still advances after each instruction. Exact AOT key, plain RAM fetch,
normal CPU mode and interrupt/reset/trace/STOP guards remain mandatory.
Complex instructions, MMIO and exceptional states retain the previous
paths. The --legacy-step regression option disables the early entry.
Shared integration contract: AmigaRecompKit 1e6a41d935f7866e0864fd854932ff6ea2041aeb.

3,824,787 synthetic differential comparisons, including 992,400 direct
steps, 2,000,162 ASM/portable comparisons and 589,824 decoder candidates
passed. Reference trace 48,274,763/48,274,780 native (99.99996%),
30,227,364 direct steps, 17 interpreted and zero misses; six rasters,
PCM, CPU/MMIO checkpoint digest, RAM SHA-256 and ordered byte/word
bus digests match reference. Hardware and host checks pass. Both GUI
scripted driving modes reach frame 3128, valid 2008, presented 392,
errors and PCM drops zero, 31 scripted inputs.

Sequential benchmark on M1 Pro: 0.17 16.51 s; 0.18 legacy step 16.25 s;
0.18 direct 7.53 s; Musashi 15.42 s. Reverse pair Musashi 15.21 s,
0.18 7.40 s. Median 7.465 vs 15.315 s, 2.05x reference throughput.
All six diagnostic traces match. Limited benchmark, not a sustained
game FPS or latency claim. No independent scheduler/exception engine
or native basic blocks; full manual race and additional trajectories
remain to be qualified.

## Interactive Preview 0.19 Hybrid — controller assignment

Configuration > Controls > Define Joystick Buttons opens the shared
controller editor. Select a connected controller on the selected backend,
define all actions or individual physical inputs, wait for neutral before
capturing a single input, test the virtual outputs and Save. Primary and
alternate bindings each support Normal, minimum-duration Hold (20–5000 ms),
Toggle and independently enabled AutoFire (1–25 Hz, nominal PAL frame timing).
Supports the five digital Amiga actions, up to 64 HID buttons and available
GameController extended-gamepad inputs. Existing default maps remain
available; model layouts are saved per game/backend. HID keys use VID/PID;
GameController keys use vendor/model category. Identical models share maps.
Runtime state is not persisted; reset and neutral rearm protect against
stuck outputs on disconnect, focus loss, pause and configuration changes.
Player ports retain connection order and the existing Swap option.
Shared implementation: AmigaRecompKit 72542fa7faf4765fbc19c35fcaf170ff6f2fcbbf.

Model/persistence, capture, two independent bindings, combined Toggle and
AutoFire, Hold, disconnect/reset, no-device and AppKit editor tests pass.
Both original scripted GUI driving regressions reach frame 3128 with 2008
valid frames, zero render errors and PCM drops. These automated regressions
use scripted game inputs, not attached physical devices. Physical GamerPro
and DaemonBite qualification is pending. No firmware changes, independent
per-serial maps, explicit player assignment, analog calibration or NTSC
timing are claimed. CPU and chipset code are unchanged from 0.18.

## Interactive Preview 0.20 Hybrid — LLAPI autofire and Bliss-Box HID

Adds LLAPI Hold and the three-on/three-off frame cadence, behaviorally
adapted from the Contra Enhanced v0.8.0 LLAPI implementation. Toggle,
separate manual fire, neutral rearm and independent player state are
preserved. Timed Hold and adjustable 1–25 Hz remain available.
Automation is disabled by default. Existing v1 profiles migrate to
a separate v2 store on save without overwriting the original settings.

Classic USB HID recognizes Bliss-Box VID/PID ports 1–4 (not a unique
GPA model identity). The paused mapping editor can request an
experimental read-only Feature Report 17 for firmware, raw controller
type and selected status flags. Unsupported or malformed reports fail
closed. No firmware/EEPROM writes, background feature-report polling
or automatic hardware turbo configuration. Adapter turbo only bypasses
host macros; users must separately disable hardware turbo when using
host autofire. Shared implementation: AmigaRecompKit 19d3e5fb561e2cfc73438930d9659ccae1453f46.

Host tests pass, including cadence, manual override, independent ports,
toggle/reset, migration, mapping editor, HID parser, CRT and offline
audio. Scripted GUI tests of the input changes in both engines reach
frame 3128, valid 2008, presented 392, errors/drops zero. Final build
also passes the separate v1/v2 migration tests. Physical GPA and
DaemonBite tests remain pending. CPU/chipset unchanged from 0.18;
no new performance measurement or independent CPU claim.

## Interactive Preview 0.21 Hybrid — macOS presentation

Original multi-resolution AppIcon (vector-generated sports car,
perspective road, Copper-style sunset) and navy/cyan/magenta demoscene
chrome for the game, configuration and controller mapping panels.
Game pixels, Metal CRT renderer, CPU, timing and PCM are unchanged.
About identifies the active engine, version, project and independent
research status. The controller UI uses Hold, Timed Hold, Toggle and
Classic AutoFire; old serialized keys remain compatible. LLAPI inspired
the cadence only, not a transport used by the Mac.

The application checks the fixed public HTTPS source-version feed
updates/stable.json on launch, at most daily after successful checks.
The menu permits opt-out and manual checks. Numeric version comparison,
schema/channel validation, bounded parsing, network timeouts and
fail-closed handling are included. A newer version is indicated in
the menu; manual checks can open the project for release notes.
This is source-version notification, not automatic binary installation.
No private game data, credentials, executable assets or user profile
data are sent by the check. A trusted private binary delivery channel
and signing/rollback policy are required before enabling installation.
Shared theme and update helper: AmigaRecompKit 6d15ba3c273d8262568e82491c6bf971361a60fb.

Host tests pass, including profile compatibility, update parser,
configuration/editor, HID, Metal CRT and offline PCM. Both scripted
GUI driving regressions reach frame 3128, valid 2008, presented 392,
errors and PCM drops zero. Icon bundle is ad-hoc signed and verified.
No new CPU benchmark or physical controller certification.

## Interactive Preview 0.22 Hybrid — game-only fullscreen / private ADF

Native macOS fullscreen uses the complete content area for the Metal
game surface. The header, theme stripe, configuration/engine toolbar,
diagnostics and help are hidden; the renderer preserves the selected CRT
and aspect-ratio policy. Configuration panels close on entry and cannot
open while fullscreen is active. Control-Command-F or the View menu
returns to the normal window and restores its controls.

Default source-only packaging does not include any ADF. For a private
local build, supply an independently obtained, supported reference ADF:

```sh
make preview-hybrid-app NATIVE_PROFILE=/private/path/to/profile.log PRIVATE_ADF=/private/path/to/reference.adf
```

This copies the exact 901120-byte image into Contents/Resources before
ad-hoc signing. A subsequent build without PRIVATE_ADF removes the
resource. The engine's existing reference validation is unchanged.
The private application opens the bundled disk directly in fullscreen
without prompting. --windowed opens the usual configuration-capable
window; --fullscreen is also supported for explicit external ADFs.
An explicit ADF path overrides the bundled image. No ADF or private
application binary belongs in the source repository or public releases.

Host update/configuration/controller/HID/Metal/audio checks passed.
Both resource-free and private-resource package signatures passed;
the private resource matched the supplied image byte-for-byte.
A bundled-ADF fullscreen GUI smoke test passed with no external ADF
argument: only the Metal surface occupied the content area, frame 1120,
710 valid frames, 143 presented, zero render errors, game prompt 977;
leaving fullscreen restored the normal controls. CPU, chipset and
controller implementation remain unchanged from 0.21.

## Interactive Preview 0.23 Hybrid — signed updates and optional display smoothing

- Display > Soft Picture switches Metal sampling from nearest to linear.
  Display > Smooth Motion (experimental) blends consecutive PAL frames
  using a display-paced, 20 ms transition and suppresses blending on
  large color changes. Discontinuities and pause reset temporal history.
  This is temporal blending, not scene-aware geometry/motion-vector
  interpolation. It may add up to one PAL frame of presentation delay.
  Both options are off by default; original CPU, PAL cadence, input and
  PCM generation are unchanged. Existing settings migrate without loss.
- Stable application identity: com.retroshoppt.ultimatelotus2.hybrid.
  Install under a fixed application name rather than a version-numbered
  path so Sparkle can replace the same bundle. Previous releases remain
  separate rollback copies.
- Sparkle 2.10.1 is pinned; install its official binary distribution in
  SPARKLE_DIR (see its documentation). Build and link it with the private
  native profile. The package script copies its framework and validates
  the resulting application signature.
- The private update archive contains no ADF or ROM. The supported,
  user-supplied reference disk is validated by SHA-256 and kept in the
  user's Application Support/Ultimate Lotus 2 Recomp/reference.adf.
  A valid bundled disk may bootstrap this location without replacing an
  existing unrelated file. Direct fullscreen startup remains supported.
- The installed application discovers appcast.xml in its private,
  locally synced Google Drive compilation folder (Updates). Sparkle
  requires HTTP(S) archive URLs; a native HTTP listener serves only a
  random loopback route and allowlisted signed feed/archive filenames.
  No public share or unauthenticated external service is created.
  Signed relative enclosure URLs work on the loopback route. Both the
  feed and update archives require the pinned Ed25519 key, with archive
  verification before extraction; the private key stays in Keychain.
  No proprietary assets or game-derived AOT binaries are public.
- Check for Updates, Automatically Check for Updates, Install Updates
  on Quit, and Include Experimental Updates are in the application menu.
  Scheduled update reminders are deferred in fullscreen; verified
  automatic downloads are scheduled for normal quit. A manual update
  requires leaving fullscreen. Stable is the default channel;
  experimental is opt-in. If the private feed is absent, source-version
  notification remains available without binary installation.
- Local personal-use release only: ad-hoc signing, not Developer ID
  notarization or public distribution. Retain previous signed packages
  and app copies for manual rollback. Binary deltas, automatic rollback,
  public HTTPS delivery, and cross-machine setup are not yet qualified.

Build and publish locally (the private folder must already be authorized):

```sh
make preview-hybrid-check preview-hybrid-app \
  NATIVE_PROFILE=/private/path/to/profile.log SPARKLE_DIR=/path/to/Sparkle-2.10.1
preview/publish-private-update.sh \
  "build/Ultimate Lotus 2 — Interactive Preview 0.23 Hybrid.app" \
  "/private/synced/Updates" /path/to/Sparkle-2.10.1 stable "Release notes"
```

The publishing script verifies the bundle, rejects disk/ROM resources,
signs and verifies the archive and appcast, and publishes the archive
before atomically replacing the feed. Build numbers increase within
each channel. Never export the private signing key or commit generated
game-derived binaries. Use the organization's Keychain signing account.

Qualification: all host update/configuration/controller/HID/Metal/audio
checks passed; optional linear edge sampling and temporal transition
reset passed. A private isolated Sparkle test found build 23 from build
22, downloaded the signed update and installed it on quit; the replaced
test bundle passed strict deep signature verification. The final package
with both display options enabled reached the game prompt (977) and
frame 1120, 710 valid frames, 143 presented, zero render errors,
fullscreen only contained the Metal surface, and exiting restored
normal controls. The final signed private feed reported up to date at
build 23. Long manual racing, image-quality assessment, background
reminder behavior in a real race and physical controllers remain
pending.

## Interactive Preview 0.24 Hybrid — display pacing and NTSC Force

Display configuration now separates the emulated video standard from
the Metal presentation rate. Select PAL (original) or NTSC Force
(experimental, next launch), Auto / 50 / 60 / 90 / 120 FPS, optional FPS
counter, Soft Picture, Smooth Motion and existing CRT/aspect settings.
Auto requests the screen's maximum refresh rate. MetalKit may choose a
nearby supported refresh divisor (50 requested produced about 40 on the
120 Hz test display); the counter measures completed GPU renders and
emulated fields per second, not unique animation frames or scanout.
The counter is off by default, including fullscreen. Existing preferences
decode without loss. NTSC is not enabled by default.

The experimental non-interlaced timing model uses 262 NTSC lines,
alternating 227/228 color clocks, 7,159,090 modeled CPU Hz, and a
119,210-cycle field (~60.054 Hz). Original PAL remains 312 x 227 color
clocks, 7,093,790 CPU Hz and 141,648 cycles (~50.080 Hz). Beam reads,
Copper comparisons/restart, vertical blank IRQ, raster sampling and
Paula's output clock use the selected standard. This is a timing subset,
not cycle-exact Amiga hardware, interlace, genlock or complete DMA/IRQ
emulation. Game speed/clock/physics and music can differ in NTSC;
subjective comparisons and full manual race qualification are pending.
Controller timed hold and Hz-based autofire use the selected nominal
50/60 field rate. Classic three-on/three-off remains frame-based.
Smooth Motion uses the selected field interval.

Metal submission no longer synchronously blocks the UI for each displayed
frame. Published source textures are immutable while retained by command
buffers, with at most two presentations in flight. Offline readback
tests remain synchronous. Audio refills when the worker finishes a
field and queue budget permits. NTSC uses 2,880-sample startup prefill
and a 3,840-sample target (60/80 ms) to improve scheduling headroom.
PAL queue defaults remain unchanged. FPS controls never alter emulated
clock or PCM sample rate.

Command-line test overrides: --pal, --ntsc-force, --fps=0/50/60/90/120,
--show-fps, --soft-picture, --smooth-motion, --fullscreen, --windowed.
Normal launches use the saved preferences. To recover from unsuitable
experimental timing, launch with --pal and select PAL in configuration.

Qualification on Apple M1 Pro:
- All hardware, configuration/migration, controller, audio, update and
  Metal/CRT readback unit tests pass, including NTSC beam sweeps, VBlank
  and exactly 48,000 PCM samples per modeled clock second.
- PAL reference/Hybrid regression: 3,122 frames, six exact raster images,
  identical CPU state/RAM/MMIO and PCM hashes. Matches the prior stable
  PAL baseline; 2,992,307 PCM frames, zero dropped.
- NTSC: 3,600 frames in both engines, 2,266 valid fields, menu/game
  prompt reached (1,113), all scripted input bits (31). Identical
  execution summaries, sampled-image and PCM hashes; 2,877,389 PCM
  frames, 2,228,220 nonzero, zero drops. Hybrid 46,248,738 of
  46,249,614 fetched instructions executed natively.
- Accelerated GUI fullscreen and NTSC driving smoke tests pass. With
  asynchronous Metal and realtime audio, PAL Auto requested 120 FPS,
  measured 115.88 render FPS and 49.64 fields/s; NTSC requested 60 FPS,
  measured 55.93 render FPS and 59.50 fields/s after NTSC queue tuning.
  Each result is the mean of recent one-second samples after pause/resume,
  not a guaranteed display refresh or long-run benchmark. Zero GPU errors,
  PCM ring drops or rejected host buffers; real audio engine exercised
  with output muted. Earlier synchronous PAL and lower-buffer NTSC tests
  fell short of realtime; fixes above address the observed bottlenecks.
- No new claim of NTSC gameplay-speed equivalence or cycle-exact hardware.

Run the reusable clock tests with make preview-timing-check and the
private reference ADF probes with build/preview_timing_hybrid and
build/preview_timing_test (arguments: reference.adf ntsc 3600).
For realtime GUI tests use --realtime-display-test with the desired
timing/FPS/filter arguments. These scripted tests do not persist settings.
The existing Sparkle signed private update channel, ADF storage and
rollback packages are preserved.

## Interactive Preview 0.25 Hybrid — NTSC Enhanced

Enhanced retains PAL CPU, Copper, VBlank, Paula, game and controller
timing, while Auto requests 60 Hz host presentation. Explicit FPS
choices override this target. It is not a rewritten 60 Hz simulation
or a cycle-exact NTSC chipset. NTSC Force remains available.

Enhanced's optional Smooth Motion uses a bounded six-field history
and independent presentation clock with nominal one-field delay.
Metal estimates bidirectional displacement on 40 x 25 tiles within
an eight-source-pixel radius. Confidence, vector consistency and
color agreement gate the warp; uncertain motion selects the nearer
original field. Gaps, pause, invalid fields and large stalls reset
or rebase history. Soft Picture and CRT remain independent.

Smooth Motion defaults on for Enhanced only if never explicitly set.
PAL remains the default. The stored legacy PAL value plus optional
Enhanced flag preserves rollback readability. Restart to apply video
mode; CLI override --ntsc-enhanced or --no-smooth-motion.

Qualification: all host tests passed, including fixed-clock resampling,
48,384/48,384 correct synthetic midpoint pixels, exact endpoints,
scene-cut fallback and pair reuse. PAL and Enhanced scripted runs
matched all measured core/audio counters (3,128 fields, 2,008 valid,
prompt 977, all input bits 31, 2,998,058 PCM frames, zero errors/drops).
Realtime Enhanced driving test: 3,122 fields, 2,002 valid, 3,687
presentations, 1,958 motion-vector pairs, 2,992,307 PCM frames,
zero PCM drops/rejections or GPU errors. Recent five one-second
samples: 58.99 render FPS and 49.89 emulated fields/s (60 requested).
The audio output was muted in this automated test. Run with
--realtime-race-test --ntsc-enhanced --show-fps --fullscreen.
Manual image quality and complete race qualification remain pending;
no independent 60 Hz game physics claim.

## Interactive Preview 0.26 Hybrid — CRT Shadow Mask Collection

A dedicated CRT Masks page provides a selectable gallery of enlarged
procedural phosphor swatches and immediate live game preview. Ten
choices: Original, Off, RGB Grille, BGR Grille, PVM Fine, Slot Mask,
Dot Mask, Delta Triad, Arcade Coarse and Mono Matrix. The eight custom
masks are original procedural approximations, not measured CRT
calibrations or copied shader assets. All periodic RGB tiles have
balanced channel averages.

Mask strength, Auto / 1 / 2 / 3 physical-pixel pitch and capped
brightness compensation are independent of CRT beam, scanlines,
Soft Picture and Smooth Motion. Original preserves legacy NeoGeo
and classic CRT behavior exactly; Off removes the grille only.
Custom masks replace rather than stack with the existing color
grille. Tiny drawable sizes fade custom mask strength to avoid
aliasing. Settings are persisted with rollback-compatible optional
fields. Defaults retain Original, 55% custom intensity, Auto pitch
and brightness compensation. Gallery swatches are magnified
illustrations; actual render pitch is based on drawable pixels.
CLI: --mask=original/off/rgb/bgr/fine/slot/dot/delta/arcade/mono,
--mask-strength=0..1, --mask-pitch=0..3, --mask-no-compensation.

Qualification: all host tests passed, including gallery controls,
ten balanced tiles, eight custom masks at three pitches and
6,144,000 GPU pixels against the CPU reference. Existing NeoGeo
and monitor tests, motion interpolation, letterbox, zero strength
and no double grille passed. The Enhanced realtime fullscreen test
with Delta Triad (55%, 2-pixel pitch) reached 1,120 fields and the
game prompt, measuring 59.70 render FPS and 50.35 emulated fields/s,
1,495 completed presentations and 679 motion pairs. No Metal
errors, PCM drops or rejected buffers. Audio output was muted in
the automated test. Actual perceived CRT appearance, brightness
and motion quality remain subject to user evaluation.

## User manual

[Official user manual (English)](docs/manual/Manual-EN.md). **Help > User Manual…** opens the built-in offline reader with language selection, chapter navigation, search and zoom. English is the only manual committed to GitHub. Private multilingual builds accept complete translations through `LOTUS_MANUAL_TRANSLATIONS_DIR`; translated source and rendered manuals are not committed. See [manual build policy](docs/manual/README.md). Update the manual and all private translations together with user-facing features.

## Controller feedback Dev 10 (experimental IE12 consumer)

See [Controller feedback Dev 10](docs/CONTROLLER-FEEDBACK-DEV10.md). Native Controls capability preview only; original digital gameplay and physical feedback remain unchanged.

## Progressive 0.30 CPU qualification

The 68000 adapter now selects a pinned timing profile before opening
the machine. The CPU Engine menu keeps Classic RC1 and Musashi available.
See the [continuity log](docs/CONTINUITY.md) for the qualification scope.

The progressive build selects **NEO68K 68000 Timing T3** on its first
normal launch, including an upgrade from 0.29. See the [build and test
record](qualification/neo68k-t3/README.md) for reproduction steps and
limits on hardware accuracy.

## Monica HD D19 CPU research

[NEON/Accelerate conversion qualification](docs/DISPLAY-ENGINE-D19.md) adds an isolated C CPU helper and portable tests, without changing the Lotus renderer or installed app.

## Monica HD D20 CPU research

See [D20 CPU conversion](docs/DISPLAY-ENGINE-D20.md). The optional NEON/vImage dispatcher and portable rectangular tests do not alter the Lotus renderer or installed app.

## Monica HD D21 CPU safety

See [D21](docs/DISPLAY-ENGINE-D21.md). A checked surface conversion interface rejects invalid buffers and aliasing without changing the game rendering path.

## Monica HD D22 CPU safety qualification

See [D22](docs/DISPLAY-ENGINE-D22.md). The optional sanitizer and deterministic fuzz corpus exercise the shared checked converter without changing the app.

## Monica HD D23 CPU buffer safety

See [D23](docs/DISPLAY-ENGINE-D23.md) for protected-page tests of the checked RGBA/BGRA converter, without changing the installed Lotus app or its renderer.

## Monica HD D24 CPU conversion

See [D24](docs/DISPLAY-ENGINE-D24.md) for the full-stride alias guard in the experimental CPU converter.

## Monica HD D25

See [D25](docs/DISPLAY-ENGINE-D25.md) for asymmetric guarded surface qualification. The live renderer is unchanged.

D26 experimental AUTO backend threshold qualification (synthetic, no production converter changes): see [`docs/DISPLAY-ENGINE-D26.md`](docs/DISPLAY-ENGINE-D26.md).

D27 experimental checked conversion and offscreen Metal blit/readback: [D27](docs/DISPLAY-ENGINE-D27.md).

D28 experimental offscreen compute shader and diagnostic stage timing: [D28](docs/DISPLAY-ENGINE-D28.md).

## Monica HD D29 — real-time audio startup diagnostic

[Isolated, muted AVAudioEngine lifecycle qualification](docs/MONICA-HD-D29-AUDIO-STARTUP.md) adds an explicit `make audio-realtime-startup-check` target. It does **not** modify audio production code or the installed app.

## Monica HD D30 — guarded startup and isolated audio qualification

[Experimental launch-option safety and independent AVAudioEngine subprocess tests](docs/MONICA-HD-D30-AUDIO-ISOLATION.md). `make preview-check` checks malformed `--*-test` flags before normal startup; `make audio-realtime-startup-check` runs eight PAL/NTSC graph cycles plus eight isolated-process starts. No guest media or production audio lifecycle change.

## Monica HD D31 — audio pause/rebuild boundary qualification

[Experimental real AVAudioEngine pause/rebuild tests](docs/MONICA-HD-D31-AUDIO-BOUNDARIES.md) cover muted PAL/NTSC shutdown with outstanding PCM and clean new-generation prefill, without a proprietary game or route change.

## Monica HD D32 — audio route diagnostics

[Experimental bounded anonymous AVAudioEngine configuration event journal](docs/MONICA-HD-D32-ROUTE-DIAGNOSTICS.md): no persisted logs, device names, audio samples or route changes. Passes D29–D32 opt-in audio checks and the native host regression suite; original intermittent AVFAudio exception remains unresolved.
