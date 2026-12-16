# Monica HD Engine D26 — deterministic AUTO dispatch boundary

16 December 2026. **Experimental regression-only milestone.**
Parents: AmigaRecompKit D25 `b7e2799f6b409fa38416aa81c3de7499e3c40c14`; Lotus2Recomp D25 `d7b22907c621b815de715aac49c62c37bfde759c`.

## Scope

D26 makes the previously isolated macOS AUTO backend boundary probe a permanent part of both source-only test suites. The checked RGBA8-to-BGRA8 converter and its existing conservative fixed threshold of 4,194,304 pixels are unchanged. No production renderer, installed app, update feed, or stable branch is touched.

The fixture checks exactly below, at and above the threshold using both one-row surfaces and multi-row shapes. Each shape exercises separate, full-stride allocations; declared final-row active extents; and exact in-place conversion. Both optimized and scalar builds compare every active output byte against an independent channel-swizzle expectation and verify padding remains unchanged. The actual backend is checked: on macOS, AUTO selects vImage for disjoint complete strides at/above the threshold and a bounded NEON/scalar row path otherwise. Other platforms use the CPU row path.

The suite compiles the fixture twice normally and twice with AddressSanitizer/UndefinedBehaviorSanitizer when `MONICA_D22_SANITIZE=1`, in addition to the pre-existing D19–D25 gates. Each binary runs 18 fixture calls; across two repositories and four variants this is 144 calls. Tests use synthetic data only.

## Qualification and limitations

Use `MONICA_D22_SANITIZE=1 sh display-engine/check.sh` in AmigaRecompKit, and `MONICA_D22_SANITIZE=1 sh display-tests/check-display.sh` in Lotus2Recomp. Metal D7–D11 and the Lotus integration checks are separate gates. The fixture verifies the *current* fixed dispatch policy, not the optimal threshold, any frame-rate improvement, macOS hardware display, game playback or live frame pacing.

Next: offscreen caller qualification with truthful capacity and replayable synthetic frames, then controlled measurements before proposing a performance-policy change.
