# CPU Lab 01 (experimental, headless)
The existing Lotus preview can be linked separately with Musashi or an
external Moira core (MIT, upstream commit 990e3d574a12bfed5d8c8a7868ca9afb371a2824).
No changes to the installed application or default CPU. The adapter implements
only the subset of the Musashi API used by this preview; PC redirection refills
Moira's prefetch, and the preview still advances hardware at instruction
boundaries. It is not a faithful per-bus-cycle Amiga integration.

Build with make cpu-lab MUSASHI=/path/to/built/musashi
MOIRA_DIR=/path/to/Moira/Moira MOIRA_LIB=/path/to/libmoira.a (one command).
Run build/cpu_lab_musashi or build/cpu_lab_moira with a locally supplied
reference ADF path and frame limit. LOTUS_LAB_TRACE=1 emits local frame hashes.
Never publish game data or traces.

Initial ARM64 headless ABBA run, 3122 frames, sampled video every 60 frames:
Musashi CPU seconds 15.879 and 15.804; Moira 1.817 and 1.794.
Both completed 120 disk reads and 2992307 PCM frames.
Each engine was internally repeatable, but audio and sampled video hashes
differed across engines. This is not a validated equivalent-workload speedup.
The Musashi build was an existing local build; compiler flags and CPU
configuration have not been independently normalized.
The subsequent diagnostic driver hashes every available frame, so its
performance is not directly comparable to the initial sampled run.
No production integration or NEO68000 speedup is claimed.

Follow-up: [CPU Lab 02](CPU-LAB-02.md) compares PCM samples by absolute
index; [CPU Lab 03](CPU-LAB-03.md) adds opt-in custom-register diagnostics
without changing the normal Lotus preview.
