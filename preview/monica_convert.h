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

/* D21 checked entry point. src_length and dst_length are accessible byte
 * lengths measured from the respective pointers. Rejects overlap of active
 * spans (including interior row padding), except exact in-place (matching
 * pointers and strides). No pixel data are modified on validation failure.
 * This API still requires the caller to truthfully describe its allocations.
 * Use this for external/untrusted surface descriptions. The optional
 * actual-backend output remains untouched when validation fails. It must not
 * alias either pixel buffer; lengths must truthfully describe allocations.
 * Disjoint active spans with intersecting final-stride padding may use
 * bounded CPU rows, never vImage. Other partial overlap remains rejected. */
int monica_rgba_to_bgra_checked(uint8_t *dst,size_t dst_length,
                               const uint8_t *src,size_t src_length,
                               size_t width,size_t height,
                               size_t dst_stride,size_t src_stride,
                               enum monica_convert_backend requested,
                               enum monica_convert_backend *actual);
#ifdef __cplusplus
}
#endif
#endif
