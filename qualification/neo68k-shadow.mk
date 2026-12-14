# Opt-in only. Include the existing Makefile for its stock reference target.
include Makefile
NEO_KIT ?= ../AmigaRecompKit
NEO_KIT_TREE ?= 929bbbae0c7be47345ca19c6be496257de6d4a45
NEO_NATIVE = $(NEO_KIT)/native
SHADOW = $(BUILD)/neo68k-shadow
.PHONY: neo68k-shadow-check neo68k-shadow-game
neo68k-shadow-check: | $(BUILD)
	@test "$$(git -C "$(NEO_KIT)" rev-parse 'HEAD^{tree}')" = "$(NEO_KIT_TREE)" || { echo "Unexpected kit source tree" >&2; exit 1; }
	@test "$$(git -C "$(MUSASHI)" rev-parse HEAD)" = 313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd
	$(CC) $(CFLAGS) -std=c11 -Werror -I "$(SRC)" -I "$(MUSASHI)" -I "$(NEO_NATIVE)" \
	  qualification/neo68k-shadow.c "$(NEO_NATIVE)/neo68k_perf.c" \
	  "$(NEO_NATIVE)/neo68k_exception.c" "$(NEO_NATIVE)/neo68k_runtime.c" \
	  "$(NEO_NATIVE)/neo68k_memory_bridge.c" "$(NEO_NATIVE)/neo68k_bus_prefetch.c" \
	  "$(NEO_NATIVE)/neo68k_bus_exception.c" "$(NEO_NATIVE)/neo68k_bus_cpu.c" \
	  $(OBJECTS) -o "$(SHADOW)"
	"$(SHADOW)" --self-test
neo68k-shadow-game: neo68k-shadow-check $(BUILD)/native_baseline
	@test -n "$(PRIVATE_ADF)" && test -n "$(RASTER_PREFIX)"
	@set -eu; tmp=$$(mktemp -d "$(BUILD)/shadow.XXXXXX"); \
	  trap 'rm -f "$$tmp/baseline" "$$tmp/observed"; rmdir "$$tmp"' EXIT; \
	  "$(BUILD)/native_baseline" "$(PRIVATE_ADF)" "$(RASTER_PREFIX)" >"$$tmp/baseline"; \
	  "$(SHADOW)" "$(PRIVATE_ADF)" "$(RASTER_PREFIX)" >"$$tmp/observed"; \
	  cmp "$$tmp/baseline" "$$tmp/observed"; \
	  echo "PASS Fusion reference parity for CPU, RAM, MMIO, raster and PCM results"
