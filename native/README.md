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

## Expanded subset and local GUI milestone (0.4)

This supersedes the initial coverage figures above, which remain historical. The emitter now handles register MOVE, CLR/NEG/NOT/SWAP/EXT, register OR/AND/EOR/ADD/SUB/CMP, all four register shift/rotate families with immediate or register counts, and supported BRA/Bcc short/word forms. BSR, odd branches, self-BRA fast path, memory operands and unimplemented instruction families fall back. The pinned fetch hook preserves taken extension-word reads and original cycle accounting. No fused basic blocks are implemented.

Synthetic tests: 2,899 generated sites, 869,700 executions in each of reference comparison and live dispatcher, plus mutation/STOP/HALT/IRQ/reset cases. Fresh private profile: 2,876 sites, 23,567,795 eligible; shadow mismatches zero. Live regression 23,567,795 native out of 48,274,780 fetched instructions (48.82%), exact previous 3,122-checkpoint digest, RAM SHA-256, 6 raster images and PCM checksum. Make the expanded local profile as described above before building. Use the same profile for the private hybrid binary. A single measured 15.76-second hybrid trace is not a benchmark.

Separate local GUI build: `make preview-hybrid-check preview-hybrid-app MUSASHI=../musashi NATIVE_PROFILE=private/native-profile.log`. Compiles the same Metal/CRT/HID/AVAudioEngine host as 0.3, with a different bundle ID, native instruction count/status and opt-in CPU object. Local generated code and the hybrid executable are private. The 0.3 build remains standard Musashi. The reusable kit contains generic semantics/emitter/test only; no Lotus memory map, patch or generated functions. Next: broaden address-register and memory operand semantics, validate basic blocks and diverse race paths, then compare actual performance and fidelity against reference.

## Address registers and guarded RAM transfers — synthetic checkpoint

The next experimental subset adds MOVE/MOVEA using Dn/An and supported ordinary-memory operands (indirect, postincrement, predecrement, displacement, brief index, absolute short, PC-relative and byte/word immediate). At most one extension word is accepted; unsupported encodings retain the original interpreter. Address operations include LEA and selected ADDQ/SUBQ/ADDA/SUBA/CMPA forms. The state now includes A0-A7. Address calculation and any single destination write are staged; before accessing data, the dispatcher checks both operands against the local plain-RAM map and alignment. MMIO and out-of-range/unaligned accesses fall back. The original bus callbacks and long predecrement word order are retained. The generic semantics depend on caller-provided eligibility/read/fetch callbacks; the game-specific dispatcher owns the RAM map.

Synthetic checkpoint: 4,306 sites × 300 states = 1,291,800 cases passed both interpreter differential testing and actual generated dispatch, with D/A registers, SR/PC, cycles and staged destination values checked. This does not yet qualify the expanded subset against the real-game AV/state trace. Keep using installed 0.4 until the next validation milestone. No fused blocks implemented.

### Real-game qualification of the effective-address subset (0.5)

The bounded reference trajectory yields 5,743 candidate sites and 32,086,199 eligible instructions before data-address checks. Shadow validation checked 31,205,894 successful candidates, rejected 880,305 by RAM/alignment checks, and found zero mismatches. Live hybrid dispatched 31,205,894 of 48,274,780 fetched instructions (64.64%); the same 880,305 rejected candidates fall back to Musashi. Register/MMIO checkpoint digest, RAM SHA-256, six images and PCM checksum exactly match the earlier interpreted reference. This is limited to the validated trajectory and is not hardware timing or full-state proof. 0.5 GUI is a separate private build, retaining 0.4. Next: more effective-address forms, immediate long and two-extension instructions, memory ALU, tested basic blocks and diverse/longer trajectories.

## Guarded memory ALU (0.6)

Memory TST, OR/AND/ADD/SUB/CMP EA-to-Dn, OR/AND/ADD/SUB/EOR Dn-to-EA, with a maximum of one extension word. Dn-to-EA stages one RAM write; odd and out-of-range destinations use the pinned interpreter. Byte/word immediate EA source forms are supported; long immediate and absolute long remain excluded. All 5,394 synthetic sites x 300 states passed both differential and native dispatcher tests, including two new explicit rejected RMW cases. All nine hardware test groups passed. The private real-game profile/shadow/live regression validated 35,507,811 native dispatches (73.55% of 48,274,780 fetches) with zero shadow mismatches and exact AV/state comparison. Next: multiple extension words, additional ALU/immediate families, actual basic blocks and diverse trajectories.

