# Display Engine D12 — direct EDR and presentation evidence

Opt-in LOTUS_D12_DIRECT_EDR=1. The OCS renderer uses a fused RGBA16Float
fragment path only for EDR without bloom, with the original opaque-black
clear and a qualified direct pipeline. The same CRT/spatial/motion shader
is shared by SDR and EDR. Quantize to BGRA8-equivalent precision before
linear-light conversion and highlight expansion; rounding/compiler
variation means not bit-identical. Bloom, nonblack clear or unavailable
pipeline retains the existing two-pass path. No guest timing change.

M1 Pro: 29,491,200 channel comparisons across six spatial filters/four CRT
modes, maximum absolute linear error 0.0078125 (gate 0.012). Bloom and
nonblack clear fallback passed. Paired offscreen GPU medians reference/direct
at 960x600 0.1124/0.0647 ms and 1920x1200 0.2261/0.1640 ms; second run
0.1013/0.0627 and 0.2205/0.1619 ms. No claim of whole-game speedup.

D12 presentation probe: same small visible window and OCS scene, each
mode in its own sequential four-second run, requested 120 Hz, depth two.
SDR 402/402 valid callbacks, EDR reference 389/389, direct 384/384; all
100% timestamp coverage and recent p50/p95 8.33/8.33 ms. Late gaps 3/7/9;
zero render errors. Short synthetic tests, not sustained physical gameplay
qualification. Missing timestamps seen in D11 are not inherent to EDR in
this probe; cause in the full app remains unresolved. Direct EDR defaults off.

Run make display-ocs-metal-check and display-d12-presentation-probe.
The reusable renderer remains a pinned source for host consumers.
