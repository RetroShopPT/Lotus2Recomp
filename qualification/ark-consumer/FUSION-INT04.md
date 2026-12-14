# ARK INT-04 — Lotus II Fusion audio and IE06 qualification

14 December 2026. Development-only source integration, not a distributed app or updater change.

- Original consumer: `ac024f15ff40f95437858ee1e5af8715a4ce1686`.
- IE06 frontend merged from `b844f4a93ed2abb89deffd8098ff346cce5a8610`, retaining D9 and the scoped dashboard/overlay adapter.
- Qualified AmigaRecompKit code: `2e80ca8fe863de18372a0c2839ec409ed650b7e7` (R13 research, Paula HD 0.9, Controller Dev 7, IE06).
- Musashi: `313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd`.

## Build and reproduction

On Apple Silicon, use clean pinned source checkouts and the prebuilt Musashi dependency. Supply the authorized local native profile and game fixture yourself. Do not copy or commit either file or package the game.

```sh
sh qualification/ark-consumer/check-fusion.sh /path/to/AmigaRecompKit \
  /path/to/musashi /private/native-profile.log
sh qualification/ark-consumer/check.sh build/ark-consumer /private/reference.adf
DYLD_FRAMEWORK_PATH="$HOME/Library/CodexBuilds/Dependencies/Sparkle-2.10.1" \
  build/ark-fusion/InteractivePreviewHybrid /private/reference.adf \
  --race-smoke-test --pal
```

Repeat the last command with `--ntsc-force`. The ARK qualification target is deliberately limited to existing local self-tests and accelerated race smoke tests with an explicit fixture. It refuses package targets; the installed app and its update feed are not changed. The qualification executable uses an isolated preferences identity. It does not activate the physical audio device during the accelerated race.

The wrapper builds the CMake consumer first, then links the same compiled Original-mode Paula libraries into the actual Hybrid AppKit frontend. The include overlay has priority: only beam and Paula are replaced by the corresponding kit headers. All other hardware headers remain those of the Lotus adapter. The bridge flushes before drain, rejects failure, and is detached on the serialized worker at the successful final test boundary. Do not treat this smoke-test shutdown as a general reusable game-session lifecycle.

## Observed results

MacBook Pro M1 Pro, arm64, macOS 27.3. The final private AOT header has 8,725 sites and compares byte-for-byte with the previously qualified IE06 reference. An initial build selected a different profile and is not the final comparison. A header include-order collision was corrected before the final build. Native preview-hybrid-check passed, including configuration, scoped OSD, D9 Metal, offline audio, and HID self-tests. Existing AVAudioEngine deprecation and linker alignment warnings remain.

The separate compatibility-core comparison was repeated with Paula HD 0.9: four private runs to 3,128 fields (PAL/NTSC reference/shared); timing, full emitted PCM hash, sampled raster hash, checkpoint/MMIO/CIA hashes and final RAM SHA-256 summaries matched within each mode. PAL 2,998,058 and NTSC 2,500,131 output frames; no drops.

The actual graphical Hybrid frontend was run twice per timing mode, first the IE06 reference, then the shared ARK qualification executable. All four accelerated race runs completed successfully. The shared consumer explicitly drained and detached in both modes.

| Mode | Guest fields | Valid fields | PCM frames | Drops | Native dispatches / fetched |
| --- | ---: | ---: | ---: | ---: | ---: |
| PAL | 3128 | 2008 | 2998058 | 0 | 48369142 / 48369906 |
| NTSC | 3600 | 2266 | 2877389 | 0 | 46248738 / 46249614 |

All compared deterministic GUI counters (including input mask, prompt, nonzero samples, errors and dispatch counts) matched. This is separate from the C compatibility-core hash test; no claim of bitwise Hybrid trace equality or sustained real-time performance.

## Open gates

The game still uses the existing Hybrid dispatcher and game-owned scheduler. R13 is a separate research executor. IE06 is connected, but Dev 7 analogue input, HRTF playback and enhanced audio modes, physical controllers, complete session teardown/relaunch, save-state/trainer features, multilingual manual integration into this combined candidate, and real-time two-player qualification remain separate work. The accelerated tests neither open a physical audio output nor establish display scanout latency. No new release or parallel distributed edition is created.
