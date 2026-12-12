# Validation — 2026-12-12

Source baseline: `0d330a5897c7bc7c03fd5b51449972ab8604c6de` (previously tested on M1 Pro).

The extracted C kit was built and run on Linux x86_64 with GCC 14.2.0. All nine groups passed with `-std=c11 -O2 -Wall -Wextra -Werror`, and all nine passed again with undefined-behavior sanitizer enabled. NEON-specific tests are conditional on ARM64 and were not exercised in this run. The extracted Swift presentation helper has not been recompiled in this checkpoint: remote Mac access timed out. The original Lotus 2 preview's Metal and input tests remain previously validated, but do not validate this new extraction automatically.

Paula is a standalone DMA-only approximation validated with synthetic samples; it has not been integrated into the Lotus 2 runtime or checked against reference audio. No game data was needed for these tests.
