#ifndef LOTUS2_BEAM_CLOCK_H
#define LOTUS2_BEAM_CLOCK_H
#include <stdint.h>
/* Deliberately approximate PAL OCS non-interlaced timing, for tracing only.
 * One color-clock tick per two 68000 cycles. No Copper, DMA, or IRQ model. */
enum { BEAM_HCLOCKS = 227, BEAM_LINES = 312, BEAM_NTSC_LINES = 262,
       BEAM_PAL_CPU_HZ = 7093790, BEAM_NTSC_CPU_HZ = 7159090 };
/* Non-interlaced timing subset: PAL 227 clocks/line; NTSC alternates
 * 227 and 228 clocks. Each complete pair has 910 CPU cycles.
 * Preserve the original PAL path for all existing research callers. */
static inline unsigned beam_lines(unsigned ntsc){return ntsc?BEAM_NTSC_LINES:BEAM_LINES;}
static inline unsigned beam_cpu_hz(unsigned ntsc){return ntsc?BEAM_NTSC_CPU_HZ:BEAM_PAL_CPU_HZ;}
static inline uint64_t beam_line_start(uint64_t line,unsigned ntsc){
 return ntsc?(line/2)*910+(line&1)*454:line*454;
}
static inline uint64_t beam_absolute_line(uint64_t cycles,unsigned ntsc){
 return ntsc?(cycles/910)*2+(cycles%910>=454):cycles/454;
}
static inline unsigned beam_frame_cycles(unsigned ntsc){
 return (unsigned)beam_line_start(beam_lines(ntsc),ntsc);
}
typedef struct { uint64_t cpu_cycles; } BeamClock;
static inline void beam_advance(BeamClock *b, unsigned cycles) { b->cpu_cycles += cycles; }
static inline unsigned beam_hpos(const BeamClock *b) {
    return (unsigned)((b->cpu_cycles / 2) % BEAM_HCLOCKS);
}
static inline unsigned beam_vpos(const BeamClock *b) {
    return (unsigned)(((b->cpu_cycles / 2) / BEAM_HCLOCKS) % BEAM_LINES);
}
static inline unsigned beam_vpos_mode(const BeamClock *b,unsigned ntsc){
 return ntsc?(unsigned)(beam_absolute_line(b->cpu_cycles,1)%BEAM_NTSC_LINES):beam_vpos(b);
}
static inline unsigned beam_hpos_mode(const BeamClock *b,unsigned ntsc){
 if(!ntsc)return beam_hpos(b);
 uint64_t line=beam_absolute_line(b->cpu_cycles,1);
 return (unsigned)((b->cpu_cycles-beam_line_start(line,1))/2);
}
static inline uint16_t beam_vposr_mode(const BeamClock *b,unsigned ntsc){return (uint16_t)(beam_vpos_mode(b,ntsc)>>8);}
static inline uint16_t beam_vhposr_mode(const BeamClock *b,unsigned ntsc){return (uint16_t)(((beam_vpos_mode(b,ntsc)&255)<<8)|beam_hpos_mode(b,ntsc));}
static inline uint16_t beam_vposr(const BeamClock *b) { return (uint16_t)(beam_vpos(b) >> 8); }
static inline uint16_t beam_vhposr(const BeamClock *b) {
    return (uint16_t)(((beam_vpos(b) & 255) << 8) | beam_hpos(b));
}
#endif
