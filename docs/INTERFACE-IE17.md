# Interface Engine IE17 in Ultimate Lotus 2

**Experimental integration · 15 December 2026**

This branch builds on [Progressive 0.31](../qualification/progressive-031/README.md)
and consumes AmigaRecompKit [IE17 at b78df30](https://github.com/RetroShopPT/AmigaRecompKit/commit/b78df3035f324c0bd3efddf5ecb3059da58d2653).
The private distribution, update feed and existing preferences are unchanged.

## Using the controls

Press Command-comma to open Interface Studio. The same actions are available
on Engine Dashboard. A focused shortcut opens the selected panel or a review
sheet. Closing the sheet without applying leaves the settings intact.

| Location | Controls | When the choice takes effect |
| --- | --- | --- |
| Audio → Sound | Original stereo, Spatial 3D headphones, Digital HD, Flat, Warm and Clarity, three ±12 dB bands | Select a renderer or apply the EQ in the current paused session |
| Audio → Output & latency | System default, available devices, refresh and adaptive buffer profiles | Apply to the running audio session |
| Audio → Capture | Capture up to 30 seconds, four voices, master format, optional mastering and FLAC export | Arm, return to gameplay, pause to stop, then export or discard |
| Audio → Live Studio | Metering and monitor window | Uses the same session and respects a manual pause |
| Play → Setup Wizard | Optimal Performance, Balanced, Authentic CRT, Enhanced CRT and Max Performance | Review and apply the picture profile. Relaunch for advanced renderer settings |
| Play → Max Performance | Game display, Metal texture reuse, conditional NEON, adaptive queue, real-time protection and optional Smooth Motion above 60 Hz | Opens the same review with Max Performance selected |
| CPU Engine | Timing T3, Classic RC1, Musashi 68000, experimental Musashi 68010 and 68020 | Quit and reopen after choosing a supported model |

Timing T3 remains the fresh-install default for the progressive build.
The two additional models use Musashi on the existing board. They can change
execution timing. Hybrid stays disabled in this build. The wizard changes
only host display settings and never changes the guest CPU, PAL/NTSC timing,
audio or input. A change to the original configuration or display target
invalidates a pending proposal. The requested display rate can be reduced
by the D10 governor.

## Source and build

The [manifest](../interface/IE17.sha256) pins 23 shared Swift files to a
single commit. The host retains its session callbacks, CPU launch policy,
renderer conversion and persistence. The former local audio view is removed.
The shared controls support the seven Interface Engine languages. Live model
messages, game-specific copy and the separately packaged manuals retain their
own language policies.

Start with the exact dependencies from the [0.31 procedure](../qualification/progressive-031/README.md).
Keep the existing RC6 and Timing T3 pins for the runtime. An optional
`INTERFACE_SOURCE` points to a separate AmigaRecompKit checkout containing
the IE17 commit. It allows comparison with the upstream Git objects.

```sh
make interface-ie17-check
make interface-ie17-check INTERFACE_SOURCE=/path/to/AmigaRecompKit
sh interface/validation/check_portable.sh .
make -j2 check neo68k-adapter-check pause-overlay-check preview-check
app="build/IE17/Ultimate Lotus 2.app"
preview/package-app.sh build/InteractivePreviewARK "$app" preview/Info-Hybrid.plist "" "$SPARKLE_DIR"
bin="$app/Contents/MacOS/InteractivePreview"
"$bin" --configuration-test
"$bin" --manual-reader-test
"$bin" --quick-settings-test
bash qualification/progressive-031/check-app.sh "$app" "$PRIVATE_ADF" build/IE17/races
"$bin" --realtime-display-test --max-performance --pal "$PRIVATE_ADF"
"$bin" --realtime-display-test --max-performance --pal --smooth-motion "$PRIVATE_ADF"
```

Use a private local disk for the runtime tests. The test application and
source archive contain no disk image.

## Validation on Apple M1 Pro

- All 23 files passed direct byte comparison against the pinned commit.
  A deliberately changed module and a missing module were both rejected
  in an isolated copy.
- Portable navigation and real host session tests passed, including
  distinct wizard actions, stale revisions and controller input protection.
- Native checks exercised all ten pages, dashboard shortcuts, five picture
  profiles, 32 combinations for Max Performance, CPU selection and restart
  state, Paula HD editor teardown, Metal and the host PCM queue. The manual
  viewer opened six languages. The base configuration without the optional
  ARK and NEO68K integrations also passed Swift type checking.
- Eight accelerated packaged runs covered 68010 and 68020 with Max Performance
  in PAL and forced NTSC, T3 in both standards, Classic RC1 and Musashi 68000
  in PAL. All reported zero rendering errors and zero dropped PCM frames.
  All eight stereo hashes matched the [0.31 table](../qualification/progressive-031/README.md).
- Muted runtime checks verified pause and resume, a 48 kHz stereo device
  readback without changing the system default, 766,766 captured frames,
  four aligned voices and the HRTF HQ graph.

After the accelerated runs, the dashboard copy and self-test assertions
were updated. The final build passed the native suite, manual viewer,
Quick Settings, configuration checks and the following two real-time tests
with a visible 2070 × 990 SDR window. Each exercise covered 1,120 PAL fields
with the default T3 model and Max Performance.

| Smooth Motion | Effective target | Rendered frames/s | Guest fields/s | Motion pairs |
| --- | ---: | ---: | ---: | ---: |
| Off | 120 Hz | 116.50 | 49.31 | 0 |
| On | 120 Hz | 116.70 | 50.04 | 36 |

Both runs passed pause and resume with zero render errors, audio queue
rejections or dropped PCM frames. Neither requested a reduction in refresh
rate. These are brief samples from the application counters. They establish
neither sustained throughput nor a performance advantage for interpolation.
Long sessions, physical controller navigation, audio quality and switching
physical outputs still require hands-on checks. No Sparkle update was issued.
