#include "monica_convert.h"
#include "display_compare.h"
#include <stdint.h>
#include <stddef.h>
#include <limits.h>
#ifdef __APPLE__
#include <Accelerate/Accelerate.h>
#endif
/* Conservative fixed threshold: no runtime benchmarks on the display thread.
 * A recommendation, not a claim that vImage is faster on every system. */
#define MONICA_VIMAGE_MIN_PIXELS ((size_t)4u*1024u*1024u)
int monica_rgba_to_bgra_rect(uint8_t *dst,const uint8_t *src,
                            size_t width,size_t height,size_t dst_stride,size_t src_stride,
                            enum monica_convert_backend requested,
                            enum monica_convert_backend *actual) {
    if (actual) *actual=MONICA_CONVERT_NEON;
    if (requested!=MONICA_CONVERT_AUTO && requested!=MONICA_CONVERT_NEON &&
        requested!=MONICA_CONVERT_VIMAGE) return 0;
    if (!width || !height) return 1;
    if (!dst || !src || width>SIZE_MAX/4) return 0;
    const size_t row=width*4;
    if (dst_stride<row || src_stride<row ||
        (height>1 && ((height-1)>(SIZE_MAX-row)/dst_stride ||
                      (height-1)>(SIZE_MAX-row)/src_stride))) return 0;
    if (dst==src && dst_stride!=src_stride) return 0;
    if (height>SIZE_MAX/width) return 0;
#ifdef __APPLE__
    if (dst!=src && (requested==MONICA_CONVERT_VIMAGE ||
        (requested==MONICA_CONVERT_AUTO && width*height>=MONICA_VIMAGE_MIN_PIXELS))) {
        vImage_Buffer input={(void*)src,height,width,src_stride};
        vImage_Buffer output={dst,height,width,dst_stride};
        const uint8_t permutation[4]={2,1,0,3};
        if (vImagePermuteChannels_ARGB8888(&input,&output,permutation,kvImageNoFlags)==kvImageNoError) {
            if (actual) *actual=MONICA_CONVERT_VIMAGE;
            return 1;
        }
        /* Explicit fallback to CPU SIMD/portable conversion on vImage error. */
    }
#else
    (void)requested;
#endif
    for (size_t y=0;y<height;++y) {
        if (!display_rgba_to_bgra_bytes(dst+y*dst_stride,src+y*src_stride,width)) return 0;
    }
    return 1;
}
