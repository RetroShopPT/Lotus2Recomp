#ifndef SAGA_HOST_H
#define SAGA_HOST_H
#include <stddef.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
/* Host-side research ABI, NOT Apollo register values. All pitches in bytes.
 * RGBA output uses bytes R,G,B,A in memory, opaque for formats without alpha.
 * Caller owns immutable source and exclusive destination for each operation.
 * No guest-visible memory, timing, IRQ, DMA, or register semantics. */
typedef enum { SAGA_CLUT8=0, SAGA_RGB555_BE=1, SAGA_RGB555_LE=2,
 SAGA_RGB565_BE=3, SAGA_RGB565_LE=4, SAGA_RGB24=5, SAGA_RGBA32=6,
 SAGA_BGRA32=7 } SagaFormat;
typedef struct { const uint8_t *data; size_t bytes, stride; uint32_t width,height; SagaFormat format; } SagaSource;
typedef struct { uint8_t *data; size_t bytes,stride; uint32_t width,height; } SagaRGBA;
/* Palette is 256 RGBA byte quads; required for CLUT8 only. No overlaps.
 * Invalid arguments fail before writing anything; row padding untouched. */
int saga_decode(SagaRGBA dst, SagaSource src, const uint8_t *palette, size_t palette_bytes);
/* Opaque clipped RGBA copy (PIP); alpha copied, not blended. No overlaps. */
int saga_pip(SagaRGBA dst, SagaRGBA src, int32_t x, int32_t y);
/* Byte-wide minterm truth table indexed by (A<<2)|(B<<1)|C per bit.
 * Not a full Amiga blitter; no shifts, fill, masks, line mode, or overlap.
 * Inputs may alias each other but not destination. */
int saga_minterm(uint8_t *d,const uint8_t *a,const uint8_t *b,const uint8_t *c,size_t n,uint8_t table);
/* Explicit per-operation selection: no global flags or mutable backend state.
 * NEON returns failure without writing when unavailable; scalar is portable C.
 * Existing entry points retain their R2 default behavior. */
typedef enum { SAGA_CPU_SCALAR=0, SAGA_CPU_NEON=1 } SagaCPUBackend;
int saga_decode_with_backend(SagaRGBA dst, SagaSource src, const uint8_t *palette, size_t palette_bytes, SagaCPUBackend backend);
int saga_pip_with_backend(SagaRGBA dst, SagaRGBA src, int32_t x, int32_t y, SagaCPUBackend backend);
int saga_minterm_with_backend(uint8_t *d,const uint8_t *a,const uint8_t *b,const uint8_t *c,size_t n,uint8_t table,SagaCPUBackend backend);
int saga_has_neon(void);
#ifdef __cplusplus
}
#endif
#endif
