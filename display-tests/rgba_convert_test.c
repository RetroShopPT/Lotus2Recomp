#define _POSIX_C_SOURCE 200809L
#include "display_compare.h"
#include <assert.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#ifdef __APPLE__
#include <Accelerate/Accelerate.h>
#endif
static volatile unsigned long sink;
static double ns(void){struct timespec t;assert(clock_gettime(CLOCK_MONOTONIC,&t)==0);return t.tv_sec*1e9+t.tv_nsec;}
static double bench(int (*fn)(uint8_t*,const uint8_t*,size_t),uint8_t*d,const uint8_t*s,size_t n){
    const int reps=n>1000000?24:80;double start=ns();
    for(int i=0;i<reps;++i){assert(fn(d,s,n));sink+=(unsigned long)d[(i*131u)%(n*4)];}
    return (ns()-start)/(double)reps/1e6;
}
int main(void){
    unsigned long cases=0;
    assert(display_rgba_to_bgra_bytes(NULL,NULL,0));
    assert(display_rgba_to_bgra_scalar(NULL,NULL,0));
    assert(!display_rgba_to_bgra_bytes(NULL,(const uint8_t*)"x",1));
    assert(!display_rgba_to_bgra_bytes((uint8_t*)"x",NULL,1));
    assert(!display_rgba_to_bgra_bytes((uint8_t*)"x",(const uint8_t*)"x",SIZE_MAX));
    for(size_t n=1;n<513;++n)for(size_t off=0;off<16;++off){
        size_t boff=(off*7+3)%16;
        uint8_t *a=malloc(n*4+off+2),*b=malloc(n*4+boff+2),*c=malloc(n*4+boff+2);assert(a&&b&&c);
        for(size_t i=0;i<n*4;++i)a[off+i]=(uint8_t)((i*37+n*11+off*19)&255);
        b[boff+n*4]=c[boff+n*4]=0xA7;
        assert(display_rgba_to_bgra_bytes(b+boff,a+off,n));
        assert(display_rgba_to_bgra_scalar(c+boff,a+off,n));
        assert(memcmp(b+boff,c+boff,n*4)==0 && b[boff+n*4]==0xA7 && c[boff+n*4]==0xA7);
        assert(display_rgba_to_bgra_bytes(a+off,a+off,n));
        assert(memcmp(a+off,b+boff,n*4)==0);
        free(a);free(b);free(c);cases++;
    }
    const size_t widths[]={320,640,1920,3840},heights[]={200,480,1080,2160};
    for(int k=0;k<4;++k){
        size_t n=widths[k]*heights[k];uint8_t*a=malloc(n*4),*b=malloc(n*4),*c=malloc(n*4);assert(a&&b&&c);
        for(size_t i=0;i<n*4;++i)a[i]=(uint8_t)((i*53u+i/17u*11u+3u)&255);
        assert(display_rgba_to_bgra_bytes(b,a,n));
        assert(display_rgba_to_bgra_scalar(c,a,n));
        assert(memcmp(b,c,n*4)==0);
#ifdef __APPLE__
        uint8_t *v=malloc(n*4);assert(v);
        vImage_Buffer in={a,heights[k],widths[k],widths[k]*4};
        vImage_Buffer out={v,heights[k],widths[k],widths[k]*4};
        uint8_t map[4]={2,1,0,3};
        assert(vImagePermuteChannels_ARGB8888(&in,&out,map,kvImageNoFlags)==kvImageNoError);
        assert(memcmp(v,b,n*4)==0);
        // Independent Apple Accelerate backend; identical output is mandatory.
        const int trials=n>1000000?24:80;
        double start=ns();
        for(int i=0;i<trials;++i){
            assert(vImagePermuteChannels_ARGB8888(&in,&out,map,kvImageNoFlags)==kvImageNoError);
            sink+=(unsigned long)v[(i*131u)%(n*4)];
        }
        double accelerate=(ns()-start)/(double)trials/1e6;
        printf("D19_VIMAGE %zux%zu accelerate_ms=%.4f\n",widths[k],heights[k],accelerate);
        free(v);
#endif
        double scalar=bench(display_rgba_to_bgra_scalar,c,a,n);
        double neon=bench(display_rgba_to_bgra_bytes,b,a,n);
        printf("D19_CONVERT %zux%zu neon=%d scalar_ms=%.4f compiled_ms=%.4f ratio=%.3f\n",widths[k],heights[k],display_equal_has_neon(),scalar,neon,scalar/neon);
        free(a);free(b);free(c);
    }
    printf("PASS D19 RGBA/BGRA %lu misaligned cases, in-place, bounds and Accelerate parity\n",cases);
    return 0;
}
