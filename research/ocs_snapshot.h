#ifndef LOTUS2_OCS_SNAPSHOT_H
#define LOTUS2_OCS_SNAPSHOT_H
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>
#include <string.h>
#if defined(__aarch64__)
#include <arm_neon.h>
#endif
/* Restricted, static OCS lo-res snapshot decoder. No mid-line Copper changes,
   DMA arbitration, sprites, HAM/EHB, scroll, interlace, or raster effects. */
typedef struct {
 unsigned width,height,planes,bytes_per_row;
 uint32_t ptr[5];
 int32_t stride[5];
 uint16_t palette[32];
} OcsSnapshot;
static inline uint16_t ocs_be16(const uint8_t *p){return (uint16_t)((p[0]<<8)|p[1]);}
static inline uint32_t ocs_rgb12(uint16_t c){
 return 0xff000000u|((uint32_t)((c>>8)&15)*17<<16)|((uint32_t)((c>>4)&15)*17<<8)|((uint32_t)(c&15)*17);
}
static inline bool ocs_config(const uint16_t r[256],OcsSnapshot *s){
 memset(s,0,sizeof *s);
 unsigned con=r[0x100/2], start=r[0x08e/2], stop=r[0x090/2];
 unsigned ds=r[0x092/2],de=r[0x094/2];
 s->planes=(con>>12)&7;
 /* Reject modes this decoder does not implement. */
 if(!s->planes||s->planes>5||(con&(0x8000|0x0800|0x0400|0x0004))||r[0x102/2]!=0)return false;
 if(ds>de||(de-ds)%8||ds>0xff||de>0xff)return false;
 s->bytes_per_row=2*((de-ds)/8+1);
 s->width=8*s->bytes_per_row;
 unsigned vs=start>>8,ve=stop>>8;
 if(!(ve&0x80))ve+=256; /* OCS DIWSTOP vertical ninth bit. */
 unsigned hs=start&255,he=(stop&255)+256;
 if(ve<=vs||ve>312||he<=hs||he-hs!=s->width||s->width>512)return false;
 s->height=ve-vs;
 for(unsigned p=0;p<s->planes;p++){
  s->ptr[p]=((uint32_t)(r[(0xe0+4*p)/2]&7)<<16)|(r[(0xe2+4*p)/2]&0xfffe);
  s->stride[p]=(int32_t)s->bytes_per_row+(int16_t)r[(p%2?0x10a:0x108)/2];
 }
 for(unsigned i=0;i<32;i++)s->palette[i]=r[(0x180+2*i)/2]&0xfff;
 return true;
}
static inline bool ocs_bounds(const OcsSnapshot *s,size_t size){
 if(!s->planes||s->planes>5||!s->width||!s->height||s->width>512||s->height>312||s->width!=s->bytes_per_row*8)return false;
 for(unsigned p=0;p<s->planes;p++){
  int64_t first=s->ptr[p],last=first+(int64_t)(s->height-1)*s->stride[p];
  int64_t low=first<last?first:last,high=first>last?first:last;
  if(low<0||high+(int64_t)s->bytes_per_row>(int64_t)size)return false;
 }
 return true;
}
static inline void ocs_byte_scalar(const uint8_t bytes[5],unsigned planes,uint8_t out[8]){
 for(unsigned i=0;i<8;i++){unsigned index=0;
  for(unsigned p=0;p<planes;p++)index|=((bytes[p]>>(7-i))&1u)<<p;
  out[i]=(uint8_t)index;
 }
}
#if defined(__aarch64__)
static inline void ocs_byte_neon(const uint8_t bytes[5],unsigned planes,uint8_t out[8]){
 const int8x8_t shifts={-7,-6,-5,-4,-3,-2,-1,0};
 uint8x8_t index=vdup_n_u8(0),one=vdup_n_u8(1);
 for(unsigned p=0;p<planes;p++){
  uint8x8_t bits=vand_u8(vshl_u8(vdup_n_u8(bytes[p]),shifts),one);
  index=vorr_u8(index,vshl_u8(bits,vdup_n_s8((int8_t)p)));
 }
 vst1_u8(out,index);
}
#endif
static inline bool ocs_render(const OcsSnapshot *s,const uint8_t *ram,size_t size,uint8_t *rgb,size_t rgb_size,bool neon){
 if(!ocs_bounds(s,size)||rgb_size<(size_t)s->width*s->height*3)return false;
 for(unsigned y=0;y<s->height;y++){
  for(unsigned x=0;x<s->bytes_per_row;x++){
   uint8_t bytes[5]={0},idx[8];
   for(unsigned p=0;p<s->planes;p++)bytes[p]=ram[(size_t)((int64_t)s->ptr[p]+(int64_t)y*s->stride[p]+x)];
#if defined(__aarch64__)
   if(neon)ocs_byte_neon(bytes,s->planes,idx);else
#else
   (void)neon;
#endif
   ocs_byte_scalar(bytes,s->planes,idx);
   for(unsigned i=0;i<8;i++){
    uint32_t c=ocs_rgb12(s->palette[idx[i]]);
    size_t off=((size_t)y*s->width+x*8+i)*3;
    rgb[off]=(uint8_t)(c>>16);rgb[off+1]=(uint8_t)(c>>8);rgb[off+2]=(uint8_t)c;
   }
  }
 }
 return true;
}
#endif
