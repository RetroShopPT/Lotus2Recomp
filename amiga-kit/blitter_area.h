#ifndef LOTUS2_BLITTER_AREA_H
#define LOTUS2_BLITTER_AREA_H
#include "blitter_subset.h"
/* Research implementation of area-mode Boolean logic. Source: Amiga HRM,
 * chapter 6, Shifts and Masks. Not a bus-cycle-accurate blitter.
 * A/B shift carry starts at zero for a blit, disabled B uses the held value
 * from the last B fetch or CPU write, not a fresh shift on every word.
 * One-word deferred D store approximates the source/destination pipeline.
 * Line drawing, fill mode and descending mode are deliberately rejected. */
typedef struct {
 BlitStats stats;
 uint16_t bhold;
 uint64_t minterms[256],channels[16];
} BlitArea;
static inline uint16_t blit_logic(unsigned mt,uint16_t a,uint16_t b,uint16_t c){
 switch(mt){
 case 0x00:return 0;
 case 0xff:return 0xffff;
 case 0xf0:return a;
 case 0xfc:return a|b;
 case 0xca:return (a&b)|((uint16_t)~a&c);
 default:{
  uint16_t result=0;
  for(unsigned i=0;i<8;i++)if(mt&(1u<<i))
   result|=(uint16_t)((i&4?a:~a)&(i&2?b:~b)&(i&1?c:~c));
  return result;
 }
 }
}
static inline uint16_t blit_shift(uint16_t prev,uint16_t word,unsigned shift){
 return (uint16_t)((((uint32_t)prev<<16)|word)>>shift);
}
static inline void blit_area_bwrite(BlitArea *s,const uint16_t *r,uint16_t previous,uint16_t v){
 s->bhold=blit_shift(previous,v,r[0x42/2]>>12);
}
static inline uint16_t blit_load(uint8_t *ram,int64_t p){return (uint16_t)((ram[p]<<8)|ram[p+1]);}
static inline void blit_store(uint8_t *ram,int64_t p,uint16_t v){ram[p]=(uint8_t)(v>>8);ram[p+1]=(uint8_t)v;}
static inline BlitResult blit_area_execute(uint16_t *r,uint16_t dma,uint8_t *ram,size_t size,BlitArea *s){
 unsigned con0=r[0x40/2],con1=r[0x42/2],mt=con0&255,channels=(con0>>8)&15;
 if(con1&0x0fff)return BLIT_UNSUPPORTED;
 if((dma&0x0240)!=0x0240)return BLIT_DMA_OFF;
 unsigned w=r[0x58/2]&63,h=r[0x58/2]>>6;
 if(!w)w=64;
 if(!h)h=1024;
 if(size>0x80000)size=0x80000;
 const unsigned pr[4]={0x50,0x4c,0x48,0x54},mr[4]={0x64,0x62,0x60,0x66};
 int64_t p[4];int mod[4];bool use[4];
 for(unsigned i=0;i<4;i++){
  p[i]=blit_ptr(r,pr[i]);mod[i]=blit_mod(r,mr[i]);use[i]=(channels&(8u>>i))!=0;
  if(use[i]&&!blit_rect_valid(p[i],(int64_t)2*w+mod[i],w,h,size))return BLIT_BOUNDS;
 }
 uint16_t aprev=0,bprev=0,aval=r[0x74/2],bval=r[0x72/2],cval=r[0x70/2],out=0;
 bool pending=false,zero=true;int64_t dest=0;uint16_t pending_value=0;
 for(unsigned y=0;y<h;y++){
  for(unsigned x=0;x<w;x++){
   if(use[0]){aval=blit_load(ram,p[0]);p[0]+=2;}
   uint16_t a=aval;
   if(!x)a&=r[0x44/2];
   if(x+1==w)a&=r[0x46/2];
   uint16_t ahold=blit_shift(aprev,a,con0>>12);aprev=a;
   if(use[1]){bval=blit_load(ram,p[1]);p[1]+=2;s->bhold=blit_shift(bprev,bval,con1>>12);bprev=bval;}
   if(use[2]){cval=blit_load(ram,p[2]);p[2]+=2;}
   if(pending)blit_store(ram,dest,pending_value);
   out=blit_logic(mt,ahold,s->bhold,cval);
   zero=zero&&out==0;
   if(use[3]){dest=p[3];p[3]+=2;pending_value=out;pending=true;}
  }
  for(unsigned i=0;i<4;i++)if(use[i])p[i]+=mod[i];
 }
 if(pending)blit_store(ram,dest,pending_value);
 for(unsigned i=0;i<4;i++)if(use[i])blit_setptr(r,pr[i],(uint32_t)p[i]);
 r[0x74/2]=aval;r[0x72/2]=bval;r[0x70/2]=cval;
 s->stats.completed++;s->stats.words+=(uint64_t)w*h;
 s->stats.copies+=mt==0xf0;s->stats.clears+=mt==0;s->stats.fills+=mt==255;s->stats.masked+=mt==0xca;s->stats.zero=zero;
 s->minterms[mt]++;s->channels[channels]++;
 return BLIT_OK;
}
#endif
