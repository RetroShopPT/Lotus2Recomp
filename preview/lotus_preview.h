#ifndef LOTUS_PREVIEW_H
#define LOTUS_PREVIEW_H
#include <stdint.h>
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif
/* One instance; all API calls must be serialized on the same worker.
   ADF loaded read-only; exact supported reference hash is checked. */
enum { LOTUS_WIDTH=320, LOTUS_HEIGHT=200, LOTUS_RGBA_BYTES=320*200*4 };
enum { LOTUS_INPUT_LEFT=1, LOTUS_INPUT_RIGHT=2, LOTUS_INPUT_UP=4, LOTUS_INPUT_DOWN=8, LOTUS_INPUT_FIRE=16 };
typedef struct {
 uint64_t frame,steps,cycles,blits,valid_frames,invalid_frames;
 uint64_t first_prompt,menu_prompt,game_prompt;
 uint32_t pc,disk_reads,valid_image,fault;
 /* Observational only: exact pixel changes across consecutive valid rasters. */
 uint64_t changed_rasters;
} LotusPreviewStatus;
/* Returns 0 on success; 1=read/size, 2=unsupported hash, 3=already open. */
int lotus_preview_open(const char *adf);
/* Select before open only. Faults never replay via Musashi. */
unsigned lotus_preview_neo68k_available(void);
int lotus_preview_select_rc1(void);
/* Progressive non-AOT builds only. Guest clock and memory map stay fixed. */
int lotus_preview_select_musashi_model(unsigned model);
unsigned lotus_preview_musashi_model(void);
int lotus_preview_select_t3(void);
/* Independent source pin, available only in the experimental build. */
int lotus_preview_select_faithful(void);
int lotus_preview_faithful_active(void);
/* Verify the initialized CPU profile, independently of UI preferences. */
int lotus_preview_t3_active(void);
uint64_t lotus_preview_neo68k_retired(void);
/* Before open only. 0 = original PAL; 1 = experimental non-interlaced NTSC.
   Returns 1 when accepted, 0 for invalid or already-open selection. */
int lotus_preview_set_ntsc(unsigned ntsc);
unsigned lotus_preview_frame_cycles(void);
unsigned lotus_preview_cpu_hz(void);
/* Returns 0=frame boundary reached, 1=bounded slice exhausted,
   negative=fault. 0..31 input bits; physical ports 1 and 2. */
int lotus_preview_step(uint32_t port1,uint32_t port2,uint32_t frames);
/* Worker only. Caller provides 32 bytes. No guest memory leaves the process. */
void lotus_preview_ram_digest(uint8_t *out);
void lotus_preview_status(LotusPreviewStatus *status);
/* RGBA8888; false until an image has been generated. */
int lotus_preview_copy_rgba(uint8_t *out,size_t bytes);
/* Optional observational Paula PCM model. Call after open, before step.
   Does not inject audio IRQs or alter CPU state. Stereo signed 16-bit, 48 kHz.
   Drain on the same serialized worker as step. */
typedef struct {
 uint64_t frames,nonzero_frames,dropped_frames;
 uint64_t starts[4],bytes[4],blocks[4],nonzero_bytes[4],out_of_bounds[4];
 uint64_t direct_data_writes,modulation_writes;
} LotusAudioStatus;
int lotus_preview_audio_enable(void);
size_t lotus_preview_audio_drain(int16_t *interleaved,size_t frame_capacity);
void lotus_preview_audio_status(LotusAudioStatus *out);
#ifdef LOTUS_ARK_PAULA
int lotus_preview_ark_audio_finish(void);
#endif
/* 0 = original compatibility sink, 1 = shared ARK Original bridge.
   Select legacy only before open. Finish is a stopped-worker diagnostic. */
int lotus_preview_audio_select_legacy(void);
unsigned lotus_preview_audio_backend(void);
int lotus_preview_audio_finish(void);
/* Optional transient four-voice monitor; no recording or asset writes.
   Start on the serialized worker at a drained block boundary. Pop exactly
   the number of frames just drained from the Original stereo ring. Stop
   explicitly discards the monitor; legacy builds report unavailable. */
int lotus_preview_audio_raw4_start(void);
size_t lotus_preview_audio_raw4_pop(float *interleaved,size_t frames);
void lotus_preview_audio_raw4_stop(void);
const char *lotus_preview_fault(void);
#ifdef __cplusplus
}
#endif
#endif
