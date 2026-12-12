# Validation — 2026-12-12

Source baseline: `0d330a5897c7bc7c03fd5b51449972ab8604c6de` (previously tested on M1 Pro).

The extracted C kit was built and run on Linux x86_64 with GCC 14.2.0. All nine groups passed with `-std=c11 -O2 -Wall -Wextra -Werror`, and all nine passed again with undefined-behavior sanitizer enabled.

The same commit was restored on the user's Apple M1 Pro and `make check check-metal` passed: all nine C groups, including 500,000 NEON parity groups and a 64,000-pixel frame; Swift keyboard/controller mapping; and all 307,200 output pixels in the Metal presentation test. Physical controllers and game-specific audio have not been tested.

Paula is a standalone DMA-only approximation validated with synthetic samples; it has not been integrated into the Lotus 2 runtime or checked against reference audio. No game data was needed for these tests.
