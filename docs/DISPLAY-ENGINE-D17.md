# Monica HD Engine D17 — CRT surface candidate

D17 retains all D16 monitor models, the logo, profile identifiers, persistence and mask pitch. Four optional adjustments are available in CRT monitors (Command-G), via Surface:

- Highlight bloom: a bounded four-tap source-neighbour highlight diffusion in approximate linear light. It is an extra local effect, not the existing D7 separable postprocess bloom.
- Glass reflection: a subtle simulated faceplate highlight in viewport coordinates with no change to curvature or input.
- Beam shaping: adjusts the scanline profile; the Classic Monitor beam responds to luminance. Requires active scanlines.
- Mask softness: a bounded four-neighbour physical-pixel filter on an active custom mask; no mask changes when disabled.

The Tube page retains curvature, RGB convergence and phosphor half-life. The two pages share a single draft; Zero effects clears both, keeping the mask selection. Old settings decode unchanged, all four new values default to zero, and no new shader samples occur at zero. Presets retain their original D16 appearance. Apply changes only the display settings.

MetalFX Spatial remains an exclusive synthetic scaling comparison, not a simultaneous CRT/HDR renderer. The scaler cache now keys input and output dimensions and reuses the private destination on sequential completed commands. Native SDR/EDR render routes share the surface effects. Existing EDR tone mapping and headroom caps are retained; this is not a new HDR mastering pipeline. Studio preview remains SDR.

Qualification uses original generated charts and texture fixtures, not game data. D16 remains available at its original revision. No automatic update feed is changed. Optical appearance on an external HDR display and in a live game remains to be checked.

## Integration baseline

AmigaRecompKit D16: 3f321b1759a76ed3f4b41645665968ec1ceb4888.
Lotus2Recomp automatic-controller follow-up: ea9813e7e3826d55080d8dd4b1c6d4647381d127 (local 0.39 hotfix, worktree 0.40).
The D17 candidate retains bundle version 0.39/39 like the controller hotfix rather than creating a Sparkle release. It is staged separately and does not replace the installed app. CPU, guest timing, chipset, audio, input and update dependencies are unchanged.

## Mac qualification — 2026-12-15

- Apple Silicon native Studio test: four individually visible surface effects, zero bypass, D16 JSON migration, gallery actions, motion and mask tests passed.
- Native MetalFX Spatial: three generated signals at 512×320 and 1024×640 passed.
- Kit full Metal/portable/NEON D7–D11 suite passed. Host display, OCS Metal and full preview-check passed, including the configuration round-trip for all D17 controls.
- D17 direct and reference EDR: 1,228,800 channel comparisons, maximum linear error 0.004638672 (tolerance 0.012). Offscreen verification only.
- Standalone D17 self-test and local ad-hoc signing passed. The Lotus package has six offline manuals; native reader checks passed for all six languages.
- An initial direct launch with an incorrect manual-test flag entered normal startup and stopped with an AVFAudio exception (player did not see an I/O cycle). The correct manual-reader test passed. The offline audio regression passed, but normal interactive gameplay/audio is not qualified. Do not promote this candidate to the update feed.
