# Display Engine D14 integration

15 December 2026 · Experimental display work on Progressive 0.29

The [reusable studio and standalone sample](https://github.com/RetroShopPT/AmigaRecompKit/blob/9d7f0672b154ed8a2a1e45b14fed8d67cea6fc57/display-engine/D14.md) are pinned to AmigaRecompKit `9d7f0672b154ed8a2a1e45b14fed8d67cea6fc57`. The host baseline is D13 `e0df4cfbb5c49aba9cd451adc1c0e6d5b90e2d5e`. Keep both baselines available. This branch carries the display changes separately from the other engine candidates.

## Compare a picture

Pause, open the Display or CRT Studio page of Interface Studio and choose **Open Display Studio…** (Shift-Command-D). The existing **Open Visual Studio…** gallery is still available for favorites and profiles.

- Select Sunset or Test card and drag the divider to compare the current picture with a draft. The preview renders an original SDR calibration signal through the shared Metal CRT path. No game capture is required.
- Try six looks, four picture modes, six filters and 18 mask choices. RGB Slots, BGR Slots, Round Dots and Horizontal Lines extend the existing IDs. Adjust scanline intensity, strength, physical pitch and brightness compensation. Zoom 2× and 4× magnifies the rendered pixels.
- **Revert** restores the starting picture. **Cancel** or Escape discards the draft. **Apply** requires an unchanged host configuration and reads back the result. It updates only the CRT profile. Host timing, CPU, sound, input and chipset settings remain unchanged.
- **MetalFX comparison** is a separate preview of nearest scaling and MetalFX Spatial. The studio disables CRT editing and Apply during that comparison. Display capabilities in the header do not establish active HDR, measured refresh, Metal 4 command submission or frame generation.

## Reproduce

On an Apple Silicon Mac with a recent macOS SDK, use a graphical session. Set `KIT` to an independent checkout of the exact Display Engine pin above. The other engine dependencies of `preview-check` remain those of the Progressive branch.

```sh
test "$(git -C "$KIT" rev-parse HEAD)" = "9d7f0672b154ed8a2a1e45b14fed8d67cea6fc57"
for f in CRTMaskLibrary.swift DisplayStudio.swift DisplayStudioRenderer.swift
do
  cmp "$KIT/display-engine/$f" "preview/$f"
done
cmp "$KIT/display-engine/tests/DisplayStudioTest.swift" display-tests/DisplayStudioTest.swift
make display-engine-check display-d13-check
proof="$(mktemp -d)"
STUDIO_PROOF_DIR="$proof" make display-d14-check
make preview-check
python3 -B docs/manual/test_manual.py
```

The standalone visual check and its test images require no game data. For an independent build, use the sample in the linked kit. The host checks use the existing optional build variables for audio, CPU and the compatibility engine.

## Evidence and limits

Apple M1 Pro passed both studio suites, the display and D13 regressions and the standard preview self-tests. The host GPU check covered 16 custom masks at three pitches over 12,288,000 pixels. Both test signals rendered via MetalFX Spatial at 512 × 320 and 1024 × 640. The two offscreen snapshots from each implementation matched pixel for pixel in the 1024 × 640 preview area. Only the screen information header varied between captures. Tests exercised both entry points, stale draft rejection, one-shot Apply and cancellation. The English manual and the private six-language build passed navigation, escaping and source-hash validation.

No live game, physical HDR validation, performance qualification, Hybrid release build or deployment is claimed. The installed application, updater, default display mode and main branch are unchanged. Repeat D13 timing checks on an idle Mac, then test moving the studio between built-in and external displays with different backing scales.
