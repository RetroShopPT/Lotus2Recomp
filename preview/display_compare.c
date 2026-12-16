#include "display_compare.h"
#if defined(__aarch64__) && defined(__ARM_NEON) && !defined(DISPLAY_FORCE_SCALAR)
#include <arm_neon.h>
#define DISPLAY_NEON 1
#else
#define DISPLAY_NEON 0
#endif
int display_equal_has_neon(void) { return DISPLAY_NEON; }
int display_equal_scalar(const uint8_t *a, const uint8_t *b, size_t count) {
    if (!count) return 1;
    if (!a || !b) return 0;
    if (a == b) return 1;
    for (size_t i = 0; i < count; ++i) if (a[i] != b[i]) return 0;
    return 1;
}
int display_equal_bytes(const uint8_t *a, const uint8_t *b, size_t count) {
    if (!count) return 1;
    if (!a || !b) return 0;
    if (a == b) return 1;
#if DISPLAY_NEON
    while (count >= 64) {
        uint8x16_t d0 = veorq_u8(vld1q_u8(a), vld1q_u8(b));
        uint8x16_t d1 = veorq_u8(vld1q_u8(a+16), vld1q_u8(b+16));
        uint8x16_t d2 = veorq_u8(vld1q_u8(a+32), vld1q_u8(b+32));
        uint8x16_t d3 = veorq_u8(vld1q_u8(a+48), vld1q_u8(b+48));
        if (vmaxvq_u8(vorrq_u8(vorrq_u8(d0,d1),vorrq_u8(d2,d3)))) return 0;
        a += 64; b += 64; count -= 64;
    }
    while (count >= 16) {
        if (vmaxvq_u8(veorq_u8(vld1q_u8(a),vld1q_u8(b)))) return 0;
        a += 16; b += 16; count -= 16;
    }
#endif
    return display_equal_scalar(a,b,count);
}

int display_rgba_to_bgra_scalar(uint8_t *dst,const uint8_t *src,size_t pixels) {
    if (!pixels) return 1;
    if (!dst || !src || pixels>SIZE_MAX/4) return 0;
    for (size_t i=0;i<pixels;++i) {
        const uint8_t r=src[4*i],g=src[4*i+1],b=src[4*i+2],a=src[4*i+3];
        dst[4*i]=b;dst[4*i+1]=g;dst[4*i+2]=r;dst[4*i+3]=a;
    }
    return 1;
}
int display_rgba_to_bgra_bytes(uint8_t *dst,const uint8_t *src,size_t pixels) {
    if (!pixels) return 1;
    if (!dst || !src || pixels>SIZE_MAX/4) return 0;
#if DISPLAY_NEON
    while (pixels>=16) {
        // Interleaved 16-lane loads also work for unaligned buffers.
        uint8x16x4_t rgba=vld4q_u8(src);
        uint8x16_t tmp=rgba.val[0];rgba.val[0]=rgba.val[2];rgba.val[2]=tmp;
        vst4q_u8(dst,rgba);
        src+=64;dst+=64;pixels-=16;
    }
#endif
    return display_rgba_to_bgra_scalar(dst,src,pixels);
}
