# Display Studio D16 on Progressive 0.29

Experimental display integration, 15 December 2026. Host parent [D15](https://github.com/RetroShopPT/Lotus2Recomp/commit/7c840783944df68af85837b1ded4c5a90589f9c5). Pinned shared [AmigaRecompKit revision b917bbc21bb17cc9fa5b21c5fda8677c811993aa](https://github.com/RetroShopPT/AmigaRecompKit/commit/b917bbc21bb17cc9fa5b21c5fda8677c811993aa). The [engine notes](https://github.com/RetroShopPT/AmigaRecompKit/blob/b917bbc21bb17cc9fa5b21c5fda8677c811993aa/display-engine/D16.md) give exact preset values, shader order, resource bounds and a standalone sample.

## Try it

Pause the preview. From Display or CRT Studio, open Display Studio with Shift-Command-D. Press Command-G and select Arcade. Drag the divider to compare the scanlines and mask with the saved picture. Zoom and pan a corner to check curvature. Try the Test card to inspect color edges. Positive Red shift and Blue shift move the corresponding channel to the right of green.

Choose Long glow and Motion test. Compare the bright points, then lower Phosphor half-life from 85 ms to zero. A static image gives little evidence of this effect. Pause freezes the test signal. Zero effects clears curvature, both shifts and persistence while retaining the mask. Revert restores the original profile. Apply commits the picture fields only.

## Implementation boundary

- The six thumbnails are local Metal renders of Sunset. The selectable families are Broadcast, Home RGB, Triad TV, Arcade, VGA and Long glow. These are artistic presets without a measured monitor match.
- `MonitorGallery.swift`, `DisplayStudio*.swift`, `DisplayCheck.swift` and the studio tests follow the pinned kit. The host keeps its own configuration, OCS presenter and EDR paths. The optional profile field preserves existing JSON, including profiles saved before D16.
- Persistence runs on the source texture using elapsed seconds. Two private half-float textures are allocated only for active decay. Turning the effect off, changing the optics or resetting the session drops that history. Red and blue offsets are horizontal, in source pixels. The mask pitch stays in output pixels. The direct EDR pass and the reference path receive the same optical parameters.
- The A/B worker uses separate histories and a nominal 30 Hz timer with backpressure. Reduce Motion starts paused. Occlusion, dismissal and the independent display check stop the timer. The display check retains its own EDR strip. The main preview is SDR.
- This change leaves CPU, chipset, audio, input, game data, release feeds and the installed application untouched.

## Checks on Apple M1 Pro

| Check | Observed result |
| --- | --- |
| `make display-d16-check` | Six unique gallery renders, control actions, legacy decoding, RGB offsets, corner clipping, independent histories, Apply and Cancel passed. All three signals passed MetalFX Spatial at 1× and 2× backing. |
| White to black at 50 ms half-life | sRGB 188 at 50 ms and 137 at 100 ms within one code. The 100 ms sample agreed at 30, 60 and 120 simulated Hz. Rewind, long gaps and disabling the effect passed. |
| `make display-engine-check display-d13-check display-ocs-metal-check` | Existing display, visibility, calibration and session checks passed. With all four controls on, 1,228,800 channel comparisons across the two OCS EDR routes yielded a maximum linear difference of 0.0029296875 against a limit of 0.012. The history was released on bypass. |
| `make preview-check` | Passed update, configuration, backup, quick settings, input, Metal, audio and HID checks using the existing RC1 CPU and RC6 audio dependencies. Monitor options survived full configuration serialization while timing, audio and protection settings were preserved. |
| `python3 -B docs/manual/test_manual.py` | English and private six-language builds passed the offline navigation and revision checks with 13 chapters each. |
| Shared kit | Portable and Metal regression suites passed. The standalone sample passed its menu check after packaging, extraction and ad hoc signature verification. |

The full preview build still emits existing SDK deprecation and linker alignment warnings. The archive reader also exercises invalid PDF input during the configuration test. No test above requires a game image.

### Live presentation strip

| Request | Valid presentations | Coverage | Presented Hz | p95 interval | Signal peak |
| --- | ---: | ---: | ---: | ---: | ---: |
| 60 Hz | 241 / 241 | 100% | 60.13 | 25.000 ms | 1× |
| Maximum | 480 / 481 | 99.79% | 119.75 | 8.333 ms | 1× |
| Maximum with EDR | 480 / 480 | 100% | 119.01 | 8.333 ms | 2× |

The four-second strip samples are specific to this run. The 60 Hz row includes uneven pacing. The visible timer, pause, simulated screen change and hidden-window teardown passed. The recorded motion example uses 180 deterministic frames over six seconds. Neither result measures sustained game performance, input latency or physical brightness.

## Next checks

Repeat the 60 Hz test on an external fixed-refresh display, compare the p95 intervals with the built-in panel, and inspect motion with both 1× and 2× backing. Measure the additional GPU cost at high resolution before choosing any new defaults. Leave older profiles and the stable release unchanged.
