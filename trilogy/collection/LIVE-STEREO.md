# Live Stereo for the collection

Development edition 0.1.8 combines the optional stereo path with IE16 profiles, two-port controller input and interactive Copper controls. All output and media remain local.

## Operating the preview

1. Start a supported Lotus II reference session. Live Stereo starts unchecked. Use the boot probe if desired. Neither diagnostic command opens an output.
2. Check Live Stereo, then choose Run Live Preview. Ready means the host has found a stereo output. Filling shows the number of queued frames before playback starts. Stereo reports pending frames in the host queue.
3. Untick to mute during playback. To enable it again, pause first. Escape, Help and focus loss stop the graph and release held controls. Resume explicitly. A pause retains the choice for the same output. A new session starts muted.
4. Use Help > Live Stereo to jump to chapter 3 in the selected offline manual. The exact control name appears in the troubleshooting chapter as well. Choose Stop Session before changing the title.

## Ownership and timing

The build checks the shared sources against AmigaRecompKit `b0c907534e54d579d559f05115b99623b34ede59`. The host uses ARKRealtimeStereo, its preallocated single-producer/single-consumer queue, the Paula HD RC6 fixed PAL thresholds and read-only route queries. The physical path follows the default output. It does not choose a device, write system settings, record sound, resample guest data in the worker or enable the adaptive, spatial or equalizer modes.

Only the live preview sends a single field at a time to the app's audio path. The AppKit owner tags each request with the current worker generation and a fresh identifier for that graph. A late reply cannot feed a graph opened after a pause or stop. On shutdown the owner invalidates the ticket first and calls stop before switching the worker. A failed close blocks replacement and quit until recovery. The existing GPU completion barrier remains in place.

| Quantity | Value |
| --- | --- |
| Source format | Signed little-endian 16-bit stereo at 48 kHz |
| Initial threshold | 1,920 frames |
| Fixed target | 2,880 frames |
| Maximum queued | 5,760 frames |
| Clock correction | At most 0.25 ms either way per host request |
| Default output check | Before opening, before playback and asynchronously at most once per 250 ms while running |

The queue can cross the start threshold by a packet. Above target the host delays its next request slightly. Below target it requests slightly earlier. The existing one-request limit remains in force. A short render fills the rest of the callback with silence. An invalid or oversized packet, a full queue, a detected output change or a failed start disables audio. Pause, check the selected output and re-enable manually. Output polling can miss transient changes and cannot prevent sound already delivered to the operating system from playing.

## Repeat the checks

For 0.1.8, use an Apple Silicon Mac with the [pinned kit checkout](../manual-reader/README.md), prebuilt Musashi and the private 0.1.8 manual directory. The supplied reference stays local. Run from the repository root.

```sh
sh trilogy/collection/check-ark.sh /path/to/AmigaRecompKit \
  /path/to/musashi /private/lotus2.adf /private/manuals/0.1.8-Integrated
```

The offline tests inject a synthetic route and use AVAudioEngine manual rendering. The real worker test checks both Float32 channels against the corresponding signed 16-bit source values, without writing the samples to disk. Offline rendering drains available samples on demand, so this test does not measure continuous hardware operation. The fixture covers prefill, a paused partially filled queue, stale graph and worker tickets, a rate change, device replacement, queue exhaustion, failed rendering and recovery.

See the [validation record](../VALIDATION.md) for measured results. Next, check audibility and sustained timing on speakers and headphones, test real route changes during playback and compare the presentation with and without stereo. Keep the output opt-in until those tests are complete.

## Check host clock drift

After the native check, set K to the same kit checkout and run the following commands. The model uses the real host gate and correction function with synthetic timing. The executable never starts an output.

```sh
K=/path/to/AmigaRecompKit
xcrun swiftc -swift-version 5 -O -framework AVFoundation -framework CoreAudio \
    -import-objc-header "$K/runtime/apple/ARKNative.h" \
    "$K/runtime/apple/ARKRealtimeStereo.swift" "$K/audio/paula_hd/apple/PaulaAdaptiveBuffer.swift" \
    "$K/audio/paula_hd/apple/PaulaAudioRoutes.swift" trilogy/collection/LivePreview.swift \
    trilogy/collection/LiveStereo.swift trilogy/collection/StereoClockTest.swift \
    build/ark-stereo-qualification/ark_stereo_queue.o -o build/stereo-clock
build/stereo-clock
```

## MG-03D output checks

The live timer no longer waits for repeated device queries. A single background query per graph can be outstanding. Results must match the graph ticket before they can mute playback. Startup still checks the selected route. Gaps reports the number of frames the callback filled with silence in the current graph. The count resets when a new graph starts. A stopped output can have both pending frames and padding from earlier short pulls.

Use the [separate zero-sample check](LIVE-GAMEPADS.md) to test the default output without playing game audio. It does not run as part of packaging or ordinary self-tests. See the [validation record](../VALIDATION.md) for limitations under load.


## Integrated wakeups in 0.1.8

The live window and the zero-sample probe now share LivePreviewTicker. It requests a strict main-queue dispatch source at five-millisecond intervals with 100 µs leeway. LivePreviewGate remains the only owner of the nominal field cadence. Late wakeups coalesce. One request may be outstanding and completed fields never trigger a burst. Cancellation clears the callback before releasing the timer. The pause panel has its own low-rate input check and never submits a worker request.

To compare scheduling policies, build the zero-sample probe from the MG-03D checkpoint with its matching kit and this branch with its own kit. Keep the output route fixed. Alternate the old and new probes in the order A B B A A B. Collect both graph totals, the longest submission interval and the exit code. Exit 3 means at least one callback used padding. Success requires zero missing frames on both graphs. A silent probe cannot establish listening quality.
