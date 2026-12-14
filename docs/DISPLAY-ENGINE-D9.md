# Display Engine D9 — adaptive bloom and game-session boundary

D9 is an opt-in host-only extension of D8. No guest raster, CPU, audio,
input or guest timing changes. Default full/half-bloom preference remains
unchanged. No release, installed app or updater change.

## Adaptive quality
Enable LOTUS_D9_ADAPTIVE_BLOOM=1 together with nonzero D7 Bloom.
The requested setting defines a hard ceiling (full or half). At actual
live drawable submission, D9 reads successful positive Metal command
buffer GPU duration, including all passes. At 45 samples calculate p90;
two windows above 85% of the requested refresh budget downgrade one
tier (full -> half -> off). Eight windows at or below 45% restore one
tier, never higher than the user's choice. Mid-band, invalid samples,
and failed completions clear consecutive evidence. Geometry, refresh,
strength, radius, output format, settings and motion/session resets
invalidate context; tier changes invalidate older completions.
A scratch allocation failure immediately attempts the next smaller
tier and falls back without unbounded allocation. Never adapt due solely
to CPU/scanout lateness. Offscreen tests leave live policy intact.
The independent existing adaptive spatial and queue policies remain
available; D9 does not auto-enable them. When both quality governors
are selected they may both reduce quality under load. This is GPU budget
feedback, not a guarantee of higher FPS or lower physical latency.
D9 diagnostic summary distinguishes requested tier, effective tier,
GPU p90, measured windows, downgrades/recoveries and scratch failures.

## Reusable display session contract (for Trilogy and Save/Replay hosts)
Main-thread owner calls quiesceDisplaySession after stopping frame
production, waits asynchronously for displaySessionDrained, then calls
reopenDisplaySession. Reject frames/submissions while quiescing; reopen
only when actual in-flight submission count is zero. Clear old OCS
raster to opaque black, temporal history, flow, pacing, exact reuse and
idle GPU scratch. Scratch pool generation retires returns from old
leases rather than retaining them after a purge. New producer uses
displaySessionGeneration plus uploadSessionFrame(...,generation:).
Late GPU completions retire resources/in-flight count but do not notify
a new session. Legacy upload remains for unchanged single-game hosts;
multigame producers must use explicit generation. No synchronous wait
on main thread. Host must separately own CPU/audio/input stop/drain,
adapter lifecycle and game state; no guest adapter switch implemented.
RTG mode switching remains a separate explicit contract.

## Tests
Native M1 Pro: display-d9-check PASS, eight target refresh rates,
heavy/quiet hysteresis, stale/error/invalid samples, scratch degradation,
geometry and requested ceiling, session reopen/drain/generation,
scratch purge and late active returns. display-ocs-metal-check PASS,
all inherited OCS tests and D9 real Metal black reset, old-generation
rejection and fresh frame. No physical two-game transition qualified.
Full D7/D8 regression, Hybrid/Studio binding and realtime reference
race are integration gates. No iPadOS or physical HDR validation.
