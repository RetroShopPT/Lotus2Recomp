#ifndef MONICA_D20_CONVERT_H
#define MONICA_D20_CONVERT_H
#include <stddef.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
/* Requested mode may be automatic, or a specific CPU backend for testing.
 * Actual backend is always reported, including fallback when unavailable. */
enum monica_convert_backend {
    MONICA_CONVERT_NEON = 0,
    MONICA_CONVERT_VIMAGE = 1,
    MONICA_CONVERT_AUTO = 2
};
/* Row-padded RGBA8->BGRA8. Exact in-place is supported only with equal strides.
 * Partial overlap is unsupported. Zero area succeeds, even with NULL buffers.
 * Outputs are pixel-identical for all available backends.
 * Caller owns buffer lengths >= (height-1)*stride + width*4. */
int monica_rgba_to_bgra_rect(uint8_t *dst,const uint8_t *src,
                            size_t width,size_t height,size_t dst_stride,size_t src_stride,
                            enum monica_convert_backend requested,
                            enum monica_convert_backend *actual);
#ifdef __cplusplus
}
#endif
#endif
