/* CLR MMIO contract: permission only for write-only clear, never RMW. */
#include "native68k.h"
#include <assert.h>
#include <stdio.h>
typedef struct {unsigned reads,fetches,queries,deny_fetch;} Fixture;
static int ram(void *ctx,uint32_t a,unsigned n){(void)ctx;return a<0x80000&&n<=0x80000-a;}
static int bus(void *ctx,uint32_t a,unsigned n){
 Fixture *f=ctx;f->queries++;return (n==1||n==2||n==4)&&a>=0xdff000&&a<=0xdff200-n&&(n==1||!(a&1));
}
static uint32_t read_data(void *ctx,uint32_t a,unsigned n){Fixture *f=ctx;(void)a;(void)n;f->reads++;return 0x1234;}
static int fetch(void *ctx,uint32_t v,unsigned n){Fixture *f=ctx;(void)v;(void)n;f->fetches++;return !f->deny_fetch;}
static Native68kState init(Fixture *f){
 *f=(Fixture){0};Native68kState s={0};s.pc=0x1000;s.sr=0x201b;
 s.ctx=f;s.allow=ram;s.read=read_data;s.fetch=fetch;s.allow_clr_bus=bus;s.a[6]=0xdff000;return s;
}
int main(void){
 Fixture f;Native68kState s=init(&f);
 assert(n68_mem_unary(&s,0x426e,0x66)==16);
 assert(s.store_addr==0xdff066&&s.store_size==2&&s.store_value==0&&s.sr==0x2014&&s.pc==0x1004);
 assert(s.used_clr_bus&&f.queries==1&&f.fetches==1&&f.reads==0);
 s=init(&f);assert(n68_mem_unary(&s,0x422e,0x101)==16&&s.store_addr==0xdff101&&s.store_size==1&&f.reads==0);
 s=init(&f);assert(n68_mem_unary(&s,0x42ae,0x80)==24&&s.store_size==4&&s.store_addr==0xdff080&&f.reads==0);
 s=init(&f);assert(!n68_mem_unary(&s,0x426e,0x67)&&!f.queries&&!f.fetches&&!f.reads);
 s=init(&f);assert(!n68_mem_unary(&s,0x42ae,0x1fe)&&!f.fetches&&!f.reads);
 s=init(&f);f.deny_fetch=1;assert(!n68_mem_unary(&s,0x426e,0x66)&&!s.store_size&&!f.reads);
 s=init(&f);assert(!n68_mem_unary(&s,0x446e,0x66)&&!f.queries&&!f.fetches&&!f.reads);
 s=init(&f);s.allow_clr_bus=0;assert(!n68_mem_unary(&s,0x426e,0x66)&&!f.reads);
 puts("PASS: write-only CLR bus permission, widths, no device read, alignment and fallback");
}
