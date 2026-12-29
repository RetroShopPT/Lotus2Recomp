#ifndef LOTUS_SCANLINE_H
#define LOTUS_SCANLINE_H
#include "ocs_snapshot.h"

/* The preview submits one 320-pixel RGB24 line at a time. Leave all other
 * shapes and disabled SIMD on the qualified OCS implementation. */
static inline bool lotus_render_scanline(const OcsSnapshot *s, const uint8_t *ram,
    size_t size, uint8_t *rgb, size_t rgb_size, bool neon) {
#if defined(__aarch64__)
    if (neon && s->height == 1 && s->width == 320 && s->bytes_per_row == 40) {
        if (!ocs_bounds(s, size) || rgb_size < 960) return false;

        /* Copper can rewrite the palette between any two lines. Build the
         * 32-entry tables from this snapshot only. RGB12 expands by x17. */
        uint8x16x2_t red, green, blue;
        const uint8x16_t nibble = vdupq_n_u8(15);
        for (unsigned k = 0; k < 2; ++k) {
            uint16x8_t a = vld1q_u16(s->palette + 16*k);
            uint16x8_t b = vld1q_u16(s->palette + 16*k + 8);
            uint8x16_t lo = vcombine_u8(vmovn_u16(a), vmovn_u16(b));
            uint8x16_t hi = vcombine_u8(vshrn_n_u16(a,8), vshrn_n_u16(b,8));
            red.val[k] = vmulq_u8(vandq_u8(hi,nibble), vdupq_n_u8(17));
            green.val[k] = vmulq_u8(vshrq_n_u8(lo,4), vdupq_n_u8(17));
            blue.val[k] = vmulq_u8(vandq_u8(lo,nibble), vdupq_n_u8(17));
        }
        const uint8x16_t masks = {128,64,32,16,8,4,2,1,128,64,32,16,8,4,2,1};
        for (unsigned x = 0; x < 40; x += 2) {
            uint8x16_t idx = vdupq_n_u8(0);
            for (unsigned p = 0; p < s->planes; ++p) {
                const uint8_t *src = ram + s->ptr[p] + x;
                uint8x16_t pair = vcombine_u8(vdup_n_u8(src[0]), vdup_n_u8(src[1]));
                idx = vorrq_u8(idx, vandq_u8(vtstq_u8(pair,masks), vdupq_n_u8(1u << p)));
            }
            uint8x16x3_t pixels = {{vqtbl2q_u8(red,idx), vqtbl2q_u8(green,idx),
                                    vqtbl2q_u8(blue,idx)}};
            vst3q_u8(rgb + 24*x, pixels);
        }
        return true;
    }
#endif
    return ocs_render(s,ram,size,rgb,rgb_size,neon);
}
#endif
