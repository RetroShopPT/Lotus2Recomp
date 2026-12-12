# AOT 68000 research (shadow execution)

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

Next: build a safe opt-in execution dispatcher with explicit reset/STOP/HALT, interrupt, exception and fetch-state contracts; compare full state and AV against reference before allowing translated instructions to replace interpreter calls. Then expand the subset and build control-flow/basic-block recovery. Keep the 0.3 preview unchanged until validated.
