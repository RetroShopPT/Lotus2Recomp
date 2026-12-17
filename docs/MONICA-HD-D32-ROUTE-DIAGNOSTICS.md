# Monica HD D32 — bounded, anonymised audio configuration events

17 December 2026. **Experimental host diagnostic**, following validated D31 `c1ea67756aacccc120d799a9aaf792b57deeacb2`.

## Implementation

`preview/AudioRouteDiagnostics.swift` defines a bounded in-memory journal of
`graphStarted`, `configurationChanged`, and `graphShutdown` events. Each record
contains only an event kind, generation/sequence counters, pending PCM frames,
and boolean running/paused state. At most sixteen snapshots are kept; nothing
is saved to disk, sent over a network, or printed automatically. It contains
no device names, device IDs, output paths, audio samples, or wall-clock times.

In the enhanced host graph only (`PAULA_HD_RC2`, spatial/EQ/explicit output),
`HostPCMOutput` now records graph creation and shutdown, and preserves the
existing `AVAudioEngineConfigurationChange` invalidation behavior while
recording the event on the main queue. A local `routeDiagnosticReport()`
accessor makes the bounded record available to an explicitly authorised
future diagnostic UI; it is **not** exported or displayed by default.
There is no production playback / route switching / volume change.

The `Makefile` incorporates the Swift helper into the native and hybrid host,
and the opt-in macOS audio test script includes a pure deterministic unit test
for generation tracking, bounded event eviction, and privacy constraints.

## Verification on Apple Silicon MacBook Pro

- `sh display-tests/check-audio-startup.sh`: **PASS (exit 0)**. Original D29
  eight muted AVAudioEngine cycles, D30 eight isolated-process cycles, D31
  eight pause/rebuild boundary cycles, plus D32 bounded diagnostics unit test.
- `make -j2 SWIFTC='swiftc -j4' preview-check`, with the same pinned shared
  ARK, NEO68K, Musashi, Interface Design Studio and Sparkle dependencies as
  D31: **PASS (exit 0)**. Includes native D30 CLI refusal, D17/D18
  MetalFX/CRT/EDR GPU regressions, offline AVAudioEngine, settings, HID and UI.
- `git diff --check`: PASS, prior to publication.

No USB/HDMI/headphone route was switched, no authorised real-game fixture was
executed, and the historical `player did not see an IO cycle` exception has
**not** been reproduced or fixed. This is diagnostic instrumentation, not a
stable release, not physical-device compatibility evidence, and not a
performance improvement claim.

## Next

With a separately authorised interactive fixture, observe configuration
notifications and capture **only** the anonymised bounded journal on
failure. Correlate graph-start/suspend/shutdown sequencing and determine
whether output reconfiguration actually precedes the exception. Only make
production playback changes once the failure is reproducible and fixed by
regression tests. Preserve stable binaries and leave RIC-32 open.
