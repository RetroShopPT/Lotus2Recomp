#include "copper_model.h"
#include <assert.h>
#include <stdio.h>
static uint16_t ram[64];
static uint16_t rd(void *ctx,uint32_t a){(void)ctx;assert(a/2<64);return ram[a/2];}
int main(void){
 CopperModel c={0}; BeamClock b={0}; uint16_t v;
 copper_reg_write(&c,0x09a,0xc010);assert(c.intena==0x4010&&copper_irq(&c)==0);
 copper_reg_write(&c,0x09c,0x8010);assert(copper_irq(&c)==3);
 assert(copper_reg_read(&c,0x01e,&v)&&v==0x10);
 copper_reg_write(&c,0x09c,0x0010);assert(copper_irq(&c)==0);
 copper_reg_write(&c,0x09a,0xa000);copper_reg_write(&c,0x09c,0xa010);assert(copper_irq(&c)==6);
 copper_reg_write(&c,0x09a,0x4000);assert(copper_irq(&c)==0);
 c=(CopperModel){0};
 /* Wait for raster line 10, set COPER, then wait forever. */
 ram[8]=0x0a01;ram[9]=0xfffe;ram[10]=0x009c;ram[11]=0x8010;ram[12]=0xffff;ram[13]=0xfffe;
 copper_reg_write(&c,0x082,16);copper_reg_write(&c,0x088,0);
 copper_reg_write(&c,0x096,0x8280);copper_reg_write(&c,0x09a,0xc010);
 b.cpu_cycles=2*BEAM_HCLOCKS*9;copper_advance(&c,&b,rd,0);
 assert(c.pc==16&&copper_irq(&c)==0);
 b.cpu_cycles=2*BEAM_HCLOCKS*10+32;copper_advance(&c,&b,rd,0);
 assert(copper_irq(&c)==3&&c.copper_requests==1&&c.pc==24);
 copper_reg_write(&c,0x09c,0x0010);assert(copper_irq(&c)==0);
 b.cpu_cycles=2*BEAM_HCLOCKS*BEAM_LINES;copper_advance(&c,&b,rd,0);
 assert(c.pc==16&&c.copper_requests==1&&c.restarts==2);
 /* Masking, SKIP, DMA gating and BFD conditions. */
 b.cpu_cycles=2*BEAM_HCLOCKS*(BEAM_LINES+10);
 assert(copper_compare(&c,&b,0x0a01,0xff00));
 c.blitter_busy=true;assert(!copper_compare(&c,&b,0x0a01,0x7f00));assert(copper_compare(&c,&b,0x0a01,0xff00));
 c.blitter_busy=false;c.pc=32;ram[16]=0x0001;ram[17]=0xffff;ram[18]=0x0180;ram[19]=0x0fff;ram[20]=0x0180;ram[21]=0x0123;
 copper_tick(&c,&b,rd,0);assert(c.pc==40);
 copper_tick(&c,&b,rd,0);assert(c.regs[0xc0]==0x0123);
 copper_reg_write(&c,0x096,0x80);copper_tick(&c,&b,rd,0);assert(c.pc==44);
 puts("PASS: SETCLR, IRQ priority/master, raster WAIT, COPER, frame restart, SKIP, DMA, BFD");
}
