#define _POSIX_C_SOURCE 200809L
#include "monica_convert.h"
#include "display_compare.h"
#include <assert.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
static volatile unsigned long sink;
static double ns(void){struct timespec t;assert(clock_gettime(CLOCK_MONOTONIC,&t)==0);return t.tv_sec*1e9+t.tv_nsec;}
static void check(size_t w,size_t h,size_t so,size_t doff,size_t sp,size_t dp){
 size_t ss=w*4+sp,ds=w*4+dp,n=(h-1)*(ss>ds?ss:ds)+w*4+64;
 uint8_t*a=malloc(n+16),*b=malloc(n+16),*c=malloc(n+16);assert(a&&b&&c);
 memset(a,0x77,n+16);memset(b,0xA6,n+16);memset(c,0xA6,n+16);
 for(size_t y=0;y<h;y++)for(size_t x=0;x<w*4;x++)a[so+y*ss+x]=(uint8_t)(x*31+y*47+w*13+h*17);
 for(size_t y=0;y<h;y++)assert(display_rgba_to_bgra_scalar(c+doff+y*ds,a+so+y*ss,w));
 for(int mode=0;mode<3;mode++){
  enum monica_convert_backend actual=MONICA_CONVERT_AUTO;
  memset(b,0xA6,n+16);
  assert(monica_rgba_to_bgra_rect(b+doff,a+so,w,h,ds,ss,(enum monica_convert_backend)mode,&actual));
  assert(actual==MONICA_CONVERT_NEON || actual==MONICA_CONVERT_VIMAGE);
  for(size_t y=0;y<h;y++){
   assert(memcmp(b+doff+y*ds,c+doff+y*ds,w*4)==0);
   for(size_t x=w*4;x<ds;x++)assert(b[doff+y*ds+x]==0xA6);
  }
  assert(b[doff+(h-1)*ds+w*4]==0xA6);
#ifdef __APPLE__
  if(mode==MONICA_CONVERT_VIMAGE)assert(actual==MONICA_CONVERT_VIMAGE);
#endif
 }
 enum monica_convert_backend actual=MONICA_CONVERT_AUTO;
 assert(monica_rgba_to_bgra_rect(a+so,a+so,w,h,ss,ss,MONICA_CONVERT_AUTO,&actual));
 assert(actual==MONICA_CONVERT_NEON);
 for(size_t y=0;y<h;y++)for(size_t x=0;x<w;x++){
  size_t i=so+y*ss+x*4,j=doff+y*ds+x*4;
  assert(a[i]==c[j]&&a[i+1]==c[j+1]&&a[i+2]==c[j+2]&&a[i+3]==c[j+3]);
 }
 free(a);free(b);free(c);
}
static void bench(size_t w,size_t h){
 size_t n=w*h*4;uint8_t*a=malloc(n),*b=malloc(n);assert(a&&b);memset(a,0x5C,n);
 for(int mode=0;mode<3;mode++){
  enum monica_convert_backend actual=MONICA_CONVERT_AUTO;
  double start=ns();int reps=n>5000000?12:40;
  for(int i=0;i<reps;i++){
   assert(monica_rgba_to_bgra_rect(b,a,w,h,w*4,w*4,(enum monica_convert_backend)mode,&actual));sink+=b[i%n];
  }
  printf("D20_CONVERT %zux%zu requested=%d actual=%d ms=%.4f\n",w,h,mode,actual,(ns()-start)/(double)reps/1e6);
 }
 free(a);free(b);
}
/* D21 tests lengths as measured from each supplied pointer, including the
 * last active row, and rejects aliasing before touching the destination. */
