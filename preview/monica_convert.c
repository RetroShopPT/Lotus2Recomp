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

/* D21 contract check: all failures occur before the first destination write.
 * uintptr comparisons guard address ranges without comparing unrelated
 * pointer objects using relational C pointer operators. */
int monica_rgba_to_bgra_checked(uint8_t *dst,size_t dst_length,
                               const uint8_t *src,size_t src_length,
                               size_t width,size_t height,
                               size_t dst_stride,size_t src_stride,
                               enum monica_convert_backend requested,
                               enum monica_convert_backend *actual) {
    /* Preserve backend output on invalid requests. Caller-owned status
     * storage is only touched after a successful conversion. */
    if (requested!=MONICA_CONVERT_NEON && requested!=MONICA_CONVERT_VIMAGE &&
        requested!=MONICA_CONVERT_AUTO) return 0;
    if (!width || !height) {
        if (actual) *actual=MONICA_CONVERT_NEON;
        return 1;
    }
    if (!src || !dst || width>SIZE_MAX/4) return 0;
    const size_t row=width*4;
    if (dst_stride<row || src_stride<row) return 0;
    /* The span is the last used pixel, not the end of row padding. */
    if (height-1>(SIZE_MAX-row)/src_stride ||
        height-1>(SIZE_MAX-row)/dst_stride) return 0;
    const size_t src_span=(height-1)*src_stride+row;
    const size_t dst_span=(height-1)*dst_stride+row;
    if (src_span>src_length || dst_span>dst_length ||
        src_span>PTRDIFF_MAX || dst_span>PTRDIFF_MAX) return 0;
    const uintptr_t sb=(uintptr_t)src,db=(uintptr_t)dst;
    if (sb>UINTPTR_MAX-src_span || db>UINTPTR_MAX-dst_span) return 0;
    if (src==dst) {
        if (src_stride!=dst_stride) return 0;
    } else if (db<sb+src_span && sb<db+dst_span) {
        /* Intersects either pixel data or padding: do not copy on overlap. */
        return 0;
    }
    /* Some Accelerate paths may inspect a full final stride. With a caller
     * whose allocation ends at the final active pixel, select the bounded
     * NEON/scalar rows instead of presenting a truncated vImage_Buffer. */
    enum monica_convert_backend safe_requested=requested;
#ifdef __APPLE__
    if (src!=dst && requested!=MONICA_CONVERT_NEON) {
        /* vImage sees the entire row-strided extent, including final padding.
         * Even disjoint active spans may share that padding. In this case
         * retain the bounded row path, which only touches active pixels. */
        if (height>SIZE_MAX/src_stride || height>SIZE_MAX/dst_stride) {
            safe_requested=MONICA_CONVERT_NEON;
        } else {
            const size_t sf=height*src_stride,df=height*dst_stride;
            if (sf>src_length || df>dst_length ||
                sf>PTRDIFF_MAX || df>PTRDIFF_MAX ||
                sb>UINTPTR_MAX-sf || db>UINTPTR_MAX-df ||
                (db<sb+sf && sb<db+df))
                safe_requested=MONICA_CONVERT_NEON;
        }
    }
#endif
    return monica_rgba_to_bgra_rect(dst,src,width,height,dst_stride,src_stride,safe_requested,actual);
}
