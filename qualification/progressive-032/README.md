# Progressive 0.32 · Interface Engine 0.17.1 and Paula HD RC7

**Private Sparkle release for Apple Silicon · 15 December 2026**

## Where to find the controls

Press Command-comma and choose Audio, or open Paula HD from Engine Dashboard.
The Sound, Output & latency and Capture tabs use the same live model as
the separate meter window. The A/V row reports the largest offset in stereo
sample frames and the cumulative fault count. It is present when the host
supplies a clock. A mismatch turns the row amber and invalidates a recording
in progress. The clock compares generated audio with emulated cycles and video
fields. A hardware latency test requires a separate loopback measurement.

Play and Engine Dashboard offer the same five-profile setup sheet.
Max Performance starts with the fastest picture profile selected for review.
It requests the game screen rate, Metal reuse, NEON when available, an adaptive
queue and real-time protection. Smooth Motion is optional above 60 Hz. The
wizard leaves CPU, audio, guest timing and input settings unchanged.

CPU Engine displays the linked backends and applies a selection on relaunch.
Fresh configurations use NEO68K 68000 Timing T3. The 68010 and 68020 are
experimental Musashi modes on the existing board. The guest instruction
timing can change. Existing 0.30 and 0.31 CPU choices persist.

## Source and build

The host starts at [IE17 on 0.31](https://github.com/RetroShopPT/Lotus2Recomp/commit/ba623d6e8537be510cf73028698914cae51f6e38).
The [shared kit](https://github.com/RetroShopPT/AmigaRecompKit/commit/cdb31c60023e05ea267723f8d0e64b96e6dcf3fe)
combines IE17 and the original [RC7 audio model](https://github.com/RetroShopPT/AmigaRecompKit/commit/11fc718555ab8a90bcdd3ebda7979d61b7198e12).
The host adapts the [earlier RC7 qualification](https://github.com/RetroShopPT/Lotus2Recomp/commit/f3b52121396e3b972679eda9fb6c0fa91a987751)
without reverting CPU selection, pause controls or the setup wizard.

Provide clean checkouts and private inputs in the following variables.

| Variable | Input |
| --- | --- |
| ARK_SOURCE and INTERFACE_SOURCE | AmigaRecompKit `cdb31c60023e05ea267723f8d0e64b96e6dcf3fe` |
| NEO68K_SOURCE | Timing T3 `66ef6eafeb176867a41f04e2408c221c3776b43d` |
| MUSASHI | Prebuilt Musashi `313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd` |
| SPARKLE_DIR | Existing Sparkle 2.10.1 distribution |
| LOTUS_MANUAL_TRANSLATIONS_DIR | Matching private 0.32 translations. Omit for an English source build |
| PRIVATE_ADF | Authorized local test disk outside the checkout |
| OLD_ZIP | Verified Progressive 0.31 archive for the five existing license notices |

```sh
make interface-ie17-check INTERFACE_SOURCE="$ARK_SOURCE"
sh interface/validation/check_portable.sh .
python3 docs/manual/test_manual.py
python3 qualification/ark-consumer/test-paula-rc7.py
make -j2 check neo68k-adapter-check pause-overlay-check preview-check
cc -std=c11 -O3 -Wall -Wextra -Wpedantic -Werror -I "$ARK_SOURCE/hardware" \
   qualification/ark-consumer/paula_clock_check.c -o build/paula_clock_check
build/paula_clock_check
```

The private package requires all six manuals. Use a fresh build directory.
The application carries no private game disk. Both test suites use an external
path, muted playback and isolated settings. Keep the resulting logs local.

```sh
q=qualification/progressive-032
bash "$q/stage-app.sh" "$OLD_ZIP"
app="$PWD/build/Release032/Ultimate Lotus 2.app"
bin="$app/Contents/MacOS/InteractivePreview"
"$bin" --configuration-test
"$bin" --manual-reader-test
"$bin" --quick-settings-test
python3 "$q/check-live.py" "$app" "$PRIVATE_ADF" build/av-live
bash "$q/check-app.sh" "$app" "$PRIVATE_ADF" build/races
python3 "$q/check-live.py" "$app" "$PRIVATE_ADF" build/av-models --models
```

## Verification on Apple M1 Pro

The shared kit passed its cross-engine suite and 56 native Studio renders
including seven fault views. The host matched all 23 shared files. The
portable and native tests passed. The shared controls also typechecked
against RC6 with the RC7 flag omitted. Six offline manuals passed their source
and navigation checks. The Swift build still emits AVFoundation deprecation
warnings from the macOS 27 SDK.

The direct DMA check matched 191,691,719 PAL and 159,854,953 NTSC stereo
frames over 200,000 fields per standard. This checks the arithmetic against
the implementation. Cycle accuracy on physical hardware is unverified.

| Muted T3 workload | Fields | Rendered frames/s | Guest fields/s | Stereo frames | Maximum sample error |
| --- | ---: | ---: | ---: | ---: | ---: |
| PAL, Max Performance | 1,120 | 116.16 | 49.87 | 1,073,473 | 0 |
| PAL, Smooth Motion enabled | 1,120 | 117.67 | 50.03 | 1,073,473 | 0 |
| NTSC Force, Digital HD and Low Latency | 1,300 | Not sampled | Not sampled | 1,039,057 | 0 |
| PAL race, HRTF HQ | 3,122 | 117.50 | 49.74 | 2,992,307 | 0 |

All four runs passed one pause and resume, clock checks, retirement with
an empty queue and zero render errors or dropped PCM frames. The HRTF race
exercised all five scripted input bits. The live display samples used visible
SDR windows. All three kept a 120 Hz target. The rate columns are the final
measurement windows. These results do not establish sustained 120 FPS,
a gain from interpolation or subjective sound quality.

The eight accelerated tests matched every [0.31 baseline](../progressive-031/README.md)
for stereo hashes, prompt fields, total fields and valid video images. There
were no dropped PCM frames or render errors. The matrix covers the default
T3, Musashi 68010 and 68020 in PAL and forced NTSC, plus Classic RC1 and
Musashi 68000 in PAL. These accelerated tests are separate from live playback.

### Audio check retries

The first packaged run completed all eight accelerated checks and the PAL
pause test. The next three Digital HD processes ended after startup without
their capture or retirement markers. The runner correctly treated these
as incomplete. The cause was not established. The same candidate was then
tested with a helper that backgrounds its own muted test window. The helper
is separate from the application and never selects an existing process.

```sh
swiftc -swift-version 5 "$q/BackgroundAudioTest.swift" -o build/background-audio
build/background-audio --studio-audio-smoke-test --pal "$PRIVATE_ADF"
build/background-audio --spatial-audio-smoke-test --pal "$PRIVATE_ADF"
python3 "$q/check-live.py" "$app" "$PRIVATE_ADF" build/av-models-repeat --models --background
```

The same signed app passed the PAL Digital HD and HRTF HQ checks in the
background. Separate Digital HD captures passed on the 68010 in PAL and
the 68020 in forced NTSC with zero sample error, zero faults and empty
queues at shutdown. These results come from individual checks after
the batch stopped at the first missing marker.

## Private Sparkle test

The private application uses an ad hoc Apple Silicon signature. It requires
macOS 27.3 or later and is not notarized. The archive and appcast are signed
separately using the existing Progressive account in the local Keychain.
The appcast embeds the [release notes](release-notes.md) and points to a
relative archive name. The following commands sign a local staging directory
and exercise disposable copies of known packages. They do not update a
release directory or change sharing permissions.

```sh
bash "$q/stage-sparkle.sh"
for build in 31 30 29; do
    bash "$q/check-sparkle.sh" "$UPDATES/Ultimate-Lotus2-0.$build-$build.zip"
done
```

The trial verifies the incoming ZIP against the documented SHA-256,
checks the app signature and version, requests discovery, installs on
quit, checks the resulting signature and compares the executable and
the entire manuals folder against the candidate.

The three isolated Sparkle trials from builds 29, 30 and 31 passed
discovery, install-on-quit and content checks. The installed build 30 and
live feed remained unchanged during testing. The private test ZIP was
verified against its SHA-256 after upload. Listening, hardware output
changes and a two-player session remain open.

## Published channel

The private Progressive channel switched to build 32 on 15 December 2026.
The remote ZIP and signed appcast matched the hashes below. Fresh copies of
0.29, 0.30 and 0.31 completed discovery and installation from the published
folder. All executables and six manuals matched the qualified build. The original 0.30
installation was left in place.

To test a synced folder against the staging checksums, pass it as the second
argument. The script reads both folders and installs into a disposable copy.

```sh
bash "$q/check-sparkle.sh" "$UPDATES/Ultimate-Lotus2-0.30-30.zip" "$UPDATES"
```

| Published artifact | SHA-256 |
| --- | --- |
| Ultimate-Lotus2-0.32-32.zip | `77b9ba4a844115f92443567c8fe0acec30179a147d9cd7da9c837c3b807bb950` |
| appcast.xml | `8a03581ba8d9026f0044239b5ae490bbab27239aab6223f25c2babbaa04e2527` |
