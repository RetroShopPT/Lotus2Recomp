cmake_minimum_required(VERSION 3.18)
project(LotusArkAudioQualification LANGUAGES C CXX)

# Source-only comparison of the existing compatibility core and ARK audio.
# Never package or copy private game resources.
set(ARK_SOURCE "" CACHE PATH "Pinned AmigaRecompKit source checkout")
set(MUSASHI "" CACHE PATH "Pinned prebuilt Musashi checkout")
set(ARK_PIN "cdb31c60023e05ea267723f8d0e64b96e6dcf3fe")
set(MUSASHI_PIN "313ebf1bd9f4d0d93341eb5ce21fd8a119e9dbdd")
get_filename_component(LOTUS_SOURCE "${CMAKE_CURRENT_SOURCE_DIR}/../.." ABSOLUTE)
if(NOT APPLE OR NOT CMAKE_SYSTEM_PROCESSOR MATCHES "^(arm64|aarch64)$")
  message(FATAL_ERROR "This qualification targets native Apple Silicon")
endif()
if(NOT EXISTS "${ARK_SOURCE}/runtime/CMakeLists.txt" OR NOT EXISTS "${MUSASHI}/m68k.h")
  message(FATAL_ERROR "Set ARK_SOURCE and MUSASHI to the pinned source checkouts")
endif()
find_package(Git REQUIRED)
execute_process(COMMAND "${GIT_EXECUTABLE}" -C "${ARK_SOURCE}" diff --quiet "${ARK_PIN}" -- hardware runtime native audio
  RESULT_VARIABLE ark_changed)
execute_process(COMMAND "${GIT_EXECUTABLE}" -C "${MUSASHI}" rev-parse HEAD
  RESULT_VARIABLE musashi_result OUTPUT_VARIABLE musashi_head OUTPUT_STRIP_TRAILING_WHITESPACE)
if(NOT ark_changed EQUAL 0 OR NOT musashi_result EQUAL 0 OR NOT musashi_head STREQUAL MUSASHI_PIN)
  message(FATAL_ERROR "Source pins differ; use the documented code baseline (documentation-only commits are permitted in ARK)")
endif()

# Use a private build-directory include overlay. Preserve every other Lotus
# hardware header; both the actual core and ARK library see the same Paula ABI.
file(GLOB lotus_headers CONFIGURE_DEPENDS "${LOTUS_SOURCE}/research/*.h")
set(overlay "${CMAKE_CURRENT_BINARY_DIR}/shared-headers")
file(MAKE_DIRECTORY "${overlay}")
foreach(h IN LISTS lotus_headers)
  get_filename_component(name "${h}" NAME)
  if(NOT name STREQUAL "beam_clock.h" AND NOT name STREQUAL "paula_dma.h")
    configure_file("${h}" "${overlay}/${name}" COPYONLY)
  endif()
endforeach()
foreach(name beam_clock.h paula_dma.h)
  configure_file("${ARK_SOURCE}/hardware/${name}" "${overlay}/${name}" COPYONLY)
endforeach()


# NC13 shared OCS primitives, retaining the already-qualified Paula and
# PAL/NTSC beam clock ABI. The slot-calendar engine is not enabled.
set(NC13_SOURCE "" CACHE PATH "Pinned NC13 source checkout")
if(NC13_SOURCE)
  execute_process(COMMAND "${GIT_EXECUTABLE}" -C "${NC13_SOURCE}" rev-parse HEAD
    OUTPUT_VARIABLE nc13_head OUTPUT_STRIP_TRAILING_WHITESPACE RESULT_VARIABLE nc13_status)
  execute_process(COMMAND "${GIT_EXECUTABLE}" -C "${NC13_SOURCE}" diff --quiet HEAD -- hardware neo-chipset
    RESULT_VARIABLE nc13_dirty)
  if(NOT nc13_status EQUAL 0 OR NOT nc13_head STREQUAL "bea4ef0d069e33c76cc5ca02e550b5ed821110f0" OR NOT nc13_dirty EQUAL 0)
    message(FATAL_ERROR "NC13 pin differs")
  endif()
  foreach(name copper_model.h blitter_area.h blitter_subset.h ocs_raster.h ocs_snapshot.h cia_input.h)
    configure_file("${NC13_SOURCE}/hardware/${name}" "${overlay}/${name}" COPYONLY)
  endforeach()
endif()

set(BUILD_TESTING OFF CACHE BOOL "Do not rebuild the kit's separate test suite" FORCE)
set(PAULA_BUILD_APPLE OFF CACHE BOOL "" FORCE)
set(PAULA_BUILD_STUDIO_CLI OFF CACHE BOOL "" FORCE)
set(PAULA_BUILD_ACOUSTIC_DEMO OFF CACHE BOOL "" FORCE)
set(PAULA_BUILD_DSP_BENCH OFF CACHE BOOL "" FORCE)
set(PAULA_BUILD_HOST_DEMO OFF CACHE BOOL "" FORCE)
set(PAULA_BUILD_NATIVE_FLAC OFF CACHE BOOL "" FORCE)
add_subdirectory("${ARK_SOURCE}/runtime" "${CMAKE_CURRENT_BINARY_DIR}/ark-runtime")

set(objects "${MUSASHI}/m68kcpu.o" "${MUSASHI}/m68kops.o"
  "${MUSASHI}/m68kdasm.o" "${MUSASHI}/softfloat/softfloat.o")
foreach(obj IN LISTS objects)
  if(NOT EXISTS "${obj}")
    message(FATAL_ERROR "Build the pinned Musashi objects first: ${obj}")
  endif()
endforeach()

foreach(kind reference shared)
  add_executable(lotus_ark_${kind}
    "${LOTUS_SOURCE}/preview/lotus_preview.c"
    "${LOTUS_SOURCE}/preview/timing_test.c")
  target_compile_features(lotus_ark_${kind} PRIVATE c_std_11)
  target_compile_options(lotus_ark_${kind} PRIVATE -UNDEBUG -Wall -Wextra -Werror)
  target_compile_definitions(lotus_ark_${kind} PRIVATE LOTUS_NATIVE_STATE_CHECK LOTUS_ARK_QUALIFICATION)
  target_include_directories(lotus_ark_${kind} PRIVATE "${LOTUS_SOURCE}/preview" "${MUSASHI}")
  target_link_libraries(lotus_ark_${kind} PRIVATE ${objects})
  if(kind STREQUAL "shared")
    target_compile_definitions(lotus_ark_${kind} PRIVATE LOTUS_ARK_PAULA)
    if(NC13_SOURCE)
      target_compile_definitions(lotus_ark_${kind} PRIVATE LOTUS_NC13)
    endif()
    target_include_directories(lotus_ark_${kind} PRIVATE "${overlay}")
    target_link_libraries(lotus_ark_${kind} PRIVATE ark_runtime)
  else()
    target_include_directories(lotus_ark_${kind} PRIVATE "${LOTUS_SOURCE}/research")
  endif()
endforeach()
