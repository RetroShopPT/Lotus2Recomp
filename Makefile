CC = clang
SWIFTC = swiftc
CFLAGS = -O3 -Wall -Wextra
BUILD = build
MUSASHI ?= ../musashi
SRC = research
HEADERS = $(wildcard $(SRC)/*.h)
OBJECTS = $(MUSASHI)/m68kcpu.o $(MUSASHI)/m68kops.o $(MUSASHI)/m68kdasm.o $(MUSASHI)/softfloat/softfloat.o
UNIT_NAMES = beam_clock_test copper_model_test cia_input_test ocs_snapshot_test blitter_subset_test blitter_area_test joystick_model_test ocs_raster_test
PROBE_NAMES = probe_loader_baseline probe_beam probe_beam_test probe_copper probe_input probe_frames probe_blit_trace probe_blitter probe_blitter_area probe_drive probe_raster
INSPECT_NAMES = inspect_boot inspect_disk_service inspect_input inspect_motor inspect_nextwait inspect_render_stage inspect_services inspect_sr inspect_transition inspect_wait inspect_menu_wait inspect_menu_input inspect_menu_start inspect_game_start

.PHONY: all check probes inspect check-probe metal
all: check
$(BUILD):
	mkdir -p $(BUILD)
$(addprefix $(BUILD)/,$(UNIT_NAMES) snapshot_from_dump): $(BUILD)/%: $(SRC)/%.c $(HEADERS) | $(BUILD)
	$(CC) $(CFLAGS) -std=c11 -Werror $< -o $@
check: $(addprefix $(BUILD)/,$(UNIT_NAMES))
	@set -e; for t in $(UNIT_NAMES); do $(BUILD)/$$t; done
$(addprefix $(BUILD)/,$(PROBE_NAMES) $(INSPECT_NAMES)): $(BUILD)/%: $(SRC)/%.c $(HEADERS) $(SRC)/probe_beam.c $(OBJECTS) | $(BUILD)
	$(CC) $(CFLAGS) -I "$(MUSASHI)" $< $(OBJECTS) -o $@
probes: $(addprefix $(BUILD)/,$(PROBE_NAMES)) $(BUILD)/snapshot_from_dump
inspect: $(addprefix $(BUILD)/,$(INSPECT_NAMES))
check-probe: $(BUILD)/probe_beam_test
	$(BUILD)/probe_beam_test
metal: $(BUILD)/ocs_metal_probe
$(BUILD)/ocs_metal_probe: $(SRC)/ocs_metal_probe.swift | $(BUILD)
	$(SWIFTC) -O -framework Metal $< -o $@
