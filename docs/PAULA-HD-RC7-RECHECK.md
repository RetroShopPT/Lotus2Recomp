# Paula HD RC7 · Fusion 0.29 and 0.35 race recheck

15 December 2026 · arm64 MacBook Pro · macOS 27.3 (26C60)

## Decision

Only the 0.29 PAL run met the cadence threshold. The 0.35 PAL run missed it even with a visible final sample and no empty queue observations. All four NTSC runs ended occluded. This small, uncontrolled comparison cannot establish a display regression or identify the cause of the slower pacing.

Keep Original with its fixed queue as the default. Keep low latency experimental. No change to the installed application, updater, CPU, display or mixer.

## Method

The same machine ran three muted, windowed, single-player races on each host, in order, first 0.29 then 0.35. RC1 was selected explicitly. The newer host includes D16 and retains the D12_RUNTIME output label. Both used the same private reference disk, 31 scripted inputs and a pause/flush/resume. Load is the one-minute system load average at launch, not CPU utilization. Tests were sequential on an active desktop.

| Host | Source revision | Executable SHA-256 |
| --- | --- | --- |
| 0.29 | 77d6adb6cbd867368aa1083f89fea121ae33d19f (report f3b5212) | eebb624dc64b7ea43d744932b51d4d99cb1438c880dfb1d11b7c9951d82cfd5c |
| 0.35 | a46f97427c32d5a386f235527d4aa7eb2904d703 | deec14c77681aa0bdedfa2a89f4ff318729ef909a1b651f2a33ded7292687848 |

## Observations

| Host | Profile | Load | Fields/s | Render/s | Drawable | Visible at end | Queue mean (ms) | Empty observations | PCM completed | Discarded | Cadence |
| --- | --- | ---: | ---: | ---: | --- | --- | ---: | ---: | ---: | ---: | --- |
| 0.29 | Digital HD NTSC | 6.09 | 55.112 | 112.012 | 2084x990 | no | 42.449 | 0 | 2872594 | 4795 | fail |
| 0.29 | HRTF HQ PAL | 5.41 | 47.885 | 118.432 | 1908x990 | yes | 40.487 | 1 | 2986557 | 5750 | pass |
| 0.29 | HRTF HQ NTSC | 4.60 | 53.942 | 112.611 | 1976x990 | no | 42.695 | 0 | 2870995 | 6394 | fail |
| 0.35 | Digital HD NTSC | 5.33 | 51.788 | 107.765 | 2084x990 | no | 42.830 | 0 | 2870995 | 6394 | fail |
| 0.35 | HRTF HQ PAL | 4.64 | 44.015 | 110.526 | 1908x990 | yes | 37.552 | 0 | 2986557 | 5750 | fail |
| 0.35 | HRTF HQ NTSC | 7.80 | 53.537 | 112.234 | 1976x990 | no | 47.336 | 3 | 2871794 | 5595 | fail |

The host averages up to five recent samples. Its field rate must be within 3 Hz of 7093790/141648 for PAL or 7159090/119210 for forced NTSC. Rendering must exceed 5 Hz and stay at or below the requested rate plus 5 Hz with the overlay visible. The final window sample is separate. Neither rate nor visibility covers the entire race.

Both executables matched the following reference counters. These counts establish comparable work for these inputs without proving identical waveforms or complete machine state.

| Timing | Fields | Prompt | Valid race fields | Retired instructions | PCM scheduled | Nonzero count |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| PAL | 3122 | 978 | 1999 | 48,082,410 | 2,992,307 | 2,277,756 |
| Forced NTSC | 3600 | 1116 | 2262 | 46,082,650 | 2,877,389 | 2,227,298 |

Completed plus discarded equalled scheduled PCM with zero pending, zero clock faults, zero maximum sample error and zero core drops. Discarded frames are included explicitly in lifecycle accounting. Empty queue observations alone cannot diagnose audible dropout. Digital HD checked exact capture and the unchanged default route. HRTF HQ checked four-channel alignment.

## Reproduction

Use an existing local ARK executable and private media. Run separately for each executable with a distinct private log path. The runner exits 1 if any case fails. Audit the complete log even then.

```sh
cd qualification/ark-consumer
python3 -B test-paula-rc7.py
python3 -B test_audit_rc7.py
python3 -B check-paula-rc7.py "$EXE" "$PRIVATE_DISK" --suite races > "$PRIVATE_LOG"
python3 -B audit_rc7.py "$PRIVATE_LOG" --require-visible
```

The offline audit accepts only the three ordered races for this reference workload. Exit 0 means the selected checks passed, 1 means a cadence failure or a hidden final sample when required, and 2 means invalid or incomplete evidence. The audit accepts either CPU counter label and rejects duplicate labels. Keep raw logs, application binaries and media private.

## Remaining work

Repeat on a dedicated visible desktop at a fixed drawable size with full-window visibility and presentation timestamps. The existing D13 evidence mode has a separate fixed matrix and cannot be mixed into these audio runs. Compare multiple runs before attributing changes to D16. Listening, loopback, two-player races and other CPUs remain unqualified by this comparison.

## Post-resume evidence

15 December 2026 · isolated 0.35 host based on aa04dd2. This follow-up adds an opt-in Paula race matrix separate from enhanced NTSC display testing. The three muted RC1 profiles run in a nonactivating panel. The runner enables D7 pacing callbacks in the child process. The application rejects extra flags, duplicate options and mixed test modes. Existing launches keep their behavior.

Build with the same ARK cdb31c6 and Timing T3 66ef6ea sources as 0.35. RC1 is selected at runtime. Keep logs outside the repository. Run the audit even after a cadence failure.

