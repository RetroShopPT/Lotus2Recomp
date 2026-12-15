/* Aggregate capture coverage for the existing reference renderer.
 * This standalone diagnostic has no window, audio device or frame output. */
#include "lotus_preview.h"
#include <stdio.h>

enum { LIVE_FIELDS = 3000, PCM_CAPACITY = 16384 };
static int16_t scratch[2 * PCM_CAPACITY];

static int advance(unsigned p1, unsigned p2, unsigned count) {
    if (lotus_preview_step(p1, p2, count) != 0) return 0;
    lotus_preview_audio_drain(scratch, PCM_CAPACITY);
    return 1;
}

int main(int argc, char **argv) {
    if (argc != 2 || !lotus_preview_set_ntsc(0) ||
        lotus_preview_open(argv[1]) || !lotus_preview_audio_enable()) return 2;
    for (unsigned i = 0; i < 160; ++i)
        if (!advance(i >= 50 && i < 53 ? LOTUS_INPUT_FIRE : 0, 0, 8)) return 3;

    unsigned complete = 0, partial = 0, empty = 0, run = 0, longest = 0;
    LotusRasterAudit total = {0};
    for (unsigned i = 0; i < LIVE_FIELDS; ++i) {
        if (!advance(i < 3 ? 0 : LOTUS_INPUT_LEFT, i < 3 ? 0 : LOTUS_INPUT_FIRE, 1)) return 4;
        LotusPreviewStatus status;
        lotus_preview_status(&status);
        LotusRasterAudit field = lotus_preview_raster_audit();
        unsigned lines = field.rendered + field.dma_off + field.outside + field.geometry +
                         field.no_planes + field.scroll + field.unsupported + field.invalid;
        if (lines != LOTUS_HEIGHT || status.frame != 1281 + i ||
            (field.rendered == LOTUS_HEIGHT) != !!status.valid_image) return 5;
        if (status.valid_image) {
            ++complete;
            run = 0;
        } else {
            if (field.rendered) ++partial;
            else ++empty;
            if (++run > longest) longest = run;
        }
        total.rendered += field.rendered;
        total.background += field.background;
        total.dma_off += field.dma_off;
        total.outside += field.outside;
        total.geometry += field.geometry;
        total.no_planes += field.no_planes;
        total.scroll += field.scroll;
        total.unsupported += field.unsupported;
        total.invalid += field.invalid;
    }
    if (complete + partial + empty != LIVE_FIELDS || !complete) return 6;
#ifdef LOTUS_OCS_BACKGROUND
    if (complete != LIVE_FIELDS || !total.background) return 7;
#endif
    printf("PASS field coverage: %u complete, %u partial, %u empty, longest incomplete run %u\n",
           complete, partial, empty, longest);
    printf("PASS background rows: %u of %u rendered\n", total.background, total.rendered);
    printf("PASS row accounting: %u rendered, %u DMA off, %u outside, %u other geometry, "
           "%u zero planes, %u scroll, %u other unsupported, %u invalid\n",
           total.rendered, total.dma_off, total.outside, total.geometry,
           total.no_planes, total.scroll, total.unsupported, total.invalid);
    return 0;
}