The separate local 0.6 GUI passed keyboard, Metal/CRT (307,200 BGRA pixels), AVAudioEngine offline and classic HID synthetic checks. Accelerated race smoke reached model frame 3128 with 392 presentations, 35,563,038 native of 48,369,906 fetched and zero Metal errors or core PCM drops. Muted audio GUI smoke reached frame 1120, 1,120 presentations, no drops/rejections, and explicit pause/flush. Prior 0.5 app remains installed; manual physical race, sound fidelity, hardware timing and sustained performance remain unverified.

## Long operands and multiple extensions (0.7)

The numeric extension key expands to 64 bits, packing up to four 16-bit words in fetch order (previous zero/one-word keys remain compatible). MOVE/MOVEA accept independent source/destination extensions, including absolute-long and immediate-long; LEA and appropriate memory ALU accept long addresses/operands. Actual 16/32-bit operand fetch callbacks and staged write ordering remain intact. Guard the entire instruction span in one plain RAM window before peeking. Four synthetic mutations of a single four-extension instruction independently forced interpreter fallback, with exact destination data, PC, SR and cycle counts. The reset observer now explicitly records and excludes the initial reset-only call; the first shadow attempt reported one mismatch caused by comparing 40 reset cycles with an unfetched instruction. The rerun matched 35,847,686 candidates with zero divergences. 5,855 sites, 1,756,500 executions per synthetic mode PASS. The real trace used 74.26% native dispatches, all reference AV/state checks identical. Next: immediate ALU families, more address arithmetic, basic-block recovery and multi-trajectory validation.

Separate local 0.7 Hybrid app passed keyboard, Metal/CRT (307,200 BGRA pixels), AVAudioEngine offline and classic HID tests. Accelerated race smoke reached frame 3128 with 392 presentations, 35,900,897 native / 48,369,906 fetched and zero Metal errors or core PCM drops. Muted audio GUI smoke reached frame 1120, 1,120 presentations, no drops/rejections, and explicit pause/flush. Prior 0.6 remains installed. Real-world manual race, physical input, audible fidelity, precise chipset timing, sustained performance and full native recompilation remain unverified.

## Immediate ALU and guarded memory unary/quick arithmetic (0.8)

ORI, ANDI, SUBI, ADDI, EORI and CMPI accept registers and eligible ordinary RAM; ADDA/SUBA/CMPA add memory and immediate source addressing; CLR/NEG/NOT/ADDQ/SUBQ add guarded memory destinations. CCR/SR special encodings and illegal effective addresses remain excluded. Fetch order, 68000 flags, cycles, address updates and staged writes are preserved. 8,234 sites × 300 states = 2,470,200 semantic comparisons and live dispatcher executions in each mode PASS. Private profile 7,736 candidate sites, 40,192,443 eligible; shadow checked 38,563,845, zero mismatches, 1,628,598 guard skips. Live 38,563,845 / 48,274,780 fetched (79.88%), 558 lookup misses, six images, PCM and full final RAM digest identical. Added private observational opcode histogram to prioritize additional families such as ADDX/SUBX, condition operations, stack/control flow, and shifts. Counts are not an exhaustive live fallback classification. Next: extend arithmetic and control flow with dedicated flag, stack, exception and fetch regression cases; actual basic blocks and diverse longer trajectories.

The local 0.8 bundle passed keyboard, Metal/CRT, offline AVAudioEngine and classic HID self-tests and signature verification. GUI smoke and manual play validation of 0.8 are pending; the running 0.7 was left undisturbed.

## Extend arithmetic and NOP (0.9)

The ADDX/SUBX register and ordinary-RAM predecrement forms use a wide intermediate, carry/borrow input X, and cumulative Z. Source predecrement precedes destination predecrement even with the same An; A7 byte operations use two-byte adjustment. Both addresses are checked before reads and the destination store is staged. NEGX supports legal register and guarded memory addressing. NOP preserves registers and flags and advances PC by two. Synthetic suites: 9,078 sites x 300 states, 2,723,400 comparisons in each mode PASS, with nine hardware groups PASS. Profile 7,794 sites, 46,852,012 eligible; shadow checked 45,223,414, zero mismatches; guard skips 1,628,598. Live 45,223,414/48,274,780 fetched (93.68%), 558 lookup misses, 3,051,366 interpreted, including 3,796,529 native ADDX/SUBX and 2,863,040 native NOP executions. NEGX is synthetically validated but not observed in this trace. All six images, preview and PCM/channel statistics, CPU/MMIO checkpoint digest and final RAM SHA-256 match. A comparison-script prefix mistake was corrected by comparing all non-dispatch output lines exactly. No speedup claim; next: stack/control flow, bit instructions, shifts and remaining families, basic blocks, diverse trajectories.

Local 0.9 application passed keyboard, Metal/CRT, offline AVAudioEngine, classic HID and signing checks. Separate GUI/manual validation is pending; prior versions remain installed.
