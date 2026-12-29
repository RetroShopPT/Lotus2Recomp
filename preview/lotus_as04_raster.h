#ifndef LOTUS_AS04_RASTER_H
#define LOTUS_AS04_RASTER_H
/* Include the pinned NC13 snapshot before the AS04 adapter. The snapshot
 * headers must be byte-identical (checked by the build). Keep the original
 * raster state machine and substitute only its bounded pixel decode. */
#include "ocs_snapshot.h"
#include "ark_ocs_adapter.h"
#include "lotus_scanline.h"
static bool lotus_as04_neon;
static inline void lotus_as04_configure(const ARKCapabilities *caps,
                                         uint32_t qualified, uint32_t allowed) {
    lotus_as04_neon = ark_ocs_backend(caps, qualified, allowed) == ARK_NEON;
}
static inline void lotus_as04_host_configure(void) {
    /* AArch64 guarantees the integer Advanced SIMD used by this kernel.
     * Do not infer Metal, display or Accelerate features from architecture.
     * No Swift main-thread runtime dependency in the C/headless test path. */
    const ARKCapabilities caps = {ARK_CAP_ABI, sizeof(ARKCapabilities),
#if defined(__aarch64__)
        ARK_CAP_ARM64 | ARK_CAP_NEON,
#else
        0,
#endif
        0, 0};
    lotus_as04_configure(&caps, ARK_BACKEND_BIT(ARK_NEON), ARK_BACKEND_BIT(ARK_NEON));
}
/* Research kernel: cache RGB24 palette once per bounded snapshot.
 * Neither palette nor pixels are cached across lines; writes remain visible. */
static inline bool lotus_as04_palette_render(const OcsSnapshot *s,
    const uint8_t *ram,size_t size,uint8_t *rgb,size_t rgb_size,bool neon) {
    if (!ocs_bounds(s,size) || rgb_size<(size_t)s->width*s->height*3) return false;
    uint8_t palette[32][3];
    for (unsigned i=0;i<32;i++) {
        uint32_t c=ocs_rgb12(s->palette[i]);
        palette[i][0]=(uint8_t)(c>>16);
        palette[i][1]=(uint8_t)(c>>8);
        palette[i][2]=(uint8_t)c;
    }
    for (unsigned y=0;y<s->height;y++) {
        size_t offset=(size_t)y*s->width*3;
        for (unsigned x=0;x<s->bytes_per_row;x++) {
            uint8_t bytes[5]={0},idx[8];
            for (unsigned p=0;p<s->planes;p++)
                bytes[p]=ram[(size_t)((int64_t)s->ptr[p]+(int64_t)y*s->stride[p]+x)];
#if defined(__aarch64__)
            if (neon) ocs_byte_neon(bytes,s->planes,idx); else
#else
            (void)neon;
#endif
            ocs_byte_scalar(bytes,s->planes,idx);
            for (unsigned i=0;i<8;i++) {
                memcpy(rgb+offset,palette[idx[i]],3);
                offset+=3;
            }
        }
    }
    return true;
}
static inline bool lotus_as04_render(const OcsSnapshot *s, const uint8_t *ram,
    size_t size, uint8_t *rgb, size_t rgb_size, bool requested_neon) {
#ifdef LOTUS_AS04_PALETTE_EXPERIMENT
    if (requested_neon && lotus_as04_neon)
        return lotus_as04_palette_render(s, ram, size, rgb, rgb_size, true);
#endif
    return lotus_render_scanline(s, ram, size, rgb, rgb_size, requested_neon && lotus_as04_neon);
}
/* The pinned raster header is unchanged: DMA, pointer updates, bounds and
 * counters retain exactly their prior implementation. Policy is resolved
 * at open, outside the per-line critical path. */
#define ocs_render lotus_as04_render
#include "ocs_raster.h"
#undef ocs_render
#endif
