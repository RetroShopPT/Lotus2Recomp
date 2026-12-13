/* Source-only tests for optional bus permissions, preflight and staging. */
#include "native68k.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
typedef struct {unsigned reads,fetches,deny_fetch,bus_queries;uint32_t last;unsigned width;} Fixture;
static int ram(void *opaque,uint32_t a,unsigned n){(void)opaque;return n&&a<0x80000&&n<=0x80000-a;}
static int bus(void *opaque,uint32_t a,unsigned n,int write){
 Fixture *f=opaque;f->bus_queries++;(void)write;
 return (n==2||n==4)&&a>=0xdff000&&a<=0xdff200-n&&!(a&1);
}
static uint32_t read_data(void *opaque,uint32_t a,unsigned n){
 Fixture *f=opaque;f->reads++;f->last=a;f->width=n;return 0x1234abcd;
}
static int fetch(void *opaque,uint32_t v,unsigned n){
 Fixture *f=opaque;(void)v;(void)n;f->fetches++;return !f->deny_fetch;
}
static Native68kState state(Fixture *f){
 memset(f,0,sizeof *f);
 Native68kState s={0};s.pc=0x1000;s.sr=0x201f;s.ctx=f;s.allow=ram;s.read=read_data;s.fetch=fetch;s.allow_move_bus=bus;return s;
}
int main(void){
 Fixture f;Native68kState s=state(&f);
 /* MOVE.W d16(A6),D0: one side-effecting read, exact flags/cycles. */
 s.a[6]=0xdff000;s.d[0]=0xbeef0000;
 assert(n68_transfer(&s,0x302e,6)==12);
 assert(f.reads==1&&f.fetches==1&&f.last==0xdff006&&f.width==2);
 assert(s.d[0]==0xbeefabcd&&s.sr==0x2018&&s.pc==0x1004&&s.used_move_bus==1);
 /* MOVE.W #imm,d16(A6): stage one write, no actual write in semantics. */
 s=state(&f);s.a[6]=0xdff000;
 assert(n68_transfer(&s,0x3d7c,UINT64_C(0x12340096))==16);
 assert(s.store_addr==0xdff096&&s.store_value==0x1234&&s.store_size==2);
 assert(f.reads==0&&f.fetches==2&&s.used_move_bus==1&&s.pc==0x1006);
 /* MOVE.L (A5)+,d16(A6), stage long write after one RAM read. */
 s=state(&f);s.a[5]=0x100;s.a[6]=0xdff000;
 assert(n68_transfer(&s,0x2d5d,0x80)==24);
 assert(s.a[5]==0x104&&f.reads==1&&f.last==0x100&&s.store_size==4&&s.store_addr==0xdff080&&s.store_value==0x1234abcd);
 /* A source with a destination extension might have to fall back later;
    reject before the source read, regardless of the destination's validity. */
 s=state(&f);s.a[5]=0xdff000;s.a[6]=0x40000;
 assert(!n68_transfer(&s,0x2d5d,0x80)&&f.reads==0&&f.fetches==0);
 /* A rejected source extension must not trigger a device read. */
 s=state(&f);s.a[6]=0xdff000;f.deny_fetch=1;
 assert(!n68_transfer(&s,0x302e,6)&&f.reads==0&&f.fetches==1);
 /* No unaligned, boundary-crossing, or two-device transaction. */
 s=state(&f);s.a[6]=0xdff000;
 assert(!n68_transfer(&s,0x302e,7)&&f.reads==0);
 s=state(&f);s.a[5]=0x100;s.a[6]=0xdff000;
 assert(!n68_transfer(&s,0x2d5d,0x1fe)&&f.reads==0);
 s=state(&f);s.a[5]=0xdff000;s.a[6]=0xdff000;
 assert(!n68_transfer(&s,0x2d5d,0x80)&&f.reads==0);
 /* Ordinary RMW retains the plain-RAM guard. */
 s=state(&f);s.a[0]=0xdff000;
 assert(!n68_ea_alu(&s,0xb158,0)&&f.reads==0&&f.bus_queries==0);
 puts("PASS: MOVE MMIO preflight, read/fetch ordering, staged writes, flags, and conservative fallback");
}
