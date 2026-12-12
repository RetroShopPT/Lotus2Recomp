#ifndef AMIGA_PAULA_DMA_H
#define AMIGA_PAULA_DMA_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
/* Experimental DMA-only Paula model. Clock units are color clocks, not CPU
 * cycles. No bus arbitration, startup discard, attachment, manual AUDxDAT,
 * analogue filter or sub-minimum-period repetition. Interrupts approximate
 * block-start/reload and last-word fetch; validate against hardware. */
#define PAULA_PAL_HZ 3546895u
#define PAULA_NTSC_HZ 3579545u
#define PAULA_CHIP_MASK 0x7fffeu
#define PAULA_IRQ(ch) (1u << (7u + (ch)))
typedef struct {
    uint32_t location, cursor, words_left, countdown;
    uint16_t length, period, word;
    uint8_t volume;
    int16_t sample;
    bool active, low_next;
} PaulaChannel;
typedef struct {
    PaulaChannel ch[4];
    uint32_t clock_hz, rate, irq_pending, dma;
    uint64_t phase, frames, invalid_fetches;
} PaulaDMA;
typedef void (*PaulaOutput)(void *ctx, int16_t left, int16_t right);
static inline bool paula_init(PaulaDMA *p, uint32_t clock, uint32_t rate) {
    if (!p || !clock || !rate || rate > clock) return false;
    memset(p, 0, sizeof(*p)); p->clock_hz=clock; p->rate=rate; return true;
}
static inline uint32_t paula_period(const PaulaChannel *c) {
    return c->period==0 ? 65536u : c->period<124 ? 124u : c->period;
}
static inline int16_t paula_signed(uint8_t x) { return x<128 ? x : (int16_t)x-256; }
static inline void paula_reload(PaulaChannel *c) {
    c->cursor=c->location & PAULA_CHIP_MASK;
    c->words_left=c->length ? c->length : 65536u;
}
static inline void paula_fetch(PaulaDMA *p, unsigned i, const uint8_t *ram, size_t size) {
    PaulaChannel *c=&p->ch[i];
    if (!c->words_left) paula_reload(c);
    uint32_t a=c->cursor;
    if (ram && a<size && size-a>=2) c->word=(uint16_t)(((uint16_t)ram[a]<<8)|ram[a+1]);
    else { c->word=0; ++p->invalid_fetches; }
    c->cursor=(a+2u)&PAULA_CHIP_MASK;
    if (--c->words_left==0) p->irq_pending |= PAULA_IRQ(i);
    c->sample=paula_signed((uint8_t)(c->word>>8)); c->low_next=true;
}
static inline bool paula_write(PaulaDMA *p, unsigned offset, uint16_t value) {
    if (offset<0xa0 || offset>=0xe0 || (offset&1)) return false;
    PaulaChannel *c=&p->ch[(offset-0xa0)/16];
    switch (offset&15) {
        case 0: c->location=(c->location&0xffffu)|((uint32_t)(value&7u)<<16); break;
        case 2: c->location=(c->location&0x70000u)|(value&0xfffeu); break;
        case 4: c->length=value; break;
        case 6: c->period=value; break;
        case 8: c->volume=(value&64u)?64u:(uint8_t)(value&63u); break;
        default: return false;
    }
    return true;
}
/* Pass the effective DMACON state after SET/CLR processing by the host. */
static inline void paula_set_dma(PaulaDMA *p, uint16_t dma, const uint8_t *ram, size_t size) {
    p->dma=dma;
    for (unsigned i=0;i<4;i++) {
        PaulaChannel *c=&p->ch[i];
        bool enable=(dma&0x200u) && (dma&(1u<<i));
        if (enable && !c->active) {
            c->active=true; paula_reload(c); p->irq_pending|=PAULA_IRQ(i);
            paula_fetch(p,i,ram,size); c->countdown=paula_period(c);
        } else if (!enable && c->active) { c->active=false; c->sample=0; }
    }
}
static inline uint32_t paula_take_irqs(PaulaDMA *p) {
    uint32_t bits=p->irq_pending; p->irq_pending=0; return bits;
}
static inline int16_t paula_mix_side(const PaulaDMA *p, unsigned a, unsigned b) {
    return (int16_t)(2*((int32_t)p->ch[a].sample*p->ch[a].volume+
                        (int32_t)p->ch[b].sample*p->ch[b].volume));
}
static inline void paula_advance(PaulaDMA *p, uint32_t clocks, const uint8_t *ram, size_t size,
                                 PaulaOutput output, void *ctx) {
    if (!p || !p->rate || !p->clock_hz) return;
    while (clocks) {
        uint32_t step=(uint32_t)((p->clock_hz-p->phase+p->rate-1u)/p->rate);
        if (step>clocks) step=clocks;
        for (unsigned i=0;i<4;i++) if (p->ch[i].active && p->ch[i].countdown<step) step=p->ch[i].countdown;
        clocks-=step; p->phase+=(uint64_t)step*p->rate;
        for (unsigned i=0;i<4;i++) {
            PaulaChannel *c=&p->ch[i]; if (!c->active) continue;
            c->countdown-=step;
            if (!c->countdown) {
                if (c->low_next) { c->sample=paula_signed((uint8_t)c->word); c->low_next=false; }
                else paula_fetch(p,i,ram,size);
                c->countdown=paula_period(c);
            }
        }
        if (p->phase>=p->clock_hz) {
            p->phase-=p->clock_hz; ++p->frames;
            if (output) output(ctx,paula_mix_side(p,0,3),paula_mix_side(p,1,2));
        }
    }
}
#endif
