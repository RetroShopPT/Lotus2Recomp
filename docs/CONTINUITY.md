# Lotus 2 Studio 0.4 · Independent Sparkle beta preparation · 2026-12-31

The standalone menu previews ProMotion, Pixel and CRT with the red Esprit Turbo SE. [StudioSparkle](../StudioSparkle/README.md) adds an optional launcher build with a separate feed, signing account and beta preference. The standard Studio build, the Progressive folder updater, Faithful and NC-29 remain unchanged. The first enabled launcher requires manual installation.

Offline validation on Linux passed the Studio manifest, the portable Metal policy test, all 13 NC-29 analysis and visibility tests and 11 Studio update tests. Run `node Studio/check.js`, `python3 -B -m unittest discover -s qualification/nc29` and `python3 -B -m unittest discover -s StudioSparkle`. The latter tests use synthetic signed packages and simulated macOS tools. Visibility fixtures do not measure real foreground performance.

Next, build on Apple Silicon with the official SDK, verify signing and test an isolated update with beta disabled and enabled. No launcher archive or feed was published.

# Lotus 2 Studio 0.3 · 2026-12-29

Replaced the standalone launcher illustration with a 320 × 114 pixel scene, a bitmap title and original animated road, traffic and sports car sprites. The new Dock icon samples that artwork. The version and identifier of the game itself are unchanged. The Studio identifier, preferences and game arguments are preserved.

Rebuild and reproduce the scene, handoff and offscreen checks using the commands in [Studio](../Studio/README.md). On Apple Silicon, 480 pairs of scene frames matched, with 480 changes including the initial frame. Nine button hit tests, navigation, pause, transitions and five nonactivating argument transfers passed. Linux x86-64 checked the portable profile contract. No game engine files changed. These checks cover the launcher and do not establish gameplay performance or real foreground behaviour. Recheck the layout on a second physical display when one is available.

# Compact window, separate Studio 0.2 and NEON scanlines · 2026-12-29

The game window now uses one short title. Open **View → Technical Details** or **ⓘ** for build, CPU and filter information. A new local preference defaults to off, independently of the older Diagnostics verbosity setting. It does not silence errors or checkpoint recovery messages. The optional [Studio launcher](../Studio/README.md) has its own profile, motion and game location. Building it alone leaves the running game unchanged.

The independent AppKit test ran with an invisible window at 840 × 440. The toolbar measured 36 points collapsed and 76 expanded. Menu and button state, preference round trip, hidden parent, capture and alerts passed. Run from the checkout root with Xcode tools.

```sh
swiftc -swift-version 5 preview/DemosceneTheme.swift preview/LotusWindowDetails.swift display-tests/LotusWindowDetailsTest.swift -o /tmp/lotus-window-check
/tmp/lotus-window-check
make lotus-scanline-check
build/lotus-scanline-test --bench
```

The standard InteractivePreview target linked with the local Musashi objects, Interface Design Studio source and Sparkle dependency. Its configuration, quick settings and Metal self-tests passed. The Studio receiver passed five launches without activating a game. This did not test a live full-screen transition, real focus, a controller or a complete race.

The new RGB24 path converts 16 pixels per NEON batch and retains the scalar implementation. On an M1 Pro, seven paired trials of 20,000 lines yielded the following median ns per line.

| Bitplanes | Scalar | NEON |
| ---: | ---: | ---: |
| 1 | 459.30 | 36.05 |
| 2 | 512.05 | 51.75 |
| 3 | 585.60 | 63.70 |
| 4 | 600.85 | 78.20 |
| 5 | 653.40 | 98.30 |

10,240 random lines plus bounds and fallback checks passed, including ASan and UBSan. Linux x86-64 passed the portable checks. The AS04 differential run matched pixels and state across four policies and 245,760 observations, of which 159,744 rendered. The normal and AS04/NC13 objects compiled. These figures measure the conversion kernel only. Recheck a full stage, the NC-29 runtime and native fullscreen with an available foreground session before promotion. No ARK snapshot or update channel changed.

# Ultimate Collection Studio 0.1 · 2026-12-29

The optional Apple Silicon launcher is separate from the installed game. The Lotus tab forwards the ProMotion, integer pixel or CRT profile. Open the original without overrides for its own settings. The four ports share one source tree and use separate app identifiers. No changes were made to timing, emulation, saved races, updates or releases.

The arm64 build and strict local signature checks passed for four apps. Each passed 52 hit tests, navigation, two animation frames per game, target detection and the 21 Off Road combinations. The independent LaunchServices receiver confirmed all 32 argument sequences, including Unicode and a no-argument launch. The portable manifest passed on macOS, two Linux and two Windows hosts. Metadata round trips also passed on a Pi 4. Reproduction commands and the local distribution limitations are in [Studio](../Studio/README.md).

Next, compare an actual Lotus stage from each profile with a direct launch using the same installed build and screen. Physical controller testing and comparative in-game frame timings are pending. Keep the stable release and private update folders unchanged.

---

# Private update folder checks · 2026-12-29

Manual folder selection now checks the private RSS catalogue and each primary enclosure off the main thread. A package must have a relative allowlisted name, a correctly formatted signature, and a matching regular file and length. Unavailable or incomplete selections leave the old choice intact. A replacement chosen while connected is saved for the next launch so Sparkle can finish its current session. Startup discovery and the Faithful and NC-29 update policy are unchanged.

On Apple M1 Pro with Sparkle 2.10.1, `make private-updates-check` passed including missing, partial and linked files, wrong URLs, bad signature shape, opt-in and asynchronous selection failure. The read-only CLI passed on three locally staged update folders for versions 0.37 through 0.39. The Sparkle preview passed Swift type checking with existing audio deprecation warnings. Neither the preflight nor these tests authenticate signatures. Next, exercise the change of folder between launches with a signed private beta on an isolated profile. No feed or release was changed.

---

# Private Sparkle channel selection · 2026-12-29

Update-enabled previews offer an explicit beta opt-in once the private folder connects. A fresh preference avoids silently enrolling users who had a dormant experimental flag set. An invalid selection no longer overwrites the last folder. A failed initial listener can be retried. Feed eligibility checks file metadata only. Sparkle still handles signature verification.

On Apple M1 Pro, `make private-updates-check` passed against Sparkle 2.10.1 including the delegate selector, preference round trip, legacy setting isolation, path allowlist and file fixtures. The preview with Sparkle passed Swift type checking with existing audio deprecation warnings. `make display-nc29-check` passed including 576 layer cases and 1,200 timing intervals. A signed beta installation remains untested. No feed, release, or Faithful/NC-29 update policy changed.

---

# NC-29 host tick experiment · 2026-12-29

