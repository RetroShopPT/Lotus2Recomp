#ifndef LOTUS_NATIVE_DISPATCH_H
#define LOTUS_NATIVE_DISPATCH_H
/* Included ONLY inside the pinned, locally generated Musashi CPU file.
 * Normal m68k_execute still consumes reset cycles, handles STOP/HALT,
 * IRQs, exception setup, opcode fetch, saved registers and cycle budget.
 * The native hook replaces one known pure-register opcode handler.
 */
#include "native68k.h"
#include <inttypes.h>
#include <stdio.h>
#ifdef LOTUS_NATIVE_SYNTHETIC
#include "native_test_generated.h"
#else
#include "native_generated.h"
#endif
#if M68K_EMULATE_PREFETCH || M68K_SEPARATE_READS || M68K_EMULATE_FC || M68K_EMULATE_TRACE || M68K_EMULATE_ADDRESS_ERROR || M68K_MONITOR_PC || M68K_INSTRUCTION_HOOK
#error "Unsupported Musashi execution configuration for native dispatch"
#endif
static uint64_t n68d_seen,n68d_native,n68d_guard,n68d_miss,n68d_kinds[5];
static inline int n68d_plain_ram(uint32_t pc){
 /* Baseline machine: 512 KiB chip RAM and the observed expansion RAM window.
  * Leave four bytes in the region for a possible extension word. */
 return !(pc&1)&&((pc<=0x7fffc)||(pc>=0x200000&&pc<=0x27fffc));
}
static int n68_dispatch_after_fetch(void){
 n68d_seen++;
 uint32_t pc=REG_PPC;
 uint16_t op=(uint16_t)REG_IR;
 unsigned kind=n68_kind(op);
 if(!kind)return 0;
 if(CPU_TYPE!=CPU_TYPE_000||CPU_STOPPED||RESET_CYCLES||FLAG_T1||FLAG_T0||
    m68ki_cpu.nmi_pending||CPU_INT_LEVEL>FLAG_INT_MASK||
    !n68d_plain_ram(pc)||REG_PC!=pc+2){
  n68d_guard++;return 0;
 }
 /* The peek is permitted only in plain RAM, on the serialized CPU worker.
  * The real opcode has already been fetched by Musashi. */
 uint16_t ext=kind==N68_DBRA?(uint16_t)m68k_read_disassembler_16(pc+2):0;
 Native68kFn fn=n68_lookup(pc,op,ext);
 if(!fn){n68d_miss++;return 0;}
 Native68kState s={0};
 s.pc=pc;s.sr=(uint16_t)m68ki_get_sr();
 for(unsigned i=0;i<8;i++)s.d[i]=REG_D[i];
 unsigned cycles=fn(&s);
 if(kind==N68_DBRA&&cycles==10){
  /* Preserve the real extension-word fetch on the taken path. The
   * non-taken DBRA path skips it, exactly as the pinned interpreter. */
  uint16_t actual=(uint16_t)m68ki_read_imm_16();
  REG_PC-=2;
  if(actual!=ext){n68d_guard++;return 0;}
 }
 for(unsigned i=0;i<8;i++)REG_D[i]=s.d[i];
 REG_PC=s.pc;
 /* DBRA does not affect CCR. Other supported instructions do. */
 if(kind!=N68_DBRA)m68ki_set_ccr(s.sr);
 USE_CYCLES(cycles);
 n68d_native++;n68d_kinds[kind]++;
 return 1;
}
uint64_t lotus_native_executions(void){return n68d_native;}
int lotus_dispatch_report(void){
 printf("dispatch seen=%" PRIu64 " native=%" PRIu64 " interpreted=%" PRIu64 " guard=%" PRIu64 " misses=%" PRIu64 "\n",n68d_seen,n68d_native,n68d_seen-n68d_native,n68d_guard,n68d_miss);
 for(unsigned i=1;i<=4;i++)printf("dispatch_kind %u native=%" PRIu64 "\n",i,n68d_kinds[i]);
 return n68d_native?0:1;
}
#endif
