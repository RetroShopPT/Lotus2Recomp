/* Independent comparison against the live kit DMA headers. Silent synthetic
 * chip, varying instruction offsets and no title resources or host device. */
#ifdef NDEBUG
#error "Run this check with assertions enabled"
#endif
#include "paula_dma.h"
#include "beam_clock.h"
#include <inttypes.h>
#include <stdio.h>
#include <assert.h>

static void count(void *p, int16_t l, int16_t r) {
    ++*(uint64_t *)p;
    (void)l;
    (void)r;
}
int main(void) {
    for(unsigned ntsc=0;ntsc<2;ntsc++) {
        const unsigned hz=beam_cpu_hz(ntsc),len=beam_frame_cycles(ntsc);
        uint64_t counted=0;
        PaulaDMA dma;
        assert(paula_init_clock(&dma,count,&counted,hz));
        unsigned jitter=123456;
        for(uint64_t f=1;f<=200000;f++) {
            jitter=jitter*1664525u+1013904223u;
            uint64_t cycles=f*len+((jitter>>16)&63);
            paula_advance(&dma,cycles,NULL,0);
            uint64_t exact=(cycles/hz)*48000+((cycles%hz+1)*48000-1)/hz;
            assert(counted==exact && counted==dma.output_frames);
        }
        printf("PASS %s DMA 200000 fields, %" PRIu64 " stereo frames\n",ntsc?"NTSC":"PAL",counted);
    }
}
