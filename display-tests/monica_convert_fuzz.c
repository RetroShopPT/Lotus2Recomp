#define _POSIX_C_SOURCE 200809L
#include "monica_convert.h"
#include "display_compare.h"
#include <assert.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* Deterministic corpus: no game data, no environmental randomness. */
static uint32_t state=0x9E3779B9u;
static uint32_t next32(void){
    uint32_t x=state;
    x^=x<<13;x^=x>>17;x^=x<<5;
    return state=x;
}
static void pixels(uint8_t *p,size_t w,size_t h,size_t stride){
    for(size_t y=0;y<h;y++)for(size_t x=0;x<w*4;x++)
        p[y*stride+x]=(uint8_t)next32();
}
static void sample(size_t *cases,size_t *negative){
    const size_t w=1+next32()%97u,h=1+next32()%40u;
    const size_t ss=w*4+(next32()%35u),ds=w*4+(next32()%35u);
    const size_t sa=next32()%16u,da=next32()%16u;
    const size_t sn=(h-1)*ss+w*4,dn=(h-1)*ds+w*4;
    const size_t extra=80;
    uint8_t *source=malloc(sa+sn+extra),*out=malloc(da+dn+extra),*reference=malloc(da+dn+extra),
            *inplace=malloc(sa+sn+extra),*before=malloc(sa+sn+extra);
    assert(source&&out&&reference&&inplace&&before);
    memset(source,0xC7,sa+sn+extra);
    memset(out,0x65,da+dn+extra);memset(reference,0x65,da+dn+extra);
    pixels(source+sa,w,h,ss);
    for(size_t y=0;y<h;y++)assert(display_rgba_to_bgra_scalar(reference+da+y*ds,source+sa+y*ss,w));
    for(int mode=0;mode<3;mode++){
        enum monica_convert_backend actual=MONICA_CONVERT_AUTO;
        memset(out,0x65,da+dn+extra);
        assert(monica_rgba_to_bgra_checked(out+da,dn,source+sa,sn,w,h,ds,ss,
                                           (enum monica_convert_backend)mode,&actual));
        assert(actual==MONICA_CONVERT_NEON || actual==MONICA_CONVERT_VIMAGE);
        assert(memcmp(out,reference,da+dn+extra)==0);
        ++*cases;
        /* Invalid declaration must fail atomically for all requested backends. */
        memset(out,0x65,da+dn+extra);
        assert(!monica_rgba_to_bgra_checked(out+da,dn-1,source+sa,sn,w,h,ds,ss,
                                            (enum monica_convert_backend)mode,&actual));
        for(size_t i=0;i<da+dn+extra;i++)assert(out[i]==0x65);
        ++*negative;
        assert(!monica_rgba_to_bgra_checked(out+da,dn,source+sa,sn-1,w,h,ds,ss,
                                            (enum monica_convert_backend)mode,&actual));
        for(size_t i=0;i<da+dn+extra;i++)assert(out[i]==0x65);
        ++*negative;
    }
    /* In-place conversion preserves all row padding and the allocation tail. */
    memcpy(inplace,source,sa+sn+extra);
    memcpy(before,source,sa+sn+extra);
    enum monica_convert_backend actual=MONICA_CONVERT_AUTO;
    assert(monica_rgba_to_bgra_checked(inplace+sa,sn,inplace+sa,sn,w,h,ss,ss,
                                      (enum monica_convert_backend)(next32()%3u),&actual));
    assert(actual==MONICA_CONVERT_NEON);
    for(size_t y=0;y<h;y++)for(size_t x=0;x<w;x++){
        size_t i=sa+y*ss+x*4;
        assert(inplace[i]==before[i+2]&&inplace[i+1]==before[i+1]&&
               inplace[i+2]==before[i]&&inplace[i+3]==before[i+3]);
    }
    for(size_t i=0;i<sa;i++)assert(inplace[i]==before[i]);
    for(size_t y=0;y<h-1;y++)for(size_t x=w*4;x<ss;x++)assert(inplace[sa+y*ss+x]==before[sa+y*ss+x]);
    for(size_t i=sa+sn;i<sa+sn+extra;i++)assert(inplace[i]==before[i]);
    ++*cases;
    /* Partial overlap intentionally rejected, including a one-byte shift. */
    if(sn>1){
        memcpy(inplace,before,sa+sn+extra);
        assert(!monica_rgba_to_bgra_checked(inplace+sa+1,sn-1,inplace+sa,sn,w,h,ss,ss,
                                           MONICA_CONVERT_AUTO,&actual));
        assert(memcmp(inplace,before,sa+sn+extra)==0);
        ++*negative;
    }
    free(source);free(out);free(reference);free(inplace);free(before);
}
int main(void){
    size_t success=0,invalid=0;
    for(size_t i=0;i<8000;i++)sample(&success,&invalid);
    printf("PASS D22 8000 deterministic randomized rectangular fixtures; %zu valid and %zu rejected calls, pixel/canary/in-place parity\n",success,invalid);
    return 0;
}
