/* Differential testing: generated ARM64 code versus Musashi, synthetic opcodes. */
#include "native68k.h"
#include "m68k.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static uint8_t ram[1<<20];
unsigned m68k_read_memory_8(unsigned a){return ram[a&((1<<20)-1)];}
unsigned m68k_read_memory_16(unsigned a){return m68k_read_memory_8(a)*256u+m68k_read_memory_8(a+1);}
unsigned m68k_read_memory_32(unsigned a){return m68k_read_memory_16(a)*65536u+m68k_read_memory_16(a+2);}
void m68k_write_memory_8(unsigned a,unsigned v){ram[a&((1<<20)-1)]=(uint8_t)v;}
void m68k_write_memory_16(unsigned a,unsigned v){m68k_write_memory_8(a,v>>8);m68k_write_memory_8(a+1,v);}
void m68k_write_memory_32(unsigned a,unsigned v){m68k_write_memory_16(a,v>>16);m68k_write_memory_16(a+2,v);}
unsigned m68k_read_disassembler_8(unsigned a){return m68k_read_memory_8(a);}
unsigned m68k_read_disassembler_16(unsigned a){return m68k_read_memory_16(a);}
unsigned m68k_read_disassembler_32(unsigned a){return m68k_read_memory_32(a);}
#include "native_test_generated.h"
#include "ea_fixture.h"
static uint32_t rng=0x5d739a51;
static uint32_t next(void){rng^=rng<<13;rng^=rng>>17;rng^=rng<<5;return rng;}
int main(void){
 m68k_init();m68k_set_cpu_type(M68K_CPU_TYPE_68000);
 m68k_write_memory_32(0,0x8000);m68k_write_memory_32(4,0x1000);
 m68k_pulse_reset();m68k_set_irq(0);m68k_execute(1); /* Consume reset cycles. */
 unsigned checked=0;
 static const uint32_t edge[]={0,1,7,8,15,16,31,32,63,64,0x7f,0x80,0xff,0x7fff,0x8000,0xffff,0x7fffffff,0x80000000,0xffffffff};
 for(unsigned i=0;i<sizeof fixtures/sizeof fixtures[0];i++){
  uint32_t pc=fixtures[i].pc;uint16_t op=fixtures[i].op;uint64_t ext=fixtures[i].ext;
  unsigned words=n68_extension_count(op,n68_kind(op));
  Native68kFn fn=n68_lookup(pc,op,ext);
  assert(fn&&!n68_lookup(pc,op^0x8000,ext));
  m68k_write_memory_16(pc,op);
  for(unsigned k=0;k<words;k++)m68k_write_memory_16(pc+2+2*k,(uint16_t)(ext>>(16*(words-1-k))));
  for(unsigned j=0;j<300;j++){
   N68Store stores[16];Native68kState s={0};s.stores=stores;
   s.pc=pc;s.sr=(uint16_t)(0x2000|(j&31));
   for(unsigned k=0;k<8;k++){s.d[k]=j<2*(sizeof edge/sizeof edge[0])?edge[(j+k*(j/19))%19]:next();m68k_set_reg((m68k_register_t)(M68K_REG_D0+k),s.d[k]);}
   for(unsigned k=0;k<8;k++)s.a[k]=j<38?edge[(j+k*(j/19))%19]:next();
   fixture_init(&s,op,j);
   /* Write code after fixture initialization, then set the exact CPU state. */
   m68k_write_memory_16(pc,op);
  for(unsigned k=0;k<words;k++)m68k_write_memory_16(pc+2+2*k,(uint16_t)(ext>>(16*(words-1-k))));
   for(unsigned k=0;k<8;k++){
    m68k_set_reg((m68k_register_t)(M68K_REG_D0+k),s.d[k]);
    m68k_set_reg((m68k_register_t)(M68K_REG_A0+k),s.a[k]);
   }
   m68k_set_reg(M68K_REG_SR,s.sr);m68k_set_reg(M68K_REG_PC,pc);
   unsigned expected=fn(&s);if(!expected&&n68_kind(op)==N68_DIV)continue;assert(expected);int actual=m68k_execute(1);
   if(actual!=(int)expected||m68k_get_reg(NULL,M68K_REG_PC)!=s.pc||m68k_get_reg(NULL,M68K_REG_SR)!=s.sr){
    fprintf(stderr,"mismatch op=%04x pc=%08x/%08x sr=%04x/%04x cycles=%d/%u\n",op,m68k_get_reg(NULL,M68K_REG_PC),s.pc,m68k_get_reg(NULL,M68K_REG_SR),s.sr,actual,expected);return 1;
   }
   for(unsigned k=0;k<8;k++)assert(m68k_get_reg(NULL,(m68k_register_t)(M68K_REG_D0+k))==s.d[k]);
   for(unsigned k=0;k<8;k++)assert(m68k_get_reg(NULL,(m68k_register_t)(M68K_REG_A0+k))==s.a[k]);
   for(unsigned k=0;k<s.store_count;k++){N68Store v=s.stores[k];assert(fixture_read(NULL,v.addr,v.size)==v.value);}
   if(s.store_size)assert(fixture_read(NULL,s.store_addr,s.store_size)==s.store_value);
   checked++;
  }
 }
 assert(!n68_lookup(0,0x7000,0));
 printf("PASS: %u generated instruction executions against Musashi, D0-D7/SR/PC/cycles\n",checked);
}
