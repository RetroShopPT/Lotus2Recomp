# Display Engine D15 integration

15 December 2026 · Experimental display branch on Progressive 0.29

The [D15 module, sample and calibration results](https://github.com/RetroShopPT/AmigaRecompKit/blob/3c8eb99a5971b872cc45b245027ebe40d366ce42/display-engine/D15.md) are pinned to AmigaRecompKit `3c8eb99a5971b872cc45b245027ebe40d366ce42`. The host base is [D14](DISPLAY-ENGINE-D14.md) at `1e09fd73fb0f743a5a436df02a0db365afafdef0`. The independent Progressive release line is unchanged.

## Try it

Pause, open **Display** or **CRT Studio** and choose **Open Display Studio…** (Shift-Command-D). At 2× and 4×, scroll or Option-drag to move both sides together. Double-click to center the view. Pan and zoom preserve the screen-space mask and the A/B divider. This also works for the MetalFX Spatial comparison.

Press Command-I for **Display check…**. Choose Auto, 60 Hz or Max and run the four-second check with the window visible. **EDR highlights** uses a separate six-step Metal strip, limited to current headroom and 2× reference white. The A/B picture stays SDR. Return via **Picture controls**. A screen change discards the old measurement. Applying a draft remains subject to the existing host snapshot and read-back checks.

## Reproduce

Use the [D13 build environment](DISPLAY-ENGINE-D13.md) for the application. Check out the exact Display Engine pin separately as `KIT`. The two studio test suites use generated patterns only.

```sh
test "$(git -C "$KIT" rev-parse HEAD)" = "3c8eb99a5971b872cc45b245027ebe40d366ce42"
for f in CRTMaskLibrary.swift DisplayCheck.swift DisplayStudio.swift DisplayStudioRenderer.swift
do
  cmp "$KIT/display-engine/$f" "preview/$f"
done
cmp "$KIT/display-engine/tests/DisplayStudioTest.swift" display-tests/DisplayStudioTest.swift
make display-engine-check display-d13-check display-d15-check
make preview-check ARK_SOURCE="$PAULA_RC6" NEO68K_RC1_SOURCE="$CLASSIC_RC1" \
    MUSASHI="$MUSASHI" SPARKLE_DIR="$SPARKLE_DIR"
python3 -B docs/manual/test_manual.py
```

The previous `display-d14-check` target remains an alias. For the integration measurement below, keep the same authorized local reference outside Git. For each target, run once with `--reverse` and once without it. Preserve all rows, including failures.

```sh
python3 -B display-tests/check-d12-realtime.py --evidence --cpu rc1 --fps 120 --reverse \
    --executable build/InteractivePreviewARK --reference "$PRIVATE_REFERENCE" \
    --sparkle-dir "$SPARKLE_DIR"
```

## Results on Apple M1 Pro

Both studio test suites passed, including 36,960 half-float calibration pixels, crop bounds, display policy, legacy settings and MetalFX. The AppKit demonstration passed a measured 60 Hz run and two maximum-rate strip checks. At Max with EDR enabled the strip reported 481 valid timestamps out of 481 submissions, 119.75 Hz mean and 8.333 ms p95. This result applies to the small strip. The host workload below uses a 2138 × 990 drawable, RC1, Enhanced timing and no motion generation.

The table reports the requested presentation target, one-minute system load, visible and hidden submissions, valid timestamps per submission, the p95 interval in milliseconds, recent simulated field rate in Hz and the audio gate. The machine had ten logical CPUs. Measurements are for the existing D13 evidence window, fields 800 through 1120. The virtual machine retains nominal 50.08 Hz timing at both targets.

| Target Hz | Order | Output | Load | Visible | Hidden | Valid | p95 ms | Fields/s | Audio OK | Result |
| ---: | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- | --- |
| 120 | reverse | edr-direct | 20.79 | 752 | 0 | 748/752 | 8.333 | 49.5 | true | PASS |
| 120 | reverse | edr-reference | 20.96 | 752 | 0 | 747/752 | 8.333 | 49.48 | true | PASS |
| 120 | reverse | sdr | 19.26 | 747 | 0 | 741/747 | 8.333 | 49.59 | true | PASS |
| 120 | standard | sdr | 16.68 | 756 | 0 | 753/756 | 8.333 | 49.98 | true | PASS |
| 120 | standard | edr-reference | 18.01 | 757 | 0 | 754/757 | 8.333 | 50.02 | true | PASS |
| 120 | standard | edr-direct | 19.75 | 751 | 0 | 744/751 | 16.667 | 49.59 | true | PASS |
| 60 | reverse | edr-direct | 13.67 | 380 | 0 | 378/380 | 16.667 | 50.15 | true | PASS |
| 60 | reverse | edr-reference | 12.69 | 362 | 0 | 360/362 | 41.667 | 45.53 | true | Cadence |
| 60 | reverse | sdr | 18.36 | 0 | 375 | 0/375 | na | 41.97 | true | Hidden |
| 60 | standard | sdr | 27.23 | 375 | 0 | 374/375 | 33.333 | 47.42 | true | PASS |
| 60 | standard | edr-reference | 28.09 | 379 | 0 | 378/379 | 16.667 | 50.09 | true | PASS |
| 60 | standard | edr-direct | 24.97 | 380 | 0 | 379/380 | 25.000 | 49.56 | true | PASS |
| 60 | retry | edr-direct | 23.86 | 0 | 377 | 0/377 | na | 50.3 | true | Hidden |
| 60 | retry | edr-reference | 21.77 | 379 | 0 | 378/379 | 16.667 | 49.58 | true | PASS |
| 60 | retry | sdr | 18.50 | 378 | 0 | 377/378 | 16.667 | 49.89 | true | PASS |

The 120 Hz target passed all six checks in both orders. Direct EDR recorded p95 of 8.333 ms in reverse order and 16.667 ms in standard order. A passing row does not guarantee delivery of every refresh. At 60 Hz the first reverse run missed the field-rate threshold with reference EDR despite a visible window. The hidden SDR run also missed cadence. The standard run passed all three outputs. The retry repeats the reverse order without changing settings. Hidden rows lack valid presentation evidence and cannot rank an output path. On the retry, reference EDR and SDR passed, while the direct EDR window was hidden. Overall, 12 of 15 rows passed. Two hidden rows are unsuitable for display timing, and one visible row failed guest cadence. All 15 audio checks passed. The private input was verified unchanged after each group.

The original checks remain unchanged. The field-rate gate allows an absolute difference below 3 Hz from the nominal field rate. The audio and presentation tests are independent. Retain all observations, including missing timestamps and hidden panels. The comparison ran with concurrent host work. Repeat on an idle Mac with an unobstructed panel before changing defaults. Keep direct EDR opt-in.

Both repositories share identical studio sources and tests. The English manual and six private offline editions passed navigation and hash checks. The D15 build is local to this branch. No release, installed application, updater or CPU defaults were changed. Secondary physical displays, optical luminance and the separate Hybrid build remain unqualified.
