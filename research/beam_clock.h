#ifndef LOTUS2_BEAM_CLOCK_H
#define LOTUS2_BEAM_CLOCK_H
#include <stdint.h>
/* Deliberately approximate PAL OCS non-interlaced timing, for tracing only.
 * One color-clock tick per two 68000 cycles. No Copper, DMA, or IRQ model. */
enum { BEAM_HCLOCKS = 227, BEAM_LINES = 312 };
typedef struct { uint64_t cpu_cycles; } BeamClock;
static inline void beam_advance(BeamClock *b, unsigned cycles) { b->cpu_cycles += cycles; }
static inline unsigned beam_hpos(const BeamClock *b) {
    return (unsigned)((b->cpu_cycles / 2) % BEAM_HCLOCKS);
}
static inline unsigned beam_vpos(const BeamClock *b) {
    return (unsigned)(((b->cpu_cycles / 2) / BEAM_HCLOCKS) % BEAM_LINES);
}
static inline uint16_t beam_vposr(const BeamClock *b) { return (uint16_t)(beam_vpos(b) >> 8); }
static inline uint16_t beam_vhposr(const BeamClock *b) {
    return (uint16_t)(((beam_vpos(b) & 255) << 8) | beam_hpos(b));
}
#endif
