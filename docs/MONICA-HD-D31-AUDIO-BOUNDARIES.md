# Monica HD D31 — paused audio rebuild boundary qualification

17 December 2026. **Experimental host diagnostic**, following validated Lotus2Recomp D30 `f07914d3a7fdd1a3ab46557c75cfcdb5e6b615bd`.

## Scope

The host can restart its live `HostPCMOutput` graph when the paused user
selects a different audio profile or output. The original unexplained
AVFAudio exception, `player did not see an IO cycle`, has not been reproduced.
Blindly modifying production graph order would risk regressions. Instead D31
adds a third explicitly opt-in qualification in
`display-tests/AudioStartupTest.swift --boundaries`.

For both PAL and NTSC, four successive rounds perform:

1. Construct an actual AVAudioEngine graph with fully muted synthetic PCM.
2. Suspend it before the first enqueue and verify paused enqueue is ignored.
   `suspend()` stops the player and flushes accounting, **not** the engine;
   check `paused && !started && pending == 0` while the graph keeps running.
   Only `shutdown()` must satisfy `graphStopped`.
3. Resume and schedule the normal 2- or 3-packet prefill.
4. Shut down while queued PCM is outstanding, then discard the old graph.
5. Construct a new graph, check clean pending accounting, suspend/resume and
   prefill it again, and shut it down.
6. Drain main-queue callbacks at the retired generation boundary.

These eight tests complement the existing eight D29 in-process lifecycle
cycles and eight D30 cold independent-process cycles. The test only uses the
current default output device (no route switch), does not modify system
volume, does not play non-silent audio, and requires no proprietary game
media. It is not a reproduction of physical device reconnection or game
startup. `sh display-tests/check-audio-startup.sh` remains explicitly
opt-in, never a default headless CI requirement.

## Validation

17 December 2026 on the connected Apple Silicon MacBook Pro:

- `sh display-tests/check-audio-startup.sh`: **PASS, exit 0**. Eight D29
  single-process starts, eight D30 independent-process starts and eight D31
  pause/rebuild boundary rounds (24 rounds total). Muted PAL and NTSC,
  synthetic PCM only. Results in the local diagnostic log
  `/tmp/monica-d31-audio-boundaries-r2.log` (not published).
- Native host `make -j2 SWIFTC='swiftc -j4' preview-check` with the pinned
  shared ARK, NEO68K, Musashi, Interface Design Studio and Sparkle:
  **PASS, exit 0**. Includes native D30 launch-option refusal, D17/D18
  MetalFX/CRT GPU regressions, offline AVAudioEngine, settings and HID tests.
- The first D31 test version failed its own `failedPauseBoundary` assertion:
  a paused player is intentionally **not** a stopped `AVAudioEngine`.
  The assertion was corrected to require the paused player and empty queue
  while allowing the graph to keep running; full `shutdown()` must stop it.
  After this correction, all tests passed. This was an incorrect test
  assumption, **not** a discovered production audio regression.
- No physical audio route switched, no game fixture was executed, and the
  original exception was not reproduced. These test results do not prove
  the root cause repaired. AVFoundation deprecation warnings on macOS 27
  are pre-existing, not a basis for an unvalidated production migration.

The source change is limited to the opt-in test harness and documentation;
no public host engine, production audio lifecycle or stable app changed. Record actual results before marking
this checkpoint validated.

## Next

Capture reliable diagnostic breadcrumbs for real user-selected audio output
changes without logging personal device names. Reproduce the original
exception on an authorized interactive fixture before modifying playback
behavior. Avoid claiming actual gameplay/physical reconnection validation.
