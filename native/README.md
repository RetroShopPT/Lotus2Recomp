# AOT 68000 research (shadow and opt-in hybrid execution)

This is the first restricted ahead-of-time translation experiment, not a replacement CPU or complete recompiler. The Python emitter specializes pure-register MOVEQ, DBRA, TST and ADDQ/SUBQ instructions to C functions compiled by clang to ARM64. Each function is selected only at its matching PC and opcode (and extension word for DBRA). It calculates D-register, PC, SR condition-code and cycle effects. Unsupported instructions are not translated; pending higher-priority interrupts or trace flags exclude candidates.

The optional observer profiles the normal Musashi preview. The shadow build invokes the compiled function on a **copy** of CPU registers before Musashi executes the instruction, then compares all D0-D7, PC, SR and returned cycles. No register or memory updates from the native candidate are applied to the live CPU. Normal app builds have neither observer. A0-A7, internal Musashi state, exception entry, self-modifying code, full bus and interrupt scheduling are not validated by these pure-register tests. No performance gain has been measured.

## Synthetic test (no game data)

```sh
make native-check MUSASHI=../musashi
```

232 generated sites, 300 independent initial states per site, including edge values and random CCRs; compares 69,600 executions with Musashi 68000. Wrong-opcode guard and unsupported-encoding rejection also tested.

## Local reference test

Requires the exact supported locally supplied ADF and the previous six private raster references. Keep profile logs and generated output private; never commit them.

```sh
mkdir -p private
make native-profile MUSASHI=../musashi
build/native_profile /path/to/reference.adf /path/to/private/raster-final.bin > private/native-profile.log
make native-shadow MUSASHI=../musashi NATIVE_PROFILE=private/native-profile.log
build/native_shadow /path/to/reference.adf /path/to/private/raster-final.bin > private/native-shadow.log
```

The two tests use the same scripted frame/input/audio regression through model frame 3122. Reference run: 48,274,781 actual interpreter invocations, 7,155,262 eligible instruction executions across 667 guarded sites; 348 rejected by the IRQ/trace guard. The shadow matched all 7,155,262 candidates (zero differences). Six 320x200 RGBA captures matched exactly and PCM checksum `77618b1192f5d0cb` with 2,992,307 stereo frames matched the preceding audio reference. ADF unmodified. Approximately 14.8% of interpreter calls in this specific run were eligible; this is **not** translated-program coverage, speedup, or a full native port.

## Opt-in hybrid execution (first validated checkpoint)

`patch_musashi.py` creates a local CPU source in build/ from the exact pinned upstream m68kcpu.c and m68kconf.h, checked by SHA-256; it retains the upstream license and never modifies that checkout. `dispatch_hook.h` runs only after the actual opcode fetch inside the original execution loop. Reset cycles, STOP/HALT, IRQ entry, bus/exception handling, original saved registers and cycle budget remain with Musashi. The hook checks CPU type, trace state, pending IRQ/NMI, plain RAM ranges, PC/opcode/extension and the supported compile-time configuration. Taken DBRA still performs its real extension fetch; expired DBRA skips it. Unknown or changed words use the original handler. The generated game-specific functions and patched upstream source remain local build outputs. Normal preview builds still use unmodified Musashi.

```sh
make native-dispatch-check MUSASHI=../musashi
make native-hybrid MUSASHI=../musashi NATIVE_PROFILE=private/native-profile.log
build/native_baseline /path/to/reference.adf /path/to/private/raster-final.bin > private/native-baseline-state.log
build/native_hybrid /path/to/reference.adf /path/to/private/raster-final.bin > private/native-hybrid.log
python3 native/compare_hybrid.py private/native-baseline-state.log private/native-hybrid.log
```

Generate the private profile first as above. If changing the profile or dependency configuration, rebuild from a clean build directory. The synthetic dispatch test covers 69,600 states plus changed opcode/extension, STOP, HALT, IRQ and reset cases. The bounded game trace reached model frame 3122 with 7,155,262 native dispatches and 41,119,518 ordinary handlers. Six sampled images, all PCM checksum/counters, a rolling digest of public CPU/selected MMIO state at 3,122 frame boundaries, and final 16 MiB memory SHA-256 matched the baseline. This is not exhaustive equivalence of hidden CPU/device state, general exception correctness, all race paths, real hardware timing, or a full native recompilation.

Next: expand instruction families and basic-block recovery; strengthen differential tests and code mutation/IRQ/exception cases; run varied inputs and longer traces. Only then consider an explicitly separate hybrid GUI build. No supported speedup claim (one baseline/hybrid wall-clock pair is not a benchmark). Keep installed Preview 0.3 intact.
