/* Headless two-field stepping compared with single-field stepping. The
 * supplied disk is opened read-only by the regular validated consumer. */
#include "lotus_preview.h"
#include <assert.h>
#include <inttypes.h>
#include <stdio.h>
#include <string.h>

int main(int argc, char **argv) {
    if (argc != 4 || (strcmp(argv[2], "pal") && strcmp(argv[2], "ntsc")) ||
        (strcmp(argv[3], "1") && strcmp(argv[3], "2"))) return 2;
    const unsigned stride = (unsigned)(argv[3][0] - '0');
    assert(lotus_preview_set_ntsc(!strcmp(argv[2], "ntsc")));
    assert(lotus_preview_select_t3() && !lotus_preview_t3_active());
    assert(!lotus_preview_open(argv[1]) && lotus_preview_t3_active());
    assert(!lotus_preview_select_rc1() && !lotus_preview_select_t3());
    assert(lotus_preview_audio_enable() && lotus_preview_audio_backend() == 1);
    LotusPreviewStatus s = {0};
    LotusAudioStatus a = {0};
    uint64_t hash = UINT64_C(1469598103934665603), frames = 0;
    int16_t pcm[4096 * 2];
    /* Use neutral input for a deterministic boot with both step sizes. */
    for (unsigned f = 0; f < 600; f += stride) {
        if (lotus_preview_step(0, 0, stride) != 0) {
            fprintf(stderr, "field %u: %s\n", f, lotus_preview_fault());
            return 3;
        }
        lotus_preview_status(&s);
        assert(!s.fault && s.frame == f + stride);
        size_t n;
        while ((n = lotus_preview_audio_drain(pcm, 4096))) {
            for (size_t i = 0; i < 2*n; i++)
                hash = (hash ^ (uint16_t)pcm[i]) * UINT64_C(1099511628211);
            frames += n;
        }
    }
    lotus_preview_audio_status(&a);
    assert(frames && frames == a.frames && !a.dropped_frames && s.disk_reads);
    assert(lotus_preview_neo68k_retired() && lotus_preview_audio_finish());
    printf("T3 %s fields=%"PRIu64" cycles=%"PRIu64" retired=%"PRIu64
           " pc=%x reads=%u pcm=%"PRIu64" hash=%016"PRIx64"\n",
           argv[2], s.frame, s.cycles, lotus_preview_neo68k_retired(),
           s.pc, s.disk_reads, frames, hash);
    return 0;
}
