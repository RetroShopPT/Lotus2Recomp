#ifndef AMIGA_DISPLAY_COMPARE_H
#define AMIGA_DISPLAY_COMPARE_H
#include <stddef.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
/* Exact byte equality; no hash, no overread. A zero-length range is equal. */
int display_equal_bytes(const uint8_t *a, const uint8_t *b, size_t count);
/* Explicit scalar reference, and whether the compiled path uses ARM64 NEON. */
int display_equal_scalar(const uint8_t *a, const uint8_t *b, size_t count);
int display_equal_has_neon(void);

/* D19: exact RGBA8 to BGRA8 byte-order conversion, for future CPU readback
 * and external surface adapters. Input/output may be exactly identical.
 * Partial overlap is unsupported. count is pixels (not bytes); all four
 * channels are preserved. No allocation, no hidden GPU work.
 * Zero pixels is valid even with NULL buffers. Returns 1 on success. */
int display_rgba_to_bgra_scalar(uint8_t *dst,const uint8_t *src,size_t pixels);
int display_rgba_to_bgra_bytes(uint8_t *dst,const uint8_t *src,size_t pixels);
#ifdef __cplusplus
}
#endif
#endif
