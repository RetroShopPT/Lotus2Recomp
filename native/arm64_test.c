#include "native_arm64.h"
#include <assert.h>
#include <stdio.h>
static uint32_t rng=0x9e3779b9;
static uint32_t next(void){rng^=rng<<13;rng^=rng>>17;rng^=rng<<5;return rng;}
static void check(uint32_t a,uint32_t b,unsigned sub){
 N68Arithmetic32 c=n68_arith32_c(a,b,sub),n=n68_arith32(a,b,sub);
 assert(c.value==n.value&&c.flags==n.flags);
}
int main(void){
 static const uint32_t e[]={0,1,2,0x7ffffffe,0x7fffffff,0x80000000,0x80000001,0xfffffffe,0xffffffff};
 unsigned count=0;
 for(unsigned i=0;i<sizeof e/sizeof *e;i++)
  for(unsigned j=0;j<sizeof e/sizeof *e;j++)
   for(unsigned sub=0;sub<2;sub++){check(e[i],e[j],sub);count++;}
 for(unsigned i=0;i<1000000;i++){
  uint32_t a=next(),b=next();check(a,b,0);check(a,b,1);count+=2;
 }
 printf("PASS: %u ADD/SUB 32-bit value and NZVC flag comparisons (ARM64 vs portable C)\n",count);
}
