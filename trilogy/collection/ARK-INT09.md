# INT-09 — continuous reference preview and shared stereo transport

14 December 2026. This is a development qualification, not a distributed release. Collection base INT-08 `794fa282c3f83ecbf07a683a611031d1e66a4c56`, merged with MG-03B live preview `6024a6922fa3c6c018365d7a329687b3f01cd7ef`. Shared kit source pin `06b331cbbcc6be3c9149feec2c6f81f94a6dac14`. Musashi remains pinned to `313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd`.

The collection retains the shared native Session Engine, its worker generation checks and separate Original media barriers. The MG-03B window supplies the existing main-thread two-port keyboard snapshot and one-outstanding-request nominal PAL scheduling. No catch-up queue. Pause, focus loss and help clear the keyboard state. The live path now consumes each valid raster through the actual shared Metal zero-effect pass, retrieves its verified readback on the worker queue, and displays the result through the existing AppKit NSImage view. This is continuous reference preview, not continuous Metal drawable scanout. Audio is rendered offline through the existing INT-08 consumer.

## Reproduce

```sh
sh trilogy/collection/check-ark.sh /path/to/AmigaRecompKit \
  /path/to/musashi /private/authorized-reference.adf \
  /path/to/private/Manuals
```

Use the seven existing private manual editions 0.1.3 with the native package builder and `--ark-source`. This developer supplement is English-only. No original game resources or private translations are committed.

## Native results

M1 Pro / macOS 27.3. The four reference sessions repeated INT-08 parity: PAL and NTSC twice, 1280 fields each, 418 exact GPU images, 4499796 exact guest PCM frames, zero normalized sample error and no pending GPU work on retirement. The actual AppKit timer path also reached boot field 1280, paused at 1380, remained frozen with neutral keyboard input, resumed to 1400 and stopped. During the live requests 115015 guest PCM frames were received. Across boot and live preview the retired media consumer verified 229 Metal images and 1341842 guest PCM frames with zero normalized sample error and 110 separately counted offline padding frames. All drain proofs passed.

Local 0.1.3 internal qualification package compiled and strict deep ad-hoc signature verification passed. Seven eight-chapter manual editions, search, render, preferences, fallback, existing protocol and lifecycle tests passed. Existing linker alignment and Apple SDK deprecation warnings remain.

The new kit stereo SPSC queue and AVAudioSourceNode graph have separately passed offline and concurrent tests. They are not the collection playback path at this checkpoint. The collection has no physical audio output, live drawable presentation, physical controller or force-feedback device. There is no measured sustained display rate, physical latency or full manual two-player race claim. Lotus I and III remain unavailable. Existing app, main and update feed remain unchanged.
