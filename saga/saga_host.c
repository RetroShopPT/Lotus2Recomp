#include "saga_host.h"
#if defined(__aarch64__) && !defined(SAGA_DISABLE_NEON)
#include <arm_neon.h>
#define SAGA_NEON 1
#else
#define SAGA_NEON 0
#endif
int saga_has_neon(void){return SAGA_NEON;}
static int valid_backend(SagaCPUBackend backend){return backend==SAGA_CPU_SCALAR||(backend==SAGA_CPU_NEON&&SAGA_NEON);}
static SagaCPUBackend default_backend(void){return SAGA_NEON?SAGA_CPU_NEON:SAGA_CPU_SCALAR;}
static int span(size_t stride,uint32_t w,uint32_t h,size_t bpp,size_t bytes,size_t *n){
 if(!w||!h||w>SIZE_MAX/bpp)return 0;
 size_t row=(size_t)w*bpp;
 if(stride<row||((size_t)h-1)>(SIZE_MAX-row)/stride)return 0;
 *n=((size_t)h-1)*stride+row;return *n<=bytes;
}
static int region(const void *p,size_t n){return p&&n&&n<=UINTPTR_MAX-(uintptr_t)p;}
static int overlap(const void *a,size_t an,const void *b,size_t bn){
 uintptr_t x=(uintptr_t)a,y=(uintptr_t)b;return x<=y ? y-x<an : x-y<bn;
}
static size_t pixel_bytes(SagaFormat f){switch(f){case SAGA_CLUT8:return 1;case SAGA_RGB555_BE:case SAGA_RGB555_LE:case SAGA_RGB565_BE:case SAGA_RGB565_LE:return 2;case SAGA_RGB24:return 3;case SAGA_RGBA32:case SAGA_BGRA32:return 4;default:return 0;}}
static uint8_t e5(unsigned x){return (uint8_t)((x<<3)|(x>>2));}
static uint8_t e6(unsigned x){return (uint8_t)((x<<2)|(x>>4));}
static void pixel(uint8_t *d,const uint8_t *s,SagaFormat f,const uint8_t *p){
 if(f==SAGA_CLUT8){p+=4u*s[0];for(int i=0;i<4;i++)d[i]=p[i];return;}
 if(f==SAGA_RGB24||f==SAGA_RGBA32||f==SAGA_BGRA32){d[0]=s[f==SAGA_BGRA32?2:0];d[1]=s[1];d[2]=s[f==SAGA_BGRA32?0:2];d[3]=f==SAGA_RGB24?255:s[3];return;}
 unsigned v=(f==SAGA_RGB555_BE||f==SAGA_RGB565_BE)?((unsigned)s[0]<<8)|s[1]:((unsigned)s[1]<<8)|s[0];
 int is565=(f==SAGA_RGB565_BE||f==SAGA_RGB565_LE);
 d[0]=e5((v>>(is565?11:10))&31);d[1]=is565?e6((v>>5)&63):e5((v>>5)&31);d[2]=e5(v&31);d[3]=255;
}
#if SAGA_NEON
static uint8x8_t exp5(uint16x8_t x){return vmovn_u16(vorrq_u16(vshlq_n_u16(x,3),vshrq_n_u16(x,2)));}
static uint8x8_t exp6(uint16x8_t x){return vmovn_u16(vorrq_u16(vshlq_n_u16(x,2),vshrq_n_u16(x,4)));}
static void bytes16(uint8_t *d,const uint8_t *s,SagaFormat f){
 if(f==SAGA_RGB24){uint8x16x3_t in=vld3q_u8(s);uint8x16x4_t o;
  o.val[0]=in.val[0];o.val[1]=in.val[1];o.val[2]=in.val[2];o.val[3]=vdupq_n_u8(255);vst4q_u8(d,o);
 }else if(f==SAGA_BGRA32){uint8x16x4_t o=vld4q_u8(s);uint8x16_t t=o.val[0];o.val[0]=o.val[2];o.val[2]=t;vst4q_u8(d,o);
 }else{for(unsigned i=0;i<64;i+=16)vst1q_u8(d+i,vld1q_u8(s+i));}
}
static void packed8(uint8_t *d,const uint8_t *s,SagaFormat f){
 uint8x8x2_t t=vld2_u8(s);int be=f==SAGA_RGB555_BE||f==SAGA_RGB565_BE;
 uint16x8_t v=vorrq_u16(vshll_n_u8(t.val[be?0:1],8),vmovl_u8(t.val[be?1:0]));
 int is565=f==SAGA_RGB565_BE||f==SAGA_RGB565_LE;
 uint16x8_t m31=vdupq_n_u16(31);uint8x8x4_t o;
 o.val[0]=exp5(vandq_u16(is565?vshrq_n_u16(v,11):vshrq_n_u16(v,10),m31));
 o.val[1]=is565?exp6(vandq_u16(vshrq_n_u16(v,5),vdupq_n_u16(63))):exp5(vandq_u16(vshrq_n_u16(v,5),m31));
 o.val[2]=exp5(vandq_u16(v,m31));o.val[3]=vdup_n_u8(255);vst4_u8(d,o);
}
#endif
int saga_decode_with_backend(SagaRGBA d,SagaSource s,const uint8_t *p,size_t pn,SagaCPUBackend backend){
 if(!valid_backend(backend))return 0;
 size_t dn,sn,bpp=pixel_bytes(s.format);
 if(!bpp||d.width!=s.width||d.height!=s.height||!span(d.stride,d.width,d.height,4,d.bytes,&dn)||!span(s.stride,s.width,s.height,bpp,s.bytes,&sn)||!region(d.data,dn)||!region(s.data,sn)||overlap(d.data,dn,s.data,sn))return 0;
 if(s.format==SAGA_CLUT8&&(pn<1024||!region(p,1024)||overlap(d.data,dn,p,1024)))return 0;
 for(uint32_t y=0;y<s.height;y++){
  const uint8_t *r=s.data+(size_t)y*s.stride;uint8_t *o=d.data+(size_t)y*d.stride;size_t x=0;
#if SAGA_NEON
  if(backend==SAGA_CPU_NEON&&bpp==2)for(;s.width-x>=8;x+=8)packed8(o+x*4,r+x*2,s.format);
  if(backend==SAGA_CPU_NEON&&bpp>=3)for(;s.width-x>=16;x+=16)bytes16(o+x*4,r+x*bpp,s.format);
#endif
  for(;x<s.width;x++)pixel(o+x*4,r+x*bpp,s.format,p);
 }return 1;
}
int saga_pip_with_backend(SagaRGBA d,SagaRGBA s,int32_t x,int32_t y,SagaCPUBackend backend){
 if(!valid_backend(backend))return 0;
 size_t dn,sn;
 if(!span(d.stride,d.width,d.height,4,d.bytes,&dn)||!span(s.stride,s.width,s.height,4,s.bytes,&sn)||!region(d.data,dn)||!region(s.data,sn)||overlap(d.data,dn,s.data,sn))return 0;
 int64_t left=x,top=y,right=left+s.width,bottom=top+s.height;
 if(left<0)left=0;if(top<0)top=0;if(right>d.width)right=d.width;if(bottom>d.height)bottom=d.height;
 if(right<=left||bottom<=top)return 1;
 size_t n=(size_t)(right-left)*4;
 for(int64_t r=top;r<bottom;r++){
  uint8_t *out=d.data+(size_t)r*d.stride+(size_t)left*4;
  const uint8_t *in=s.data+(size_t)(r-y)*s.stride+(size_t)(left-x)*4;
  size_t i=0;
#if SAGA_NEON
  if(backend==SAGA_CPU_NEON)for(;n-i>=16;i+=16)vst1q_u8(out+i,vld1q_u8(in+i));
#endif
  for(;i<n;i++)out[i]=in[i];
 }return 1;
}
static uint8_t lut(uint8_t a,uint8_t b,uint8_t c,uint8_t t){
 uint8_t v=0;for(unsigned i=0;i<8;i++)if(t&(1u<<i))v|=(uint8_t)((i&4?a:~a)&(i&2?b:~b)&(i&1?c:~c));return v;
}
int saga_minterm_with_backend(uint8_t *d,const uint8_t *a,const uint8_t *b,const uint8_t *c,size_t n,uint8_t t,SagaCPUBackend backend){
 if(!valid_backend(backend))return 0;
 if(!n)return 1;
 if(!region(d,n)||!region(a,n)||!region(b,n)||!region(c,n)||overlap(d,n,a,n)||overlap(d,n,b,n)||overlap(d,n,c,n))return 0;
 size_t i=0;
#if SAGA_NEON
 /* Shannon decomposition: eight constant truth bits, seven bit selects. */
 if(backend==SAGA_CPU_NEON){
 uint8x16_t m[8];for(unsigned j=0;j<8;j++)m[j]=vdupq_n_u8((t&(1u<<j))?255:0);
 for(;n-i>=16;i+=16){
  uint8x16_t av=vld1q_u8(a+i),bv=vld1q_u8(b+i),cv=vld1q_u8(c+i);
  uint8x16_t lo=vbslq_u8(bv,vbslq_u8(cv,m[3],m[2]),vbslq_u8(cv,m[1],m[0]));
  uint8x16_t hi=vbslq_u8(bv,vbslq_u8(cv,m[7],m[6]),vbslq_u8(cv,m[5],m[4]));
  vst1q_u8(d+i,vbslq_u8(av,hi,lo));
 }
 }
#endif
 for(;i<n;i++)d[i]=lut(a[i],b[i],c[i],t);return 1;
}

int saga_decode(SagaRGBA d,SagaSource s,const uint8_t *p,size_t pn){return saga_decode_with_backend(d,s,p,pn,default_backend());}
int saga_pip(SagaRGBA d,SagaRGBA s,int32_t x,int32_t y){return saga_pip_with_backend(d,s,x,y,default_backend());}
int saga_minterm(uint8_t *d,const uint8_t *a,const uint8_t *b,const uint8_t *c,size_t n,uint8_t t){return saga_minterm_with_backend(d,a,b,c,n,t,default_backend());}
