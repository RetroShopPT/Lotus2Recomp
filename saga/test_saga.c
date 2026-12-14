#include "saga_host.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
static uint32_t rng=0x5a6a1234u;
static uint8_t rnd(void){rng^=rng<<13;rng^=rng>>17;rng^=rng<<5;return (uint8_t)rng;}
static void fill(uint8_t*p,size_t n){for(size_t i=0;i<n;i++)p[i]=rnd();}
static uint8_t ext(unsigned v,unsigned bits){return (uint8_t)(bits==5?(v*8+v/4):(v*4+v/16));}
static void ref(uint8_t *d,const uint8_t*s,int f,const uint8_t*p){
 if(f==0){memcpy(d,p+s[0]*4,4);return;}
 if(f>=5){d[0]=s[f==7?2:0];d[1]=s[1];d[2]=s[f==7?0:2];d[3]=f==5?255:s[3];return;}
 unsigned v=(f==1||f==3)?256u*s[0]+s[1]:256u*s[1]+s[0];unsigned g=f>=3?6:5;
 d[0]=ext((v>>(g+5))%32,5);d[1]=ext((v>>5)%(1u<<g),g);d[2]=ext(v%32,5);d[3]=255;
}
static SagaCPUBackend selected;
static int decode(SagaRGBA d,SagaSource s,const uint8_t *p,size_t pn){return saga_decode_with_backend(d,s,p,pn,selected);}
static int minterm(uint8_t *d,const uint8_t *a,const uint8_t *b,const uint8_t *c,size_t n,uint8_t t){return saga_minterm_with_backend(d,a,b,c,n,t,selected);}
static int pip(SagaRGBA d,SagaRGBA s,int32_t x,int32_t y){return saga_pip_with_backend(d,s,x,y,selected);}
static void run(void){
 uint8_t p[1024],s[520],d[540],want[540];fill(p,sizeof p);uint64_t pixels=0,tests=0,logic=0,pips=0;
 for(int f=0;f<8;f++)for(unsigned w=1;w<=31;w++)for(unsigned h=1;h<=4;h++)for(unsigned pad=0;pad<=3;pad++){
  unsigned bpp=f==0?1:f<=4?2:f==5?3:4,ss=w*bpp+pad,ds=w*4+pad;fill(s,sizeof s);memset(d,0xa5,sizeof d);memcpy(want,d,sizeof d);
  for(unsigned y=0;y<h;y++)for(unsigned x=0;x<w;x++)ref(want+y*ds+x*4,s+y*ss+x*bpp,f,p);
  assert(decode((SagaRGBA){d,sizeof d,ds,w,h},(SagaSource){s,sizeof s,ss,w,h,(SagaFormat)f},p,sizeof p));
  assert(!memcmp(d,want,sizeof d));tests++;pixels+=(uint64_t)w*h;
 }
 /* All 16-bit words in all packed formats, including high unused RGB555 bit. */
 uint8_t *raw=malloc(65536*2),*out=malloc(65536*4);assert(raw&&out);
 for(int f=1;f<=4;f++){for(unsigned i=0;i<65536;i++){raw[i*2]=(uint8_t)(i>>8);raw[i*2+1]=(uint8_t)i;}
 assert(decode((SagaRGBA){out,65536*4,65536*4,65536,1},(SagaSource){raw,65536*2,65536*2,65536,1,(SagaFormat)f},NULL,0));
 for(unsigned i=0;i<65536;i++){uint8_t v[4];ref(v,raw+2*i,f,p);assert(!memcmp(v,out+4*i,4));}pixels+=65536;tests++;}free(raw);free(out);
 uint8_t a[80],b[80],c[80];fill(a,80);fill(b,80);fill(c,80);
 for(unsigned t=0;t<256;t++)for(size_t n=0;n<=80;n++){memset(d,0xa5,sizeof d);memcpy(want,d,sizeof d);for(size_t i=0;i<n;i++){unsigned v=0;for(unsigned j=0;j<8;j++){unsigned k=((a[i]>>j&1)<<2)|((b[i]>>j&1)<<1)|(c[i]>>j&1);v|=((t>>k)&1)<<j;}want[i]=(uint8_t)v;}assert(minterm(d,a,b,c,n,(uint8_t)t));assert(!memcmp(d,want,sizeof d));logic+=n;}
 fill(s,sizeof s);for(int y=-8;y<=8;y++)for(int x=-10;x<=10;x++){memset(d,0xa5,sizeof d);memcpy(want,d,sizeof d);for(int j=0;j<4;j++)for(int i=0;i<6;i++)if(x+i>=0&&x+i<9&&y+j>=0&&y+j<7)memcpy(want+(y+j)*39+(x+i)*4,s+j*27+i*4,4);assert(pip((SagaRGBA){d,sizeof d,39,9,7},(SagaRGBA){s,sizeof s,27,6,4},x,y));assert(!memcmp(d,want,sizeof d));pips++;}
 memset(d,0xa5,sizeof d);memcpy(want,d,sizeof d);SagaRGBA dd={d,sizeof d,16,4,4};SagaSource ss={s,sizeof s,4,4,4,SAGA_CLUT8};
 assert(!decode(dd,ss,p,1023));ss.data=d;assert(!decode(dd,ss,p,1024));ss.data=s;ss.bytes=15;assert(!decode(dd,ss,p,1024));ss.bytes=sizeof s;ss.format=(SagaFormat)99;assert(!decode(dd,ss,p,1024));ss.format=SAGA_CLUT8;assert(!decode(dd,ss,d,sizeof d));assert(!minterm(d,d,b,c,16,255));assert(!pip(dd,dd,0,0));assert(!memcmp(d,want,sizeof d));
 assert(pip(dd,(SagaRGBA){s,sizeof s,16,4,4},INT32_MIN,INT32_MAX));assert(!memcmp(d,want,sizeof d));
 printf("PASS: selected=%d NEON available=%d; decode cases=%llu pixels=%llu; minterm bytes=%llu; PIP placements=%llu; guards PASS\n",selected,saga_has_neon(),(unsigned long long)tests,(unsigned long long)pixels,(unsigned long long)logic,(unsigned long long)pips);
}

int main(void){
 selected=SAGA_CPU_SCALAR;run();
 if(saga_has_neon()){selected=SAGA_CPU_NEON;run();}
 uint8_t out[16], before[16],in[16]={0};memset(out,0xa5,sizeof out);memcpy(before,out,16);
 SagaRGBA d={out,sizeof out,4,1,1},p={in,sizeof in,4,1,1};SagaSource s={in,sizeof in,4,1,1,SAGA_RGBA32};
 for(int bad=1;bad<=2;bad++){if(bad==1&&saga_has_neon())continue;SagaCPUBackend b=(SagaCPUBackend)bad;
  assert(!saga_decode_with_backend(d,s,0,0,b));assert(!saga_pip_with_backend(d,p,0,0,b));assert(!saga_minterm_with_backend(out,in,in,in,16,255,b));assert(!memcmp(out,before,16));}
 assert(saga_decode(d,s,0,0));assert(saga_pip(d,p,0,0));assert(saga_minterm(out,in,in,in,16,255));
 puts("PASS: invalid/unavailable backend leaves destination untouched; legacy entry points callable");return 0;
}
