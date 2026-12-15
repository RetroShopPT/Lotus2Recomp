# NEO68K 68000 Timing T3 for Progressive 0.30

## Launch behavior

The progressive build selects the serialized MC68000 profile
`NEO_BCPU_PROFILE_TIMING_T3` on a fresh machine. The old Classic RC1
profile uses the same pinned CPU library. Musashi remains the compatibility
option. Hybrid/AOT is excluded from this package.

The first normal launch records `LotusCPU.TimingT3Default.030` separately
from settings backups. It changes the CPU field once, keeping the other
preferences. Later CPU changes survive restarts. Interface Studio shows
the active CPU and the pending choice separately. A reset to defaults
also selects T3. The command-line switches are `--cpu-t3`, `--cpu-rc1`
and `--cpu-musashi`. The app rejects conflicting switches.

Automated runs ignore saved CPU preferences and do not write the migration
marker. The worker checks the profile inside the initialized C core and
reports the retired instruction count. A fault never triggers replay on
another backend.

## Timing contract and limits

The CPU measures time in quarter clocks. For T3, a transfer completing at
the Copper deadline sees the current MMIO timestamp and takes effect
before the coincident host event. The host then advances the chipset
calendar, schedules its next deadline and delivers the IRQ level. RC1
keeps its previous ordering.

Only a qualified odd access can hand off to the T3 vector 3 sequencer.
It keeps completed writes and commits the partial address-register changes
once. A second fault, an unsupported instruction or a hardware bus error
stops execution. No new TAS ownership or peripheral RESET behavior is
assumed. Loader services remain title-specific, with the CPU idle at a
validated boundary.

The existing Lotus raster, Copper, blitter and Paula models remain in
place. The standalone kit's DMA calendar requires a board-specific grant
schedule. The app does not infer a schedule from the observed image.
The software reference and host tests cannot establish exact pin timing,
full DMA contention, physical interrupt sampling, VPA/E-clock behavior
or sustained real-time performance on a specific machine.

## Reproduction on Apple Silicon

Use clean local checkouts. Supply absolute paths to the following inputs.

| Variable | Checkout or directory |
| --- | --- |
| NEO68K_SOURCE | [AmigaRecompKit Timing T3](https://github.com/RetroShopPT/AmigaRecompKit/tree/66ef6eafeb176867a41f04e2408c221c3776b43d) |
| ARK_SOURCE | [AmigaRecompKit audio RC6](https://github.com/RetroShopPT/AmigaRecompKit/tree/ff52214cf538e20d31f537605d8788b360c00b58) |
| MUSASHI | Musashi 313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd, built objects |
| SPARKLE_DIR | Sparkle 2.10.1 macOS distribution |
| LOTUS_MANUAL_TRANSLATIONS_DIR | Private 0.30 manual sources, optional for English-only builds |

```sh
make neo68k-adapter-check pause-overlay-check preview-check
python3 docs/manual/test_manual.py
make neo68k-boot-check PRIVATE_ADF="$LOCAL_DISK"
preview/package-app.sh build/InteractivePreviewARK "build/Ultimate Lotus 2.app" preview/Info-Hybrid.plist "" "$SPARKLE_DIR"
"build/Ultimate Lotus 2.app/Contents/MacOS/InteractivePreview" --manual-reader-test
qualification/neo68k-t3/check-app.sh "build/Ultimate Lotus 2.app" "$LOCAL_DISK" build/races
```

The boot check supplies the local reference only to the test process.
It requires identical counters, program counter and stereo PCM digest
when stepping one and two fields at a time for 600 fields in each mode.
The synthetic cases exercise the profile lock, deadline ordering, an
IRQ3 autovector with a six-byte frame and a vector 3 fault with a
fourteen-byte frame. The packaged checks require nonzero instruction
retirements, visible output, control inputs, an actual race prompt and a
drained PCM queue. Compatibility checks pin the earlier PAL audio hashes.

For the private release include the five license notices before the final
ad hoc signature. Keep the existing progressive identifier and the
Keychain signing account. Stage the signed application archive and the
signed feed in a separate directory. Verify discovery, installation on
quit, code signature, binary equality and manual manifest on a disposable
0.29 copy before replacing the private feed. Never include a disk image,
game-derived AOT output or signing keys in the archive.

## Results on Apple Silicon, 2026-12-15

All 58 portable kit tests and the four local adapter cases passed.
With the [pinned reference data](https://github.com/SingleStepTests/m68000/tree/64b253116a3de04aaac4346c43680960dc9b67e5),
the kit's T3 auditor matched all 127 files both continuously and with
a deadline every quarter clock. Each run covered 239,312 retirements,
21,352 short exceptions, 55,606 address-error sequences and 1,230 STOP
cases. This is a software comparison. The UI test used isolated settings
to check installation, migration from the earlier RC1 marker, subsequent
choices, disabled profiles and resets.

| Packaged run | Fields | Valid images | Retired by NEO68K | Stereo frames | PCM hash |
| --- | ---: | ---: | ---: | ---: | --- |
| Default PAL | 3,128 | 1,997 | 47,929,188 | 2,998,058 | 551daf8fcc904c53 |
| Default NTSC Force | 3,600 | 2,254 | 45,820,170 | 2,877,389 | 683a5d13a90656c9 |
| Classic RC1 PAL | 3,128 | 2,005 | 48,172,120 | 2,998,058 | 9cc597dd54302633 |
| Musashi PAL | 3,128 | 2,008 | 0 | 2,998,058 | 1d55728b099dbb93 |

Every run reached the race prompt, exercised all five input bits, drained
the audio queue and recorded zero rendering errors or dropped PCM frames.
The two compatibility hashes match 0.29. T3 differs from both. The T3
pause run froze the field, flushed queued audio and resumed through
1,120 fields with zero rejected buffers. Both boot step sizes agreed
through field 600 in PAL and NTSC. These tests do not establish physical
timing, subjective audio quality or two-player gameplay.

The native checks and all six offline WebKit manual tests passed.
A disposable 0.29 copy detected build 30 through Sparkle, downloaded it
and installed it on quit. The installed signature, executable, manual
manifest and CPU preference checks passed. The signed feed embeds its
notes and uses a relative URL for the local server's dynamic port.
The original 0.29 copy was left unchanged.

| Artifact | SHA-256 |
| --- | --- |
| App-only ZIP | b7613283148c87dfd71a5f627084a45cff0901530cb2a120a05ebe197d656982 |
| Signed feed | e6cde3303adce268902e9a833faf4709ad1461a9fd27f66919fc52b33a3377d0 |
