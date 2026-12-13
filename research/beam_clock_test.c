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
    assert(beam_frame_cycles(0)==141648 && beam_frame_cycles(1)==119210);
    assert(beam_cpu_hz(0)==7093790 && beam_cpu_hz(1)==7159090);
    for(unsigned line=0;line<2*BEAM_NTSC_LINES;line++){
        unsigned clocks=227+(line&1);
        for(unsigned x=0;x<clocks;x++){
            BeamClock n={beam_line_start(line,1)+2*x};
            assert(beam_absolute_line(n.cpu_cycles,1)==line);
            assert(beam_vpos_mode(&n,1)==line%BEAM_NTSC_LINES);
            assert(beam_hpos_mode(&n,1)==x);
            assert(beam_vposr_mode(&n,1)==(line%BEAM_NTSC_LINES)>>8);
            assert(beam_vhposr_mode(&n,1)==(((line%BEAM_NTSC_LINES)&255)<<8|x));
        }
    }
    puts("PASS: NTSC alternating 227/228 clocks, all 262 lines, V8 and two field wraps");
    puts("PASS: half-clock, line wrap, V8, frame wrap, full PAL model sweep");
}
