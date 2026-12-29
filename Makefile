CC = clang
SWIFTC = swiftc
METAL_PACING_DIR = shared/metal_pacing
METAL_PACING_FILES = $(METAL_PACING_DIR)/ump.h $(METAL_PACING_DIR)/module.modulemap
METAL_PACING_SWIFT = -I $(METAL_PACING_DIR)
CFLAGS = -O3 -Wall -Wextra
BUILD = $(if $(strip $(FAITHFUL_SOURCE)),build-faithful,build)
IE17_STUDIO_SOURCES = interface/InterfaceDemosceneFX.swift \
                      interface/InterfacePresentation.swift \
                      interface/InterfacePresentationChrome.swift \
                      interface/InterfaceStudioOptions.swift \
                      interface/InterfaceStudioText.swift \
                      interface/InterfaceSetupPanel.swift \
                      interface/InterfacePaulaControls.swift
MUSASHI ?= ../musashi
SRC = research
HEADERS = $(wildcard $(SRC)/*.h)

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

# Optional pinned AmigaRecompKit Original audio runtime. The app remains one
# product; both original backends can be selected in the linked executable.
DESIGN_STUDIO_SOURCE ?= $(ARK_SOURCE)/interface-engine/InterfaceDesignStudio.swift
ARK_SOURCE ?=
NC13_SOURCE ?=
NC13_FLAGS = $(if $(NC13_SOURCE),-DLOTUS_NC13)
ifneq ($(strip $(LOTUS_NC_SOURCE)),)
ifeq ($(strip $(ARK_AS04_SOURCE)),)
$(error The NC comparison requires the AS04 Faithful experiment)
endif
NC_OVERLAY_FLAGS = -I "$(abspath $(BUILD))/nc-headers" -I "$(LOTUS_NC_SOURCE)/neo-chipset" -DLOTUS_NC$(LOTUS_NC_VERSION)
NC_SWIFT_FLAGS = -D LOTUS_NC_BENCH -D LOTUS_NC$(LOTUS_NC_VERSION)
NC_PREPARE = python3 qualification/nc29/overlay.py "$(LOTUS_NC_VERSION)" "$(LOTUS_NC_SOURCE)" "$(ARK_BUILD)/shared-headers" "$(abspath $(BUILD))/nc-headers"
endif
# Both 68000 profiles come from one checked build of the Timing T3 tree.
# The historical RC1 checkout cannot provide the Timing T3 API.
ifneq ($(strip $(NEO68K_RC1_SOURCE)),)
$(error Use NEO68K_SOURCE with the pinned C14 checkout for 0.36)
endif
NEO68K_SOURCE ?=
ifneq ($(strip $(FAITHFUL_SOURCE)),)
ifeq ($(strip $(NEO68K_SOURCE)),)
$(error Faithful also requires the pinned C14 NEO68K_SOURCE)
endif
ifneq ($(strip $(LOTUS_NC_SOURCE)),)
ifneq ($(words $(LOTUS_NC_VERSION)),1)
$(error Set LOTUS_NC_VERSION to 28 or 29)
endif
ifneq ($(filter 28 29,$(LOTUS_NC_VERSION)),$(LOTUS_NC_VERSION))
$(error Invalid NC version)
endif
ifneq ($(BUILD),build-nc$(LOTUS_NC_VERSION))
$(error Use the isolated build-nc$(LOTUS_NC_VERSION) directory)
endif
else
ifneq ($(BUILD),build-faithful)
$(error Use the isolated build-faithful directory)
endif
endif
endif
NEO68K_FLAGS =
NEO68K_SWIFT_FLAGS =
NEO68K_LIB =
ifneq ($(strip $(NEO68K_SOURCE)),)
ifeq ($(strip $(ARK_SOURCE)),)
$(error The NEO68K consumer also needs ARK_SOURCE)
endif
NEO68K_FLAGS = -DLOTUS_NEO68K -DLOTUS_C14 -I "$(NEO68K_SOURCE)/native"
NEO68K_SWIFT_FLAGS = -D LOTUS_NEO68K_UI -D LOTUS_C14_UI
NEO68K_LIB = $(BUILD)/libneo68k-c14.a
NEO68K_NAMES = neo68k_bus_cpu neo68k_bus_exception neo68k_bus_prefetch neo68k_runtime neo68k_exception neo68k_memory_bridge neo68k_ram_flight neo68k_exception_flight
.PHONY: neo68k-pin-check
neo68k-pin-check:
	test "$$(git -C "$(NEO68K_SOURCE)" rev-parse HEAD)" = a9891e4c56ec76bf8f63a132cddf22e505b86b35
	test -z "$$(git -C "$(NEO68K_SOURCE)" status --porcelain -- native)"
$(BUILD)/neo68k-c14/%.o: $(NEO68K_SOURCE)/native/%.c | $(BUILD) neo68k-pin-check
	mkdir -p $(BUILD)/neo68k-c14
	$(CC) $(CFLAGS) -Werror -I "$(NEO68K_SOURCE)/native" -c $< -o $@
$(NEO68K_LIB): $(addprefix $(BUILD)/neo68k-c14/,$(addsuffix .o,$(NEO68K_NAMES)))
	ar rcs $@ $^
ifneq ($(strip $(FAITHFUL_SOURCE)),)
NEO68K_FLAGS += -DLOTUS_FAITHFUL
NEO68K_SWIFT_FLAGS += -D LOTUS_FAITHFUL -Xcc -DLOTUS_FAITHFUL
$(BUILD)/InteractivePreviewARK: qualification/faithful/controls.h qualification/faithful/stage.h
$(BUILD)/faithful_race: qualification/faithful/race.c qualification/faithful/stage.h qualification/faithful/controls.h $(BUILD)/lotus_preview_ark.o $(NEO68K_LIB) $(OBJECTS)
	$(CC) $(CFLAGS) -Werror -UNDEBUG -I preview $< $(BUILD)/lotus_preview_ark.o $(NEO68K_LIB) $(OBJECTS) $(PREVIEW_ARK_LIBS) -o $@
.PHONY: faithful-race-check
faithful-race-check: $(BUILD)/faithful_race
	bash qualification/faithful/check.sh "$(PRIVATE_ADF)"
NEO68K_LIB += $(BUILD)/libfaithful.a
.PHONY: faithful-ports-check faithful-stage-check
$(BUILD)/faithful_ports: qualification/faithful/ports.c $(BUILD)/libfaithful.a ark-preview-prepare
	$(CC) $(CFLAGS) -Werror -UNDEBUG -I preview -I "$(FAITHFUL_SOURCE)/native" -I "$(ARK_BUILD)/shared-headers" $< $(BUILD)/libfaithful.a -o $@
faithful-ports-check: $(BUILD)/faithful_ports
	$(BUILD)/faithful_ports pal 8
	$(BUILD)/faithful_ports ntsc 8
faithful-stage-check: $(BUILD)/faithful_race
	bash qualification/faithful/stage.sh "$(PRIVATE_ADF)"
.PHONY: faithful-pin-check
faithful-pin-check:
	test "$$(git -C "$(FAITHFUL_SOURCE)" rev-parse HEAD)" = 779c208de8d43636b63fea4cd2e90d9bac1a8d1d
	test -z "$$(git -C "$(FAITHFUL_SOURCE)" status --porcelain -- native)"
$(BUILD)/libfaithful.a: qualification/faithful/build-core.sh preview/faithful_bridge.c preview/faithful_bridge.h $(wildcard $(FAITHFUL_SOURCE)/native/*.h) $(addprefix $(FAITHFUL_SOURCE)/native/,$(addsuffix .c,$(NEO68K_NAMES))) | faithful-pin-check
	CC="$(CC)" bash qualification/faithful/build-core.sh "$(FAITHFUL_SOURCE)" "$(BUILD)" $(NEO68K_NAMES)
endif
.PHONY: neo68k-adapter-check
neo68k-adapter-check: $(BUILD)/neo68k_adapter_test
	$(BUILD)/neo68k_adapter_test t3
	$(BUILD)/neo68k_adapter_test rc1
	$(BUILD)/neo68k_adapter_test odd
	$(BUILD)/neo68k_adapter_test irq
ifneq ($(strip $(FAITHFUL_SOURCE)),)
	$(BUILD)/neo68k_adapter_test faithful-t3
	$(BUILD)/neo68k_adapter_test faithful-odd
	$(BUILD)/neo68k_adapter_test faithful-irq
endif
$(BUILD)/neo68k_adapter_test: qualification/neo68k-t3/adapter_test.c preview/lotus_preview.c preview/lotus_scanline.h preview/lotus_preview.h preview/lotus_neo68k.inc $(NEO68K_LIB) $(HEADERS) $(OBJECTS) | $(BUILD) neo68k-pin-check
	$(CC) $(CFLAGS) -Werror -UNDEBUG $(NEO68K_FLAGS) -I "$(SRC)" -I "$(MUSASHI)" -I preview $< $(OBJECTS) $(NEO68K_LIB) -o $@

$(BUILD)/neo68k_boot: qualification/neo68k-t3/boot.c $(BUILD)/lotus_preview_ark.o $(NEO68K_LIB) $(OBJECTS)
	$(CC) $(CFLAGS) -Werror -UNDEBUG -I preview $< $(BUILD)/lotus_preview_ark.o $(NEO68K_LIB) $(OBJECTS) $(PREVIEW_ARK_LIBS) -o $@
.PHONY: neo68k-boot-check
neo68k-boot-check: $(BUILD)/neo68k_boot
	@test -n "$(PRIVATE_ADF)"
	@set -e; for mode in pal ntsc; do \
	  for step in 1 2; do \
	    $(BUILD)/neo68k_boot "$(PRIVATE_ADF)" $$mode $$step > "$(BUILD)/$$mode-$$step.txt"; \
	  done; \
	  cmp "$(BUILD)/$$mode-1.txt" "$(BUILD)/$$mode-2.txt"; \
	  cat "$(BUILD)/$$mode-1.txt"; \
	done

endif
PREVIEW_CORE_OBJECT = $(BUILD)/lotus_preview.o
PREVIEW_EXECUTABLE = $(BUILD)/InteractivePreview
PREVIEW_HYBRID_EXECUTABLE = $(BUILD)/InteractivePreviewHybrid
PREVIEW_ARK_LIBS =
PREVIEW_ARK_SWIFT_FLAGS =
ARK_AS04_SOURCE ?=
AS04_FLAGS =
AS04_OBJECT =
ifneq ($(strip $(ARK_AS04_SOURCE)),)
ifeq ($(strip $(FAITHFUL_SOURCE)),)
$(error AS04 is restricted to the isolated experimental Faithful build)
endif
ifeq ($(strip $(NC13_SOURCE)),)
$(error AS04 requires the pinned NC13 raster)
endif
ifeq ($(strip $(ARK_SOURCE)),)
$(error AS04 requires the pinned ARK runtime)
endif
AS04_FLAGS = -DLOTUS_ARK_AS04 -I "$(ARK_AS04_SOURCE)/apple-silicon"
ifeq ($(AS04_PALETTE_EXPERIMENT),1)
AS04_FLAGS += -DLOTUS_AS04_PALETTE_EXPERIMENT
endif
AS04_OBJECT = $(BUILD)/ark_as04_backend.o
.PHONY: as04-pin-check
as04-pin-check:
	test "$$(git -C "$(ARK_AS04_SOURCE)" rev-parse HEAD)" = abab45e1e7fb4c79722ed4bbab504199d0430a3d
	test -z "$$(git -C "$(ARK_AS04_SOURCE)" status --porcelain -- apple-silicon hardware)"
	test "$$(git -C "$(NC13_SOURCE)" rev-parse HEAD)" = bea4ef0d069e33c76cc5ca02e550b5ed821110f0
	test -z "$$(git -C "$(NC13_SOURCE)" status --porcelain -- hardware)"
	cmp "$(NC13_SOURCE)/hardware/ocs_snapshot.h" "$(ARK_AS04_SOURCE)/hardware/ocs_snapshot.h"
$(AS04_OBJECT): $(ARK_AS04_SOURCE)/apple-silicon/ark_backend.c | $(BUILD) as04-pin-check
	$(CC) $(CFLAGS) -Werror -c $< -o $@
.PHONY: as04-raster-check
as04-raster-check: $(AS04_OBJECT) as04-pin-check
	$(CC) $(CFLAGS) -std=c11 -Werror -UNDEBUG $(AS04_FLAGS) -I preview -I "$(NC13_SOURCE)/hardware" qualification/as04/raster.c qualification/as04/reference.c $(AS04_OBJECT) -o $(BUILD)/as04-raster-check
	$(BUILD)/as04-raster-check
	$(CC) $(CFLAGS) -std=c11 -Werror -UNDEBUG $(AS04_FLAGS) -DLOTUS_AS04_PALETTE_EXPERIMENT -I preview -I "$(NC13_SOURCE)/hardware" qualification/as04/raster.c qualification/as04/reference.c $(AS04_OBJECT) -o $(BUILD)/as04-palette-check
	$(BUILD)/as04-palette-check
	$(CC) $(CFLAGS) -std=c11 -Werror -UNDEBUG $(AS04_FLAGS) -I preview -I "$(NC13_SOURCE)/hardware" qualification/as04/bench.c $(AS04_OBJECT) -o $(BUILD)/as04-bench
	$(BUILD)/as04-bench
endif
PREVIEW_ARK_SWIFT_SOURCES =
ifneq ($(strip $(ARK_SOURCE)),)
ARK_BUILD = $(abspath $(BUILD))/ark-consumer
PREVIEW_CORE_OBJECT = $(BUILD)/lotus_preview_ark.o
PREVIEW_EXECUTABLE = $(BUILD)/InteractivePreviewARK
PREVIEW_HYBRID_EXECUTABLE = $(BUILD)/InteractivePreviewHybridARK
ARK_RUNTIME = $(ARK_BUILD)/ark-runtime
PREVIEW_ARK_LIBS = $(AS04_OBJECT) "$(ARK_RUNTIME)/libark_paula_bridge.a" "$(ARK_RUNTIME)/paula/libpaula_host.a" "$(ARK_RUNTIME)/paula/libpaula_spatial.a" "$(ARK_RUNTIME)/paula/libpaula_acoustic.a" "$(ARK_RUNTIME)/paula/libpaula_dsp.a" "$(ARK_RUNTIME)/paula/libpaula_capture.a" "$(ARK_RUNTIME)/paula/libpaula_meter.a" "$(ARK_RUNTIME)/paula/libpaula_studio.a" -lc++
PREVIEW_ARK_SWIFT_FLAGS = $(if $(NC13_SOURCE),-D LOTUS_NC13_UI) -D LOTUS_ARK_AUDIO_QUALIFICATION -D PAULA_HD_RC2 -D PAULA_HD_RC7 -Xcc -DLOTUS_ARK_PAULA -Xcc -I -Xcc "$(ARK_SOURCE)/audio/paula_hd/include"
PREVIEW_ARK_SWIFT_SOURCES = $(abspath $(ARK_SOURCE))/audio/paula_hd/apple/PaulaLiveSpatialGraph.swift $(abspath $(ARK_SOURCE))/audio/paula_hd/apple/PaulaStudioLive.swift $(abspath $(ARK_SOURCE))/audio/paula_hd/apple/PaulaMastering.swift $(abspath $(ARK_SOURCE))/audio/paula_hd/apple/PaulaAudioRoutes.swift $(abspath $(ARK_SOURCE))/audio/paula_hd/apple/PaulaAdaptiveBuffer.swift $(abspath $(ARK_SOURCE))/audio/paula_hd/apple/PaulaAVTimeline.swift
.PHONY: ark-preview-prepare
ark-preview-prepare: | $(BUILD)
	cmake -S qualification/ark-consumer -B "$(ARK_BUILD)" -DCMAKE_BUILD_TYPE=Release -DARK_SOURCE="$(abspath $(ARK_SOURCE))" -DMUSASHI="$(abspath $(MUSASHI))" -DNC13_SOURCE="$(NC13_SOURCE)"
	cmake --build "$(ARK_BUILD)" --target ark_paula_bridge paula_meter paula_studio --parallel 2
$(BUILD)/lotus_preview_ark.o: preview/lotus_preview.c preview/lotus_scanline.h preview/lotus_as04_raster.h $(AS04_OBJECT) preview/lotus_preview.h preview/lotus_neo68k.inc preview/lotus_nc13_copper.h $(NEO68K_LIB) $(HEADERS) $(OBJECTS) ark-preview-prepare $(if $(NEO68K_LIB),neo68k-pin-check) | $(BUILD)
	$(NC_PREPARE)
	$(CC) $(CFLAGS) -Werror $(NEO68K_FLAGS) $(NC13_FLAGS) $(AS04_FLAGS) $(NC_OVERLAY_FLAGS) -DLOTUS_ARK_PAULA -I "$(ARK_BUILD)/shared-headers" -I "$(ARK_SOURCE)/runtime" -I "$(ARK_SOURCE)/audio/paula_hd/include" -I "$(MUSASHI)" -I preview -c $< -o $@
endif

# Experimental interactive macOS frontend (Apple Silicon).
CONTROLLER_FEEDBACK_SWIFT = $(sort $(wildcard controller-engine/*.swift))
.PHONY: interface-ie17-check
interface-ie17-check:
	$(PYTHON) interface/validation/check_ie17.py $(if $(INTERFACE_SOURCE),"$(INTERFACE_SOURCE)")

.PHONY: preview preview-app preview-check
$(BUILD)/lotus_preview.o: preview/lotus_preview.c preview/lotus_scanline.h preview/lotus_preview.h $(HEADERS) $(OBJECTS) | $(BUILD)
	$(CC) $(CFLAGS) -Werror -I "$(SRC)" -I "$(MUSASHI)" -I preview -c $< -o $@
$(BUILD)/preview_core_test: preview/preview_core_test.c preview/lotus_preview.h $(BUILD)/lotus_preview.o $(OBJECTS)
	$(CC) $(CFLAGS) -Werror $< $(BUILD)/lotus_preview.o $(OBJECTS) -o $@
$(BUILD)/classic_hid.o: preview/classic_hid.c preview/classic_hid.h controller-engine/ControllerEngineInputTrace.h controller-engine/HIDAxisValue.inc | $(BUILD)
	$(CC) $(CFLAGS) -Werror -c $< -o $@
$(BUILD)/display_compare.o: preview/display_compare.c preview/display_compare.h | $(BUILD)
	$(CC) $(CFLAGS) -std=c11 -Werror -c $< -o $@
$(PREVIEW_EXECUTABLE): preview/InteractivePreview.swift preview/DisplayQualification.swift preview/DisplayStudioRenderer.swift preview/DisplayStudio.swift preview/DisplayCheck.swift preview/MonitorGallery.swift preview/GameConfiguration.swift preview/LotusRestart.swift preview/CRTMaskLibrary.swift preview/PresentationTimeline.swift preview/DemosceneTheme.swift preview/LotusWindowDetails.swift preview/UpdateCheck.swift preview/PrivateGameData.swift preview/SparkleUpdates.swift preview/ControllerMapping.swift preview/ControllerMappingWindow.swift $(CONTROLLER_FEEDBACK_SWIFT) save-studio/BackupEngine.swift preview/LotusSaveStudio.swift preview/LotusManualWindow.swift interface/InterfaceEngine.swift interface/InterfaceInteraction.swift interface/InterfaceQuickMenu.swift interface/InterfaceQuickOverlay.swift interface/InterfaceHostSession.swift interface/InterfaceVisualStudio.swift interface/InterfaceVisualLibrary.swift interface/InterfaceVisualPanel.swift interface/InterfaceVisualProfilesPanel.swift preview/LotusVisualAdapter.swift preview/LotusVisualWindow.swift preview/LotusInterfacePreferences.swift preview/LotusMenuWindow.swift interface/InterfaceLanguage.swift interface/InterfacePauseOverlay.swift interface/InterfaceLocalizedPanels.swift interface/InterfaceMenuNavigation.swift interface/InterfaceMenuPanel.swift interface/InterfaceMenuAppKitKeys.swift interface/InterfaceFeatureMenu.swift preview/LotusInterfaceSession.swift preview/LotusQuickSettings.swift preview/LotusInterfaceProfile.swift preview/LotusSetupWizard.swift $(IE17_STUDIO_SOURCES) preview/ConfigurationWindow.swift $(DESIGN_STUDIO_SOURCE) preview/GameArchive.swift preview/ArchiveReaderState.swift preview/ArchiveReaderWindow.swift preview/LotusShowcase.swift preview/LotusShowcaseView.swift preview/DisplayD7.swift $(METAL_PACING_FILES) preview/CRTDisplay.swift preview/DisplayEngine.swift preview/HostPCMOutput.swift preview/AudioRouteDiagnostics.swift $(PREVIEW_ARK_SWIFT_SOURCES) saga/SagaOptions.swift saga/SagaOptionsView.swift saga/SagaPreferencesDialog.swift preview/PreviewBridge.h preview/classic_hid.h preview/lotus_preview.h preview/display_compare.h $(BUILD)/display_compare.o $(BUILD)/classic_hid.o $(PREVIEW_CORE_OBJECT) $(OBJECTS) $(NEO68K_LIB)
	$(SWIFTC) $(METAL_PACING_SWIFT) $(NEO68K_SWIFT_FLAGS) $(NC_SWIFT_FLAGS) $(SPARKLE_FLAGS) $(PREVIEW_ARK_SWIFT_FLAGS) -D DISPLAY_NATIVE_COMPARE -swift-version 5 -O -import-objc-header preview/PreviewBridge.h -framework Cocoa -framework WebKit -framework PDFKit -framework ImageIO -framework UniformTypeIdentifiers -framework Metal -framework MetalFX -framework MetalKit -framework GameController -framework AVFoundation -framework IOKit $< preview/DisplayQualification.swift preview/DisplayStudioRenderer.swift preview/DisplayStudio.swift preview/DisplayCheck.swift preview/MonitorGallery.swift preview/GameConfiguration.swift preview/LotusRestart.swift preview/CRTMaskLibrary.swift preview/PresentationTimeline.swift preview/DemosceneTheme.swift preview/LotusWindowDetails.swift preview/UpdateCheck.swift preview/PrivateGameData.swift preview/SparkleUpdates.swift preview/ControllerMapping.swift preview/ControllerMappingWindow.swift $(CONTROLLER_FEEDBACK_SWIFT) save-studio/BackupEngine.swift preview/LotusSaveStudio.swift preview/LotusManualWindow.swift interface/InterfaceEngine.swift interface/InterfaceInteraction.swift interface/InterfaceQuickMenu.swift interface/InterfaceQuickOverlay.swift interface/InterfaceHostSession.swift interface/InterfaceVisualStudio.swift interface/InterfaceVisualLibrary.swift interface/InterfaceVisualPanel.swift interface/InterfaceVisualProfilesPanel.swift preview/LotusVisualAdapter.swift preview/LotusVisualWindow.swift preview/LotusInterfacePreferences.swift preview/LotusMenuWindow.swift interface/InterfaceLanguage.swift interface/InterfacePauseOverlay.swift interface/InterfaceLocalizedPanels.swift interface/InterfaceMenuNavigation.swift interface/InterfaceMenuPanel.swift interface/InterfaceMenuAppKitKeys.swift interface/InterfaceFeatureMenu.swift preview/LotusInterfaceSession.swift preview/LotusQuickSettings.swift preview/LotusInterfaceProfile.swift preview/LotusSetupWizard.swift $(IE17_STUDIO_SOURCES) preview/ConfigurationWindow.swift $(DESIGN_STUDIO_SOURCE) preview/GameArchive.swift preview/ArchiveReaderState.swift preview/ArchiveReaderWindow.swift preview/LotusShowcase.swift preview/LotusShowcaseView.swift preview/DisplayD7.swift preview/CRTDisplay.swift preview/DisplayEngine.swift preview/HostPCMOutput.swift preview/AudioRouteDiagnostics.swift $(PREVIEW_ARK_SWIFT_SOURCES) saga/SagaOptions.swift saga/SagaOptionsView.swift saga/SagaPreferencesDialog.swift $(BUILD)/display_compare.o $(BUILD)/classic_hid.o $(PREVIEW_CORE_OBJECT) $(OBJECTS) $(PREVIEW_ARK_LIBS) $(NEO68K_LIB) -o $@
preview: $(PREVIEW_EXECUTABLE) $(BUILD)/preview_core_test
preview-check: preview interface-ie17-check
	sh display-tests/check-launch-options.sh $(PREVIEW_EXECUTABLE) "$(SPARKLE_DIR)"
	$(SPARKLE_ENV) $(PREVIEW_EXECUTABLE) --update-test
	$(SPARKLE_ENV) $(PREVIEW_EXECUTABLE) --configuration-test
	$(SPARKLE_ENV) $(PREVIEW_EXECUTABLE) --backup-test
	$(SPARKLE_ENV) $(PREVIEW_EXECUTABLE) --quick-settings-test
	$(SPARKLE_ENV) $(PREVIEW_EXECUTABLE) --input-test
	$(SPARKLE_ENV) $(PREVIEW_EXECUTABLE) --metal-test
	$(SPARKLE_ENV) $(PREVIEW_EXECUTABLE) --audio-test
	$(SPARKLE_ENV) $(PREVIEW_EXECUTABLE) --hid-test
preview-app: preview
	preview/package-app.sh "$(PREVIEW_EXECUTABLE)" "$(BUILD)/Ultimate Lotus 2.app" preview/Info-Hybrid.plist "$(PRIVATE_ADF)" "$(SPARKLE_DIR)"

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
$(BUILD)/native_profile_core.o: preview/lotus_preview.c preview/lotus_scanline.h preview/lotus_preview.h native/native_research.h native/native68k.h native/native_ea.h native/native_arm64.h $(HEADERS) $(OBJECTS) | $(BUILD)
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
$(BUILD)/native_shadow_core.o: preview/lotus_preview.c preview/lotus_scanline.h preview/lotus_preview.h native/native_research.h native/native68k.h native/native_ea.h native/native_arm64.h $(BUILD)/native_generated.h $(HEADERS) $(OBJECTS)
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
$(BUILD)/native_state_core.o: preview/lotus_preview.c preview/lotus_scanline.h preview/lotus_preview.h $(HEADERS) $(OBJECTS) | $(BUILD)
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
ifneq ($(strip $(FAITHFUL_SOURCE)),)
SPARKLE_FLAGS =
else
SPARKLE_FLAGS = -D LOTUS_SPARKLE -F "$(SPARKLE_DIR)" -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks
endif

.PHONY: preview-hybrid-check preview-hybrid-app
$(PREVIEW_HYBRID_EXECUTABLE): preview/InteractivePreview.swift preview/DisplayQualification.swift preview/DisplayStudioRenderer.swift preview/DisplayStudio.swift preview/DisplayCheck.swift preview/MonitorGallery.swift preview/GameConfiguration.swift preview/LotusRestart.swift preview/CRTMaskLibrary.swift preview/PresentationTimeline.swift preview/DemosceneTheme.swift preview/LotusWindowDetails.swift preview/UpdateCheck.swift preview/PrivateGameData.swift preview/SparkleUpdates.swift preview/ControllerMapping.swift preview/ControllerMappingWindow.swift $(CONTROLLER_FEEDBACK_SWIFT) save-studio/BackupEngine.swift preview/LotusSaveStudio.swift preview/LotusManualWindow.swift interface/InterfaceEngine.swift interface/InterfaceInteraction.swift interface/InterfaceQuickMenu.swift interface/InterfaceQuickOverlay.swift interface/InterfaceHostSession.swift interface/InterfaceVisualStudio.swift interface/InterfaceVisualLibrary.swift interface/InterfaceVisualPanel.swift interface/InterfaceVisualProfilesPanel.swift preview/LotusVisualAdapter.swift preview/LotusVisualWindow.swift preview/LotusInterfacePreferences.swift preview/LotusMenuWindow.swift interface/InterfaceLanguage.swift interface/InterfacePauseOverlay.swift interface/InterfaceLocalizedPanels.swift interface/InterfaceMenuNavigation.swift interface/InterfaceMenuPanel.swift interface/InterfaceMenuAppKitKeys.swift interface/InterfaceFeatureMenu.swift preview/LotusInterfaceSession.swift preview/LotusQuickSettings.swift preview/LotusInterfaceProfile.swift preview/LotusSetupWizard.swift $(IE17_STUDIO_SOURCES) preview/ConfigurationWindow.swift $(DESIGN_STUDIO_SOURCE) preview/GameArchive.swift preview/ArchiveReaderState.swift preview/ArchiveReaderWindow.swift preview/LotusShowcase.swift preview/LotusShowcaseView.swift preview/DisplayD7.swift $(METAL_PACING_FILES) preview/CRTDisplay.swift preview/DisplayEngine.swift preview/HostPCMOutput.swift preview/AudioRouteDiagnostics.swift $(PREVIEW_ARK_SWIFT_SOURCES) saga/SagaOptions.swift saga/SagaOptionsView.swift saga/SagaPreferencesDialog.swift preview/PreviewBridge.h preview/classic_hid.h preview/lotus_preview.h preview/display_compare.h $(BUILD)/display_compare.o $(BUILD)/classic_hid.o $(PREVIEW_CORE_OBJECT) $(BUILD)/m68kcpu_dispatch.o $(NATIVE_OTHER_OBJECTS)
	$(SWIFTC) $(METAL_PACING_SWIFT) $(PREVIEW_ARK_SWIFT_FLAGS) -D LOTUS_HYBRID_PREVIEW $(SPARKLE_FLAGS) -D DISPLAY_NATIVE_COMPARE -swift-version 5 -O -import-objc-header preview/PreviewBridge.h -framework Cocoa -framework WebKit -framework PDFKit -framework ImageIO -framework UniformTypeIdentifiers -framework Metal -framework MetalFX -framework MetalKit -framework GameController -framework AVFoundation -framework IOKit $< preview/DisplayQualification.swift preview/DisplayStudioRenderer.swift preview/DisplayStudio.swift preview/DisplayCheck.swift preview/MonitorGallery.swift preview/GameConfiguration.swift preview/LotusRestart.swift preview/CRTMaskLibrary.swift preview/PresentationTimeline.swift preview/DemosceneTheme.swift preview/LotusWindowDetails.swift preview/UpdateCheck.swift preview/PrivateGameData.swift preview/SparkleUpdates.swift preview/ControllerMapping.swift preview/ControllerMappingWindow.swift $(CONTROLLER_FEEDBACK_SWIFT) save-studio/BackupEngine.swift preview/LotusSaveStudio.swift preview/LotusManualWindow.swift interface/InterfaceEngine.swift interface/InterfaceInteraction.swift interface/InterfaceQuickMenu.swift interface/InterfaceQuickOverlay.swift interface/InterfaceHostSession.swift interface/InterfaceVisualStudio.swift interface/InterfaceVisualLibrary.swift interface/InterfaceVisualPanel.swift interface/InterfaceVisualProfilesPanel.swift preview/LotusVisualAdapter.swift preview/LotusVisualWindow.swift preview/LotusInterfacePreferences.swift preview/LotusMenuWindow.swift interface/InterfaceLanguage.swift interface/InterfacePauseOverlay.swift interface/InterfaceLocalizedPanels.swift interface/InterfaceMenuNavigation.swift interface/InterfaceMenuPanel.swift interface/InterfaceMenuAppKitKeys.swift interface/InterfaceFeatureMenu.swift preview/LotusInterfaceSession.swift preview/LotusQuickSettings.swift preview/LotusInterfaceProfile.swift preview/LotusSetupWizard.swift $(IE17_STUDIO_SOURCES) preview/ConfigurationWindow.swift $(DESIGN_STUDIO_SOURCE) preview/GameArchive.swift preview/ArchiveReaderState.swift preview/ArchiveReaderWindow.swift preview/LotusShowcase.swift preview/LotusShowcaseView.swift preview/DisplayD7.swift preview/CRTDisplay.swift preview/DisplayEngine.swift preview/HostPCMOutput.swift preview/AudioRouteDiagnostics.swift $(PREVIEW_ARK_SWIFT_SOURCES) saga/SagaOptions.swift saga/SagaOptionsView.swift saga/SagaPreferencesDialog.swift $(BUILD)/display_compare.o $(BUILD)/classic_hid.o $(PREVIEW_CORE_OBJECT) $(BUILD)/m68kcpu_dispatch.o $(NATIVE_OTHER_OBJECTS) $(PREVIEW_ARK_LIBS) $(NEO68K_LIB) -o $@
preview-hybrid-check: $(PREVIEW_HYBRID_EXECUTABLE) interface-ie17-check
	$(SPARKLE_ENV) $(PREVIEW_HYBRID_EXECUTABLE) --update-test
	$(SPARKLE_ENV) $(PREVIEW_HYBRID_EXECUTABLE) --configuration-test
	$(SPARKLE_ENV) $(PREVIEW_HYBRID_EXECUTABLE) --backup-test
	$(SPARKLE_ENV) $(PREVIEW_HYBRID_EXECUTABLE) --quick-settings-test
	$(SPARKLE_ENV) $(PREVIEW_HYBRID_EXECUTABLE) --input-test
	$(SPARKLE_ENV) $(PREVIEW_HYBRID_EXECUTABLE) --metal-test
	$(SPARKLE_ENV) $(PREVIEW_HYBRID_EXECUTABLE) --audio-test
	$(SPARKLE_ENV) $(PREVIEW_HYBRID_EXECUTABLE) --hid-test
preview-hybrid-app: $(PREVIEW_HYBRID_EXECUTABLE)
	preview/package-app.sh "$(PREVIEW_HYBRID_EXECUTABLE)" "$(BUILD)/Ultimate Lotus 2 — 0.27 IE12 Visual Qualification.app" preview/Info-Hybrid.plist "$(PRIVATE_ADF)" "$(SPARKLE_DIR)"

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
	$(SWIFTC) $(METAL_PACING_SWIFT) -swift-version 5 -O -framework Cocoa -framework Metal -framework MetalFX preview/DisplayEngine.swift preview/GameConfiguration.swift preview/PresentationTimeline.swift preview/CRTMaskLibrary.swift preview/DisplayD7.swift preview/CRTDisplay.swift display-tests/OCSMetalTest.swift -o $(BUILD)/display-ocs-metal-test
	$(BUILD)/display-ocs-metal-test

.PHONY: lotus-scanline-check
lotus-scanline-check: | $(BUILD)
	$(CC) $(CFLAGS) -std=c11 -Werror -UNDEBUG -I preview -I "$(SRC)" display-tests/lotus_scanline_test.c -o $(BUILD)/lotus-scanline-test
	$(BUILD)/lotus-scanline-test

.PHONY: display-shared-metal-check
display-shared-metal-check: | $(BUILD)
	$(CC) -std=c11 -O2 -Wall -Wextra -Werror -UNDEBUG $(METAL_PACING_DIR)/test_ump.c -o $(BUILD)/test-ump
	$(BUILD)/test-ump
	$(SWIFTC) $(METAL_PACING_SWIFT) -swift-version 5 -O -framework Metal -framework QuartzCore preview/DisplayD7.swift display-tests/DrawablePoolTest.swift -o $(BUILD)/display-nc29-pool-test
	$(BUILD)/display-nc29-pool-test

.PHONY: display-d7-check
display-d7-check: | $(BUILD)
	$(SWIFTC) $(METAL_PACING_SWIFT) -swift-version 5 -O -framework Metal preview/DisplayD7.swift display-tests/DisplayD7Test.swift -o $(BUILD)/display-d7-test
	$(BUILD)/display-d7-test

# Opt-in visible synthetic window, no game data; never part of unattended checks.
.PHONY: display-d7-pacing-probe
display-d7-pacing-probe: | $(BUILD)
	$(SWIFTC) $(METAL_PACING_SWIFT) -swift-version 5 -O -framework Cocoa -framework Metal -framework MetalKit preview/DisplayD7.swift display-tests/DisplayD7PacingProbe.swift -o $(BUILD)/display-d7-pacing-probe
	$(BUILD)/display-d7-pacing-probe

.PHONY: display-d8-check
display-d8-check: | $(BUILD)
	$(SWIFTC) $(METAL_PACING_SWIFT) -swift-version 5 -O -framework Metal preview/DisplayD7.swift display-tests/DisplayD8Test.swift -o $(BUILD)/display-d8-test
	$(BUILD)/display-d8-test

.PHONY: display-d9-check
display-d9-check: | $(BUILD)
	$(SWIFTC) $(METAL_PACING_SWIFT) -swift-version 5 -O -framework Metal preview/DisplayD7.swift display-tests/DisplayD9Test.swift -o $(BUILD)/display-d9-test
	$(BUILD)/display-d9-test

.PHONY: display-d10-check
display-d10-check: | $(BUILD)
	$(SWIFTC) $(METAL_PACING_SWIFT) -swift-version 5 -O -framework Metal preview/DisplayD7.swift display-tests/DisplayD10Test.swift -o $(BUILD)/display-d10-test
	$(BUILD)/display-d10-test

.PHONY: display-d11-check
display-d11-check: | $(BUILD)
	$(SWIFTC) $(METAL_PACING_SWIFT) -swift-version 5 -O -framework Metal preview/DisplayD7.swift display-tests/DisplayD11Test.swift -o $(BUILD)/display-d11-test
	$(BUILD)/display-d11-test

.PHONY: display-d14-check display-d15-check display-d16-check
display-d14-check display-d15-check: display-d16-check
display-d16-check: | $(BUILD)
	$(SWIFTC) $(METAL_PACING_SWIFT) -D STUDIO_TEST -Onone -whole-module-optimization -swift-version 5 -framework AppKit -framework Metal -framework MetalFX \
		preview/DisplayEngine.swift preview/GameConfiguration.swift preview/PresentationTimeline.swift \
		preview/CRTMaskLibrary.swift preview/DisplayD7.swift preview/CRTDisplay.swift \
		preview/DisplayStudioRenderer.swift preview/DisplayStudio.swift preview/DisplayCheck.swift preview/MonitorGallery.swift display-tests/DisplayStudioTest.swift \
		-o $(BUILD)/display-d16-test
	$(BUILD)/display-d16-test

.PHONY: display-nc29-check
display-nc29-check: display-tick-check display-d7-check display-d8-check display-d9-check display-d10-check display-d11-check display-d13-check display-shared-metal-check
	$(PYTHON) -B -m unittest discover -s qualification/nc29

.PHONY: display-d13-check
display-d13-check: | $(BUILD)
	$(PYTHON) display-tests/test_display_evidence.py
	$(SWIFTC) $(METAL_PACING_SWIFT) -swift-version 5 -O -framework Metal preview/DisplayD7.swift preview/DisplayQualification.swift display-tests/DisplayD13Test.swift -o $(BUILD)/display-d13-test
	$(BUILD)/display-d13-test

.PHONY: display-d12-presentation-probe
display-d12-presentation-probe: | $(BUILD)
	$(SWIFTC) $(METAL_PACING_SWIFT) -swift-version 5 -O -framework Cocoa -framework Metal -framework MetalFX -framework MetalKit preview/DisplayEngine.swift preview/GameConfiguration.swift preview/PresentationTimeline.swift preview/CRTMaskLibrary.swift preview/DisplayD7.swift preview/CRTDisplay.swift display-tests/DisplayD12Probe.swift -o $(BUILD)/display-d12-presentation-probe
	$(BUILD)/display-d12-presentation-probe sdr
	$(BUILD)/display-d12-presentation-probe edr-reference
	$(BUILD)/display-d12-presentation-probe edr-direct


.PHONY: pause-overlay-check
pause-overlay-check: | $(BUILD)
	$(SWIFTC) -swift-version 5 -O -framework Cocoa interface/InterfaceEngine.swift interface/InterfaceInteraction.swift interface/InterfaceQuickMenu.swift interface/InterfaceHostSession.swift interface/InterfaceLanguage.swift interface/InterfacePauseOverlay.swift interface/PauseOverlayTest.swift -o $(BUILD)/PauseOverlayTest
	$(BUILD)/PauseOverlayTest

.PHONY: audio-realtime-startup-check
audio-realtime-startup-check:
	sh display-tests/check-audio-startup.sh

ifneq ($(strip $(LOTUS_NC_SOURCE)),)
NC_METAL_SRCS = preview/DisplayEngine.swift preview/GameConfiguration.swift preview/PresentationTimeline.swift preview/CRTMaskLibrary.swift preview/DisplayD7.swift preview/CRTDisplay.swift qualification/nc29/Offscreen.swift
$(BUILD)/nc-offscreen.o: $(NC_METAL_SRCS) $(METAL_PACING_FILES) | $(BUILD)
	$(SWIFTC) $(METAL_PACING_SWIFT) -swift-version 5 -parse-as-library -O -whole-module-optimization -emit-object $(NC_METAL_SRCS) -o $@
$(BUILD)/nc-race.o: qualification/faithful/race.c qualification/faithful/stage.h qualification/faithful/controls.h | $(BUILD)
	$(CC) $(CFLAGS) -Werror -UNDEBUG -DLOTUS_NC_OFFSCREEN -I preview -c $< -o $@
$(BUILD)/nc-race: $(BUILD)/nc-offscreen.o $(BUILD)/nc-race.o $(BUILD)/lotus_preview_ark.o $(NEO68K_LIB) $(OBJECTS)
	$(SWIFTC) -framework Cocoa -framework Metal -framework MetalFX -framework MetalKit $^ $(PREVIEW_ARK_LIBS) -o $@
endif

.PHONY: display-tick-check
display-tick-check: | $(BUILD)
	$(SWIFTC) $(METAL_PACING_SWIFT) -swift-version 5 -O -framework Metal preview/DisplayD7.swift display-tests/StrictTicks.swift -o $(BUILD)/strict-ticks
	$(BUILD)/strict-ticks

.PHONY: private-updates-check
private-updates-check: | $(BUILD)
	$(SWIFTC) -swift-version 5 -D LOTUS_SPARKLE -F "$(SPARKLE_DIR)" -framework Sparkle preview/SparkleUpdates.swift display-tests/PrivateUpdatesTest.swift -o $(BUILD)/private-updates-test
	$(SPARKLE_ENV) $(BUILD)/private-updates-test
