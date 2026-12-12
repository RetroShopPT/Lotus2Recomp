#include "ocs_snapshot.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
static uint32_t rng=0x13572468;
static uint32_t rnd(void){rng^=rng<<13;rng^=rng>>17;rng^=rng<<5;return rng;}
int main(void){
 assert(ocs_rgb12(0xf81)==0xffff8811u);
 assert(ocs_rgb12(0x000)==0xff000000u);
 assert(ocs_rgb12(0xfff)==0xffffffffu);
 uint16_t regs[256]={0};
 regs[0x100/2]=0x5200;regs[0x08e/2]=0x2c81;regs[0x090/2]=0xf4c1;
 regs[0x092/2]=0x38;regs[0x094/2]=0xd0;
 for(unsigned p=0;p<5;p++)regs[(0xe2+4*p)/2]=(uint16_t)(p*8000);
 OcsSnapshot s;
 assert(ocs_config(regs,&s)&&s.width==320&&s.height==200&&s.planes==5);
 regs[0x102/2]=1;assert(!ocs_config(regs,&s));regs[0x102/2]=0;
 regs[0x100/2]=0x5a00;assert(!ocs_config(regs,&s));regs[0x100/2]=0x5200;
 assert(ocs_config(regs,&s));
 uint8_t b[5]={0x80,0x40,0x20,0x10,0x08},idx[8];
 ocs_byte_scalar(b,5,idx);
 uint8_t expect[8]={1,2,4,8,16,0,0,0};assert(!memcmp(idx,expect,8));
#if defined(__aarch64__)
 for(unsigned p=1;p<=5;p++)for(unsigned n=0;n<100000;n++){
  for(unsigned k=0;k<5;k++)b[k]=(uint8_t)rnd();
  uint8_t a[8],v[8];ocs_byte_scalar(b,p,a);ocs_byte_neon(b,p,v);assert(!memcmp(a,v,8));
 }
#endif
 uint8_t *ram=malloc(40000),*a=malloc(320*200*3),*v=malloc(320*200*3);
 assert(ram&&a&&v);
 for(unsigned i=0;i<40000;i++)ram[i]=(uint8_t)rnd();
 for(unsigned i=0;i<32;i++)s.palette[i]=(uint16_t)(rnd()&4095);
 assert(ocs_render(&s,ram,40000,a,320*200*3,false));
 assert(ocs_render(&s,ram,40000,v,320*200*3,true));
 assert(!memcmp(a,v,320*200*3));
 assert(!ocs_render(&s,ram,39999,a,320*200*3,false));
 s.ptr[0]=1;s.stride[0]=-40;assert(!ocs_bounds(&s,40000));
 free(ram);free(a);free(v);
#if defined(__aarch64__)
 puts("PASS: OCS palette, geometry, plane order, mode rejection, bounds and scalar/NEON parity (500000 groups, 64000-pixel frame)");
#else
 puts("PASS: OCS palette, geometry, plane order, mode rejection, bounds and 64000-pixel scalar frame (NEON not tested on this host)");
#endif
}