static void checked_cases(void){
    unsigned long cases=0;
    enum monica_convert_backend actual=MONICA_CONVERT_AUTO;
    assert(monica_rgba_to_bgra_checked(NULL,0,NULL,0,0,9,0,0,MONICA_CONVERT_AUTO,&actual));
    assert(monica_rgba_to_bgra_checked(NULL,0,NULL,0,4,0,0,0,MONICA_CONVERT_AUTO,&actual));
    assert(!monica_rgba_to_bgra_checked(NULL,0,NULL,0,1,1,4,4,MONICA_CONVERT_AUTO,&actual));
    uint8_t src[160],dst[160],ref[160],copy[160];
    for(int i=0;i<160;i++)src[i]=(uint8_t)(i*17+3);
    for(int requested=0;requested<3;requested++){
        memset(dst,0xAC,sizeof dst);memset(ref,0xAC,sizeof ref);
        assert(display_rgba_to_bgra_scalar(ref,src,3));
        assert(display_rgba_to_bgra_scalar(ref+28,src+20,3));
        assert(monica_rgba_to_bgra_checked(dst,40,src,32,3,2,28,20,
                                          (enum monica_convert_backend)requested,&actual));
        assert(memcmp(dst,ref,sizeof dst)==0);
        /* Last-row padding is not promised in this checked allocation;
         * vImage must not be used even if explicitly requested. */
        assert(actual==MONICA_CONVERT_NEON);cases++;
        memset(dst,0xAC,sizeof dst);memcpy(copy,dst,sizeof dst);
        for(size_t dl=0;dl<40;dl++){
            assert(!monica_rgba_to_bgra_checked(dst,dl,src,32,3,2,28,20,
                        (enum monica_convert_backend)requested,&actual));
            assert(memcmp(dst,copy,sizeof dst)==0);cases++;
        }
        for(size_t sl=0;sl<32;sl++){
            assert(!monica_rgba_to_bgra_checked(dst,40,src,sl,3,2,28,20,
                        (enum monica_convert_backend)requested,&actual));
            assert(memcmp(dst,copy,sizeof dst)==0);cases++;
        }
        memcpy(copy,src,sizeof src);
        /* Adjacent spans do not overlap; overlapping by one byte does. */
        assert(!monica_rgba_to_bgra_checked(src+31,40,src,32,3,2,28,20,
                      (enum monica_convert_backend)requested,&actual));
        assert(memcmp(src,copy,sizeof src)==0);cases++;
        /* Overlap inside padding before last active row is rejected too. */
        assert(!monica_rgba_to_bgra_checked(src+15,40,src,32,3,2,28,20,
                      (enum monica_convert_backend)requested,&actual));
        assert(memcmp(src,copy,sizeof src)==0);cases++;
        assert(!monica_rgba_to_bgra_checked(src,40,src,40,3,2,28,20,
                      (enum monica_convert_backend)requested,&actual));
        assert(memcmp(src,copy,sizeof src)==0);cases++;
    }
    /* Full stride capacity permits vImage on nonoverlapping allocations. */
    memset(dst,0xAC,sizeof dst);
    assert(monica_rgba_to_bgra_checked(dst,56,src,40,3,2,28,20,
                                      MONICA_CONVERT_VIMAGE,&actual));
#ifdef __APPLE__
    assert(actual==MONICA_CONVERT_VIMAGE);
#endif
    for(int y=0;y<2;y++){
        uint8_t expected[12];assert(display_rgba_to_bgra_scalar(expected,src+20*y,3));
        assert(memcmp(dst+28*y,expected,12)==0);
    }
    cases++;
    /* Exact in-place is allowed; vImage request correctly reports fallback. */
    memcpy(copy,src,sizeof src);
    assert(monica_rgba_to_bgra_checked(src,32,src,32,3,2,20,20,
                                      MONICA_CONVERT_VIMAGE,&actual));
    assert(actual==MONICA_CONVERT_NEON);cases++;
    for(int y=0;y<2;y++)for(int x=0;x<3;x++){
        int i=y*20+x*4;
        assert(src[i]==copy[i+2] && src[i+1]==copy[i+1] &&
               src[i+2]==copy[i] && src[i+3]==copy[i+3]);
    }
    memcpy(src,copy,sizeof src);
    actual=MONICA_CONVERT_AUTO;
    assert(!monica_rgba_to_bgra_checked(dst,160,src,160,3,2,28,20,
                                       (enum monica_convert_backend)99,&actual));
    assert(actual==MONICA_CONVERT_AUTO);
    assert(!monica_rgba_to_bgra_checked(dst,160,src,160,3,2,11,20,
                                       MONICA_CONVERT_AUTO,&actual));
    assert(!monica_rgba_to_bgra_checked(dst,160,src,160,3,2,28,11,
                                       MONICA_CONVERT_AUTO,&actual));
    assert(!monica_rgba_to_bgra_checked(dst,160,src,160,SIZE_MAX,2,28,20,
                                       MONICA_CONVERT_AUTO,&actual));
    assert(!monica_rgba_to_bgra_checked(dst,160,src,160,3,SIZE_MAX,28,20,
                                       MONICA_CONVERT_AUTO,&actual));
    assert(!monica_rgba_to_bgra_checked(dst,160,src,160,1,2,SIZE_MAX,SIZE_MAX,
                                       MONICA_CONVERT_AUTO,&actual));
    assert(!monica_rgba_to_bgra_checked((uint8_t*)(UINTPTR_MAX-2),64,src,32,3,2,28,20,
                                       MONICA_CONVERT_AUTO,&actual));
    assert(!monica_rgba_to_bgra_checked(dst,40,(const uint8_t*)(UINTPTR_MAX-2),32,3,2,28,20,
                                       MONICA_CONVERT_AUTO,&actual));
    printf("PASS D21 %lu checked lengths, overlap, in-place and address-overflow checks\n",cases);
}

