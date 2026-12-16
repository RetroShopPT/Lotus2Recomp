# CPU Lab 08 — precise Moira clock callback IRQ probe

Original standalone NOP stream, no game assets. The precise Moira sync
callback advances its clock one cycle at a time and asserts IPL3 at offsets
1 through 16 after reset and SR initialization. This is a software callback
experiment, not a physical pin or bus trace. No Musashi or NEO68000 comparison
is made in this milestone. The fixture checks the requested assertion cycle,
IRQ handler PC and six-byte stack frame size.

Observed entry cycles relative to the starting clock:
1–2: 48; 3–6: 52; 7–10: 56; 11–14: 60; 15–16: 64.
Saved PCs respectively 0x1002, 0x1004, 0x1006, 0x1008, 0x100a.
These are observations of the pinned Moira revision
990e3d574a12bfed5d8c8a7868ca9afb371a2824, not hardware correctness claims.

Run make cpu-lab-irq-poll-check with MOIRA_DIR and MOIRA_PRECISE_LIB
as documented in C05. Next: independently compare the same schedule with
NEO68000 T3 and validate the actual IPL sampling phase. Production untouched.
