#include "beam_clock.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
    BeamClock b = {0};
    assert(beam_vposr(&b) == 0 && beam_vhposr(&b) == 0);
    beam_advance(&b, 1); assert(beam_hpos(&b) == 0);
    beam_advance(&b, 1); assert(beam_hpos(&b) == 1);
    beam_advance(&b, 2 * (BEAM_HCLOCKS - 1));
    assert(beam_hpos(&b) == 0 && beam_vpos(&b) == 1);
    beam_advance(&b, 2 * BEAM_HCLOCKS * 255);
    assert(beam_vpos(&b) == 256 && beam_vposr(&b) == 1 && beam_vhposr(&b) == 0);
    beam_advance(&b, 2 * BEAM_HCLOCKS * (BEAM_LINES - 256));
    assert(beam_vpos(&b) == 0 && beam_hpos(&b) == 0);
    for (unsigned i = 0; i < BEAM_LINES * BEAM_HCLOCKS; ++i) {
        assert(beam_hpos(&b) == i % BEAM_HCLOCKS);
        assert(beam_vpos(&b) == i / BEAM_HCLOCKS);
        beam_advance(&b, 2);
    }
    assert(beam_vhposr(&b) == 0);
    puts("PASS: half-clock, line wrap, V8, frame wrap, full PAL model sweep");
}
