#include "blitter_subset.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
static void put(uint8_t *m,unsigned p,uint16_t v){m[p]=v>>8;m[p+1]=v;}
static uint16_t get(uint8_t *m,unsigned p){return (uint16_t)((m[p]<<8)|m[p+1]);}
int main(void){
 uint16_t r[256]={0};uint8_t ram[512];BlitStats s={0};
 memset(ram,0xa5,sizeof ram);
 r[0x40/2]=0x49f0;r[0x44/2]=0xffff;r[0x46/2]=0xffff;
 r[0x58/2]=(2<<6)|2;r[0x64/2]=2;r[0x66/2]=4;
 blit_setptr(r,0x50,0);blit_setptr(r,0x54,128);
 put(ram,0,0x1234);put(ram,2,0xabcd);put(ram,6,0x5678);put(ram,8,0x9abc);
 assert(blit_execute(r,0x240,ram,sizeof ram,&s)==BLIT_OK);
 assert(get(ram,128)==0x0123&&get(ram,130)==0x4abc&&get(ram,136)==0xd567&&get(ram,138)==0x89ab);
 assert(blit_ptr(r,0x50)==12&&blit_ptr(r,0x54)==144&&s.words==4&&!s.zero);
 /* Single-word rows: both masks applied before the shift. */
 r[0x40/2]=0x19f0;r[0x44/2]=0xff00;r[0x46/2]=0x0fff;r[0x58/2]=65;
 r[0x64/2]=r[0x66/2]=0;blit_setptr(r,0x50,0);blit_setptr(r,0x54,200);
 put(ram,0,0xffff);
 assert(blit_execute(r,0x240,ram,sizeof ram,&s)==BLIT_OK&&get(ram,200)==0x0780);
 /* Every 0..15 shift, independently computed bit-stream across rows. */
 for(unsigned shift=0;shift<16;shift++){
  r[0x40/2]=(shift<<12)|0x09f0;r[0x44/2]=0xffff;r[0x46/2]=0xffff;
  r[0x58/2]=(3<<6)|3;r[0x64/2]=2;r[0x66/2]=2;
  blit_setptr(r,0x50,0);blit_setptr(r,0x54,256);
  uint8_t bits[144]={0};
  for(unsigned i=0;i<9;i++){
   unsigned src=(i/3)*8+(i%3)*2;
   uint16_t word=(uint16_t)(i*0x23a7+0x96ed);
   put(ram,src,word);
   for(unsigned b=0;b<16;b++)bits[i*16+b]=(word>>(15-b))&1;
  }
  assert(blit_execute(r,0x240,ram,sizeof ram,&s)==BLIT_OK);
  for(unsigned i=0;i<9;i++){
   uint16_t expected=0;
   for(unsigned b=0;b<16;b++){int pos=(int)(i*16+b)-(int)shift;expected=(uint16_t)((expected<<1)|(pos<0?0:bits[pos]));}
   assert(get(ram,256+(i/3)*8+(i%3)*2)==expected);
  }
 }
 /* D-only clear, negative modulo and guard bytes. */
 r[0x40/2]=0x0100;r[0x58/2]=(3<<6)|2;r[0x66/2]=0xfffa;
 blit_setptr(r,0x54,400);memset(ram+390,0x5a,20);
 assert(blit_execute(r,0x240,ram,sizeof ram,&s)==BLIT_OK&&s.zero);
 for(unsigned i=396;i<404;i++)assert(ram[i]==0);
 assert(ram[395]==0x5a&&ram[404]==0x5a);
 r[0x40/2]=0x01ff;r[0x58/2]=65;r[0x66/2]=0;
 blit_setptr(r,0x54,406);
 assert(blit_execute(r,0x240,ram,sizeof ram,&s)==BLIT_OK&&get(ram,406)==0xffff&&!s.zero&&s.fills==1);
 uint8_t before[512];memcpy(before,ram,512);
 r[0x58/2]=66;blit_setptr(r,0x54,510);
 assert(blit_execute(r,0x240,ram,sizeof ram,&s)==BLIT_BOUNDS&&!memcmp(before,ram,512));
 assert(blit_execute(r,0x200,ram,sizeof ram,&s)==BLIT_DMA_OFF);
 r[0x42/2]=1;assert(blit_execute(r,0x240,ram,sizeof ram,&s)==BLIT_UNSUPPORTED);
 /* CA cookie-cut: A selects B, otherwise C. C and D may alias.
    Two words, distinct shifts, then guard against unsupported mode. */
 memset(r,0,sizeof r);
 r[0x40/2]=0x3fca;r[0x42/2]=0x5000;r[0x44/2]=0xffff;r[0x46/2]=0xffff;r[0x58/2]=66;
 blit_setptr(r,0x50,0);blit_setptr(r,0x4c,16);blit_setptr(r,0x48,32);blit_setptr(r,0x54,32);
 uint16_t aa[2]={0xf0f0,0x55aa},bb[2]={0x9abc,0x1234},cc[2]={0x4567,0xfedc};
 uint16_t ref[2]={0};
 for(unsigned i=0;i<2;i++){
  put(ram,i*2,aa[i]);put(ram,16+i*2,bb[i]);put(ram,32+i*2,cc[i]);
  for(unsigned bit=0;bit<16;bit++){
   int ai=(int)(i*16+bit)-3,bi=(int)(i*16+bit)-5;
   unsigned av=ai<0?0:(aa[ai/16]>>(15-ai%16))&1;
   unsigned bv=bi<0?0:(bb[bi/16]>>(15-bi%16))&1;
   unsigned cv=(cc[i]>>(15-bit))&1;
   ref[i]=(uint16_t)((ref[i]<<1)|(av?bv:cv));
  }
 }
 assert(blit_execute(r,0x240,ram,sizeof ram,&s)==BLIT_OK&&s.masked==1);
 assert(get(ram,32)==ref[0]&&get(ram,34)==ref[1]);
 assert(blit_ptr(r,0x50)==4&&blit_ptr(r,0x4c)==20&&blit_ptr(r,0x48)==36&&blit_ptr(r,0x54)==36);
 puts("PASS: A->D copy, all 16 shifts, cross-row carry, first/last masks, modulos, D-only clear/fill, CA masked copy, DMA gating and bounds");
}
