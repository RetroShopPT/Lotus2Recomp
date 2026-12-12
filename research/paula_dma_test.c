#include "paula_dma.h"
#include <assert.h>
#include <stdio.h>
typedef struct { uint64_t frames,hash,nonzero; int16_t l,r; } Capture;
static void capture(void *ctx,int16_t l,int16_t r){
 Capture *c=ctx;c->frames++;c->l=l;c->r=r;c->nonzero+=(l||r);
 c->hash=(c->hash*1099511628211ULL)^(uint16_t)l;
 c->hash=(c->hash*1099511628211ULL)^(uint16_t)r;
}
static uint8_t ram[PAULA_CHIP_SIZE];
static void write_reg(PaulaDMA *p,uint64_t t,unsigned reg,unsigned v){paula_write(p,t,reg,(uint16_t)v,ram,sizeof ram);}
static void config(PaulaDMA *p,unsigned n,unsigned addr,unsigned words,unsigned period,unsigned vol){
 unsigned r=0xa0+n*16;
 write_reg(p,0,r,addr>>16);write_reg(p,0,r+2,addr);
 write_reg(p,0,r+4,words);write_reg(p,0,r+6,period);write_reg(p,0,r+8,vol);
}
int main(void){
 PaulaDMA p,q;Capture a={0},b={0};
 ram[0x100]=0x40;ram[0x101]=0xc0;ram[0x102]=0x7f;ram[0x103]=0x80;
 ram[0x200]=0x20;ram[0x201]=0xe0;
 paula_init(&p,capture,&a);config(&p,0,0x100,2,200,64);
 config(&p,1,0x200,1,200,32);
 write_reg(&p,0,0x96,0x8003);
 assert(!p.ch[0].active);
 write_reg(&p,0,0x96,0x8200);
 assert(p.ch[0].active&&p.ch[1].active&&p.ch[0].sample==64);
 paula_advance(&p,200,ram,sizeof ram);
 assert(a.l==8192&&a.r==2048);
 paula_advance(&p,600,ram,sizeof ram);
 assert(a.l==-8192&&a.r==-2048);
 write_reg(&p,600,0xa2,0x200);write_reg(&p,600,0xa4,1);
 paula_advance(&p,1600,ram,sizeof ram);
 assert(p.ch[0].blocks==1&&p.ch[0].ptr==0x201&&p.ch[0].sample==32);
 write_reg(&p,1600,0xa8,0x7f);assert(p.ch[0].volume==64);
 write_reg(&p,1600,0x96,1);assert(!p.ch[0].active&&p.ch[1].active);
 write_reg(&p,1600,0x96,0x200);assert(!p.ch[1].active);
 paula_advance(&p,2000,ram,sizeof ram);assert(!a.l&&!a.r);
 write_reg(&p,2000,0x96,0x8201);assert(p.ch[0].starts==2&&p.ch[0].ptr==0x201);
 paula_advance(&p,2001,ram,sizeof ram);
 /* All four channels, deterministic across different advance chunk sizes. */
 paula_init(&p,capture,&a);paula_init(&q,capture,&b);a=(Capture){0};
 for(unsigned i=0;i<4;i++){config(&p,i,0x100+2*(i&1),2,180+i*31,64-i*8);config(&q,i,0x100+2*(i&1),2,180+i*31,64-i*8);}
 write_reg(&p,0,0x96,0x820f);write_reg(&q,0,0x96,0x820f);
 paula_advance(&p,PAULA_CPU_HZ,ram,sizeof ram);
 for(uint64_t t=71;t<PAULA_CPU_HZ;t+=71)paula_advance(&q,t,ram,sizeof ram);
 paula_advance(&q,PAULA_CPU_HZ,ram,sizeof ram);
 assert(a.frames==48000&&b.frames==48000&&a.hash==b.hash&&a.nonzero>0);
 for(unsigned i=0;i<4;i++)assert(p.ch[i].bytes==q.ch[i].bytes&&p.ch[i].blocks>0);
 paula_init(&p,NULL,NULL);config(&p,0,0x7fffe,0,1,64);write_reg(&p,0,0x96,0x8201);
 assert(p.ch[0].remaining==131071&&paula_period(&p.ch[0])==248);
 paula_advance(&p,496,ram,sizeof ram);assert(p.ch[0].ptr==1&&p.ch[0].oob==0);
 paula_init(&p,NULL,NULL);config(&p,0,0x100,1,200,64);paula_write(&p,0,0x96,0x8201,ram,32);
 assert(p.ch[0].oob==1&&p.ch[0].sample==0);
 printf("PASS: Paula 4-channel DMA, signed PCM, stereo, volume, loop reload, stop/restart, length zero, bounds, 48000 samples/s and deterministic chunking\n");
}
