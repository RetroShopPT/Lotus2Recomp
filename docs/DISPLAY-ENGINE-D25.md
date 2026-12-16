# Monica HD Engine D25 — asymmetric guarded surface qualification

16 December 2026. Experimental regression-only milestone.
Parents: AmigaRecompKit D24 8a197026927908291c705dd608563d6e0b459be6;
Lotus2Recomp D24 b5b995c363b7a50d97b8ac30342d6f922303beca.

D24 guarded full-stride aliasing. D25 extends the existing D23 macOS
protected-page fixture to independently padded source and destination
surfaces. It does not modify the converter or live renderer.

The matrix crosses 12 widths, three heights, six ordered pairs of
different padding sizes (0, 5, 16 bytes), and four combinations of
active-span-only/full-stride allocation: 864 layouts. Each layout
tests all three requested backends (NEON/scalar, vImage, auto), a
successful conversion and two independent one-byte-short length
declarations: 7,776 calls per test binary. Source pages are read-only,
both allocations end immediately before an inaccessible guard page,
and a separate explicit channel-permutation reference checks all
destination bytes, including padding. Failure must preserve the
destination and actual-backend output. The bounded row backend is
required if either final stride is incomplete. Fully allocated
surfaces may legitimately fall back if vImage rejects the layout.

Run the existing display-engine/check.sh or display-tests/check-display.sh
on macOS, with MONICA_D22_SANITIZE=1 for the normal and scalar
ASan/UBSan variants. D23 symmetric/4K, D22 fuzz and D24 alias checks
remain in the suite. No physical display, actual game, audio latency,
or performance gain is asserted. This tests valid declared memory
extent, not arbitrary forged pointers or concurrent mutation.

Next: distinguish actual backend selection at the auto-selection
threshold using synthetic disjoint fully allocated surfaces, then
assess a dedicated offscreen integration caller separately.

## Apple Silicon qualification — 16 December 2026

Both complete regression commands exited 0 on the MacBook Pro ARM64.
The D25 fixture passed four variants per repository (NEON, forced scalar,
and both variants with ASan/UBSan): 31,104 calls per repository,
62,208 across both mirrored test suites. The kit Metal D7–D11 suite
and the Lotus linked preview-check passed, including synthetic Metal,
configuration, offline PCM and HID checks. No application was installed
or update feed changed. A compiler deprecation warning was observed in
the existing audio code; no new renderer behavior is claimed.
