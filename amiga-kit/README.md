# Amiga Recomp Kit 0.1 — research foundation

Portable, source-only components recovered from the Ultimate Lotus 2 research
checkpoint `0d330a5897c7bc7c03fd5b51449972ab8604c6de`. The individual hardware
models are reusable; this is **not** a cycle-accurate emulator, a game engine, or
an automatic 68000-to-native recompiler. The original Lotus 2 project remains
unchanged outside this directory.

## Components and limits

| Module | Reuse / limits |
|---|---|
| `beam_clock.h` | Approximate PAL beam timing. |
| `copper_model.h` | Copper lists, WAIT/SKIP/MOVE, DMA and interrupt state. Timing and arbitration remain approximate. |
| `blitter_subset.h`, `blitter_area.h` | Synchronous ascending-area minterms, masks, shifts, latches, modulo. No line mode, descending or area fill. |
| `ocs_snapshot.h`, `ocs_raster.h` | CPU/NEON planar decoding and per-scanline palette/pointer sampling. Restricted geometry; not word-accurate DMA. |
| `cia_input.h`, `joystick_model.h` | Digital joystick and active-low fire switches. Not a complete CIA or mouse. The Lotus racing script is deliberately excluded. |
| `ocs_bitplanes.metal`, `ocs_metal_probe.swift` | Metal compute reference for planar snapshot conversion. |
| `AmigaPresentation.swift` | Independent fixed 320×200 Metal presenter and GameController/keyboard mapping extracted from the tested preview. |
| `paula_dma.h` | New standalone four-channel DMA audio prototype, signed 8-bit samples, PAL/NTSC clocks, PCM stereo output and approximate audio interrupt events. No game integration yet. |

## Validation and integration

`make check` runs nine synthetic C groups, including the new Paula tests, without
a game disk or ROM. On Apple Silicon the OCS snapshot test additionally exercises
NEON parity. `make check-metal` builds the extracted presenter on macOS and runs
its synthetic input and Metal pixel tests. Both commands passed on Apple M1 Pro; the nine C groups also passed on Linux x86_64, including an undefined-behavior sanitizer run. See VALIDATION.md.

Each new game should have its own loader/asset adapter, CPU backend or native
translation, memory map and register dispatch. Keep original game files and
generated dumps outside public repositories. Pin the kit revision. Validate
each hardware operation against an Amiga/reference emulator, then add a
game-specific regression suite and host presentation. The kit has no dependency
on the Lotus 2 loader, input script or private disk.

### Paula host contract

1. Initialize with `paula_init(&p, PAULA_PAL_HZ, 48000)` (or NTSC).
2. Route AUDxLC/LEN/PER/VOL writes with `paula_write` using custom-register offsets.
3. Pass the effective DMACON state after SET/CLR with `paula_set_dma`.
4. Advance by **color clocks**, not CPU clocks; for the approximate PAL 68000 model,
   carry odd CPU cycles between calls and divide by two.
5. Collect stereo signed 16-bit samples via the output callback and enqueue
   them to a bounded audio buffer. OR `paula_take_irqs` into the host INTREQ.
6. Treat unsupported register writes explicitly: manual AUDxDAT, attachment,
   exact DMA timing and the analogue filter are not implemented. Start/stop,
   period clamp, word/loop latch and IRQ timing are diagnostic approximations.

References: [Amiga Hardware Reference Manual, Audio Hardware](https://amigadev.elowar.com/read/ADCD_2.1/Hardware_Manual_guide/node00D8.html),
[DMA playback](https://amigadev.elowar.com/read/ADCD_2.1/Hardware_Manual_guide/node00E0.html),
[Audio state machine](https://amigadev.elowar.com/read/ADCD_2.1/Hardware_Manual_guide/node00F2.html).
No copyrighted waveforms or game assets are included.

License: MIT, inherited from the project. Third-party dependencies and game
assets are not included. Native translation of 68000 instructions remains a
future separate project.
