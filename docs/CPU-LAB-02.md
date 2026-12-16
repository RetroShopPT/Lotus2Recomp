# CPU Lab 02 — Time-aligned PCM diagnostics
Adds local-only optional LOTUS_LAB_PCM stereo signed 16-bit sample export
and per-frame cycle, step and sample counters. Do not publish PCM or
game-derived traces. Both engines complete 500 frames and 118 disk reads.
Both produce 479229 stereo sample frames. First 396673 sample frames
are byte-identical; first mismatch is zero-based index 396673.
The earlier frame-15 cumulative hash mismatch was a sample-count
difference (14377 versus 14376), not a PCM content mismatch.
First observed cumulative video mismatch was frame 420.
This does not establish which CPU is correct or prove a common cause.
No production CPU changes. Next: isolate IRQ and custom-register timing
near the first real divergence; compare physical timing before changing NEO.
