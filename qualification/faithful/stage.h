#ifndef LOTUS_STAGE_H
#define LOTUS_STAGE_H
#include "controls.h"

/* PAL, default car and manual gearbox. Only observe the previous rendered
 * field and provide ordinary joystick signals. No guest state writes. */
enum { LOTUS_STAGE_FIELDS = 15300 };
typedef struct {
    int history[16];
    unsigned finishFields;
    uint64_t firstFinish;
} LotusStage;

static inline int lotus_grey(const uint8_t *rgba, int x, int y, int value) {
    const uint8_t *p = rgba + 4*(y*LOTUS_WIDTH+x);
    return p[0] == value && p[1] == value && p[2] == value;
}

/* Return the signed road offset. Ignore rows hidden by hills or scenery. */
static inline int lotus_road_offset(const uint8_t *rgba) {
    int sum = 0, rows = 0;
    for (int y = 155; y <= 171; ++y) {
        int left = LOTUS_WIDTH, right = -1, count = 0;
        for (int x = 0; x < LOTUS_WIDTH; ++x) {
            if (!lotus_grey(rgba, x, y, 34)) continue;
            if (!count) left = x;
            right = x;
            ++count;
        }
        if (count >= 48) {
            sum += (left+right)/2 - 159;
            ++rows;
        }
    }
    return rows ? sum/rows : 0;
}

static inline unsigned lotus_stage_controls(LotusStage *stage, const LotusPreviewStatus *s,
                                            const uint8_t *rgba) {
    uint64_t f = s->frame;
    if (f < 2100) return lotus_soak_controls(s, 0);
    /* One lane preference per 200 fields from the first acceleration.
     * 0 tracks centre, 1/2 shift the aim, 3 removes motion prediction.
     * Selected offline by driving short segments and comparing speed. */
    static const uint8_t lane[] = {
        0,2,0,0,0,2,0,0,0,0,0,0,0,1,0,0,1,2,2,1,1,2,
        2,0,0,1,0,1,2,1,0,1,2,1,2,1,0,0,2,0,2,0,1,3,
        0,0,3,2,0,2,1,2,0,1,2,0,1,1,2,1,3,2,0,0,0
    };
    static const int aim[] = {0,-35,35,0};
    unsigned policy = f >= 2300 && f < LOTUS_STAGE_FIELDS ? lane[(f-2300)/200] : 0;
    int offset = lotus_road_offset(rgba);
    unsigned index = (unsigned)(f % 16);
    int delta = offset - stage->history[index];
    stage->history[index] = offset;
    int error = offset + aim[policy] + (policy == 3 ? 0 : delta*9/10);
    unsigned input = LOTUS_INPUT_FIRE;
    if (error > 14) input |= LOTUS_INPUT_RIGHT;
    if (error < -14) input |= LOTUS_INPUT_LEFT;
    if (f >= 2330 && (f-2330)%80 < 15) input |= LOTUS_INPUT_UP;
    return input;
}

/* Fingerprint the light text mask of the LEVEL COMPLETED banner. Only
 * count actual matches. An expired timer or a field limit cannot pass. */
static inline void lotus_stage_observe(LotusStage *stage, uint64_t field, const uint8_t *rgba) {
    uint64_t bits = UINT64_C(14695981039346656037);
    for (int y = 11; y < 21; ++y)
        for (int x = 96; x < 224; ++x)
            bits = (bits ^ lotus_grey(rgba, x, y, 204)) * UINT64_C(1099511628211);
    if (bits == UINT64_C(0xde30be9bccb49fa1)) {
        if (!stage->finishFields) stage->firstFinish = field;
        ++stage->finishFields;
    }
}
#endif
