# Display Engine D11 — guarded recovery and presentation evidence

D11 extends the opt-in D10 host protection policy. It never modifies guest
clocks, input or PCM. A failed quality recovery within six measured windows
doubles the next healthy-window requirement, from 12 to 24 and then 48.
The limit resets on new configuration; pause/reanchor clears probation.
This avoids repeated aggressive recovery under intermittent contention.
It is a conservative policy, not a promise of a fixed presentation rate.

Presentation telemetry now reports submissions, observed callbacks,
accepted positive monotonic timestamps, missing callbacks, explicit zero
timestamps, invalid timestamps and valid timestamp coverage separately.
Zero timestamps and unobserved callbacks are not counted as proven drops.
A synthetic probe can qualify only with at least 150 submissions, at
least 149 measured intervals and at least 95% valid timestamp coverage,
in addition to its existing recent timing limits. Valid-timestamp
percentiles alone are insufficient evidence of sustained physical 120 Hz.
Counters reset by presentation generation.

Run make display-d11-check, display-d10-check, display-d7-check and
display-ocs-metal-check. The higher-level app integration must preserve
the latest Studio/backup/manual contracts and retain a single release
line. Physical EDR, gameplay 2P, sustained scanout and iPadOS remain
qualification gates.
