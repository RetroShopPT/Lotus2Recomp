/* Independent BTST bus preflight and RTE host-capability contract tests. */
#include "native68k.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
typedef struct {unsigned reads,fetches,deny_fetch,bus_queries;uint32_t last;unsigned width;uint16_t frame_sr;uint32_t frame_pc;} Fixture;
static int ram(void *opaque,uint32_t a,unsigned n){(void)opaque;return n&&a<0x80000&&n<=0x80000-a;}
static int bus(void *opaque,uint32_t a){
 Fixture *f=opaque;f->bus_queries++;return a==0xbfe001u||(a>=0xdff000u&&a<0xdff200u);
}
static uint32_t read_data(void *opaque,uint32_t a,unsigned n){
 Fixture *f=opaque;f->reads++;f->last=a;f->width=n;
 if(a==0x41000&&n==2)return f->frame_sr;
 if(a==0x41002&&n==4)return f->frame_pc;
 return 0x40;
}
static int fetch(void *opaque,uint32_t v,unsigned n){Fixture *f=opaque;(void)v;(void)n;f->fetches++;return !f->deny_fetch;}
static Native68kState state(Fixture *f){
 memset(f,0,sizeof *f);
 Native68kState s={0};s.pc=0x1000;s.sr=0x201f;s.ctx=f;s.allow=ram;s.read=read_data;s.fetch=fetch;s.allow_btst_bus=bus;return s;
}
int main(void){
 Fixture f;Native68kState s=state(&f);
 assert(n68_bit(&s,0x0839,UINT64_C(0x000600bfe001))==20);
 assert(f.reads==1&&f.fetches==2&&f.last==0xbfe001&&f.width==1);
 assert(s.sr==0x201b&&s.pc==0x1008&&s.used_btst_bus&&!s.store_size);
 s=state(&f);s.a[6]=0xdff000;
 assert(n68_bit(&s,0x082e,UINT64_C(0x00070002))==16);
 assert(f.reads==1&&f.last==0xdff002&&s.sr==0x201f&&s.used_btst_bus);
 s=state(&f);s.a[6]=0xdff000;f.deny_fetch=1;
 assert(!n68_bit(&s,0x082e,UINT64_C(0x00070002))&&f.reads==0);
 s=state(&f);
 assert(!n68_bit(&s,0x08b9,UINT64_C(0x000600bfe001))&&f.reads==0&&f.bus_queries==0);
 s=state(&f);
 assert(!n68_bit(&s,0x0839,UINT64_C(0x000600bfe003))&&f.reads==0);
 s=state(&f);s.a[7]=0x41000;s.sr=0x2700;s.irq=3;f.frame_sr=0x201f;f.frame_pc=0x50000;
 assert(!n68_rte(&s,0x4e73,0)&&s.a[7]==0x41000);
 s.rte_irq_commit=1;
 assert(n68_rte(&s,0x4e73,0)==20&&s.a[7]==0x41006&&s.pc==0x50000&&s.sr==0x201f&&s.rte_irq_transition);
 s=state(&f);s.a[7]=0x41000;s.rte_irq_commit=1;f.frame_sr=0x001f;f.frame_pc=0x50000;
 assert(!n68_rte(&s,0x4e73,0)&&s.a[7]==0x41000);
 f.frame_sr=0xa000;assert(!n68_rte(&s,0x4e73,0)&&s.a[7]==0x41000);
 puts("PASS: BTST single read after fetch/preflight, RMW rejection, RTE IRQ capability and supervisor guards");
}