/* D24: disjoint active spans may overlap in final-row padding.
 * Both address orders and adjacent active spans must stay on the bounded
 * row backend; genuinely separate full strides remain vImage-eligible. */
static void d24_stride_alias_cases(void){
    uint8_t buf[512],ref[512],before[512];
    const size_t row=16, stride=32, height=2, span=48, full=64;
    unsigned cases=0;
    for(int reverse=0;reverse<2;reverse++){
        for(size_t gap=0;gap<=16;gap++){
            for(int mode=0;mode<3;mode++){
                size_t so=reverse?span+gap:0,dd=reverse?0:span+gap;
                for(size_t i=0;i<sizeof buf;i++)buf[i]=(uint8_t)(i*19+3);
                memcpy(before,buf,sizeof buf);
                memcpy(ref,buf,sizeof buf);
                for(size_t y=0;y<height;y++)
                    assert(display_rgba_to_bgra_scalar(ref+dd+y*stride,before+so+y*stride,row/4));
                enum monica_convert_backend actual=MONICA_CONVERT_AUTO;
                assert(monica_rgba_to_bgra_checked(buf+dd,full,buf+so,full,row/4,height,stride,stride,
                           (enum monica_convert_backend)mode,&actual));
                assert(memcmp(buf,ref,sizeof buf)==0);
                if(gap<16 || mode==MONICA_CONVERT_NEON || mode==MONICA_CONVERT_AUTO)
                    assert(actual==MONICA_CONVERT_NEON);
#ifdef __APPLE__
                else assert(actual==MONICA_CONVERT_VIMAGE);
#endif
                cases++;
            }
        }
    }
    printf("PASS D24 %u disjoint-active/full-stride alias and adjacency cases\n",cases);
}

int main(void){
 d24_stride_alias_cases();
 checked_cases();
 enum monica_convert_backend actual=MONICA_CONVERT_AUTO;
 assert(monica_rgba_to_bgra_rect(NULL,NULL,0,9,0,0,MONICA_CONVERT_AUTO,&actual));
 assert(!monica_rgba_to_bgra_rect(NULL,(uint8_t*)"x",1,1,4,4,MONICA_CONVERT_AUTO,&actual));
 assert(!monica_rgba_to_bgra_rect((uint8_t*)"x",NULL,1,1,4,4,MONICA_CONVERT_AUTO,&actual));
 assert(!monica_rgba_to_bgra_rect((uint8_t*)"x",(uint8_t*)"x",SIZE_MAX,1,4,4,MONICA_CONVERT_AUTO,&actual));
 assert(!monica_rgba_to_bgra_rect((uint8_t*)"x",(uint8_t*)"x",2,2,7,8,MONICA_CONVERT_AUTO,&actual));
 assert(!monica_rgba_to_bgra_rect((uint8_t*)"x",(uint8_t*)"x",1,SIZE_MAX,4,4,MONICA_CONVERT_AUTO,&actual));
 for(size_t w=1;w<=33;w++)for(size_t h=1;h<=11;h++)for(size_t off=0;off<8;off++)
  check(w,h,off,(off*5+3)%8,off%5,off%7);
 check(320,200,1,3,7,13);check(640,480,3,7,11,7);check(1920,1080,3,5,4,12);check(3840,2160,0,0,0,0);
 bench(320,200);bench(1920,1080);bench(3840,2160);
 printf("PASS D20 2912 rectangular tests, padded rows, in-place, invalid dimensions, forced/auto backends\n");
 return 0;
}
