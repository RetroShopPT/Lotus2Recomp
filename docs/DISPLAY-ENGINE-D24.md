# Monica HD Engine D24 — full-stride alias guard

16 December 2026. **Experimental CPU converter correction**, based on
AmigaRecompKit D23 (8f29d64c5f07959b4830bfd13a1b680ecb4de218) and
Lotus2Recomp D23 (87b6e735c8b044c67e1cc2294bdc41f1f5106700).

## Problem and correction

The checked adapter rejects intersecting active spans, including the
padding between rows. D23 also required sufficient allocation length for
the final stride before invoking Accelerate. However, two disjoint active
spans can still have intersecting full-stride extents when final-row
padding is shared. D23 could therefore select vImage for a pair of views
whose complete row-strided extents overlap. The new regression reproduced
this backend-selection defect on macOS (assertion exit 134); it did not
demonstrate actual pixel corruption.

D24 checks full-stride lengths, PTRDIFF_MAX, address wrapping and aliasing
before using vImage. If the active spans are disjoint but the full-stride
extents intersect, it keeps the bounded CPU row path. The earlier overlap
rejection and exact in-place rules remain unchanged. No copying or new
allocation is introduced. Normal non-overlapping full strides remain
eligible for vImage.

## Qualification

The new fixture exercises 102 cases: both address orders, gaps of 0–16
bytes between active spans, and all three requested backend modes.
It compares the entire backing allocation against the scalar reference
and checks backend selection. Adjacent full-stride views are still
eligible for forced vImage on macOS. The D19–D23 tests remain in the
normal regression gate.

## Scope

No game render path, CPU engine, installed app, update feed or stable
branch is changed. This is a conservative safety correction, not a
claim of higher FPS or lower latency. Physical display, live audio and
end-to-end gameplay remain outside the test scope.

## Verified qualification — 16 December 2026

On MacBookPro.Home (Apple Silicon), both repository regression commands
completed with exit code 0. The kit ran the native Metal and D7–D11
checks with MONICA_D22_SANITIZE=1; the host ran display-engine-check and
preview-check, including linked Metal/EDR, offline audio and HID fixtures.
The 102 new D24 alias/adjacency cases passed in both ordinary native and
forced-scalar binaries in each repository. The identical D24 test was
also compiled directly with ASan/UBSan for each CPU variant; both exited
0. D22 deterministic fuzz and D23 protected-page regressions passed.
A nonfatal CoreGraphics PDF diagnostic appeared in the host suite;
physical gameplay, display, live audio and peripherals were not tested.
No application or update feed was installed or changed.

Next: extend asymmetric source/destination stride coverage and verify
full-span boundary behavior without enabling any new live render path.
