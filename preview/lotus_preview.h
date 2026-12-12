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
} LotusPreviewStatus;
/* Returns 0 on success; 1=read/size, 2=unsupported hash, 3=already open. */
int lotus_preview_open(const char *adf);
/* Returns 0=frame boundary reached, 1=bounded slice exhausted,
   negative=fault. 0..31 input bits; physical ports 1 and 2. */
int lotus_preview_step(uint32_t port1,uint32_t port2,uint32_t frames);
void lotus_preview_status(LotusPreviewStatus *status);
/* RGBA8888; false until an image has been generated. */
int lotus_preview_copy_rgba(uint8_t *out,size_t bytes);
const char *lotus_preview_fault(void);
#ifdef __cplusplus
}
#endif
#endif
