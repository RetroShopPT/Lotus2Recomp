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
int main(void){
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
