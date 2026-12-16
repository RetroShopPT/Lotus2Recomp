/* D26: deterministic AUTO dispatch boundary on synthetic, disjoint surfaces.
 * This test checks behavior, not whether the threshold is performance-optimal. */
#include "monica_convert.h"
#include <assert.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define THRESHOLD ((size_t)4194304)
static void check(size_t w,size_t h,int mode) {
    assert(w && h && w<=SIZE_MAX/4-4);
    size_t row=w*4, stride=row+16, full=h*stride, span=(h-1)*stride+row;
    uint8_t *src=malloc(full), *dst=malloc(full);
    assert(src && dst);
    for(size_t i=0;i<full;i++)src[i]=(uint8_t)(i*17+(i>>8));
    memset(dst,0xA5,full);
    const int inplace=mode==2;
    uint8_t *out=inplace?src:dst;
    enum monica_convert_backend actual=MONICA_CONVERT_AUTO;
    assert(monica_rgba_to_bgra_checked(out,mode==1?span:full,
               src,mode==1?span:full,w,h,stride,stride,
               MONICA_CONVERT_AUTO,&actual));
#ifdef __APPLE__
    enum monica_convert_backend expected=(mode==0 && w*h>=THRESHOLD)
                  ?MONICA_CONVERT_VIMAGE:MONICA_CONVERT_NEON;
#else
    enum monica_convert_backend expected=MONICA_CONVERT_NEON;
#endif
    assert(actual==expected);
    for(size_t y=0;y<h;y++){
        for(size_t x=0;x<w;x++){
            size_t i=y*stride+4*x;
            for(size_t c=0;c<4;c++){
                size_t j=i+(c==0?2:c==2?0:c);
                assert(out[i+c]==(uint8_t)(j*17+(j>>8)));
            }
        }
        for(size_t i=y*stride+row;i<(y+1)*stride;i++)
            assert(out[i]==(inplace?(uint8_t)(i*17+(i>>8)):0xA5));
    }
    free(src);free(dst);
}
int main(void){
    unsigned cases=0;
    for(size_t w=THRESHOLD-1;w<=THRESHOLD+1;w++)
        for(int mode=0;mode<3;mode++){check(w,1,mode);cases++;}
    for(size_t h=2047;h<=2049;h++)
        for(int mode=0;mode<3;mode++){check(2048,h,mode);cases++;}
    printf("PASS D26 %u AUTO boundary/stride/in-place checks\n",cases);
    return 0;
}