The [opt-in dispatch wakeup](../qualification/nc29/README.md#optional-main-thread-tick-experiment) keeps the main queue nonblocking. An older timer callback cannot restart the preview after cancellation. On Apple M1 Pro the display suite passed, including timer transitions, 576 layer cases, 12 invalid rates, 1,200 timing intervals, 13 NC checks and three evidence checks. Swift type checking passed for the NC-29 Faithful preview with existing audio warnings. A linked stage comparison with this switch is still pending. Keep the default timer and existing releases.

---

# Experimental CPU pin refresh · 2026-12-29

Branch `experimental/lotus-faithful-779c208` updates only the opt-in Faithful dependency to `779c208de8d43636b63fea4cd2e90d9bac1a8d1d`, leaving the existing ARK, NC13, C14 and Musashi pins and stable update path unchanged. Linux-02 source-only PAL/NTSC bridge and 2,048 input pairs passed; the eight-source prefixed ELF archive co-linked without namespace leakage. See [qualification record](../qualification/faithful/README.md#29-december-2026--experimental-cpu-pin-refresh). Native Apple Silicon build, real-time consumer checks and physical MC68000 qualification remain open. No app installation or distribution.

---

# Lotus 2 experimental continuation · first PAL finish · 2026-12-28

The [stage test](../qualification/faithful/README.md#first-stage-pal-regression) on experimental/lotus-faithful-693b70d drives using joystick signals and the previous guest image. The Faithful candidate and C14 matched field-for-field at all 255 sampled points, including a confirmed finish banner at 14,783. The older timeout test remains a separate required scenario. Musashi consumed the identical input bytes without seeing the completion banner. Do not equate different engine timing with a broken CPU or declare a release.

The new IRQ3 handler test exercises all 1,024 pairs of joystick states and the odd CIA-A byte on every GRID worker. It does not certify physical controllers. Keep recordings, screenshots and disk data outside Git. The first signed-app stage run reached the finish but failed sustained PAL cadence at 46.06 guest Hz while driving. A second run stopped early. Require the stage auditor even after exit zero. Next isolate host scheduling and rendering stalls, then qualify a two-player session, an NTSC stage finish and hardware timing. No default, updater or release changes.

---

# Lotus 2 experimental continuation · 2026-12-28

The [Faithful experiment](../qualification/faithful/README.md) starts at D32 eac2423d on branch experimental/lotus-faithful-693b70d. It adds a separately linked 68000 candidate from AmigaRecompKit 693b70d alongside C14 and Musashi. The experimental app uses an isolated configuration suite. Keep the existing CPU default and release channel unchanged.

Reproduce the six single-player runs and the long real-time checks with the pinned inputs in the linked notes. Faithful and C14 matched all 280 comparisons through timer expiry. The last five display samples alone can hide a slow race. Keep the whole-trace and driving checks. Next validate a stage through the finish line, controller play, cross-version checkpoint compatibility and physical timing before considering promotion.

---

# Ultimate Lotus 2 — continuation 2026-12-12

Existing loader research recovered from the October 2026 local project.
Original files and local emulator-based app preserved.
Historical research notes, preserved at each milestone. The December 12 publication includes source and documentation, not private game material.

Reference ADF SHA-256 82dc1faf56823653cd3b0b299e179932c1fae117b03cae220e121d96ae8b3a06 verified before/after; exact copy restored to readable state via targeted brctl download. Do not use the installed application's differently hashed ADF as this baseline.
Musashi freshly retrieved and compiled at 313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd; old objects were dataless. Keep upstream license.
beam_clock.h implements deliberately approximate non-interlaced PAL OCS timing (227 color clocks/line, 312 lines/frame, 2 CPU cycles/color clock). Not a cycle-accurate chipset.
beam_clock_test.c PASS: line/frame wrapping, V8, entire model frame. probe_beam_test.c PASS: synthetic 68000 wait loop exits after 37 instructions; MMIO byte-count tests pass.
probe_beam.c introduces experimental --trace-beam, VPOSR/VHPOSR reads, read/write-byte counts for custom registers, and explicit stopping reasons.
Baseline --trace-loads: 10,000,000 steps, 117 disk requests, PC 0x1698, expected exit 3.
First experimental run: 6,518,684 steps, 118 disk requests, PC 0x20f314 (DBRA D1 self-loop), exit 3. Old repeated-PC heuristic falsely stops a valid delay.
Second experimental run: repeated-PC guard disabled ONLY in beam mode; bounded 20M steps, 118 requests, stop_reason=step_budget, PC 0x20df18 (tst.w ($2fd8,A3)), 208,722,276 modeled CPU cycles. ADF hash unchanged; exit 3 is incomplete trace, not gameplay success.
Private logs and dumps under private/; do not distribute. No game code translated, no graphics/audio/input implementation or gameplay validation, no app installation.
Next: trace recent PCs and reads/writes around 0x20df18, identify actual condition/interrupt source; implement only verified interrupt/CIA/custom-chip semantics; compare to the Amiga baseline before starting native translation. Copper, bitplanes, blitter, Paula and input remain unimplemented. Preserve the prior emulated app as rollback.

## 2026-12-12 — Copper and fire-input investigation
- Recovered game wait at 0x20DF18: flag A3+0x2FD8 is set by the genuine level-3 handler 0x20F762. Real COP1 list at 0x7FEDA includes WAIT line 248 and MOVE INTREQ,0x8010. INTENA/INTREQ set/clear and priority behavior implemented in copper_model.h, plus an approximate MOVE/WAIT/SKIP interpreter, COPJMP and frame restart, and DMA gating. Source references: https://amigadev.elowar.com/read/ADCD_2.1/Hardware_Manual_guide/node004B.html and node0050.html; interrupt map https://arisamiga.github.io/amiga-bootcamp/06_exec_os/interrupts/ . No actual blitter, accurate bus arbitration, bitplane fetch, audio or CIA timers yet. Blitter is assumed idle; 512 KiB chip RAM only; byte custom writes not fully modeled. One blocked Copper operation occurred in traces.
- copper_model_test PASS after correcting test's backwards frame time; covers SETCLR, IRQ mask/priority, WAIT, SKIP, DMA, frame restart, BFD. probe_copper compiled ARM64. Original initial SR=0x2700 masks all IRQs: 30M steps, 118 disk requests, 1,843 Copper requests, no IRQ handler entry, PC 0x20DF18. Separate --trace-copper-sr0 mode starts SR=0x2000 (research hypothesis; not verified against actual Kickstart boot). No manual flag patch. 30M steps, 118 reads, 136,322 Copper MOVE, 1,868 level-3 handler observations at vector+4 with SR mask 3, 1 exit from original wait; PC 0x20DF58, waiting for user fire. CPU SR transitions show actual handler and RTE. Raw ADF unchanged.
- cia_input.h implements active-low fire bits 6/7 of CIA-A PRA, respecting DDRA; unit test PASS. probe_input.c implements idle and scripted Fire modes, separate from previous baseline. JOY direction remains zero/neutral; no full CIA timers/keyboard yet. Script schedules port 2 fire for 3 model frames, starting two frames after observing second wait, no memory/flag patch.
- Matched ADF hash verified 82dc1faf56823653cd3b0b299e179932c1fae117b03cae220e121d96ae8b3a06 before/after. Both input runs used 30M instruction budget; both exit 3 = bounded research trace, not success. Idle: PC 0x20DF58, 118 reads, second_wait_exits=0. Fire: schedule frame 660, second_wait_exits=1, 122 reads, PC 0x210D20, 1,699 observed level-3 IRQs, 124,561 Copper MOVE. The original handler reacts to fire and progresses without patching game state. Logs private/input-idle.log and private/input-fire.log; private dumps never publish. Next inspect new PC region and subsequent hardware dependency, build proper palette and bitplane renderer with reference capture, then blitter/CIA/Paula; verify CPU initial status against emulator baseline. No native game code or app generated, no gameplay or audio/video validation. Existing installed app preserved. No GitHub push yet.

## 2026-12-12 — first recognizable OCS images, NEON and Metal
- ocs_snapshot.h: restricted static lo-res planar snapshot decoder, 1–5 planes, RGB12 palette to RGB888, signed modulos, geometry and bounds validation, rejects hires/HAM/EHB/dual-playfield/interlace/scroll and unsupported geometry. No live DMA, sprite rendering, mid-frame palette or raster changes. ocs_snapshot_test.c PASS: known plane ordering, RGB12, mode and bounds checks, scalar/NEON parity for 500,000 8-pixel groups (4M indices) and a 64,000-pixel full frame. NEON optimized code validated for correctness, not a measured FPS speedup.
- snapshot_from_dump.c: restricted offline replay of initial COP1 moves from private 16 MiB probe dumps; rejects unsupported waits, jumps, late display-register changes. Verified identical scalar, NEON and independent Python decode for 2 real snapshots, 320x200, 5 planes. Idle 3 distinct RGB values, 5,996 nonblack pixels. Fire 30 distinct RGB values, 51,293 nonblack pixels; visually verified recognizable original Lotus Elan SE technical information screen. Private files snapshot-{idle,fire}.ppm/png; fire PPM SHA256 ba74861d23f2200242c7233053b05c4a557972eadd5bfc13f6dd260e786ab737. Private captures game-derived, no public distribution.
- ocs_bitplanes.metal + ocs_metal_probe.swift: independent Metal compute implementation on Apple M1 Pro, arm64 Swift probe. Real GPU execution PASS against CPU/NEON RGB for both 64k-pixel frames (128k RGBA comparisons, including alpha). Not a Metal presentation window, no real-time renderer yet. Metal input .bin/.rgb remain private.
- probe_frames.c: separate --trace-frames mode with existing CIA Fire script (no new scripted controls), 60M instruction budget; samples current Copper regs and chip RAM every 120 modeled frames near line 246, with 32 capture limit. ADF hash verified identical before/after. 60,000,000 steps, 123 disk requests, 263,514 Copper MOVE, 2,080 observed IRQ3 handler entries, 608,939,404 modeled cycles, PC 0x063176, stop_reason=step_budget, exit 3. 32 valid static captures, 1 skipped before display ready. Visually inspected private/frame-contact.png: original Lotus logo/title, credits, front car view, Elan SE info; captures from frame 2520 through 3960 are black. Some duplicate frames expected. No validated gameplay. At stop PC 0x63176 DBRA in audio-related routine (surrounding code writes Paula DMA regs); not established as permanent hang. MMIO includes 57 writes to BLTSIZE (0x058) and substantial Paula register activity. Blitter still assumed idle with no actual operations, audio absent; Copper limitation and initial SR hypothesis remain.
- Next: implement and validate OCS blitter subset from observed register traces and investigate dark transition, then Paula audio with reference emulation. Compare rendered screens with known-correct baseline, keep data private. User-installed app unchanged. No translated original game code, no GitHub push, no native playable release.

## 2026-12-12 — OCS Blitter, area-mode subset
- Instrumented prior probe, reproduced 60M steps, 123 disk reads and PC 0x063176; logged 57 CPU BLTSIZE writes: 56 A->D shifted copies (F0, all 16 shift values represented) and one D-only zero clear (00). No previous graphics operations executed in that baseline.
- Implemented blitter_subset.h / blitter_subset_test.c / probe_blitter.c; separate --trace-blitter mode, ARM64. Supports ascending A->D with 0..15 shifts and carry across rows, A masks, signed even modulo, pointers, D-only zero/ones fills, all-channel CA masked copy (A selects B, otherwise C) with A/B shifts and C/D alias. Chip memory bounds and DMA enable checked; rejects unsupported modes before modifying memory. Synchronous approximation, immediate completion IRQ and zero flag, not cycle accurate; no busy/bus arbitration, line/descending/area-fill or general minterms yet. CPU writes only, not Copper-started blits. Source: Amiga HRM https://amigadev.elowar.com/read/ADCD_2.1/Hardware_Manual_guide/node011F.html and https://amigadev.elowar.com/read/ADCD_2.1/Hardware_Manual_guide/node012D.html .
- Unit tests PASS (known and independently calculated shifts, cross-row carry, first/last mask, signed modulo, clear/fill, CA mask, DMA and bounds).
- Real ADF CPY hash 82dc1faf56823653cd3b0b299e179932c1fae117b03cae220e121d96ae8b3a06 verified before/after each run. V1 completed 60 operations, stopped unsupported 01FF; V2 completed 66, stopped unsupported 3FCA/3000; V3 completed 98 (60 copies, 4 clears, 2 fills, 32 CA masked), 16,800 words = 33,600 bytes written, 36,870,300 steps, 123 disk requests, stop_reason=unsupported_blit at PC 0x2175F4, BLTCON0=09FC, BLTCON1=0000, BLTSIZE=0241. All stops exit 3, not game success. Real execution with actual blits diverges from original no-blit baseline; count is not FPS or proof of accuracy. 19 static captures before transition. No post-transition image obtained yet.
- Next: inspect 09FC (A or B, B DMA disabled; verify B data latch semantics), extend minterm support with disabled-channel behavior, validate against emulator and address synchronous completion approximation; then continue transition and Paula. Private logs/dumps/captures in private/blitter-*. No public data/push, previous app intact.

## 2026-12-12 — generalized Blitter, original menu and race start
- blitter_area.h generalizes ascending area-mode Boolean logic to all 256 minterms, all channel-enable masks, A masks/shift, B held-data shift, C latch, signed even modulo, pointers, and approximate one-word deferred D store. Retains the old subset for regression. Unit tests PASS for all truth tables, FC, disabled A/B/C/D, B shift latch, overlapping copy, rejection and bounds. Still synchronous: no exact bus timing/busy, descending, line or area-fill; held-data and write pipeline semantics not independently checked against reference emulator.
- probe_blitter_area.c: --trace-blitter 60M steps, 125 disk requests, 72,751 completed operations, 7,932,026 words, eight observed minterms (00/0A/30/CA/F0/FA/FC/FF), zero unsupported. Prior 19/19 captures byte-identical. Captures private/area-contact.png visibly show attract/demo race (moving road, opponents, speed and timer), high scores and title. Prior black transition now crossed. Final PC 0x20DFCC.
- --trace-menu 85M steps; scripted second Fire (frame 740, 3 model frames) at original input wait, menu_entry_hits=1, 119 disk requests, PC 0x20E302. Snapshot private/menu-contact.png shows actual player/gear/accelerator/control/password/GAME menu. No direct writes to game variables.
- --trace-game 100M steps; third Fire scheduled frame 1127 when original selection index is 7 (GAME), held 3 modeled frames. menu_entry_hits=1, game_entry_hits=1, 122 disk requests, 320,585 Blitter operations, 40,040,312 processed words, zero unsupported, 41 captures and 13 skipped, final PC 0x0014A8, stop_reason=step_budget, exit 3. Visually inspected private/game-contact.png: menu, starting grid, countdown/GO, actual race at 9 MPH without further input. Several frames have incomplete road/background composition; not a verified raster output or playable interactive port. No player steering/acceleration, audio or native 68000 translation yet. No FPS claims.
- Reference CPY ADF hash verified 82dc1faf56823653cd3b0b299e179932c1fae117b03cae220e121d96ae8b3a06 before/after. Exact private copy at private/reference-cpy.adf recovered from cloud placeholder; do not publish. Raw logs/dumps and captures remain private. All executions are research interpretation via Musashi, not native recompilation.
- Next: model joystick directional registers JOY0DAT/JOY1DAT and input scripts, validate acceleration/steering causally against neutral control; correct snapshot composition/raster/DMA timing and compare to real Amiga/emulator; Paula audio and eventually static translation. Continue with new area probe, preserve previous modes as regressions.

## 2026-12-12 — race input and causal control comparison
- Prior recovery archive menu-race-2710eb2 verified remotely in private Drive, 17,335,825 bytes, SHA-256 1d9534b360c006a7a316b64e42cf3a91c008cb66b6702fd5a14b4d9117471b5c, not shared. Source commit 2710eb2 preserved.
- joystick_model.h implements digital JOY0DAT/JOY1DAT per Amiga Hardware Reference Manual (https://amigadev.elowar.com/read/ADCD_2.1/Hardware_Manual_guide/node0183.html): left/right direct, up/down XOR, all 16 switch combinations and diagonal encodings tested. Model does not implement mouse counters, analog inputs or actual host-controller events.
- probe_drive.c --trace-drive extends the previous scripted menu/race trace with Fire on port 1 (physical second port, CIA-A bit 7) at modeled frames 2260–2719, left 2370–2399, right 2490–2519, down 2720–2819, up 2920–3019. No writes to game variables. 100M research steps, 122 disk requests, 323,733 blits, 39,736,990 words, 0 unsupported blits, 65 snapshots, 13 skipped, final PC 0x001362, exit 3 (step_budget). Port 1 direction reads: left 30, right 30, up 100, down 100, neutral 5886. 920 CIA reads while Fire held. ADF SHA-256 unchanged. 11/11 snapshots before input match previous neutral race.
- Causal comparison --trace-drive-fire: same Fire timing and same snapshot cadence, no direction switches, stops just after frame 3120. 48,262,091 steps, 120 reads, 103,650 blits, 43 captures/7 skipped, exit 3 comparison_window. Before steering, frames 2340/2370 byte-identical; frame 2400 differs in 7,008/64,000 pixels, frame 2520 in 13,239; frame 2580 and 2700 converge again. Visually inspected private/drive-compare.png: directional input changes relative road/car position at the same indicated 35 mph; neutral earlier race showed 9 mph; Fire reaches 35 mph by frame 2340. At frame 2730, Fire-only coast 32 mph vs down+released Fire 26 mph; at 2790, 16 vs 9 mph. Both are sampled HUD values, not hardware timing validation. At frame 2700 the two comparison frames are identical before down input. Up reads observed, but no separately demonstrated effect. Original ADF unchanged.
- Images show continuing raster composition defects (missing road/alternating background); no real-time rendering, actual physical joystick or keyboard frontend, audio, or native translated game. Do not call this playable recompilation. Next: improve raster snapshot phase/bitplane state and Copper/blitter timing versus reference, build real-time input/presentation prototype, model Paula, then translation. All raw logs/captures/dumps are private.

## 2026-12-12 — scanline palette and bitplane DMA capture
- Observed actual private race Copper lists: initial list at 0x7F5EE configures 4 planes, DDF 0x38–0xD0, DIW lines 44–243, odd/even modulo 2; jumps via COP2 to per-line COLOR12 gradient list and later road COLOR4/8/12 changes. Previous whole-frame snapshot used final palette for all lines, causing gray/green sky and apparently missing road markings.
- Added optional Copper register-write observer (no model change when disabled), ocs_raster.h, ocs_raster_test.c, raster_probe.h and probe_raster.c --trace-raster. Tracks BPLxPT writes independently of register image, increments pointers by fetch bytes + modulo each supported visible line, samples current palette and chip RAM at approximate H=0x40. Only complete 320x200 frames with known geometry exported. Other supported geometries advance pointers but are not rendered. This is diagnostic scanline sampling, NOT per-word DMA, mid-line palette, sprite, scroll, interlace, bus-arbitration or cycle-accurate raster emulation. Unsupported/inconsistent lines counted explicitly.
- HRM references https://amigadev.elowar.com/read/ADCD_2.1/Hardware_Manual_guide/node0072.html (dynamic pointers/modulo), https://amigadev.elowar.com/read/ADCD_2.1/Hardware_Manual_guide/node0075.html (pointer reload), https://www.amigadev.elowar.com/read/ADCD_2.1/Hardware_Manual_guide/node004B.html (Copper WAIT).
- Synthetic test PASS: dynamic line palette, DMA pointer progression, modulo, pointer rewrite, DMA gating/window. Original Copper test PASS. ARM64 build.
- Paired Fire-only trace with same script as checkpoint 4a3a3bb: 48,262,091 steps, 120 disk requests, final PC 0x2136BE, 103,650 blits/11,920,548 processed words, exit 3 comparison_window. CPU memory dump byte-identical to earlier Fire-only trace; 43/43 old snapshots identical. New final run exported 41 complete raster captures (8,200 rendered lines), 6 skipped selected frames, 28,480 pointer writes, 401,430 advanced lines, 142,459 invalid/unsupported line observations across entire run. First 40 new images reproduced byte-identically; final completed frame flushed at exit. ADF SHA-256 unchanged.
- Inspected private/raster-compare.png: sky restored to blue with gradient, road markings now visible, palette range 15->26 at frame 2280 and 12->24 at frame 2580; road stripes and background now vary with scanlines. Seven earlier title/menu captures identical to old static mode; later race captures differ as expected. Not claimed perfect hardware fidelity: sampling phase/word DMA and timing still approximate; no actual Amiga/emulator reference comparison performed. No FPS or native gameplay claim. Logs private/raster-final.log, captures private/raster-final.bin.raster-*.ppm, earlier comparison private/raster-fire.* and private/raster-compare.png.
- Next: use this improved raster sampler to build Metal presentation and live keyboard/controller input, then compare actual raster timing with reference emulator, implement Paula and translate 68000. Preserve previous static and scripted regression modes.

## 2026-12-12 — Interactive Preview 0.1
- New separate preview/lotus_preview.c + lotus_preview.h: single-instance frame-stepping C API, all calls serialized by client, exact SHA-256 reference ADF check, read-only load, same experimental boot/loader bypass and interpreted Musashi CPU/MMIO as preceding probe. Continuous scanline sampler renders complete 320x200 frames in memory (no intermediate disk capture needed); unsupported/partial display frames return black with invalid-image status. Input bit masks on physical ports 1 and 2, diagnostic read-only prompt observations; no hardcoded gameplay input in normal frontend. Existing research probe modes untouched.
- preview_core_test.c drove the public C API with the validated scripted Fire sequence and identical acceleration window through modeled frame 3122: 48,274,916 steps, 120 disk reads, 103,779 blits, 2,002 complete frames / 1,119 invalid or unsupported frames. Exact pixel comparison at frames 1080/2280/2400/2700/3000/3120 against prior raster capture: 6/6 PASS, zero differing components including alpha. A synthetic same-size invalid ADF rejected (open=2). ADF unchanged.
- InteractivePreview.swift: Cocoa/MetalKit window, nearest-sampled textured quad with aspect-preserving letterbox, separate serial CPU worker, nominal 20 ms frame scheduling (actual FPS not benchmarked), input mapping arrows/WASD, Space/Enter Fire, Escape pause, GameController extended gamepad D-pad/stick/A/X/RT. Keyboard/axis/opposing-direction synthetic mapping PASS; no physical USB gamepad or manual key interaction verified. Metal offscreen PASS on M1 Pro: all 307,200 BGRA pixels of 640x480 output match expected nearest-scale/letterbox. GUI accelerated smoke launched real application window, 1120 model frames, 710 valid frames, 141 presentations, zero Metal errors, reached GAME menu prompt at model frame 977. Auto smoke exits; normal mode has no auto Fire. Audio absent, unsupported display modes and approximate timing remain.
- Packaged ad-hoc-signed standalone /Applications/Ultimate Lotus 2 — Interactive Preview.app, version 0.1, bundle id com.retroshoppt.ultimatelotus2.interactivepreview; original /Applications/Ultimate Lotus 2.app preserved. Actual compiled Mach-O arm64 min macOS 27.3 (current SDK/toolchain); package-app.sh derives minos rather than claiming untested older macOS support. No notarization, no ADF or game assets in app. Launch with the supported private reference ADF via file picker or open -a app --args path/to/reference.adf.
- Private logs preview-core-test.log, preview-gui-smoke.log, preview-reject-test.log. Next: manual play test, controller detection and mapping with physical hardware; fix raster/unsupported modes and timing, add Paula audio; separate native 68000-to-ARM64 translation still pending. Do not market as finished native game.

## 2026-12-12 — Paula PCM observation and reusable hardware kit

- Added research/paula_dma.h and synthetic suite: four DMA channels, signed 8-bit samples, PAL period, volume, block reload and stereo 48 kHz PCM. Simplified startup/stop and period clamp, sample-and-hold; no exact DMA state machine, IRQ assertion, ADKCON modulation, direct AUDxDAT playback or analog filters. No audio host playback yet.
- Preview C API now optionally enables observational Paula and exposes a 16,384-frame ring, drain function and per-channel statistics. Existing application stays silent unless explicitly enabling this diagnostic API; installed Interactive Preview 0.1 is unchanged.
- Private original-game trace through modeled frame 3122: 48,274,916 steps, 120 disk reads, 103,779 blits, 2,002 valid display frames; all six prior raster samples exactly equal. 2,992,307 PCM stereo frames, 2,277,866 nonzero, no ring drops, no out-of-bounds sample fetches, all four channels active (67/104/30/60 starts). No direct AUDxDAT or modulation writes observed in this run. ADF SHA-256 unchanged. PCM data not published; aggregate diagnostics in private/preview-audio-test.log. This is not a verified audible soundtrack or hardware-accurate reproduction.
- Nine synthetic C groups PASS, independent kit extraction and macOS input/Metal synthetic presentation PASS. Generic modules were separated from game-specific disk and control scripts. Shared kit is maintained separately; its extraction does not make the game a native recompilation.
- Next: bounded host audio queue using AVAudioEngine, real-time pacing and pause, listening and reference comparisons; validate IRQ/timing when needed, then translate 68000 routines. Preserve installed v0.1.

## 2026-12-12 — Interactive Preview 0.2, AVAudioEngine output

- Added preview/HostPCMOutput.swift: host stereo 48 kHz PCM to AVAudioEngine via AVAudioPlayerNode, bounded 5,760-frame queue, prefill 1,920 frames, target 2,880 frames, completion counters and generation-safe pause/flush. Producer drains the existing core PCM ring after each bounded step; UI steps follow queue demand, with nominal PAL pacing if the output device fails. Gain 0.35; no change to system volume. This does not implement cycle-accurate Paula IRQ/timing or measured A/V latency.
- Synthetic queue/epoch test PASS; actual offline AVAudioEngine test rendered 4,096 stereo frames, all nonzero, zero channel-ratio error. Input and Metal presentation tests PASS. macOS 27 SDK emitted deprecation warnings for connect/play APIs, not errors.
- Muted actual output GUI smoke (--audio-smoke-test, private/preview-02-audio-gui-smoke.log): 1,120 modeled frames/presentations in 26.00 seconds, GAME prompt 977, zero Metal errors; 1,073,473 stereo PCM frames generated/scheduled, 629,292 nonzero, 1,066,764 playback completions, peak 3,835 queued frames, zero core drops or queue rejections, 2,875 frames deliberately flushed at automated pause. No microphone/listening test; uninterrupted audio, accurate timing and soundtrack fidelity remain unverified.
- Ad-hoc-signed separate ARM64 application installed at /Applications/Ultimate Lotus 2 — Interactive Preview 0.2.app; previous 0.1 and emulated app unchanged. Supported reference CPY ADF only. No game data bundled or published. Reusable HostPCMOutput also published in private AmigaRecompKit commit d46d77ed047589a7b32ecc0d56fd6424a158a856.
- Next: manual keyboard/gamepad play and listening, underrun and A/V latency measurement, Paula reference timing, then native 68000 translation.

## 2026-12-12 — Interactive Preview 0.3, CRT and classic HID

- Separate ARM64 app 0.3 installed with unique bundle ID. Previous 0.1, 0.2 and original launcher retained. Four GPU modes and adjustable intensity, optional 4:3 aspect, nearest sampling, scanline beam modulation, RGB aperture mask, horizontal spread. Metal tests passed: raw 307,200 output pixels, gray fixture 128/64 bright/dark, RGB mask, zero-intensity bypass, 4:3.
- Classic IOKit HID backend opens only when selected, non-exclusive matching of joystick/gamepad usages. Axes X/Y, signed/unsigned ranges, hats, D-pad switches, any Fire or button 1–4, port swap, two first connected devices; keyboard retained. Synthetic mapping tests PASS. Physical legacy DB9 adapters and unusual/multi-collection HID devices not yet tested. No direct electrical DE-9 support.
- Race GUI smoke --race-smoke-test reached frame 3128, 2008 valid frames, 392 presentations, GAME prompt 977, input mask 31, 2,998,058 PCM frames (2,283,572 nonzero), zero core drops/Metal errors, 20.42 s; accelerated mode does not play audio on device. Muted --audio-smoke-test reached frame 1120 with 1120 presentations, 1,073,473 frames scheduled, 1,066,764 completed before shutdown, queue peak 3835, no rejects/core drops, deliberate pause flush 2875, 24.20 s. ADF unchanged. Logs private/preview-03-race-gui.log and private/preview-03-audio-gui.log.
- Shared CRT/HID module promoted to AmigaRecompKit commit ccdbb34493645751ff82e05606bc97123d4f753b. Next: manual race, physical legacy adapters, audio listening, actual race completion and native translation. No unsupported claim of a finished native game.

## 2026-12-12 — first AOT native instruction shadow validation
- Recovered actual HEAD 0450d73 (Interactive Preview 0.3 already installed, CRT, HID and audio), no repeated frontend work. New native/ generic restricted emitter and helpers for MOVEQ, DBRA, TST, ADDQ/SUBQ register forms, PC/opcode/extension guards, explicit PC/SR/cycle effects. Optional compile-time profiling/shadow observer in preview/lotus_preview.c; no effect on regular preview build. No live CPU replacement, no native release.
- Synthetic generator: 232 sites x 300 independent initial states = 69,600 Musashi differential tests PASS on ARM64, D0-D7/PC/SR/cycles, including boundary values and random flags. Invalid encodings and lookup mismatch rejected.
- Reference run private/native-profile.log: 48,274,916 API steps (48,274,781 actual interpreter calls), frame 3122, 120 reads, 103,779 blits, 2,002 valid/1,119 invalid frames. 667 eligible guarded sites, 7,155,262 executions, 348 excluded by IRQ/trace guard, no table overflow. Approx 14.8% of calls in this bounded trace, not code coverage or performance improvement.
- Private generated header compiled by clang to ARM64; private/native-shadow.log: all 7,155,262 executions compared, zero mismatches; MOVEQ 663,708, DBRA 3,599,308, TST 60,647, ADDQ/SUBQ 2,831,599. Six image comparisons match, 2,992,307 PCM frames, hash 77618b1192f5d0cb, exact previous counters, no ring drops. ADF remains read-only. Native candidate results not installed into live state. Original 0.3 application preserved.
- Next: safely dispatch validated pure-register translated instructions under reset/STOP/HALT and IRQ/fetch guards, compare full state/AV, expand instruction subset and recover basic blocks. Do not claim production-ready native execution or speedup; no manual controller/audio fidelity validation. Keep game-derived profile/generated header private.

## 2026-12-12 — first live hybrid ARM64 instruction dispatch
- Pinned Musashi source/config hashes verified; patch_musashi.py generates private build/m68kcpu_dispatch.c with original licensing, upstream checkout unchanged. dispatch_hook.h runs after real opcode fetch inside m68k_execute, preserving normal reset/STOP/HALT/IRQ/exception setup, fetch and cycle budget. Exact 68000/trace/IRQ/NMI/plain RAM/PC/opcode/extension/config guards, fallback to original handlers. Taken DBRA performs actual extension fetch; expired DBRA skips it. Opt-in separate binary only; normal preview unchanged.
- Synthetic native-dispatch-check PASS: 69,600 generated executions using the independently validated fixture, plus changed supported opcode and extension, STOP/HALT, IRQ wake and reset tests; 69,601 native dispatches including the post-reset instruction. Previous native-check PASS. Hardware 9 groups and preview input/Metal/CRT/AVAudioEngine/HID regressions PASS. ADF SHA-256 intact. No public game-derived source or modified upstream source.
- Baseline/hybrid same bounded AV regression to model frame 3122: 48,274,916 API steps, 120 disk requests, 103,779 blits, 2,002 valid/1,119 invalid frames. Actual fetched instructions 48,274,780; 7,155,262 executed through compiled native functions and 41,119,518 original handlers (14.82% of this trace; not translated-program coverage). By kind: MOVEQ 663,708; DBRA 3,599,308; TST 60,647; ADDQ/SUBQ 2,831,599. Six RGBA references exact. 2,992,307 PCM frames, 2,277,866 nonzero, PCM hash 77618b1192f5d0cb, all audio channel counters equal, zero drops. Public D/A/PC/SR/PPC/IR/USP/ISP and selected Copper/display/beam/status state at 3,122 frame boundaries digest eac81320f736c98b equal; final full 16 MiB memory SHA-256 5738ffbbfe3c8e403fcf702f9f1e8ecdf2e76c1e29ca71d2c35c1d3458049b1f equal. compare_hybrid.py verifies required lines. Logs private/native-baseline-state.log, private/native-hybrid.log, private/native-hybrid-preview-regression.log. This is not an exhaustive internal CPU/device state proof. Single wall-clock pair 16.33s baseline/15.33s hybrid, no reliable performance claim.
- Next: broaden instruction subset, control-flow/basic-block recovery, more diverse input and longer runs, stronger IRQ/exception/state equivalence; integrate generic components in AmigaRecompKit after validating them. No GUI hybrid release; installed 0.3 preserved, original game still partly interpreted, physical adapters/audio fidelity not verified.

## 2026-12-12 — expanded AOT subset and Interactive Preview 0.4 Hybrid
- Added register MOVE, unary CLR/NEG/NOT/SWAP/EXT, OR/SUB/CMP/AND/ADD/EOR register forms, AS/LS/ROX/RO shifts (immediate/register count), guarded BRA/Bcc short/word. Preserves extension reads on taken word branches, excludes BSR, odd targets and self-BRA optimization. D0-D7/SR/PC/cycle semantics; no memory operands, address-register translation or fused basic blocks yet.
- 2,899 synthetic sites × 300 inputs = 869,700 cases PASS in each semantic reference test and actual dispatcher, plus opcode/extension mutation/STOP/HALT/IRQ/reset tests. Boundary values, all 32 CCR combinations, distinct operands, zero/large shift counts. Expanded profile private/native-profile-expanded.log: 2,876 guarded sites, 23,567,795 eligible executions; no table overflow. Shadow private/native-shadow-expanded.log: 23,567,795 comparisons, zero mismatches; live private/native-hybrid-expanded.log: 23,567,795 native / 48,274,780 fetched, 24,706,985 fallback (48.82% of bounded trace vs prior 14.82%). 48,274,916 API steps, 120 reads, 103,779 blits, 2,002 valid/1,119 invalid, 3,122 CPU/MMIO digest eac81320f736c98b, 16 MiB RAM SHA-256 5738ffbbfe3c8e403fcf702f9f1e8ecdf2e76c1e29ca71d2c35c1d3458049b1f, 6/6 images and PCM 2,992,307 frames/hash 77618b1192f5d0cb all equal baseline. ADF unchanged. Single run 15.76 s, not performance benchmark.
- Built/validated separate ad-hoc-signed ARM64 app 0.4 Hybrid, unique bundle ID com.retroshoppt.ultimatelotus2.interactivepreview04hybrid. Native count/ratio displayed via serialized worker; original 0.3 version uses unmodified Musashi. Both host synthetic suites PASS (keyboard, Metal 307,200 pixels, CRT, AVAudioEngine 4,096 frames, classic HID). Accelerated --race-smoke-test: frame 3128, valid 2008, presented 392, errors 0, gamePrompt 977, inputs 31, PCM 2998058 nonzero 2283572 drops 0; native 23,597,204 / fetched 48,369,906, 21.48 s. Muted --audio-smoke-test: frame 1120, presented 1120, errors 0, PCM 1,073,473 scheduled, 1,068,681 completed, peak 3834, zero core drops/rejections, flush 1917, pause true, native 9,316,705 / fetched 17,196,698, 29.96 s. No physical listening/playtest; actual fidelity and frame timing still approximate. ADF checked unchanged.
- Installed separate /Applications/Ultimate Lotus 2 — Interactive Preview 0.4 Hybrid.app, prior original/0.1/0.2/0.3 preserved. Local private binary contains locally derived AOT functions, no ADF/assets bundled, not to be distributed. Generated header/profile/logs private. Generic native68k.h, emit68k.py and synthetic tests promoted to AmigaRecompKit main c8118b7e17a7c2e7e0ab0414870a0490e13a47da, verified remote; kit native-check 869,700 + nine hardware groups PASS. No game-specific dispatch, memory map or data in kit.
- Next: address-register and memory-operand families, actual basic-block recovery and multi-path differential validation, longer races, manual physical controls/listening, reference chipset/audio timing and measured performance. Do not equate trace ratio with percentage completion of a native port.

## 2026-12-12 — effective addresses and RAM transfer synthetic checkpoint
- Added native_ea.h and expanded state, decoder/emitter, fixture and optional dispatch/shadow support. MOVE/MOVEA (supported register and RAM forms, maximum one extension), LEA, ADDQ/SUBQ to An, selected register ADDA/SUBA/CMPA. Signed displacement/index handling, A7 byte increment/decrement, source-before-destination address updates and staged writes. Both data addresses preflight checked for plain RAM/alignment; MMIO, odd accesses, unsupported encodings and unknown words stay with Musashi. Existing hardware model and installed 0.4 unchanged.
- 4,306 synthetic sites × 300 inputs = 1,291,800 cases PASS in each of reference differential and actual dispatch (D0-D7/A0-A7, SR/PC, cycles, destination contents), plus prior opcode/extension/STOP/HALT/IRQ/reset cases. Real-game expanded profile/shadow/live AV/state comparison still pending. No new GUI or native coverage/speed claim at this checkpoint.

## 2026-12-12 — guarded RAM live qualification and Interactive Preview 0.5 Hybrid
- Synthetic checkpoint c6c8336be70f086d0cbba9d2bb9fbd8ae0921008 already pushed. Fresh profile 5,743 candidates, 32,086,199 eligible before data guards, zero table overflow. Shadow 31,205,894 checked, 880,305 RAM guard skips, zero mismatches. Live 31,205,894 native / 48,274,780 fetched (64.64% vs 48.82%); 17,068,886 interpreted, 880,305 guard fallbacks, zero lookup misses. Transfer 6,268,060 and address operations 1,370,039 native. 48,274,916 API steps, 120 reads, 103,779 blits, 2,002 valid/1,119 invalid images; 3,122 checkpoint digest eac81320f736c98b, RAM SHA-256 5738ffbbfe3c8e403fcf702f9f1e8ecdf2e76c1e29ca71d2c35c1d3458049b1f, 6/6 images and PCM hash 77618b1192f5d0cb exactly match baseline. ADF unchanged. Single hybrid timing 16.01 s, no speedup claim.
- Built and installed separate ARM64 /Applications/Ultimate Lotus 2 — Interactive Preview 0.5 Hybrid.app, unique bundle ID com.retroshoppt.ultimatelotus2.interactivepreview05hybrid, min macOS 27.3, ad hoc codesign verified and binary compared. Previous 0.4 and original preserved. Host synthetic input, 307,200-pixel Metal, CRT, AVAudioEngine offline and classic HID tests PASS. Race GUI smoke: frame 3128, valid 2008, presented 392, errors 0, inputs 31, native 31,252,097 / fetched 48,369,906, PCM 2,998,058, nonzero 2,283,572, drops 0. Muted audio GUI smoke: frame 1120, presented 1120, errors 0, PCM 1,073,473 scheduled, 1,069,639 completed, peak 3834, zero core drops/rejections, flush 1917, pause true, native 11,600,259/fetched 17,196,698. No physical listening/controller test or completed manual race. Logs private/native-{profile,shadow,hybrid}-ea.log and private/preview05-{build,race-gui,audio-gui}.log. No new game data published.
- Next: expand memory operand forms, immediate/absolute long and ALU memory, safe block recovery/translation, varied longer races and measured performance. Preserve all prior versions. Native dispatch ratio is not project completion.

## 15 December 2026 — Fusion Display D13

The development branch `experimental/fusion-display-d13` starts from
Progressive 0.29 `22fa8b550ba9adf2bb2fdc32607d36df792a36f8`.
The [D13 report](DISPLAY-ENGINE-D13.md) contains the reproduction
commands, source pins, observed failures and follow-up. The private
reference stays outside the source tree. No change to release channels.
Next, compare both mode orders without concurrent builds. Preserve
failures, require visible windows and check physical output separately.

## 15 December 2026 — Controller Engine Dev 11

The experimental branch `experimental/controller-smart-assign-dev11` starts at D13 `e0df4cfbb5c49aba9cd451adc1c0e6d5b90e2d5e`. The [implementation and test report](CONTROLLER-DEV11.md) records the exact kit pin, build dependencies and limitations. Smart Assign is opt-in. The host checks connection tokens, confirms players explicitly and keeps lost slots neutral. Compatibility and Hybrid passed 50 checks each. The 50/60 Hz paired mapping tests and six offline manuals passed. Recheck physical pads and GPA mode changes next. No guest changes, release or persistent assignment.

## 2026-12-15 · Progressive 0.30 development, Timing T2 baseline

Starting from 22fa8b5, connected the opt-in MC68000 profile from AmigaRecompKit
84b1aa3, retaining Classic RC1 and Musashi. Kept the shared audio runtime
at ff52214 and Musashi at 313ebf1. Verified 51 portable tests, both adapter
checks, migration, reset, CPU selection, pause rendering and the native test
suite on arm64. Fixed the settings test to count its two new CPU edits.
Across 600 fields, running one or two fields per call gave identical cycles,
PC, reads, instruction count and PCM hash in each standard. The first
unforced T2 PAL run reached 3,128 fields with 47,929,188 instructions,
1,997 valid images, no render errors or dropped samples and PCM hash
551daf8fcc904c53. Six manual sources passed catalogue checks.
This checkpoint was never posted to Sparkle. Next, qualify the newer T3
exception timing before selecting the profile for distribution. Physical
timing, full board DMA and manual two-player coverage remain open.

## 2026-12-15 · Progressive 0.30, build 30

The released default is MC68000 Timing T3 from AmigaRecompKit 66ef6ea.
The earlier T2 experiment at d5c795d remained internal. The first regular
0.30 launch sets only the CPU preference once. Classic RC1 and Musashi
remain selectable. See the [integration notes and results](../qualification/neo68k-t3/README.md)
for pinning, qualification, the two ordered trace passes and the isolated
Sparkle upgrade. The app uses the previously stored local reference.
No disk image or game-derived AOT output was added to the release.
Further work requires real board timing, live board-specific DMA grants
and controlled one- and two-player sessions.

## 15 December 2026 — Controller Engine Dev 12

[Input Monitor](CONTROLLER-DEV12.md) joins the Controller Dev 11 and D13 work with Progressive 0.30 Timing T3 at merge `84aa4335ddf74f06628d7f954bdfb55d6ec9842b`. The component source matches kit `1a49eedf36cfa22a07c9e56a3eebbb44b9818aae`. The live plot follows the current two slots. Only selected Classic HID sources populate the host timing window during gameplay.

Compatibility and Hybrid passed 53 checks each. The native probe reported no controllers, so physical checks and latency measurements are pending. The manual explains how to distinguish unavailable readings from a zero delay. No installed version or update channel changed. Next, exercise both physical slots, reconnect and focus behavior, GPA swaps and external timing measurements.

## 2026-12-15 · Progressive 0.31 · Interface Studio audio

Based on 26b392f. Added RC6 Sound, Output & latency and Capture directly to
Audio, using the existing session model and host graph. Command-comma also
opens the auxiliary panel in full screen. Returning to the live meter
preserves the original pause owner. The release channel remains unchanged.
The pinned 0.30 dependencies and private local reference are unchanged.
On Apple M1 Pro, make check, neo68k-adapter-check, pause-overlay-check and
preview-check passed, including the hosted Audio page, EQ presets and
page teardown. Physical routes and listening need manual qualification.
Next, add a display-aware performance option, test CPU choices and verify
the complete candidate with the existing isolated app procedure.

## 2026-12-15 · Progressive 0.31 · Mac wizard and CPU models

The Max Performance wizard keeps guest timing, CPU, sound and controller
preferences. The optional 68010 and 68020 run through Musashi on the existing
board with startup readback. The 68000 T3 default and earlier user choices
remain unchanged. See [the qualified build](../qualification/progressive-031/README.md)
for test commands and results. Eight packaged races, capture, HRTF HQ, pause,
six offline manuals and a Sparkle installation on a disposable 0.30 app passed.
D10 reduced the 120 Hz target to 60 Hz twice. The hidden-window 60 Hz control
failed once and passed on repeat. Foreground testing, extended driving,
listening and two-player verification remain open. No new game data is shipped.

## 2026-12-15 · Interface Engine IE17 · Progressive development branch

The branch `experimental/interface-engine-ie17` is based on 0.31
(`78316b4`). It consumes [AmigaRecompKit IE17](https://github.com/RetroShopPT/AmigaRecompKit/commit/b78df3035f324c0bd3efddf5ecb3059da58d2653)
from `integration/interface-engine-ie17`. All 23 shared files match the
recorded commit. Keep the existing RC6 and Timing T3 runtime pins.

The Audio page shares the live Paula HD model. Play and Engine Dashboard
open the same display wizard. The CPU picker retains the 68000 Timing T3
default and keeps the optional Musashi 68010 and 68020 restart-only.
The Dashboard displays the shared version. The installed app, update feed,
release branches and original private data were left alone.

[IE17 validation](INTERFACE-IE17.md) covers the host and portable suites,
eight accelerated races with the 0.31 PCM hashes, muted pause and resume,
capture, device readback and HRTF HQ. Repeat foreground cadence and listening
checks with a physical output change, full-screen input and a longer race
before considering a separate release.

## 2026-12-15 · Progressive 0.32 · IE17.1 and Paula HD RC7

The experimental branch `experimental/progressive-032` starts at the
IE17 host (`ba623d6`). It consumes [AmigaRecompKit IE17.1](https://github.com/RetroShopPT/AmigaRecompKit/commit/cdb31c60023e05ea267723f8d0e64b96e6dcf3fe)
for the shared UI and RC7 clock. The Timing T3 and Musashi pins are
unchanged. Keep the 0.30 preference migration marker. Use the same
Progressive bundle identity and signing account.

[Release documentation](../qualification/progressive-032/README.md)
contains the commands, measured results, release notes and artifact hashes.
The compact Audio page and Live Studio share the guest sample clock.
The host checks playback graph retirement separately from display cadence.
The native suite, 23-file comparison and six offline manuals passed. The
visible PAL HRTF race reached 3,122 fields with no sample mismatch.
The eight accelerated race hashes matched 0.31. Three Digital HD runs
ended early without final markers and passed on repeat with the same app
in the background. Disposable 0.29, 0.30 and 0.31 copies upgraded to 0.32
through Sparkle. The private Testes archive is verified.

### Private rollout on 15 December 2026

Build 32 from [b2ac1bf](https://github.com/RetroShopPT/Lotus2Recomp/commit/b2ac1bf67a1076afde2dfdfd8169b672e68b30f5) is active on the
private Progressive channel. The signed ZIP reached Drive before the signed
appcast replaced 0.31. Both hashes matched the release documentation in Drive.
The previous signed feed is retained locally in `build/rollback-031`. All
previous ZIP files remain available. No sharing settings changed.
Fresh 0.29, 0.30 and 0.31 copies discovered and installed build 32 from
the published folder. All signatures, executables and manuals passed
verification. The local
installation stayed on build 30. Next, check listening, switching real
devices and a longer two-player run.

## 2026-12-15 · Progressive 0.33 · Restart and race checkpoints

The branch `experimental/progressive-033-restart` starts at 640a3ed.
[Qualification](../qualification/progressive-033/README.md) records the release
hashes, dependency pins, test procedure and replay boundaries. The 0.32 channel
and its ZIP can be recovered independently. The 0.33 channel uses the same
Progressive signing identity. No original media, recordings or memory dumps
belong in this repository.

The host prompts on a new effective CPU or timing change. Later keeps the
selection and leaves the current CPU in place. The restart button remains in
the footer. A new process opens the same bundle after exit. Replay is optional
and uses the original profile. It does not migrate state between CPUs.

The next validation priorities are a long two-player session, recovery after
a physical controller reconnect and real audio output switching. A full
serializable machine state and physical timing validation remain open.

## Validation on Apple Silicon

- The native configuration, controller, audio, Metal, overlay, T3 adapter and
  portable regressions passed. The six manuals passed catalogue validation.
- The decision test checked 3,375 active/previous/target combinations and
  seven sets of strings. The AppKit trial ran Later, Restart Now, a boot
  with 68020 and a second relaunch with the original T3 checkpoint.
- Five independent replay trials reached field 3,122 and continued to 3,123
  after exact RAM and counter comparisons. The runs used T3 PAL, RC1 PAL,
  Musashi 68000 PAL, 68010 PAL and 68020 forced NTSC. Damaged payloads and
  a deliberately divergent input stream failed recovery as expected.
- All eight scripted CPU/timing race checks matched the previous audio
  hashes without render errors or dropped PCM. The signed local feed
  upgraded disposable builds 29, 30, 31 and 32. Each installed executable
  and manual directory matched the packaged build.

These checks use scripted input on a Mac. They do not measure original
hardware timing, physical two-player controls or subjective sound quality.

## 15 December 2026 · Controller Dev 13 on Progressive 0.31

The experimental branch `experimental/controller-calibration-dev13` integrates
[Dev 12 and Progressive 0.31](https://github.com/RetroShopPT/Lotus2Recomp/commit/7fc22540aef0d65920d52f6f3b6e16fa56a16160).
The [Dev 13 report](CONTROLLER-DEV13.md) pins the generic kit, lists the
verification commands and documents the session-only stick correction.
Compatibility and Hybrid passed with 57 PASS lines each. Device-free routing
passed at 50 and 60 Hz. Six offline manuals passed their catalogue checks.
The private translations and local profiles remain outside Git. Only simulation
was exercised. Next verify two physical sticks, reconnection, adapter identity,
focus and port swapping before considering a release. No stable branch,
installed app or update channel was changed by this experiment.

## 2026-12-15 · Progressive 0.34 · Controller Dev13 integration

Merge the 0.33 restart host and the independently qualified Dev13 source,
resolving seven conflicted files. Preserve IE17.1 and Paula RC7, the existing
Timing T3 and Musashi pins, signed-feed identity and audio retirement gates.
18 controller files and 23 shared interface files match their kit revisions.
Smart Assign, Input Monitor and session-only stick calibration now coexist
with the 0.33 recovery flow. The English manual and five private translations
have 13 chapters each. The actual WebKit reader passed all six languages.
Native/portable checks and eight packaged accelerated races passed with the
previous PCM hashes, zero dropped PCM and zero rendering errors. See
[0.34 qualification](../qualification/progressive-034/README.md). Local package
`build/Release034/Ultimate Lotus 2.app` is ad hoc signed, disk-free and not
rolled out. Do not treat physical controllers, stable 120 Hz, cross-release
replay recovery or the newer chipset/display branches as qualified here.

## 15 December 2026 — Display Studio D14

The [D14 display candidate](DISPLAY-ENGINE-D14.md) starts at D13 `e0df4cfbb5c49aba9cd451adc1c0e6d5b90e2d5e` and pins the [reusable kit](https://github.com/RetroShopPT/AmigaRecompKit/commit/9d7f0672b154ed8a2a1e45b14fed8d67cea6fc57) on `feature/display-engine-d14`. Both repositories use the same mask catalogue, AppKit panel, renderer and test source. The standalone sample and host checks passed on Apple M1 Pro. The two preview regions matched pixel for pixel. Keep MetalFX Spatial confined to calibration. The D13 timing comparison on an idle Mac and tests on a second physical display remain open. No release or updater change.

## 15 December 2026 — Display Studio D15

The [D15 integration and measurement table](DISPLAY-ENGINE-D15.md) starts at D14 `1e09fd73fb0f743a5a436df02a0db365afafdef0` and pins [the shared engine](https://github.com/RetroShopPT/AmigaRecompKit/commit/3c8eb99a5971b872cc45b245027ebe40d366ce42) on `feature/display-engine-d15`. Command-I opens the display check. The Metal strip reported 119.75 Hz at Max with EDR. The integration passed 6/6 checks at the 120 Hz target and 6/9 at 60 Hz. Two 60 Hz windows were hidden and one visible reference EDR run missed guest cadence. The retry passed the two previously failing paths. All audio gates passed. Keep the existing defaults. Repeat with an unobstructed window and less host load, then verify a physical monitor switch. No installed release or feed changed.

## 15 December 2026 — Display Studio D16

The [D16 integration and checks](DISPLAY-ENGINE-D16.md) start at D15 `7c840783944df68af85837b1ded4c5a90589f9c5` and pin [the reusable engine](https://github.com/RetroShopPT/AmigaRecompKit/commit/b917bbc21bb17cc9fa5b21c5fda8677c811993aa). Command-G opens six monitor presets and four optical adjustments. The moving A/B pattern uses independent time-based decay. Existing profiles keep the bypass. The studio, OCS/EDR, preview and manual tests passed on an M1 Pro. The presentation strip measured 60.13, 119.75 and 119.01 Hz with a 25 ms p95 interval on the 60 Hz run. Check pacing on an external fixed-refresh display next. No release or installer change.

## 2026-12-15 · Progressive 0.35 · D16 checkpoint

See [qualification](../qualification/progressive-035/README.md). Merge D16 into 804abba without replacing the existing CPU, chipset, interface, audio or controller pins. Isolated D16 and future-engine preflight passed. The private channel remains unchanged.

Native, portable and eight packaged accelerated race checks now pass, with PCM hashes matching 0.34; six native offline manuals passed. The private backup of source 647f7ac and packaged app has a verified remote checksum. Sparkle stays on 0.33. See the 0.35 qualification record for limitations.

## Progressive 0.36 · C14 and NC13

See [engine checkpoint](../qualification/progressive-036/README.md). C14 guarded batching and NC13 OCS primitives are wired into the existing host. Boundary and PRIME remain single-step to preserve replay counters. Full slot DMA and AGA/SAGA remain separate. Sparkle untouched.

All 60 independent checkpoint comparisons, eight packaged races and six native manuals passed. The source and disk-free app archive are verified on the private Drive. No update-feed changes.

## 15 December 2026 · Monica HD Engine · 0.36.1

The [local integration record](../qualification/monica-hd/README.md) starts at 0.36 `88708f955c7c521250a84395b23581446a829816` and pins [the INT-11 editor and logo](https://github.com/RetroShopPT/AmigaRecompKit/commit/3f321b1759a76ed3f4b41645665968ec1ceb4888). The new View command reuses Display Studio's guarded Apply path. The preferences mark passed all three themes. Six private offline manuals and local installation were verified. Preserve the existing feed and verify signed delivery independently before release.

## 15 December 2026 · Ultimate Lotus 2 · Design Studio 0.37

The owner selected the single-title app for the Studio design shared by MiSTer SDCard Studio and Ultimate Controller Studio. Continue on experimental/lotus2-design-studio from Monica HD 868a285. Use [the DS01 build and validation record](../qualification/design-studio/README.md) for private Progressive build 37. Keep Trilogy separate. Preserve the selected update folder, key, local disk and existing settings. Future release builds must increment the build number.

## 15 December 2026 · Ultimate Lotus 2 · Progressive 0.38

The Controller Studio Performance Lab reference informs the center of the preferences window. Preserve the adaptive workspace, grouped cards, icon headings, separators and explicit restart cues. Keep the existing CPU, display, input and update handlers. Continue from experimental/lotus2-design-studio. See [the build record](../qualification/design-studio/README.md) for staging and isolated upgrade checks. Keep release 37 available for recovery.

## 15 December 2026 · Progressive 0.39 · Settings

Use Settings in the English host and the localized equivalent in the other interface languages. Keep Design Studio and Interface Engine as technical names. The shared label provider comes from AmigaRecompKit 918a71f. The original IE17 source manifest remains pinned independently. See the [build record](../qualification/design-studio/README.md). Preserve build 38 for rollback.

## 16 December 2026 — Monica HD Engine D19 CPU conversion research

See [D19.md](DISPLAY-ENGINE-D19.md). The shared conversion utility and test fixture are byte-for-byte identical between kit and host; D18 remains the production baseline, and there is no Sparkle or installed app change. Tests validate NEON, scalar and macOS Accelerate parity; future CPU conversions require an actual consumer and workload measurement before enabling.

## 16 December 2026 — Monica HD D20 optional CPU backend

The D20 research branch adds a separate rectangular RGBA8-to-BGRA8 CPU dispatcher. It selects NEON/scalar for small buffers and conservatively selects vImage for distinct 4M+ pixel buffers on macOS. See [D20](DISPLAY-ENGINE-D20.md) for the exact contract, fallbacks and benchmark limitations. It is not linked into the installed Lotus app; the D18 game render path and update feed remain unchanged.

## 16 December 2026 — Monica HD D21 checked CPU buffer API

The D21 research branch adds `monica_rgba_to_bgra_checked` to the optional D20 CPU converter. Its boundary validation and overlap rejection precede processing, with a specific vImage fallback for truncated final-row padding. D20 remains intact. This is not integrated into the Lotus game renderer or update feed. See [D21](DISPLAY-ENGINE-D21.md).

## 16 December 2026 — Monica HD D22 deterministic CPU converter qualification

This experimental checkpoint adds 8,000 reproducible synthetic stress fixtures for the optional checked D21 RGBA/BGRA CPU converter, plus an opt-in macOS ASan/UBSan gate on both compiled NEON and forced scalar backends. Code and regression tests remain separate from the installed Lotus app and Sparkle. See [D22](DISPLAY-ENGINE-D22.md).

## 16 December 2026 — Monica HD D23 protected-page safety

D23 follows the separate experimental D22 CPU converter, adds protected source/destination allocation boundary testing and preserves the actual-backend output on invalid calls. See [D23](DISPLAY-ENGINE-D23.md). This is not a game-renderer integration or Sparkle release; D16–D22 remain intact.

## 16 December 2026 — Monica HD D24 full-stride alias guard

D24 follows D23 and prevents vImage dispatch for intersecting full-stride extents even if active spans do not overlap. The bounded row path remains available, and adjacent non-overlapping full strides remain eligible. See [D24](DISPLAY-ENGINE-D24.md). No change to the live renderer or installed app.

## 16 December 2026 — Monica HD D25

The D25 experimental branch extends the protected-page fixture to asymmetric strides; see [D25](DISPLAY-ENGINE-D25.md). D24 remains preserved. No production renderer or release changes.

D26: regression-only AUTO backend threshold fixture; see [DISPLAY-ENGINE-D26.md](DISPLAY-ENGINE-D26.md). Source-only and isolated from stable renderer.

D27: standalone synthetic checked conversion and Metal GPU blit/readback qualification; [D27](DISPLAY-ENGINE-D27.md). No production renderer or release changes.

D28: synthetic offscreen Metal compute shader with exact RGBA8 reference and optional stage timing; [D28](DISPLAY-ENGINE-D28.md). No production renderer or release changes.

## 16 December 2026 — Monica HD D29 host audio startup qualification

D29 is host-only, based on the verified D28 host checkpoint, with an opt-in standalone synthetic real-time AVAudioEngine startup / pause / resume / shutdown test (`make audio-realtime-startup-check`). Eight muted PAL/NTSC starts passed twice; the prior D17 interactive IO-cycle exception was not reproduced, and no production behavior was changed. The true interactive root cause and actual gameplay/audio latency remain unverified. Read [D29](MONICA-HD-D29-AUDIO-STARTUP.md) before considering any audio lifecycle refactor.

## 29 December 2026 — NC-29 Metal timing

Integrated the separate Metal timing work at 2693acc with the experimental NC-29 host.
The pool policy stays opt-in. The timing analyser withholds presentation latency when
cadence fails. See [measurements and coverage](../qualification/nc29/README.md#metal-timing-and-the-second-offscreen-comparison).
The signed visible comparison uses 86eb877 and ARK 03fc7c9. Reanalyse its logs
with the current analyser once both stages finish. Preserve the release channel.

## 29 December 2026 — NC-29 shared Metal policy

`experimental/nc29-shared-metal` builds on `f703984`, retaining NC_DRAW,
NC_PRESENT and the cadence checks. The host now calls the shared C
drawable selector from Swift. The policy remains opt-in. The layer
can change only while idle. See the [policy and test commands](../qualification/nc29/README.md#shared-metal-policy).

On Apple M1 Pro, `make display-nc29-check` passed including the 13 NC
and three display evidence tests. The OCS and RTG Metal checks passed.
The portable test passed with AddressSanitizer and UndefinedBehaviorSanitizer.
The NC-29 Faithful preview passed Swift type checking across 81 inputs
with existing audio deprecation warnings. The offscreen Swift sources
compiled to an arm64 object. This checkpoint has no full application
link, visible race or end-to-end latency comparison. Keep the stable
channel unchanged pending a matched visible comparison.
