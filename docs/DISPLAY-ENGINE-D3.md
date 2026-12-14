# Display Engine D3 — experimental source checkpoint

D3 extends the INT-01/SAGA R4/Display D1/D2 candidate on the original Lotus2Recomp 0.26 base. It is not a release or a replacement for the stable application. All changes to appearance are opt-in. The legacy 320×200 OCS presentation and guest timing are unchanged by D3.

## CRT profiles

CRT Studio includes Save Current Profile, Load Profile and Delete Profile. The local configuration stores up to 16 user-named profiles. Duplicate names are rejected case-insensitively; save never overwrites an existing preset silently. Each profile snapshots picture mode, CRT intensity, mask/pitch/strength/compensation, aspect, scaling, soft sampling, tone and edge filters. CPU, guest timing, screen refresh, interpolation, audio, input, diagnostics, texture reuse and Metal queue preferences are excluded. Existing preferences migrate without selecting a preset; malformed entries are isolated.

## RTG presenter

`RTGSurfaceLayout` accepts RGBA surfaces of 1–4096 pixels per dimension, a four-byte aligned stride and at most 64 MiB per surface. `RTGPresenter` accepts a caller-owned Metal command buffer and a distinct RGBA8 texture, renders to a BGRA8 render target, and reuses the established CRT shader and mask library. CPU upload is optional; a SAGA GPU decoder may encode into the same command buffer before the presenter, without CPU readback. The source and target must not alias; the caller owns ordering, resource lifetime and immutability until completion. The RTG path has no interpolation in D3, no guest RTG mode driver, no 4K native Lotus render, and no automatic activation in the game. Existing OCS smooth motion remains independent.

## Qualification

- `make display-engine-check` — portable model tests and Swift syntax parse.
- `make display-rtg-metal-check` — macOS-only hardware parity harness. Five sizes including odd dimensions and 720p, padded CPU upload and SAGA GPU decode-to-render, integer scale and black borders; verifies all output pixels via readback **only in tests**.
- `make saga-r4-check` — previous SAGA portable tests.
- On macOS also run `make preview-hybrid-check` and a private 1P/2P replay. Validate AppKit layout and Save/Load/Delete interactions.

Linux portable tests passed; Apple Metal/AppKit SDK type checking, GPU execution, hardware performance, installed application, real gameplay and native NEON qualification remain pending. No proprietary game data, ROM, ADF, private trace or release binaries are included. Keep this branch isolated until qualification is complete.
