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
