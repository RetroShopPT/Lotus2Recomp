# Display Engine D10 — realtime protection candidate

D10 addresses the D9 heavy realtime workload, which finished the race
but failed the guest field-rate gate. This is optional host presentation
policy, not a change to emulated clocks, CPU instruction scheduling,
audio format, input, or stored display preferences.

Enable LOTUS_D10_REALTIME_PROTECTION=1. The governor samples monotonic
wall time and guest field counters over windows of at least one second.
Two consecutive windows below 90% of the nominal guest field rate reduce
one tier. Twelve consecutive windows at 97–110% recover one tier.
Discontinuity, backward counters or gaps over five seconds reanchor.
Pause clears evidence without resetting the chosen tier. No inference
from missing presentation timestamps, and no use in accelerated smokes.

| Tier | Host rate | Spatial | Motion | Bloom / EDR |
|---|---|---|---|---|
| Requested | Saved request | Saved filter | Saved | Saved |
| Efficient | At most 60 Hz | Advanced capped at bicubic | Blend, no optical flow | Half bloom, requested EDR |
| Protect | At most 60 Hz | Advanced capped at bilinear | Latest field only | Bloom off, SDR |

Low-cost filters are not upgraded. The D10 tier owns spatial/bloom
quality while enabled, rather than independently changing D6/D9 tiers.
The existing queue policy remains separate. EDR format changes wait
for no in-flight buffers. Offscreen validation retains reference settings.
Main-thread draw, worker execution and completion handoff are measured
separately using bounded recent p90 samples; these are not input latency
or physical display measurements. No attempt to modify guest timing.

## Validation

Run make display-d10-check, display-ocs-metal-check and existing
regression checks. D10 is an experimental candidate until realtime
guest rate and presentation are validated in the reference application.
The integration branch must keep all previous Studio preferences and
the single progressive Lotus application identity.
