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
#ifdef __cplusplus
}
#endif
#endif
