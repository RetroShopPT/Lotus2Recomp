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
uint64_t lotus_native_executions(void);
uint64_t lotus_native_direct_steps(void);
int lotus_dispatch_report(void);
void lotus_native_set_enabled(int enabled);
int main(void){
 m68k_init();m68k_set_cpu_type(M68K_CPU_TYPE_68000);
 m68k_write_memory_32(0,0x8000);m68k_write_memory_32(4,0x1000);
 m68k_pulse_reset();m68k_set_irq(0);m68k_execute(1); /* Consume reset cycles. */
 unsigned checked=0;
 uint64_t native_start=lotus_native_executions();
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
 assert(lotus_native_executions()-native_start==checked);
 assert(lotus_native_direct_steps()>0);
 printf("PASS: %llu direct single-step executions in differential suite\n",(unsigned long long)lotus_native_direct_steps());
 /* A known PC with a changed opcode must fall back. */
 uint32_t pc=fixtures[0].pc;
 m68k_write_memory_16(pc,0x7001);
 m68k_set_reg(M68K_REG_PC,pc);
 uint64_t before=lotus_native_executions();
 assert(m68k_execute(1)==4&&m68k_get_reg(NULL,M68K_REG_PC)==pc+2);
 assert(m68k_get_reg(NULL,M68K_REG_D0)==1);
 assert(lotus_native_executions()==before);
 /* Changed DBRA extension, same PC/opcode, must fall back. */
 for(unsigned i=0;i<sizeof fixtures/sizeof fixtures[0];i++){
  if((fixtures[i].op&0xfff8)!=0x51c8)continue;
  pc=fixtures[i].pc;m68k_write_memory_16(pc,fixtures[i].op);m68k_write_memory_16(pc+2,6);
  m68k_set_reg((m68k_register_t)(M68K_REG_D0+(fixtures[i].op&7)),2);
  m68k_set_reg(M68K_REG_PC,pc);
  assert(m68k_execute(1)==10&&m68k_get_reg(NULL,M68K_REG_PC)==pc+8);
  assert(lotus_native_executions()==before);break;
 }
 /* A staged RMW whose address is odd or outside the plain RAM windows
    must use the pinned interpreter exactly once, including postincrement.
    Address-error emulation is disabled in this pinned configuration. */
 unsigned rmw_guard_cases=0;
 for(unsigned i=0;i<sizeof fixtures/sizeof fixtures[0];i++){
  if(fixtures[i].op!=0xb158)continue; /* EOR.W D0,(A0)+ */
  pc=fixtures[i].pc;m68k_write_memory_16(pc,fixtures[i].op);
  static const uint32_t rejected[]={0x90000,0x40001};
  for(unsigned k=0;k<2;k++){
   uint32_t addr=rejected[k];
   m68k_write_memory_16(addr,0xa5a5);
   m68k_set_reg(M68K_REG_D0,0x5a5a);
   m68k_set_reg(M68K_REG_A0,addr);
   m68k_set_reg(M68K_REG_SR,0x201f);
   m68k_set_reg(M68K_REG_PC,pc);
   assert(m68k_execute(1)==12);
   assert(m68k_get_reg(NULL,M68K_REG_PC)==pc+2);
   assert(m68k_get_reg(NULL,M68K_REG_A0)==addr+2);
   assert(m68k_get_reg(NULL,M68K_REG_SR)==0x2018);
   assert(m68k_read_memory_16(addr)==0xffff);
   assert(lotus_native_executions()==before);rmw_guard_cases++;
  }
  break;
 }
 assert(rmw_guard_cases==2);
 /* Every word of a four-extension instruction participates in the key.
    Change each in isolation and require exactly one interpreter execution. */
 unsigned long_mutation_cases=0;
 for(unsigned i=0;i<sizeof fixtures/sizeof fixtures[0];i++){
  if(fixtures[i].op!=0x23f9)continue; /* MOVE.L (xxx).L,(xxx).L */
  pc=fixtures[i].pc;uint64_t original=fixtures[i].ext;
  for(unsigned k=0;k<4;k++){
   uint64_t changed=original^(UINT64_C(2)<<(16*(3-k)));
   uint32_t src=(uint32_t)(changed>>32),dst=(uint32_t)changed;
   m68k_write_memory_16(pc,fixtures[i].op);
   for(unsigned j=0;j<4;j++)m68k_write_memory_16(pc+2+2*j,(uint16_t)(changed>>(16*(3-j))));
   m68k_write_memory_32(src,0x89abcdef);m68k_write_memory_32(dst,0);
   m68k_set_reg(M68K_REG_PC,pc);m68k_set_reg(M68K_REG_SR,0x201f);
   assert(m68k_execute(1)==36);
   assert(m68k_get_reg(NULL,M68K_REG_PC)==pc+10);
   assert(m68k_get_reg(NULL,M68K_REG_SR)==0x2018);
   assert(m68k_read_memory_32(dst)==0x89abcdef);
   assert(lotus_native_executions()==before);
   long_mutation_cases++;
  }
  break;
 }
 assert(long_mutation_cases==4);
 /* Guarded control transfers fall back without a duplicate stack mutation. */
 unsigned control_guard_cases=0;
 for(unsigned i=0;i<sizeof fixtures/sizeof fixtures[0];i++){
  if(fixtures[i].op==0x4e75){
   pc=fixtures[i].pc;m68k_write_memory_16(pc,0x4e75);
   for(unsigned k=0;k<2;k++){
    uint32_t sp=k?0x40001:0x90000;
    m68k_write_memory_32(sp,0x50000);
    m68k_set_reg(M68K_REG_SR,0x201f);m68k_set_reg(M68K_REG_SP,sp);
    m68k_set_reg(M68K_REG_PC,pc);
    assert(m68k_execute(1)==16);
    assert(m68k_get_reg(NULL,M68K_REG_PC)==0x50000);
    assert(m68k_get_reg(NULL,M68K_REG_SP)==sp+4);
    assert(m68k_get_reg(NULL,M68K_REG_SR)==0x201f);
    assert(lotus_native_executions()==before);control_guard_cases++;
   }
  }else if(fixtures[i].op==0x4e90){ /* JSR (A0), unsafe stack */
   pc=fixtures[i].pc;m68k_write_memory_16(pc,0x4e90);
   m68k_set_reg(M68K_REG_SR,0x201f);m68k_set_reg(M68K_REG_SP,0x90004);
   m68k_set_reg(M68K_REG_A0,0x50000);m68k_set_reg(M68K_REG_PC,pc);
   assert(m68k_execute(1)==16);
   assert(m68k_get_reg(NULL,M68K_REG_PC)==0x50000);
   assert(m68k_get_reg(NULL,M68K_REG_SP)==0x90000);
   assert(m68k_read_memory_32(0x90000)==pc+2);
   assert(m68k_get_reg(NULL,M68K_REG_SR)==0x201f);
   assert(lotus_native_executions()==before);control_guard_cases++;
  }else if(fixtures[i].op==0x4ed0){ /* JMP (A0), self-loop budget */
   pc=fixtures[i].pc;m68k_write_memory_16(pc,0x4ed0);
   m68k_set_reg(M68K_REG_SR,0x201f);m68k_set_reg(M68K_REG_A0,pc);
   m68k_set_reg(M68K_REG_PC,pc);
   assert(m68k_execute(1)>0);
   assert(m68k_get_reg(NULL,M68K_REG_PC)==pc);
   assert(lotus_native_executions()==before);control_guard_cases++;
  }
 }
 assert(control_guard_cases==4);
 /* A stopped CPU must not dispatch the next instruction. An interrupt
    wakes it and executes its normal vector handler instead. */
 pc=fixtures[0].pc;
 m68k_write_memory_16(pc,fixtures[0].op);
 m68k_write_memory_16(pc-4,0x4e72);m68k_write_memory_16(pc-2,0x2000);
 m68k_write_memory_32((24+3)*4,0x1e000);m68k_write_memory_16(0x1e000,0x4e71);
 m68k_set_reg(M68K_REG_SR,0x2000);m68k_set_reg(M68K_REG_SP,0xe000);
 m68k_set_reg(M68K_REG_PC,pc-4);m68k_execute(1);
 assert(m68k_get_reg(NULL,M68K_REG_PC)==pc);
 m68k_execute(1);assert(m68k_get_reg(NULL,M68K_REG_PC)==pc);
 assert(lotus_native_executions()==before);
 m68k_set_irq(3);m68k_execute(1);m68k_set_irq(0);
 assert(m68k_get_reg(NULL,M68K_REG_PC)==0x1e002);
 assert(lotus_native_executions()==before);
 /* HALT is not STOP: no native instruction may run until reset. */
 m68k_set_reg(M68K_REG_PC,pc);m68k_pulse_halt();m68k_execute(1);
 assert(m68k_get_reg(NULL,M68K_REG_PC)==pc&&lotus_native_executions()==before);
 /* Reset delay must be consumed by Musashi, not by a translated handler. */
 m68k_write_memory_32(0,0xe000);m68k_write_memory_32(4,pc);
 m68k_pulse_reset();m68k_execute(1);
 assert(m68k_get_reg(NULL,M68K_REG_PC)==pc);
 assert(lotus_native_executions()==before);
 assert(m68k_execute(1)==4);
 assert(lotus_native_executions()==before+1);
 /* A known generated site executes exclusively via Musashi when disabled.
    Test toggling in the isolated harness, never in the frontend mid-game. */
 uint64_t count=lotus_native_executions();
 lotus_native_set_enabled(0);m68k_set_reg(M68K_REG_PC,pc);
 assert(m68k_execute(1)==4&&m68k_get_reg(NULL,M68K_REG_PC)==pc+2);
 assert(lotus_native_executions()==count);
 lotus_native_set_enabled(1);m68k_set_reg(M68K_REG_PC,pc);
 assert(m68k_execute(1)==4&&lotus_native_executions()==count+1);
 puts("PASS: compatibility mode bypasses generated handlers");
 /* RTE unmasking a pending IRQ must acknowledge it and push exactly the
    same frame as the original handler, with the same combined cycle cost. */
 uint32_t rte_pc=0;
 for(unsigned i=0;i<sizeof fixtures/sizeof fixtures[0];i++)if(fixtures[i].op==0x4e73){rte_pc=fixtures[i].pc;break;}
 assert(rte_pc);
 for(unsigned level=1;level<=6;level++){
  uint32_t reference[9]={0};int reference_cycles=0;
  for(unsigned enabled=0;enabled<2;enabled++){
   lotus_native_set_enabled(enabled);
   m68k_set_irq(0);m68k_set_reg(M68K_REG_SR,0x2700);
   m68k_set_reg(M68K_REG_SP,0x41000);
   m68k_write_memory_16(0x41000,0x201f);
   m68k_write_memory_32(0x41002,0x50000);
   m68k_write_memory_32((24+level)*4,0x51000);
   m68k_write_memory_16(rte_pc,0x4e73);m68k_set_reg(M68K_REG_PC,rte_pc);
   m68k_set_irq(level);
   uint64_t native_before=lotus_native_executions();
   int actual_cycles=m68k_execute(1);
   uint32_t result[]={m68k_get_reg(NULL,M68K_REG_PC),m68k_get_reg(NULL,M68K_REG_SR),
    m68k_get_reg(NULL,M68K_REG_SP),m68k_get_reg(NULL,M68K_REG_ISP),m68k_get_reg(NULL,M68K_REG_USP),
    m68k_read_memory_16(0x41000),m68k_read_memory_32(0x41002),
    m68k_get_reg(NULL,M68K_REG_PPC),m68k_get_reg(NULL,M68K_REG_IR)};
   assert(result[0]==0x51000&&result[1]==(0x201fu|(level<<8))&&result[2]==0x41000);
   assert(result[5]==0x201f&&result[6]==0x50000);
   assert(lotus_native_executions()==native_before+enabled);
   if(!enabled){memcpy(reference,result,sizeof result);reference_cycles=actual_cycles;}
   else assert(!memcmp(reference,result,sizeof result)&&actual_cycles==reference_cycles);
  }
 }
 m68k_set_irq(0);
 puts("PASS: RTE pending IRQ transitions 1-6, exception frame, CPU state and combined cycles");

 assert(lotus_dispatch_report()==0);
 printf("PASS: %u generated native instruction executions; state/cycles and opcode/extension/STOP/HALT/IRQ/reset fallback\n",checked);
}
