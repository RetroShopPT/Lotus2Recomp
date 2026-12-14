# D12 — shared Metal display in the live collection

Based on the MG-03B live collection checkpoint 6024a6922fa3c6c018365d7a329687b3f01cd7ef.
The OCS source files in preview/ match the D12 Lotus source pin
67c246e6d6e68bda99276a09156372ca67fb770f. No separate shader fork.
The shared session engine is pinned at 9583669936d468c3d2a578cacb071ffdb8a35b2f.

The native collection view sends the existing 320x200 RGBA packets to
Presenter, with nearest/pixel-perfect SDR, bounded source reuse and
coalesced dirty redraw. No guest timing, keyboard, worker protocol or
PCM changes. A fallback NSImage path is available on machines without
Metal. The host quiesces the renderer, waits asynchronously for actual
GPU completion (bounded three-second deadline), then lets the worker
transition proceed. Failure blocks new sessions until explicit stop
recovery. Reopen advances the generation and clears the old raster;
failed preflight can restore the old accepted raster. Late packets with
the old generation cannot publish into the new session.

Native M1 Pro check-ark.sh exit 0. Seven manuals, process/protocol and
input tests, four actual PAL/NTSC worker sessions (1280 fields each)
and deterministic per-mode payload traces passed. Native live AppKit
Metal: boot 1280, pause 1380, resume 1400, 115015 drained PCM frames,
122 Metal completions in this run. Clean GPU drain, worker restart,
black reset and rejection of an old-generation raster passed. No
physical input/play, audible audio or physical 120 Hz claim. The worker
still drains PCM without playback. Only Lotus II is qualified; Lotus I/III
adapters pending. IE13 visual controls and the latest collection owner
must be reconciled separately, not overwritten by this MG-03B branch.
No installed app, stable branch, assets or release change.
