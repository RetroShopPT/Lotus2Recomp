CC ?= cc
CFLAGS ?= -O2 -Wall -Wextra -Werror
BUILD := build
MODULES := beam_clock copper_model cia_input blitter_subset blitter_area ocs_snapshot ocs_raster joystick_model paula_dma
TESTS := $(addprefix $(BUILD)/,$(addsuffix _test,$(MODULES)))
.PHONY: all check check-metal clean
all: check
$(BUILD):
	mkdir -p $@
$(BUILD)/%_test: %_test.c $(wildcard *.h) | $(BUILD)
	$(CC) -std=c11 $(CFLAGS) $< -o $@
check: $(TESTS)
	@set -e; for t in $(TESTS); do $$t; done
check-metal: | $(BUILD)
	swiftc -swift-version 5 -O -framework Cocoa -framework Metal -framework MetalKit -framework GameController AmigaPresentation.swift PresentationTest.swift -o $(BUILD)/presentation_test
	$(BUILD)/presentation_test
clean:
	rm -rf $(BUILD)
