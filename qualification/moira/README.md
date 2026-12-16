# Moira 68000 — Lotus 0.41 research (Apple Silicon)

This isolated consumer only links the upstream CPU engine by reference. Pinned Moira upstream: `990e3d574a12bfed5d8c8a7868ca9afb371a2824` (no bundled upstream source). The app-specific `bus_adapter.cpp` maps 8/16/32-bit CPU bus access to the existing Lotus 24-bit board MMIO and exposes a narrow C ABI to the game preview. Existing NEO68K Timing T3, RC1, Musashi 68000 and the released Sparkle 0.40 are unchanged. The research build has a separate preferences suite and updater disabled.

## Rebuild on Mac

The checkout at `MOIRA_SOURCE` must be at the exact pinned revision and clean. Run `make moira-check` to build the upstream static archive, adapter and a no-ROM synthetic CPU test. To build the actual Lotus research consumer, use the existing pinned ARK, NEO68K C14, NC13, Design Studio, Musashi and Sparkle paths documented in `qualification/design-studio/README.md`, with `MOIRA=1` on `make preview-check`. Use `--cpu-moira --pal` or `--cpu-moira --ntsc-force` with the privately held reference ADF. The ADF, gameplay logs, any private translations and audio hashes are never committed. The stable Sparkle 0.40 remains the release.

## Validation gates

1. `make moira-check` passes bus, arithmetic, reset and prefetch-redirect synthetic checks.
2. `make MOIRA=1 ... preview-check` passes all general application tests and the Moira-specific CPU setting selection test.
3. Run accelerated race smoke tests with Moira PAL and NTSC and capture fields, game prompt, 31 input observations, PCM drops and render errors. Record the results without committing game-derived logs.
4. Generate `qualification/cpu-benchmark/run.py ... --moira --sparkle-dir PATH` to compare all four 68000 engines with the **same build and machine**. HTML SVG charts are offline and JS-free. Source-only report generator may be committed; measured reports from the private ADF remain outside the public repo.
5. Before any release, run differential CPU state/RAM/raster/audio tests against Musashi, interactive tests, deterministic restart, real-time pacing and Game Mode ON/OFF comparison. No supported host API is used to infer Game Mode state. Observe it in the macOS user interface.

`MOIRA=1` is experimental and opt-in. Passing race smoke tests does not establish exact CPU, DMA, game-audio or original-hardware fidelity.

## Isolated local 0.41 app staging

`qualification/moira/stage-research-app.sh` packages the **already compiled** candidate into ignored `build/Research041/Ultimate Lotus 2.app`, embeds the generated four-chart offline HTML report and signs the app ad hoc. The script sets the research bundle metadata to `0.41`, advertises the macOS Games category, and explicitly disables Sparkle automatic checks and installation. It never writes to the released app or signed feed. Optional `PRIVATE_ADF` adds the user's local reference disk inside the **ignored local research bundle only**. Never upload that bundle to GitHub. Without a private translation directory, the research bundle intentionally contains only the English source manual; complete EN/PT-PT/ES/FR/IT/DE manuals are a required future release gate.

The local 0.41 package passed its `--configuration-test` and `--update-test`, and `codesign --verify --deep --strict`. Game Mode activation is controlled by macOS and **has not been observed** yet. The local research app is neither an additional distribution channel nor a 0.41 Sparkle release.

## 0.41 differential findings (16 December 2026)

A new private-media diagnostic (`compare_checkpoint.c` and `check-differential.py`) compares 60 fields in PAL and NTSC, sampling every 10 fields plus field 1. It shows a mismatch in CPU cycles, instruction steps and RAM digest at field 1 for both video modes; in PAL the PC also differs at field 1, and in NTSC the PC differs by field 10. Cumulative PCM differs by field 30 PAL / 50 NTSC. Blitter count, valid and invalid frame counts, disk reads and sampled raster RGBA remain equal through field 60 (these frames are not yet valid game raster output). **Exact parity FAILED**. Reports may record first divergent field, but game-derived hashes are private and ignored. Differences might arise from CPU timing or prefetch/IRQ scheduling and must be investigated, not suppressed or patched by changing the game program.

The Moira adapter now exposes read-only SR, USP, ISP and internal CPU clock for subsequent state and cycle diagnostics, with a matching synthetic reset/arithmetic check. Do not equate step counts from two differently timed CPU implementations with the same instruction stream, or claim game correctness from passing an accelerated race.

## Validation after differential instrumentation

The regular 0.41 frontend with new read-only Moira SR, stack and clock access was recompiled successfully on the Mac; the complete configuration self-test passed and the Moira PAL accelerated race again completed with 3,128 emulated fields, zero render errors and zero PCM drop counters, with the same prior audio hash. No accuracy or numerical speed improvement is inferred from this diagnostic-only instrumentation. The macOS build exposed non-blocking API deprecation warnings; no unrelated code was changed.

## CPU mode build isolation

The default ARK build produces `build/lotus_preview_ark.o` and `build/InteractivePreviewARK`. Opting into `MOIRA=1` produces separate `build/lotus_preview_ark.moira.o` and `build/InteractivePreviewARKMoira`. Switching from Moira to the ordinary backend cannot accidentally reuse the other backend's C object, Swift options or executable. The research package staging script defaults to `InteractivePreviewARKMoira` and refuses to package an executable without the linked Moira step symbol. The filenames are **local build cache variants**, not extra product versions or updater channels; Sparkle 0.40 remains unchanged. Verify with `python3 qualification/moira/check-build-modes.py`, which tests Make's resolved outputs without compiling a game or requiring private assets.

### Isolated-build regression results (16 December 2026)

- Both backends compiled as independent Mach-O arm64 C objects with AppleClang. The normal object has no unresolved Moira-step symbol; the experimental object has the expected Moira reference.
- `python3 qualification/moira/check-build-modes.py` PASS: separate C object and Swift executable paths, correct Swift `LOTUS_MOIRA_UI` flag, and rejection of `MOIRA=1` without `ARK_SOURCE`.
- `make -j2 check`: ten existing research unit tests passed.
- `make -j2 moira-check`: pinned Moira library compiled from source and the synthetic CPU adapter test passed.
- Research-only app staging with a previously compiled Moira-enabled executable passed local signature verification, version 0.41, Game Mode category and Sparkle-off checks. The same staging command rejected an actual non-Moira 0.40 binary with exit 3, before creating a package. No private ADF was included in this staging test.
- This check concerns **build isolation only**, not improved emulation accuracy or gameplay. The separate guest-engine trace worktree is intentionally not modified, merged or recompiled by these checks; the published 0.40 Sparkle feed remains unchanged.
