#ifndef LOTUS2_BLITTER_SUBSET_H
#define LOTUS2_BLITTER_SUBSET_H
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>
/* Deliberately synchronous OCS area-mode subset: A->D (F0), zero->D (00), ones->D (FF), masked B/C->D (CA).
 * No line/area-fill, descending, cycle arbitration or deferred DMA.
 * Pointers/modulos are byte addresses, low bit ignored. A shift carry
 * crosses row boundaries. See HRM chapter 6, Shifts and Masks. */
typedef enum { BLIT_OK=0, BLIT_UNSUPPORTED, BLIT_DMA_OFF, BLIT_BOUNDS } BlitResult;
typedef struct { uint64_t completed,words,copies,clears,fills,masked; bool zero; } BlitStats;
static inline uint32_t blit_ptr(const uint16_t *r,unsigned reg){
 return ((uint32_t)(r[reg/2]&7)<<16)|(r[(reg+2)/2]&0xfffe);
}
static inline void blit_setptr(uint16_t *r,unsigned reg,uint32_t p){
 r[reg/2]=(uint16_t)((p>>16)&7);r[(reg+2)/2]=(uint16_t)(p&0xfffe);
}
static inline int blit_mod(const uint16_t *r,unsigned reg){return (int16_t)(r[reg/2]&0xfffe);}
static inline bool blit_rect_valid(int64_t ptr,int64_t stride,unsigned width,unsigned height,size_t size){
 int64_t last=ptr+stride*(height-1);
 int64_t lo=ptr<last?ptr:last,hi=ptr>last?ptr:last;
 return lo>=0&&hi+(int64_t)width*2<=(int64_t)size;
}
static inline BlitResult blit_execute(uint16_t *r,uint16_t dma,uint8_t *ram,size_t size,BlitStats *stats){
 unsigned con0=r[0x40/2],con1=r[0x42/2];
 bool copy=(con0&0x0fff)==0x09f0,clear=(con0&0x0fff)==0x0100,fill=(con0&0x0fff)==0x01ff,masked=(con0&0x0fff)==0x0fca;
 if((masked?(con1&0x0fff)!=0:con1!=0)||(!copy&&!clear&&!fill&&!masked))return BLIT_UNSUPPORTED;
 if((dma&0x0240)!=0x0240)return BLIT_DMA_OFF;
 unsigned w=r[0x58/2]&63,h=r[0x58/2]>>6;
 if(!w)w=64;
 if(!h)h=1024;
 if(size>0x80000)size=0x80000;
 int64_t a=blit_ptr(r,0x50),b=blit_ptr(r,0x4c),c=blit_ptr(r,0x48),d=blit_ptr(r,0x54);
 int am=blit_mod(r,0x64),bm=blit_mod(r,0x62),cm=blit_mod(r,0x60),dm=blit_mod(r,0x66);
 int64_t as=(int64_t)2*w+am,ds=(int64_t)2*w+dm;
 if(!blit_rect_valid(d,ds,w,h,size)||((copy||masked)&&!blit_rect_valid(a,as,w,h,size))
    ||(masked&&(!blit_rect_valid(b,(int64_t)2*w+bm,w,h,size)||!blit_rect_valid(c,(int64_t)2*w+cm,w,h,size))))return BLIT_BOUNDS;
 unsigned shift=con0>>12,bshift=con1>>12;uint16_t prior=0,prior_b=0;bool zero=true;
 for(unsigned y=0;y<h;y++){
  for(unsigned x=0;x<w;x++){
   uint16_t out=fill?0xffff:0;
   if(copy||masked){
    uint16_t word=(uint16_t)((ram[a]<<8)|ram[a+1]);a+=2;
    if(!x)word&=r[0x44/2];
    if(x+1==w)word&=r[0x46/2];
    out=(uint16_t)((((uint32_t)prior<<16)|word)>>shift);
    prior=word;
    if(masked){
     uint16_t bw=(uint16_t)((ram[b]<<8)|ram[b+1]);b+=2;
     uint16_t cv=(uint16_t)((ram[c]<<8)|ram[c+1]);c+=2;
     uint16_t bv=(uint16_t)((((uint32_t)prior_b<<16)|bw)>>bshift);
     prior_b=bw;
     out=(uint16_t)((out&bv)|((uint16_t)~out&cv));
    }
   }
   ram[d]=(uint8_t)(out>>8);ram[d+1]=(uint8_t)out;d+=2;
   zero=zero&&out==0;
  }
  if(copy||masked)a+=am;
  if(masked){b+=bm;c+=cm;}
  d+=dm;
 }
 if(copy||masked)blit_setptr(r,0x50,(uint32_t)a);
 if(masked){blit_setptr(r,0x4c,(uint32_t)b);blit_setptr(r,0x48,(uint32_t)c);}
 blit_setptr(r,0x54,(uint32_t)d);
 stats->completed++;stats->words+=(uint64_t)w*h;
 stats->copies+=copy;stats->clears+=clear;stats->fills+=fill;stats->masked+=masked;stats->zero=zero;
 return BLIT_OK;
}
#endif
