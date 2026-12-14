# ARK Session Engine — real Lotus II worker qualification (INT-06)

14 December 2026. Headless native Apple Silicon development qualification, not a collection application or public game release.

## Source and build

- Trilogy MG-02 base: `b9411dfd1b119804d9a0cbc556033377da38292c`.
- AmigaRecompKit INT-06 code: `c8d47e56d570126c45660868b3c1692ddaf51850`.
- Prebuilt Musashi: `313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd`.

```sh
sh trilogy/session-supervisor/check.sh /path/to/AmigaRecompKit \
  /path/to/musashi /private/authorized-reference.adf
```

The script compiles the existing real reference core and MG-02 worker. A thin C ABI links the actual pinned `runtime/ark_session.c`, rather than duplicating the state machine. Python is the serialized diagnostic owner of the subprocess, not a new game engine. The resource is preflighted read-only against the exact supported edition and checked again by the actual game core. It is not copied, modified or distributed.

## Actual transition contract

The host performs synchronous bounded STEP requests; the worker's entire validated frame/PCM packet is consumed before another request. There are no independent GPU, audio, input or feedback devices or asynchronous presentation consumers in this headless host.

A valid launch obtains a new generation from the native supervisor and invalidates the previous ticket. An invalid preflight leaves the old process and generation unchanged. For normal replacement the owner stops issuing STEP, sends QUIT, requires BYE and successful process exit, verifies no extra bytes and closes the pipes. Only then does it acknowledge the serialized barrier proofs and finish the transition. Old handles cannot send new guest commands. A failed drain becomes BLOCKED. Explicit stop recovery confirms the failed child is reaped (terminating only that owned child if needed) and closes the invalid protocol stream; no failed STEP is replayed.

The binding owns stable native coordinator storage and retains callbacks. This is a headless, single-owner qualification adapter, not an asynchronous AppKit main-thread implementation or a security sandbox. The real graphical host must still stop physical input/feedback, audio and GPU workers and prove their actual completion before using the same lifecycle.

## Native results

M1 Pro / arm64, macOS 27.3. Four fresh sessions, alternating PAL/NTSC twice, each with 160 eight-field requests and scripted digital commands on both input ports. In each mode the two complete observed traces matched, including every returned RGBA/PCM payload and counter. No payload is saved to a file.

| Mode | Guest fields | CPU loop steps | Modeled cycles | Video batches | PCM frames |
| --- | ---: | ---: | ---: | ---: | ---: |
| PAL | 1280 | 17377767 | 181309442 | 109 | 1226827 |
| NTSC | 1280 | 14782027 | 152588810 | 100 | 1023071 |

The invalid-resource preflight preserved the active process and token. Stale STEP and barrier tickets were rejected. A real malformed command made the child exit with an error; replacement was refused as a normal drain, explicit stop recovery reaped the failed child, a fresh PAL process executed eight fields, and the final stop passed. Five actual child lifetimes balanced, four graceful stops and one explicit fault recovery. Existing linker alignment warning only.

No independent hardware CPU comparison, complete race, manual two-player gameplay, physical playback, GPU presentation, full session switch between different titles, save-state restore or collection UI was qualified. The original Lotus II CPU/reference scheduler and audio path remain unchanged; this test does not enable R19, NeoChipset NC-01, RC4 enhanced audio or IE11 in the game. The existing offline embedded manual app and its private translations remain untouched. Merge this contract with the separately developed MG-03 collection host only after its real async resource ownership is reviewed.
