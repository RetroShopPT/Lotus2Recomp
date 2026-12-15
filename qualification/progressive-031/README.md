# Progressive 0.31 · Mac profiles and Paula HD

Start with the exact pins and environment described in the
[Timing T3 integration notes](../neo68k-t3/README.md). Set the manual
directory to the private 0.31 inputs or omit it for an English build.
The standalone trial and six-language builds use the same executable.
The test requires the user's local reference. Keep it outside the app.

```sh
make check neo68k-adapter-check pause-overlay-check preview-check
python3 docs/manual/test_manual.py
app="build/Ultimate Lotus 2.app"
preview/package-app.sh build/InteractivePreviewARK "$app" preview/Info-Hybrid.plist "" "$SPARKLE_DIR"
bin="$app/Contents/MacOS/InteractivePreview"
"$bin" --manual-reader-test
bash qualification/progressive-031/check-app.sh "$app" "$PRIVATE_ADF" build/races
"$bin" --realtime-display-test --max-performance --pal "$PRIVATE_ADF"
```

Include the existing five license notices before the final ad hoc signature.
Use the progressive signing identity, embedded release notes and a relative
ZIP URL. Check both signatures after signing the final feed. Verify discovery
and installation on an isolated 0.30 copy before activating any private update.

## Choices

- Command-comma opens the full-screen auxiliary panel or the windowed panel.
  The compact Audio editor shares the paused RC6 session with Live Studio.
  The original, EQ and spatial renderers are alternatives. Master volume and
  mute persist. The device, buffer and graph changes are local to the session.
- The Max Performance shortcut and wizard share a proposal and review step.
  Auto tracks the display. Pixel Perfect uses nearest sampling. Bounded Metal
  texture reuse, an adaptive queue, NEON comparison when supported and D10
  cadence protection are enabled. Smooth Motion is opt-in above 60 Hz. The
  high refresh target is a presentation request. D10 can lower it to 60 Hz.
  Advanced settings are applied on relaunch.
- The Musashi model is selected before opening the disk and read back from
  the CPU. The 68010 and 68020 are opt-in, with different instruction timing
  on the same board. The guest clock, chipset and 24-bit board memory map
  remain unchanged. The model selection neither selects another Amiga model
  nor qualifies new NEO68K cores. Hybrid code is excluded.
- Fresh settings use NEO68K 68000 Timing T3. The 0.30 migration marker is
  retained, so an explicit CPU choice survives this upgrade.

## Apple M1 Pro · 15 December 2026

Native checks passed. The wizard covers 32 combinations of display limits,
motion requests and comparison support. Tests include CPU picker dispatch,
restart preferences, a detached audio page, the Metal renderer and sample
queue. The offline reader checked English, Portuguese, Spanish, French,
Italian and German.

| CPU | Video | Fields | Race prompt | Valid images | Stereo PCM hash |
| --- | --- | ---: | ---: | ---: | --- |
| Musashi 68010 | PAL | 3128 | 991 | 1984 | 62c6f95516df9293 |
| Musashi 68010 | NTSC Force | 3600 | 1133 | 2233 | ef520531dfd4429d |
| Musashi 68020 | PAL | 3128 | 632 | 2535 | 442419817343d53 |
| Musashi 68020 | NTSC Force | 3600 | 700 | 2900 | 640f85228364cc3b |
| NEO68K Timing T3 | PAL | 3128 | 982 | 1997 | 551daf8fcc904c53 |
| NEO68K Timing T3 | NTSC Force | 3600 | 1120 | 2254 | 683a5d13a90656c9 |
| NEO68K Classic RC1 | PAL | 3128 | 978 | 2005 | 9cc597dd54302633 |
| Musashi 68000 | PAL | 3128 | 977 | 2008 | 1d55728b099dbb93 |

All eight accelerated runs exercised five input bits, drained their queues
and reported zero render errors and dropped PCM frames. The original four
regression hashes match 0.30. The different prompt times illustrate why
the optional CPUs are unsuitable as transparent speed upgrades.

The muted real-time tests passed pause and resume, Digital HD, output
readback, 766,766 stereo frames of verified capture, four-voice alignment
and HRTF HQ. Actual headphone quality, physical output changes, manual
full-screen navigation and long two-player races still need user testing.

Two muted 1,120-field PAL runs requested 120 Hz. Both passed the existing
guest cadence check. D10 reduced the effective target to 60 Hz, with
56.82 and 57.01 rendered frames/s and 48.14 and 48.37 guest fields/s
respectively. An unprotected 60 Hz control failed at 10.17 fields/s.
A repeat passed at 48.89 fields/s with 57.99 rendered frames/s. The window
reported no visibility during measurement. These figures cannot establish
a speedup or sustained 120 Hz operation. Repeat in the foreground on an
idle machine, first with interpolation off and then with it on.

The private Sparkle trial found and installed 31 on an isolated 0.30 copy.
The resulting executable and manual manifest matched the source package,
and code signing verified. The ZIP is app-only, ad hoc signed for Apple
Silicon on macOS 27.3 or later. It has no notarization.

| File | SHA-256 |
| --- | --- |
| Ultimate-Lotus2-0.31-31.zip | 5442b811839e309ff5443c45073f329792e5fb41015566a0f2b126bb7b5e3b60 |
| appcast.xml | c53e193129867ff2926fcda385e78e4ea532cca0e31d3a9e850c94de81c1945c |
