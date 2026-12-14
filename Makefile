CC = clang
SWIFTC = swiftc
CFLAGS = -O3 -Wall -Wextra
BUILD = build
MUSASHI ?= ../musashi
SRC = research
HEADERS = $(wildcard $(SRC)/*.h)

# Private ARK frontend qualification only. The wrapper validates source pins,
# builds the CMake consumer, and passes its libraries/consistent header overlay.
# Default build recipes and update channels remain unchanged.
ARK_QUALIFICATION ?= 0
ifeq ($(ARK_QUALIFICATION),1)
ifneq ($(BUILD),build/ark-fusion)
$(error ARK qualification must use BUILD=build/ark-fusion)
endif
ifeq ($(strip $(ARK_SOURCE)),)
$(error ARK_SOURCE must point to the pinned shared kit)
endif
ifneq ($(filter preview-app preview-hybrid-app,$(MAKECMDGOALS)),)
$(error ARK qualification is an internal executable, not an app package)
endif
ARK_OVERLAY = build/ark-consumer/shared-headers
ARK_CMAKE_LIB = build/ark-consumer/ark-runtime
ARK_LINK = $(ARK_CMAKE_LIB)/libark_paula_bridge.a $(ARK_CMAKE_LIB)/paula/libpaula_host.a $(ARK_CMAKE_LIB)/paula/libpaula_spatial.a $(ARK_CMAKE_LIB)/paula/libpaula_acoustic.a $(ARK_CMAKE_LIB)/paula/libpaula_dsp.a $(ARK_CMAKE_LIB)/paula/libpaula_capture.a $(ARK_CMAKE_LIB)/paula/libpaula_meter.a $(ARK_CMAKE_LIB)/paula/libpaula_studio.a
ARK_CORE_FLAGS = -DLOTUS_ARK_PAULA -I "$(ARK_OVERLAY)" -I "$(ARK_SOURCE)/runtime" -I "$(ARK_SOURCE)/audio/paula_hd/include" -I "$(ARK_SOURCE)/hardware"
ARK_CORE_DEPS = $(wildcard $(ARK_OVERLAY)/*.h) $(ARK_SOURCE)/runtime/ark_paula_bridge.h $(ARK_LINK)
ARK_SWIFT_FLAGS = -D LOTUS_ARK_AUDIO_QUALIFICATION -Xcc -DLOTUS_ARK_PAULA -D PAULA_HD_RC2 -Xcc -I -Xcc "$(ARK_SOURCE)/audio/paula_hd/include"
ARK_SWIFT_SOURCES = $(abspath $(ARK_SOURCE))/audio/paula_hd/apple/PaulaLiveSpatialGraph.swift $(abspath $(ARK_SOURCE))/audio/paula_hd/apple/PaulaStudioLive.swift $(abspath $(ARK_SOURCE))/audio/paula_hd/apple/PaulaMastering.swift $(abspath $(ARK_SOURCE))/audio/paula_hd/apple/PaulaAudioRoutes.swift $(abspath $(ARK_SOURCE))/audio/paula_hd/apple/PaulaAdaptiveBuffer.swift
ARK_SWIFT_LINK = $(ARK_LINK) -lc++
endif

OBJECTS = $(MUSASHI)/m68kcpu.o $(MUSASHI)/m68kops.o $(MUSASHI)/m68kdasm.o $(MUSASHI)/softfloat/softfloat.o
UNIT_NAMES = beam_clock_test copper_model_test cia_input_test ocs_snapshot_test blitter_subset_test blitter_area_test joystick_model_test ocs_raster_test paula_dma_test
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

# Experimental interactive macOS frontend (Apple Silicon).
.PHONY: preview preview-app preview-check
$(BUILD)/lotus_preview.o: preview/lotus_preview.c preview/lotus_preview.h $(HEADERS) $(ARK_CORE_DEPS) $(OBJECTS) | $(BUILD)
	$(CC) $(CFLAGS) -Werror $(ARK_CORE_FLAGS) -I "$(SRC)" -I "$(MUSASHI)" -I preview -c $< -o $@
$(BUILD)/preview_core_test: preview/preview_core_test.c preview/lotus_preview.h $(BUILD)/lotus_preview.o $(OBJECTS)
	$(CC) $(CFLAGS) -Werror $< $(BUILD)/lotus_preview.o $(OBJECTS) -o $@
$(BUILD)/classic_hid.o: preview/classic_hid.c preview/classic_hid.h | $(BUILD)
	$(CC) $(CFLAGS) -Werror -c $< -o $@
$(BUILD)/display_compare.o: preview/display_compare.c preview/display_compare.h | $(BUILD)
	$(CC) $(CFLAGS) -std=c11 -Werror -c $< -o $@
$(BUILD)/InteractivePreview: preview/InteractivePreview.swift preview/GameConfiguration.swift preview/CRTMaskLibrary.swift preview/PresentationTimeline.swift preview/DemosceneTheme.swift preview/UpdateCheck.swift preview/PrivateGameData.swift preview/SparkleUpdates.swift preview/ControllerMapping.swift preview/ControllerMappingWindow.swift save-studio/BackupEngine.swift preview/LotusSaveStudio.swift preview/LotusManualWindow.swift interface/InterfaceEngine.swift interface/InterfaceInteraction.swift interface/InterfaceQuickMenu.swift interface/InterfaceQuickOverlay.swift interface/InterfaceHostSession.swift preview/LotusInterfaceSession.swift preview/LotusQuickSettings.swift preview/LotusInterfaceProfile.swift preview/ConfigurationWindow.swift preview/GameArchive.swift preview/ArchiveReaderState.swift preview/ArchiveReaderWindow.swift preview/LotusShowcase.swift preview/LotusShowcaseView.swift preview/DisplayD7.swift preview/CRTDisplay.swift preview/DisplayEngine.swift preview/HostPCMOutput.swift saga/SagaOptions.swift saga/SagaOptionsView.swift saga/SagaPreferencesDialog.swift preview/PreviewBridge.h preview/classic_hid.h preview/lotus_preview.h preview/display_compare.h $(BUILD)/display_compare.o $(BUILD)/classic_hid.o $(BUILD)/lotus_preview.o $(OBJECTS)
	$(SWIFTC) -D DISPLAY_NATIVE_COMPARE -swift-version 5 -O -import-objc-header preview/PreviewBridge.h -framework Cocoa -framework WebKit -framework PDFKit -framework ImageIO -framework UniformTypeIdentifiers -framework Metal -framework MetalKit -framework GameController -framework AVFoundation -framework IOKit $< preview/GameConfiguration.swift preview/CRTMaskLibrary.swift preview/PresentationTimeline.swift preview/DemosceneTheme.swift preview/UpdateCheck.swift preview/PrivateGameData.swift preview/SparkleUpdates.swift preview/ControllerMapping.swift preview/ControllerMappingWindow.swift save-studio/BackupEngine.swift preview/LotusSaveStudio.swift preview/LotusManualWindow.swift interface/InterfaceEngine.swift interface/InterfaceInteraction.swift interface/InterfaceQuickMenu.swift interface/InterfaceQuickOverlay.swift interface/InterfaceHostSession.swift preview/LotusInterfaceSession.swift preview/LotusQuickSettings.swift preview/LotusInterfaceProfile.swift preview/ConfigurationWindow.swift preview/GameArchive.swift preview/ArchiveReaderState.swift preview/ArchiveReaderWindow.swift preview/LotusShowcase.swift preview/LotusShowcaseView.swift preview/DisplayD7.swift preview/CRTDisplay.swift preview/DisplayEngine.swift preview/HostPCMOutput.swift saga/SagaOptions.swift saga/SagaOptionsView.swift saga/SagaPreferencesDialog.swift $(BUILD)/display_compare.o $(BUILD)/classic_hid.o $(BUILD)/lotus_preview.o $(OBJECTS) -o $@
preview: $(BUILD)/InteractivePreview $(BUILD)/preview_core_test
preview-check: preview
	$(BUILD)/InteractivePreview --quick-settings-test
	$(BUILD)/InteractivePreview --input-test
	$(BUILD)/InteractivePreview --metal-test
	$(BUILD)/InteractivePreview --audio-test
	$(BUILD)/InteractivePreview --hid-test
preview-app: preview
	preview/package-app.sh "$(BUILD)/InteractivePreview" "$(BUILD)/Ultimate Lotus 2 — Interactive Preview 0.3.app"

$(BUILD)/preview_audio_test: preview/preview_audio_test.c preview/lotus_preview.h $(BUILD)/lotus_preview.o $(OBJECTS)
	$(CC) $(CFLAGS) -Werror $< $(BUILD)/lotus_preview.o $(OBJECTS) -o $@
.PHONY: preview-audio
preview-audio: $(BUILD)/preview_audio_test

# Opt-in AOT research. The normal preview never uses the generated code.
PYTHON = python3
NATIVE_FLAGS = -I native -I "$(BUILD)" -I "$(SRC)" -I "$(MUSASHI)" -I preview
NATIVE_PROFILE ?= private/native-profile.log
.PHONY: native-check native-profile native-shadow
$(BUILD)/native_test_generated.h: native/test_emit.py native/emit68k.py | $(BUILD)
	$(PYTHON) native/test_emit.py $@
$(BUILD)/native68k_test: native/native68k_test.c native/ea_fixture.h native/native68k.h native/native_ea.h native/native_arm64.h $(BUILD)/native_test_generated.h $(OBJECTS)
	$(CC) $(CFLAGS) -Werror $(NATIVE_FLAGS) $< $(OBJECTS) -o $@
native-check: $(BUILD)/native68k_test
	$(BUILD)/native68k_test
$(BUILD)/native_profile_core.o: preview/lotus_preview.c preview/lotus_preview.h native/native_research.h native/native68k.h native/native_ea.h native/native_arm64.h $(HEADERS) $(OBJECTS) | $(BUILD)
	$(CC) $(CFLAGS) -Werror $(NATIVE_FLAGS) -DLOTUS_NATIVE_RESEARCH -c $< -o $@
$(BUILD)/native_profile: native/profile_driver.c preview/preview_audio_test.c $(BUILD)/native_profile_core.o $(OBJECTS)
	$(CC) $(CFLAGS) -Werror $< $(BUILD)/native_profile_core.o $(OBJECTS) -o $@
native-profile: $(BUILD)/native_profile
# A different profile may be older than an existing generated header. Regenerate
# atomically on every requested native build, preserving mtime if bytes match.
.PHONY: force-native-profile
force-native-profile:
$(BUILD)/native_generated.h: native/emit68k.py $(NATIVE_PROFILE) force-native-profile | $(BUILD)
	@set -e; tmp=$$(mktemp "$(BUILD)/native_generated.XXXXXX"); \
	trap 'rm -f "$$tmp"' EXIT HUP INT TERM; \
	$(PYTHON) native/emit68k.py "$(NATIVE_PROFILE)" "$$tmp" --limit 16384; \
	if ! cmp -s "$$tmp" "$@"; then mv -f "$$tmp" "$@"; fi
$(BUILD)/native_shadow_core.o: preview/lotus_preview.c preview/lotus_preview.h native/native_research.h native/native68k.h native/native_ea.h native/native_arm64.h $(BUILD)/native_generated.h $(HEADERS) $(OBJECTS)
	$(CC) $(CFLAGS) -Werror $(NATIVE_FLAGS) -DLOTUS_NATIVE_RESEARCH -DLOTUS_NATIVE_SHADOW -c $< -o $@
$(BUILD)/native_shadow: native/profile_driver.c preview/preview_audio_test.c $(BUILD)/native_shadow_core.o $(OBJECTS)
	$(CC) $(CFLAGS) -Werror $< $(BUILD)/native_shadow_core.o $(OBJECTS) -o $@
native-shadow: $(BUILD)/native_shadow

# Separate opt-in hybrid CPU. The normal preview links unmodified Musashi.
NATIVE_CPU_SOURCE = $(BUILD)/m68kcpu_dispatch.c
NATIVE_OTHER_OBJECTS = $(filter-out $(MUSASHI)/m68kcpu.o,$(OBJECTS))
.PHONY: native-dispatch-check native-hybrid
$(NATIVE_CPU_SOURCE): native/patch_musashi.py $(MUSASHI)/m68kcpu.c $(MUSASHI)/m68kconf.h | $(BUILD)
	$(PYTHON) native/patch_musashi.py "$(MUSASHI)" $@
$(BUILD)/m68kcpu_dispatch_test.o: $(NATIVE_CPU_SOURCE) native/dispatch_hook.h native/native68k.h native/native_ea.h native/native_arm64.h $(BUILD)/native_test_generated.h
	$(CC) $(CFLAGS) -w $(NATIVE_FLAGS) -DLOTUS_NATIVE_SYNTHETIC -c $< -o $@
$(BUILD)/native_dispatch_test: native/native_dispatch_test.c native/ea_fixture.h $(BUILD)/m68kcpu_dispatch_test.o $(NATIVE_OTHER_OBJECTS) $(BUILD)/native_test_generated.h native/native68k.h native/native_ea.h native/native_arm64.h
	$(CC) $(CFLAGS) -Werror $(NATIVE_FLAGS) $< $(BUILD)/m68kcpu_dispatch_test.o $(NATIVE_OTHER_OBJECTS) -o $@
native-dispatch-check: $(BUILD)/native_dispatch_test
	$(BUILD)/native_dispatch_test
$(BUILD)/m68kcpu_dispatch.o: $(NATIVE_CPU_SOURCE) native/dispatch_hook.h native/native68k.h native/native_ea.h native/native_arm64.h $(BUILD)/native_generated.h
	$(CC) $(CFLAGS) -w $(NATIVE_FLAGS) -c $< -o $@
$(BUILD)/native_state_core.o: preview/lotus_preview.c preview/lotus_preview.h $(HEADERS) $(OBJECTS) | $(BUILD)
	$(CC) $(CFLAGS) -Werror $(NATIVE_FLAGS) -DLOTUS_NATIVE_STATE_CHECK -c $< -o $@
$(BUILD)/native_baseline: native/hybrid_driver.c preview/preview_audio_test.c $(BUILD)/native_state_core.o $(OBJECTS)
	$(CC) $(CFLAGS) -Werror $< $(BUILD)/native_state_core.o $(OBJECTS) -o $@
$(BUILD)/native_hybrid: native/hybrid_driver.c preview/preview_audio_test.c $(BUILD)/native_state_core.o $(BUILD)/m68kcpu_dispatch.o $(NATIVE_OTHER_OBJECTS)
	$(CC) $(CFLAGS) -Werror -DLOTUS_HYBRID $< $(BUILD)/native_state_core.o $(BUILD)/m68kcpu_dispatch.o $(NATIVE_OTHER_OBJECTS) -o $@
native-hybrid: $(BUILD)/native_baseline $(BUILD)/native_hybrid

# Private, locally generated hybrid application; never distribute its binary.
# PRIVATE_ADF is optional and must remain outside source control.
PRIVATE_ADF ?=
SPARKLE_DIR ?= $(HOME)/Library/CodexBuilds/Dependencies/Sparkle-2.10.1
SPARKLE_ENV = DYLD_FRAMEWORK_PATH="$(SPARKLE_DIR)"
SPARKLE_FLAGS = -D LOTUS_SPARKLE -F "$(SPARKLE_DIR)" -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks

.PHONY: preview-hybrid-check preview-hybrid-app
$(BUILD)/InteractivePreviewHybrid: preview/InteractivePreview.swift preview/GameConfiguration.swift preview/CRTMaskLibrary.swift preview/PresentationTimeline.swift preview/DemosceneTheme.swift preview/UpdateCheck.swift preview/PrivateGameData.swift preview/SparkleUpdates.swift preview/ControllerMapping.swift preview/ControllerMappingWindow.swift save-studio/BackupEngine.swift preview/LotusSaveStudio.swift preview/LotusManualWindow.swift interface/InterfaceEngine.swift interface/InterfaceInteraction.swift interface/InterfaceQuickMenu.swift interface/InterfaceQuickOverlay.swift interface/InterfaceHostSession.swift preview/LotusInterfaceSession.swift preview/LotusQuickSettings.swift preview/LotusInterfaceProfile.swift preview/ConfigurationWindow.swift preview/GameArchive.swift preview/ArchiveReaderState.swift preview/ArchiveReaderWindow.swift preview/LotusShowcase.swift preview/LotusShowcaseView.swift preview/DisplayD7.swift preview/CRTDisplay.swift preview/DisplayEngine.swift preview/HostPCMOutput.swift $(ARK_SWIFT_SOURCES) saga/SagaOptions.swift saga/SagaOptionsView.swift saga/SagaPreferencesDialog.swift preview/PreviewBridge.h preview/classic_hid.h preview/lotus_preview.h preview/display_compare.h $(BUILD)/display_compare.o $(BUILD)/classic_hid.o $(BUILD)/lotus_preview.o $(BUILD)/m68kcpu_dispatch.o $(NATIVE_OTHER_OBJECTS) $(ARK_LINK)
	$(SWIFTC) $(ARK_SWIFT_FLAGS) -D LOTUS_HYBRID_PREVIEW $(SPARKLE_FLAGS) -D DISPLAY_NATIVE_COMPARE -swift-version 5 -O -import-objc-header preview/PreviewBridge.h -framework Cocoa -framework WebKit -framework PDFKit -framework ImageIO -framework UniformTypeIdentifiers -framework Metal -framework MetalKit -framework GameController -framework AVFoundation -framework IOKit $< preview/GameConfiguration.swift preview/CRTMaskLibrary.swift preview/PresentationTimeline.swift preview/DemosceneTheme.swift preview/UpdateCheck.swift preview/PrivateGameData.swift preview/SparkleUpdates.swift preview/ControllerMapping.swift preview/ControllerMappingWindow.swift save-studio/BackupEngine.swift preview/LotusSaveStudio.swift preview/LotusManualWindow.swift interface/InterfaceEngine.swift interface/InterfaceInteraction.swift interface/InterfaceQuickMenu.swift interface/InterfaceQuickOverlay.swift interface/InterfaceHostSession.swift preview/LotusInterfaceSession.swift preview/LotusQuickSettings.swift preview/LotusInterfaceProfile.swift preview/ConfigurationWindow.swift preview/GameArchive.swift preview/ArchiveReaderState.swift preview/ArchiveReaderWindow.swift preview/LotusShowcase.swift preview/LotusShowcaseView.swift preview/DisplayD7.swift preview/CRTDisplay.swift preview/DisplayEngine.swift preview/HostPCMOutput.swift $(ARK_SWIFT_SOURCES) saga/SagaOptions.swift saga/SagaOptionsView.swift saga/SagaPreferencesDialog.swift $(BUILD)/display_compare.o $(BUILD)/classic_hid.o $(BUILD)/lotus_preview.o $(BUILD)/m68kcpu_dispatch.o $(NATIVE_OTHER_OBJECTS) $(ARK_SWIFT_LINK) -o $@
preview-hybrid-check: $(BUILD)/InteractivePreviewHybrid
	$(SPARKLE_ENV) $(BUILD)/InteractivePreviewHybrid --update-test
	$(SPARKLE_ENV) $(BUILD)/InteractivePreviewHybrid --configuration-test
	$(SPARKLE_ENV) $(BUILD)/InteractivePreviewHybrid --backup-test
	$(SPARKLE_ENV) $(BUILD)/InteractivePreviewHybrid --quick-settings-test
	$(SPARKLE_ENV) $(BUILD)/InteractivePreviewHybrid --input-test
	$(SPARKLE_ENV) $(BUILD)/InteractivePreviewHybrid --metal-test
	$(SPARKLE_ENV) $(BUILD)/InteractivePreviewHybrid --audio-test
	$(SPARKLE_ENV) $(BUILD)/InteractivePreviewHybrid --hid-test
preview-hybrid-app: $(BUILD)/InteractivePreviewHybrid
	preview/package-app.sh "$(BUILD)/InteractivePreviewHybrid" "$(BUILD)/Ultimate Lotus 2 — 0.27 Qualification.app" preview/Info-Hybrid.plist "$(PRIVATE_ADF)" "$(SPARKLE_DIR)"

.PHONY: native-decode-check
native-decode-check:
	$(PYTHON) native/decode_audit.py

.PHONY: native-move-bus-check
$(BUILD)/move_bus_test: native/move_bus_test.c native/native68k.h native/native_ea.h native/native_arm64.h | $(BUILD)
	$(CC) $(CFLAGS) -Werror -I native $< -o $@
native-move-bus-check: $(BUILD)/move_bus_test
	$(BUILD)/move_bus_test

.PHONY: native-bit-irq-check
$(BUILD)/bit_irq_test: native/bit_irq_test.c native/native68k.h native/native_ea.h native/native_arm64.h | $(BUILD)
	$(CC) $(CFLAGS) -Werror -I native $< -o $@
native-bit-irq-check: $(BUILD)/bit_irq_test
	$(BUILD)/bit_irq_test

.PHONY: native-clr-bus-check
$(BUILD)/clr_bus_test: native/clr_bus_test.c native/native68k.h native/native_ea.h native/native_arm64.h | $(BUILD)
	$(CC) $(CFLAGS) -Werror -I native $< -o $@
native-clr-bus-check: $(BUILD)/clr_bus_test
	$(BUILD)/clr_bus_test

.PHONY: native-asm-check
$(BUILD)/arm64_test: native/arm64_test.c native/native_arm64.h | $(BUILD)
	$(CC) $(CFLAGS) -Werror -I native $< -o $@
native-asm-check: $(BUILD)/arm64_test
	$(BUILD)/arm64_test

.PHONY: preview-timing-check
$(BUILD)/preview_timing_test: preview/timing_test.c $(BUILD)/lotus_preview.o $(OBJECTS)
	$(CC) $(CFLAGS) -Werror -I preview -I "$(SRC)" $< $(BUILD)/lotus_preview.o $(OBJECTS) -o $@
$(BUILD)/preview_timing_hybrid: preview/timing_test.c $(BUILD)/lotus_preview.o $(BUILD)/m68kcpu_dispatch.o $(NATIVE_OTHER_OBJECTS)
	$(CC) $(CFLAGS) -Werror -DLOTUS_HYBRID -I preview -I "$(SRC)" $< $(BUILD)/lotus_preview.o $(BUILD)/m68kcpu_dispatch.o $(NATIVE_OTHER_OBJECTS) -o $@
preview-timing-check: $(BUILD)/preview_timing_test $(BUILD)/preview_timing_hybrid
	$(BUILD)/preview_timing_test
	$(BUILD)/preview_timing_hybrid

# Explicit research targets, never part of the stable build/check path.
.PHONY: saga-r4-check saga-r4-benchmark saga-r4-metal-benchmark
saga-r4-check:
	sh saga/check-r4.sh
saga-r4-benchmark: | $(BUILD)
	sh saga/check-benchmark.sh "$(abspath $(BUILD))/saga-r4-cpu.json"
saga-r4-metal-benchmark: | $(BUILD)
	SAGA_METAL=1 sh saga/check-benchmark.sh "$(abspath $(BUILD))/saga-r4-metal.json"

.PHONY: display-engine-check
display-engine-check:
	sh display-tests/check-display.sh

.PHONY: display-rtg-metal-check
display-rtg-metal-check:
	sh display-tests/check-rtg-metal.sh

.PHONY: display-ocs-metal-check
display-ocs-metal-check: | $(BUILD)
	$(SWIFTC) -swift-version 5 -O -framework Cocoa -framework Metal preview/DisplayEngine.swift preview/GameConfiguration.swift preview/PresentationTimeline.swift preview/CRTMaskLibrary.swift preview/DisplayD7.swift preview/CRTDisplay.swift display-tests/OCSMetalTest.swift -o $(BUILD)/display-ocs-metal-test
	$(BUILD)/display-ocs-metal-test

.PHONY: display-d7-check
display-d7-check: | $(BUILD)
	$(SWIFTC) -swift-version 5 -O -framework Metal preview/DisplayD7.swift display-tests/DisplayD7Test.swift -o $(BUILD)/display-d7-test
	$(BUILD)/display-d7-test

# Opt-in visible synthetic window, no game data; never part of unattended checks.
.PHONY: display-d7-pacing-probe
display-d7-pacing-probe: | $(BUILD)
	$(SWIFTC) -swift-version 5 -O -framework Cocoa -framework Metal -framework MetalKit preview/DisplayD7.swift display-tests/DisplayD7PacingProbe.swift -o $(BUILD)/display-d7-pacing-probe
	$(BUILD)/display-d7-pacing-probe

.PHONY: display-d8-check
display-d8-check: | $(BUILD)
	$(SWIFTC) -swift-version 5 -O -framework Metal preview/DisplayD7.swift display-tests/DisplayD8Test.swift -o $(BUILD)/display-d8-test
	$(BUILD)/display-d8-test

.PHONY: display-d9-check
display-d9-check: | $(BUILD)
	$(SWIFTC) -swift-version 5 -O -framework Metal preview/DisplayD7.swift display-tests/DisplayD9Test.swift -o $(BUILD)/display-d9-test
	$(BUILD)/display-d9-test
