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
