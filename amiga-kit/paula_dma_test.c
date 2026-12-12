#include "paula_dma.h"
#include <assert.h>
#include <stdio.h>
typedef struct { uint64_t n; int16_t left,right; } Output;
static void record(void *ctx,int16_t l,int16_t r) { Output *o=ctx; ++o->n; o->left=l; o->right=r; }
int main(void) {
    PaulaDMA p; Output out={0}; uint8_t ram[32]={0x7f,0x80,0x20,0xe0,0x40,0xc0};
    assert(!paula_init(&p,0,48000)); assert(paula_init(&p,PAULA_PAL_HZ,48000));
    assert(paula_write(&p,0xa0,0)); assert(paula_write(&p,0xa2,0));
    assert(paula_write(&p,0xa4,2)); assert(paula_write(&p,0xa6,124));
    assert(paula_write(&p,0xa8,0x7f)); assert(!paula_write(&p,0xaa,0));
    paula_set_dma(&p,1,ram,sizeof ram); assert(!p.ch[0].active);
    paula_set_dma(&p,0x201,ram,sizeof ram); assert(p.ch[0].sample==127 && p.ch[0].volume==64);
    assert(paula_take_irqs(&p)==PAULA_IRQ(0)); assert(paula_take_irqs(&p)==0);
    paula_advance(&p,124,ram,sizeof ram,record,&out); assert(p.ch[0].sample==-128);
    paula_advance(&p,124,ram,sizeof ram,record,&out); assert(p.ch[0].sample==32);
    assert(paula_take_irqs(&p)==PAULA_IRQ(0));
    assert(paula_write(&p,0xa2,4)); assert(paula_write(&p,0xa4,1));
    paula_advance(&p,248,ram,sizeof ram,record,&out); assert(p.ch[0].sample==64);
    assert(p.ch[0].cursor==6 && paula_take_irqs(&p)==PAULA_IRQ(0));
    paula_set_dma(&p,0x200,ram,sizeof ram); assert(!p.ch[0].active && p.ch[0].sample==0);
    for (unsigned i=0;i<4;i++) {
        unsigned b=0xa0+i*16; paula_write(&p,b+2,(uint16_t)(i==0||i==3?0:4));
        paula_write(&p,b+4,1); paula_write(&p,b+6,1); paula_write(&p,b+8,64);
    }
    paula_set_dma(&p,0x20f,ram,sizeof ram);
    assert(paula_mix_side(&p,0,3)==32512 && paula_mix_side(&p,1,2)==16384);
    assert(paula_take_irqs(&p)==0x780); assert(paula_period(&p.ch[3])==124);
    paula_advance(&p,124,ram,sizeof ram,record,&out);
    assert(paula_mix_side(&p,0,3)==-32768 && paula_mix_side(&p,1,2)==-16384);
    paula_set_dma(&p,0,ram,sizeof ram); assert(paula_mix_side(&p,0,3)==0);
    assert(paula_init(&p,PAULA_PAL_HZ,48000)); out=(Output){0};
    paula_advance(&p,PAULA_PAL_HZ,ram,sizeof ram,record,&out);
    assert(out.n==48000 && p.frames==48000 && out.left==0 && out.right==0 && p.phase==0);
    paula_write(&p,0xa2,0x100); paula_set_dma(&p,0x201,ram,sizeof ram);
    assert(p.invalid_fetches==1 && p.ch[0].sample==0 && p.ch[0].words_left==65535);
    puts("PASS: four DMA channels, signed stereo mix, loop/latches, IRQ bits, volume, bounds, 48000 samples/s");
}
