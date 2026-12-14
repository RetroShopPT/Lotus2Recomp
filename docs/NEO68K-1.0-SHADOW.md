# NEO68K 1.0 Performance in the Fusion CPU diagnostic

14 December 2026. Based on Lotus II 0.27 qualification commit
`0b4ec2fd3ba6ee170c77bbaf12735de0dd12b525`. The AmigaRecompKit source
tree is pinned at `929bbbae0c7be47345ca19c6be496257de6d4a45` so equivalent Git commits can be used
without changing the qualified sources.

## Scope

The opt-in test compiles a separate copy of the Fusion preview with a local
observer around its single-instruction Musashi calls. It runs the existing
PAL audio and six-image regression. Musashi remains the only CPU that
controls the game. The observer reads registers and ordinary executable
RAM, then runs the MC68000 accelerator on a detached CPU state. It never
substitutes predicted values into the preview or writes through its bus.
The packaged app, Hybrid, updater, generated game code and default Makefile
remain unchanged.

The observer compares D0–D7, A0–A6, both stack pointers, PC, SR and nominal
instruction clocks. It accounts separately for reset, interrupt or trace
boundaries, addresses outside the two direct RAM banks and unhandled
instructions. It also replays consecutive eligible steps in groups of 2–16,
checking the final state and total clocks. These windows overlap the
individual checks and must not be added to them. All mismatches fail the
test. A separate uninstrumented run supplies the baseline for byte-for-byte
comparison of the existing regression output.

## Reproduce

Use a clean kit checkout and the existing Musashi checkout at
`313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd` with its standard local objects.
Run from the Lotus II repository root.

```sh
make -f qualification/neo68k-shadow.mk neo68k-shadow-check \
  NEO_KIT=../AmigaRecompKit MUSASHI=../musashi
make -f qualification/neo68k-shadow.mk neo68k-shadow-game \
  NEO_KIT=../AmigaRecompKit MUSASHI=../musashi \
  PRIVATE_ADF=/path/to/private/reference.adf \
  RASTER_PREFIX=/path/to/private/raster-final.bin
```

The first command requires no game input. It exercises the observer on a
synthetic loop, checks the RAM guards and rejects a corrupted expected CPU
state on both replayers. The second requires the user's matching ADF and
six private raster references. The console reports aggregate counts.
The gate compares the kit checkout's Git tree with the pin. Use a clean
checkout because local edits are outside the tree hash. Set
`NEO_KIT_TREE` explicitly when testing a different research tree.
The samples exist only in process memory. The two regression reports are
compared in a temporary directory under the build folder and removed on
exit. No private inputs, traces or translated sites are distributed.

## Observed results

Apple Silicon ARM64, Apple Clang 21, `-O3`. The synthetic fixture also
passed with ASan and UBSan on the observer and CPU code, using the existing
unsanitized Musashi objects. The game fixture completed 3,122 PAL
fields with the same six image comparisons, 2,992,307 PCM frames, zero
audio drops, CPU and device checkpoint digest, custom bus and CIA digests,
and final RAM SHA-256 as the uninstrumented reference.

| Observation | Count |
| --- | ---: |
| Musashi execute calls | 48,274,781 |
| Reset / pending boundary / unmapped | 1 / 3,273 / 0 |
| Skipped by the accelerator | 15,854,965 |
| Register and clock checks | 32,416,542 (67.15% of calls) |
| Verified multi-instruction windows | 4,619,483 |
| Checked instructions inside those windows | 26,730,977 |
| State / clock / window errors | 0 / 0 / 0 |

## Detached replay measurement

A deterministic reservoir selected 1,024 dynamic windows from 4,606,019
eligible windows. Repetitions are retained. The capture requires a 512-byte
span within one bank, including space for extensions and prefetch. It
excluded 13,464 windows. Both engines replayed the same 5,697 instructions
per pass with identical final states and nominal cycle totals. Seven
trials alternated engine order. Each trial repeated the sample
128 times after warm-up.
The timer covers execution of each batch including cache lookup or explicit
bus fetches. Setup, the two cold RC1 queue fetches per window, final state
checks, display, audio and host scheduling are outside it.

| Engine | Median MIPS | Trial range |
| --- | ---: | ---: |
| 1.0 RC1, explicit bus with zero waits | 6.733 | 6.716–6.739 |
| 1.0 Performance, register blocks | 68.580 | 67.721–69.009 |

Earlier development builds produced 62.103 and 64.362 MIPS on the same
sample, with the corresponding RC1 runs at 6.067 and 6.427 MIPS. Host load
varied, so differences between builds cannot be ascribed to a single change.

These figures characterize repeated short windows in a warm workload.
The fast engine assumes pure memory and omits observable fetches. The RC1
executor models those fetches. The comparison neither predicts full-game
throughput nor measures a speedup over Hybrid or Musashi. Physical cycles,
MMIO, interrupts during execution, scheduler deadlines, a live handoff and
manual one- or two-player gameplay remain outside this qualification.

The final tree-pinned repeat used [kit commit b582c6b](https://github.com/RetroShopPT/AmigaRecompKit/commit/b582c6bf9940659dd564656ac99a403dd82d1de3).
The same PAL totals and all parity checks passed. The RC1 median was
6.559 MIPS (6.485–6.610), and the block median was 67.166 MIPS
(66.431–67.954) on the same detached sample.