```sh
make -j3 build/InteractivePreviewARK ARK_SOURCE="$ARK" NEO68K_SOURCE="$T3" MUSASHI="$MUSASHI"
make display-d13-check
export DYLD_FRAMEWORK_PATH="$HOME/Library/CodexBuilds/Dependencies/Sparkle-2.10.1"
python3 -B qualification/ark-consumer/check-paula-rc7.py build/InteractivePreviewARK "$PRIVATE_DISK" --suite races --evidence > "$PRIVATE_LOG"
python3 -B qualification/ark-consumer/audit_rc7.py "$PRIVATE_LOG" --require-window
```

The runner reports host cadence. The second command that reads the log also enforces a 120 Hz request, stable visibility from field 800 until the end, unchanged geometry and screen, no pacing resets, at least 150 submissions, 149 intervals and 95% valid timestamps. Exit 1 indicates failed checks and exit 2 invalid evidence. Legacy logs remain readable without the new option.

The executable SHA-256 was c361ba7dc17944a94719e175454b2a4904c8e1a9a68124d062a8699f42688f70. The Swift build emitted deprecation warnings and a linker alignment warning. The preflight was interrupted to enable presentation callbacks before the full run. The three complete runs used a live desktop.

| Profile | Fields/s | Visible draws | Hidden draws | Visibility changes | Resets | Last generation valid/submitted | Empty observations |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Digital HD NTSC | 52.928 | 1598 | 4190 | 1 | 851 | 0/2815 | 1 |
| HRTF HQ PAL | 45.016 | 5507 | 156 | 6 | 713 | 2624/2725 | 2 |
| HRTF HQ NTSC | 57.767 | 5253 | 0 | 0 | 851 | 2436/2439 | 0 |

All three runs matched RC1 instruction and PCM reference counters with zero maximum sample error. Only spatial NTSC passed the recent cadence test. No run passed the full audit. All reported a drawable resize. PAL ended visible despite six visibility changes. Spatial NTSC had no hidden samples and its last generation had a recent p95 interval of 16.667 ms. The interval statistic covers at most 240 intervals.

Visibility counts span all observed generations. D7 clears presentation counters on reset, so the timestamp column describes only the final generation. A reset invalidates whole-window coverage even if the last generation passes. Both NTSC runs recorded 851 resets despite different occlusion histories. The host calls resetMotion on invalid images or epoch changes, and that clears pacing too. These counters do not identify individual reset causes. Instrument those causes and track a separate fixed-size, in-race interval after transitions while retaining the whole-window audit. Do not infer a mixer fault or audible glitch. Keep Original and fixed buffering as defaults.

Validation passed for the D13 Swift test, three display parser tests, 105 runner checks and seven audio audit tests. An incompatible Studio invocation and legacy evidence missing the window record both returned 2 as expected.

## Reset diagnosis

The same opt-in race command now emits RC7_SEGMENT. Run the previous build and evidence commands again and use the following audit on the new transcript.

```sh
python3 -B qualification/ark-consumer/audit_rc7.py "$PRIVATE_LOG" --segments
```

This includes the original whole-window checks. Starting after the field 800 pause, count calls to resetMotion from the invalid-image or stale-epoch branch. A stale epoch takes precedence if both conditions apply. Compare those counts to independently observed D7 generation changes. In preview/lotus_preview.c, finish_frame accepts exactly 200 raster rows. A different count clears the host image and its validity flag. In InteractivePreview.swift each such packet triggers resetMotion, which also resets D7 pacing. A count of invalid images alone cannot distinguish a game transition from a rendering defect.

Measure 600 field increments by monotonic host uptime from 3000 to 3600 for forced NTSC and 2522 to 3122 for PAL. Observe geometry, screen changes, visibility and pacing generation throughout. Do not reset the presenter at either boundary. The audit requires a stable segment and the same absolute tolerance below 3 Hz. This average measures emulated field throughput. Presented frames and the existing recent five-sample estimate are separate metrics.

Executable SHA-256 fdfd54ad7827c8ec35b7ba7c03bc0f846cb5a6511476ab159895b4e0262367e5. Same arm64 host, RC1, muted low latency, active desktop. Build completed with deprecation and linker alignment warnings.

| Case | Invalid / stale | Generation changes | Last reset field | Final 600 Hz | Hidden samples | Recent Hz | Empty queue observations |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Digital HD NTSC | 851 / 0 | 851 | 2301 | 47.838 | 743 | 50.877 | 4 |
| HRTF HQ PAL | 713 / 0 | 713 | 2000 | 40.815 | 2198 | 38.639 | 1 |
| HRTF HQ NTSC | 851 / 0 | 851 | 2301 | 50.115 | 1823 | 53.378 | 3 |

All reset totals matched invalid-image calls. No stale packets were observed. Both NTSC profiles stopped resetting at the same field. All three final segments retained their size, screen and pacing generation, yet throughput was low. Hidden observations were 743/1770, 2198/2198 and 1823/1825 respectively. Host load averages at launch were 10.57, 13.81 and 21.38. None qualified. Neither workload nor visibility was controlled enough to assign a cause to the slowdown. Instruction and audio counts passed. Empty observations are not proof of audible dropouts.

The D13 Swift test, three display parser tests, 105 runner checks and eight audit tests passed. Keep the existing renderer and audio defaults. Next capture row-count distributions around transitions, then compare visible and occluded runs with identical workload and matched load. Avoid changing the 200-row acceptance rule until the source of the transitions is known.
