#ifndef LOTUS_NATIVE_DISPATCH_H
#define LOTUS_NATIVE_DISPATCH_H
/* Included ONLY inside the pinned, locally generated Musashi CPU file.
 * Normal m68k_execute still consumes reset cycles, handles STOP/HALT,
 * IRQs, exception setup, opcode fetch, saved registers and cycle budget.
 * The native hook replaces one guarded register or plain-RAM opcode handler.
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
static int n68d_enabled=1,n68d_direct_step_enabled=1;
void lotus_native_set_direct_step(int enabled){n68d_direct_step_enabled=!!enabled;}
/* Configure on the CPU worker before boot; no live frontend mode switch. */
void lotus_native_set_enabled(int enabled){n68d_enabled=!!enabled;}
static uint64_t n68d_guard_op[65536],n68d_unsupported_op[65536];
static uint64_t n68d_seen,n68d_native,n68d_guard,n68d_miss,n68d_bus,n68d_btst_bus,n68d_rte_irq,n68d_clr_bus,n68d_fast,n68d_direct_steps,n68d_kinds[N68_KIND_COUNT];
static inline int n68d_plain_ram(uint32_t pc,unsigned words){
 /* Entire opcode and its extensions must remain in one plain-RAM window. */
 unsigned n=2+2*words;
 return words<=4&&!(pc&1)&&(pc<=0x80000u-n||(pc>=0x200000u&&pc<=0x280000u-n));
}
static int n68d_data_allow(void *ctx,uint32_t a,unsigned n){
 (void)ctx;
 return n&&n<=4&&((a<=0x80000u-n)||(a>=0x200000u&&a<=0x280000u-n));
}
/* This adapter models custom registers via the existing memory callbacks.
 * No general expansion of plain RAM; no CIA, instruction, stack or RMW MMIO.
 * The pinned configuration disables bus/address exceptions and FC callbacks.
 * The Lotus callbacks do not inspect or mutate CPU registers. */
static int n68d_move_bus_allow(void *ctx,uint32_t a,unsigned n,int write){
 (void)ctx;(void)write;
#ifndef LOTUS_NATIVE_SYNTHETIC
 if(n==1)return (a>=0xdff000u&&a<0xdff200u)||
                      (write?a==0xbfe201u:a==0xbfe001u);
 return (n==2||n==4)&&!(a&1)&&a>=0xdff000u&&a<=0xdff200u-n;
#else
 /* Synthetic dispatch tests continue using plain-RAM policy. */
 (void)a;(void)n;return 0;
#endif
}
/* Single byte BTST is read-only. Only the modeled custom-register
 * window and CIA-A port A (fire input) are explicitly authorized. */
static int n68d_btst_bus_allow(void *ctx,uint32_t a){
 (void)ctx;
#ifndef LOTUS_NATIVE_SYNTHETIC
 return (a>=0xdff000u&&a<0xdff200u)||a==0xbfe001u;
#else
 (void)a;return 0;
#endif
}
static int n68d_clr_bus_allow(void *ctx,uint32_t a,unsigned n){
 (void)ctx;
#ifndef LOTUS_NATIVE_SYNTHETIC
 return (n==1||n==2||n==4)&&(n==1||!(a&1))&&
        a>=0xdff000u&&a<=0xdff200u-n;
#else
 (void)a;(void)n;return 0;
#endif
}
/* Immutable decoder metadata; calculate once, not once per dispatch. */
_Static_assert(N68_KIND_COUNT<=32,"decode metadata kind exceeds five bits");
static uint16_t n68d_decode[65536];
static int n68d_decode_ready;
static unsigned n68d_needs_bus(unsigned kind,uint16_t op){
 return kind==N68_TRANSFER||kind==N68_ADDRESS||kind==N68_EA_ALU||
        kind==N68_IMMEDIATE||kind==N68_MEM_UNARY||kind==N68_NEGX||
        kind==N68_CONTROL||kind==N68_BIT||kind==N68_MUL||
        kind==N68_MEM_SHIFT||kind==N68_CCR||kind==N68_MOVEM||
        kind==N68_DIV||kind==N68_EXG||kind==N68_CMPM||
        kind==N68_SCC||kind==N68_RTE||kind==N68_AN_ALU||
        (kind==N68_EXTEND&&(op&8));
}
/* Only instructions with no data-bus access, no exception path, and
 * known fixed instruction boundary behavior may bypass execute(1).
 * Word branch extensions retain their real fetch on the taken path. */
static unsigned n68d_fast_eligible(unsigned k,uint16_t op){
 switch(k){
 case N68_NOP:case N68_MOVEQ:case N68_TST:case N68_MOVE:
 case N68_DBRA:case N68_BRANCH:case N68_QUICK:case N68_ALU:
 case N68_UNARY:case N68_SHIFT:return 1;
 case N68_EXTEND:return !(op&8);
 case N68_NEGX:return (op&0x38)==0;
 default:return 0;
 }
}
static void n68d_init_decode(void){
 for(unsigned op=0;op<65536;op++){
  unsigned k=n68_kind((uint16_t)op),w=k?n68_extension_count((uint16_t)op,k):0;
  n68d_decode[op]=(uint16_t)(k|(w<<5)|(n68d_needs_bus(k,(uint16_t)op)<<8)|(n68d_fast_eligible(k,(uint16_t)op)<<9));
 }
 n68d_decode_ready=1;
}
enum { N68_MISS_CAP=2048 };
typedef struct {uint32_t pc;uint16_t op;uint64_t ext,count;} N68Miss;
static N68Miss n68d_miss_sites[N68_MISS_CAP];
static uint64_t n68d_miss_overflow;
static void n68d_record_miss(uint32_t pc,uint16_t op,uint64_t ext){
 unsigned k=((pc>>1)^(unsigned)op^(uint32_t)ext^(uint32_t)(ext>>32))&(N68_MISS_CAP-1);
 for(unsigned i=0;i<N68_MISS_CAP;i++,k=(k+1)&(N68_MISS_CAP-1)){
  N68Miss *m=&n68d_miss_sites[k];
  if(!m->count){*m=(N68Miss){pc,op,ext,1};return;}
  if(m->pc==pc&&m->op==op&&m->ext==ext){m->count++;return;}
 }
 n68d_miss_overflow++;
}
static uint32_t n68d_data_read(void *ctx,uint32_t a,unsigned n){
 (void)ctx;
 return n==1?m68ki_read_8(a):n==2?m68ki_read_16(a):m68ki_read_32(a);
}
static int n68d_fetch(void *ctx,uint32_t ext,unsigned words){
 (void)ctx;return words==1?(uint16_t)m68ki_read_imm_16()==ext:words==2&&m68ki_read_imm_32()==ext;
}
/* Fast paths run only AFTER the full generated-site key is matched.
 * They avoid staging/copying the complete 68k state for operations whose
 * only effects are known register/CCR/PC updates. No device accesses. */
static inline void n68d_logic_flags(uint32_t value,unsigned w){
 FLAG_N=w==8?NFLAG_8(value):w==16?NFLAG_16(value):NFLAG_32(value);
 FLAG_Z=value;FLAG_V=VFLAG_CLEAR;FLAG_C=CFLAG_CLEAR;
}
static inline int n68d_condition(unsigned cc){
 switch(cc){
 case 0:return 1;case 1:return 0;case 2:return COND_HI();case 3:return COND_LS();
 case 4:return COND_CC();case 5:return COND_CS();case 6:return COND_NE();case 7:return COND_EQ();
 case 8:return COND_VC();case 9:return COND_VS();case 10:return COND_PL();case 11:return COND_MI();
 case 12:return COND_GE();case 13:return COND_LT();case 14:return COND_GT();default:return COND_LE();
 }
}
static inline void n68d_arith_flags(N68Arithmetic32 r,unsigned cmp){
 FLAG_N=(r.flags&8u)<<4;FLAG_Z=!(r.flags&4u);
 FLAG_V=(r.flags&2u)<<6;FLAG_C=(r.flags&1u)<<8;
 if(!cmp)FLAG_X=FLAG_C;
}
static inline N68Arithmetic32 n68d_arith(uint32_t a,uint32_t b,unsigned w,unsigned sub){
 if(w==32)return n68_arith32(a,b,sub);
 uint32_t mask=n68_mask(w),sign=1u<<(w-1),v=(sub?a-b:a+b)&mask;
 unsigned c=sub?a<b:a+b>mask;
 unsigned ov=!!((sub?(a^b)&(a^v):~(a^b)&(a^v))&sign);
 return (N68Arithmetic32){v,n68_nz(v,w)|ov*2u|c};
}
static inline void n68d_write_d(unsigned r,unsigned w,uint32_t value){
 uint32_t mask=n68_mask(w);REG_D[r]=(REG_D[r]&~mask)|(value&mask);
}
static inline int n68d_fast_register(unsigned kind,uint16_t op,uint64_t ext,unsigned words){
 unsigned src=op&7,dst=(op>>9)&7,sz=(op>>6)&3;
 switch(kind){
 case N68_NOP:return 4;
 case N68_MOVEQ:{
  uint32_t v=n68_sign8(op);REG_D[dst]=v;n68d_logic_flags(v,32);return 4;
 }
 case N68_TST:{
  unsigned w=8u<<sz;uint32_t v=REG_D[src]&n68_mask(w);n68d_logic_flags(v,w);return 4;
 }
 case N68_MOVE:{
  unsigned top=op>>12,w=top==1?8:top==2?32:16;uint32_t mask=n68_mask(w),v=REG_D[src]&mask;
  REG_D[dst]=(REG_D[dst]&~mask)|v;n68d_logic_flags(v,w);return 4;
 }
 case N68_DBRA:{
  uint32_t low=(REG_D[src]-1u)&0xffffu;
  if(low!=0xffffu){
   if((uint16_t)m68ki_read_imm_16()!=(uint16_t)ext){REG_PC-=2;return -1;}
   REG_PC-=2;REG_PC+=n68_sign16((uint32_t)ext);
  }else REG_PC+=2;
  REG_D[src]=(REG_D[src]&0xffff0000u)|low;return low==0xffffu?14:10;
 }
 case N68_BRANCH:{
  if(!n68d_condition((op>>8)&15u)){REG_PC+=words?2:0;return words?12:8;}
  if(words){
   if((uint16_t)m68ki_read_imm_16()!=(uint16_t)ext){REG_PC-=2;return -1;}
   REG_PC-=2;REG_PC+=n68_sign16((uint32_t)ext);
  }else REG_PC+=n68_sign8(op);
  return 10;
 }
 case N68_QUICK:{
  unsigned w=8u<<sz;uint32_t a=REG_D[src]&n68_mask(w);
  N68Arithmetic32 r=n68d_arith(a,dst?dst:8,w,(op>>8)&1u);
  n68d_write_d(src,w,r.value);n68d_arith_flags(r,0);return w==32?8:4;
 }
 case N68_ALU:{
  unsigned top=op>>12,mode=(op>>6)&7,w=8u<<(mode&3);
  unsigned target=dst,source=src;
  if(mode>=4){target=src;source=dst;}
  uint32_t mask=n68_mask(w),a=REG_D[target]&mask,b=REG_D[source]&mask;
  if(mode>=4||top==8||top==12){
   uint32_t v=mode>=4?a^b:top==8?a|b:a&b;
   n68d_write_d(target,w,v);n68d_logic_flags(v,w);
   return w==32?(mode>=4?8:6):4;
  }
  unsigned cmp=top==11;N68Arithmetic32 r=n68d_arith(a,b,w,top!=13);
  if(!cmp)n68d_write_d(target,w,r.value);
  n68d_arith_flags(r,cmp);return w==32?6:4;
 }
 case N68_UNARY:{
  unsigned w=8u<<sz,base=op&0xff00u;uint32_t v;
  if((op&0xfff8)==0x4840){w=32;v=REG_D[src];v=(v<<16)|(v>>16);}
  else if((op&0xfff8)==0x4880){w=16;v=n68_sign8(REG_D[src])&0xffffu;}
  else if((op&0xfff8)==0x48c0){w=32;v=n68_sign16(REG_D[src]);}
  else{
   uint32_t a=REG_D[src]&n68_mask(w);
   if(base==0x4400){N68Arithmetic32 r=n68d_arith(0,a,w,1);n68d_write_d(src,w,r.value);n68d_arith_flags(r,0);return w==32?6:4;}
   v=base==0x4200?0:(~a)&n68_mask(w);
  }
  n68d_write_d(src,w,v);n68d_logic_flags(v,w);
  return w==32&&(base==0x4200||base==0x4600)?6:4;
 }
 case N68_EXTEND:case N68_NEGX:{
  if(kind==N68_EXTEND&&(op&8))return 0;
  if(kind==N68_NEGX&&(op&0x38))return 0;
  unsigned w=8u<<sz,target=kind==N68_NEGX?src:dst;
  Native68kState local={.sr=(uint16_t)m68ki_get_sr()};
  uint32_t v=n68_extend_value(&local,kind==N68_NEGX?0:REG_D[target],REG_D[src],w,kind==N68_NEGX||(op>>12)==9);
  n68d_write_d(target,w,v);m68ki_set_ccr(local.sr);
  return w==32?(kind==N68_NEGX?6:8):4;
 }
 case N68_SHIFT:{
  unsigned w=8u<<sz,type=(op>>3)&3,left=(op>>8)&1;
  unsigned count=(op&0x20)?REG_D[dst]&63u:dst?dst:8;
  Native68kState local={.sr=(uint16_t)m68ki_get_sr()};
  uint32_t v=n68_shift_value(&local,REG_D[src],w,type,left,count);
  n68d_write_d(src,w,v);m68ki_set_ccr(local.sr);
  return (w==32?8:6)+2*count;
 }
 default:return 0;
 }
}
/* Pure single-step fast path, called before the pinned execute loop.
 * Never skips an emulated instruction boundary: the caller still advances
 * Copper/Paula/beam by the returned cycles and re-samples IRQ. No setjmp
 * is needed here because the only bus operations are verified RAM fetches.
 * Everything else retains the original scheduler/exception behavior. */
static inline int n68d_try_direct_step(void){
 if(!n68d_enabled||!n68d_direct_step_enabled||CPU_TYPE!=CPU_TYPE_000||
    CPU_STOPPED||RESET_CYCLES||FLAG_T1||FLAG_T0||m68ki_cpu.nmi_pending||
    CPU_INT_LEVEL>FLAG_INT_MASK||CPU_RUN_MODE!=RUN_MODE_NORMAL)return 0;
 uint32_t pc=REG_PC;
 if(!n68d_plain_ram(pc,0))return 0;
 uint16_t op=(uint16_t)m68k_read_disassembler_16(pc);
 if(!n68d_decode_ready)n68d_init_decode();
 unsigned meta=n68d_decode[op];
 if(!(meta&512u))return 0;
 unsigned kind=meta&31u,words=(meta>>5)&7u;
 if(!n68d_plain_ram(pc,words))return 0;
 uint64_t ext=0;
 for(unsigned i=0;i<words;i++)ext=(ext<<16)|(uint16_t)m68k_read_disassembler_16(pc+2+2*i);
 if(!n68_words_valid(op,kind,ext)||!n68_lookup(pc,op,ext))return 0;
 uint32_t old_ppc=REG_PPC,old_ir=REG_IR;
 REG_PPC=pc;
 for(unsigned i=0;i<16;i++)REG_DA_SAVE[i]=REG_DA[i];
 REG_IR=m68ki_read_imm_16();
 if(REG_IR!=op){REG_PC=pc;REG_PPC=old_ppc;REG_IR=old_ir;return 0;}
 int cycles=n68d_fast_register(kind,op,ext,words);
 if(cycles<=0){REG_PC=pc;REG_PPC=old_ppc;REG_IR=old_ir;return 0;}
 SET_CYCLES(1);m68ki_initial_cycles=1;USE_CYCLES(cycles);
 REG_PPC=REG_PC;
 n68d_seen++;n68d_native++;n68d_kinds[kind]++;n68d_fast++;n68d_direct_steps++;
 return cycles;
}
uint64_t lotus_native_direct_steps(void){return n68d_direct_steps;}
static int n68_dispatch_after_fetch(void){
 n68d_seen++;
 if(!n68d_enabled)return 0;
 uint32_t pc=REG_PPC;
 uint16_t op=(uint16_t)REG_IR;
 if(!n68d_decode_ready)n68d_init_decode();
 unsigned meta=n68d_decode[op],kind=meta&31u,needs_bus=meta&256u;
 if(!kind){n68d_unsupported_op[op]++;return 0;}
 unsigned words=(meta>>5)&7u;
 if(CPU_TYPE!=CPU_TYPE_000||CPU_STOPPED||RESET_CYCLES||FLAG_T1||FLAG_T0||
    m68ki_cpu.nmi_pending||CPU_INT_LEVEL>FLAG_INT_MASK||
    !n68d_plain_ram(pc,words)||REG_PC!=pc+2){
  n68d_guard++;n68d_guard_op[op]++;return 0;
 }
 /* The peek is permitted only in plain RAM, on the serialized CPU worker.
  * The real opcode has already been fetched by Musashi. */
 uint64_t ext=0;
 for(unsigned i=0;i<words;i++)ext=(ext<<16)|(uint16_t)m68k_read_disassembler_16(pc+2+2*i);
 if(!n68_words_valid(op,kind,ext)){n68d_guard++;n68d_guard_op[op]++;return 0;}
 Native68kFn fn=n68_lookup(pc,op,ext);
 if(!fn){n68d_miss++;n68d_record_miss(pc,op,ext);return 0;}
 int fast=n68d_fast_register(kind,op,ext,words);
 if(fast<0){REG_PC=pc+2;n68d_guard++;n68d_guard_op[op]++;return 0;}
 if(fast){
  USE_CYCLES(fast);n68d_native++;n68d_kinds[kind]++;n68d_fast++;return 1;
 }
 N68Store stores[16];Native68kState s={0};
 s.stores=stores;s.irq=CPU_INT_LEVEL>>8;
 s.pc=pc;s.sr=(uint16_t)m68ki_get_sr();
 for(unsigned i=0;i<8;i++)s.d[i]=REG_D[i];
 if(needs_bus){
  for(unsigned i=0;i<8;i++)s.a[i]=REG_A[i];
  s.allow=n68d_data_allow;s.read=n68d_data_read;s.fetch=n68d_fetch;
  if(kind==N68_TRANSFER)s.allow_move_bus=n68d_move_bus_allow;
  if(kind==N68_BIT)s.allow_btst_bus=n68d_btst_bus_allow;
  if(kind==N68_MEM_UNARY)s.allow_clr_bus=n68d_clr_bus_allow;
  if(kind==N68_RTE)s.rte_irq_commit=1;
 }
 unsigned cycles=fn(&s);
 if(!cycles){REG_PC=pc+2;n68d_guard++;n68d_guard_op[op]++;return 0;}
 if((kind==N68_DBRA||kind==N68_BRANCH)&&n68_has_ext(op,kind)&&cycles==10){
  /* Preserve the real extension-word fetch on the taken path. The
   * non-taken word branch/expired DBRA path skips it, exactly as the pinned interpreter. */
  uint16_t actual=(uint16_t)m68ki_read_imm_16();
  REG_PC-=2;
  if(actual!=ext){n68d_guard++;n68d_guard_op[op]++;return 0;}
 }
 for(unsigned i=0;i<8;i++)REG_D[i]=s.d[i];
 if(needs_bus){
  for(unsigned i=0;i<8;i++)REG_A[i]=s.a[i];
  for(unsigned i=0;i<s.store_count;i++){
   N68Store v=s.stores[i];
   if(v.size==2)m68ki_write_16(v.addr,v.value);
   else if(v.pd){m68ki_write_16(v.addr+2,v.value&0xffff);m68ki_write_16(v.addr,v.value>>16);}
   else m68ki_write_32(v.addr,v.value);
  }
  if(s.store_size==1)m68ki_write_8(s.store_addr,s.store_value);
  else if(s.store_size==2)m68ki_write_16(s.store_addr,s.store_value);
  else if(s.store_size==4){
   if(s.store_pd){m68ki_write_16(s.store_addr+2,s.store_value&0xffff);m68ki_write_16(s.store_addr,s.store_value>>16);}
   else m68ki_write_32(s.store_addr,s.store_value);
  }
 }
 REG_PC=s.pc;
 /* DBRA and Bcc leave CCR unchanged. */
 if(kind==N68_RTE){
  /* Match m68k_op_rte_32: the restored PC/SP precede set_sr, which
   * may acknowledge an IRQ, push an exception frame and charge cycles.
   * The original RTE cycles are deducted below, after that transition. */
  m68ki_set_sr(s.sr);CPU_INSTR_MODE=INSTRUCTION_YES;CPU_RUN_MODE=RUN_MODE_NORMAL;
 }
 else if(kind!=N68_DBRA&&kind!=N68_BRANCH&&kind!=N68_NOP&&kind!=N68_CONTROL&&kind!=N68_MOVEM&&kind!=N68_EXG&&kind!=N68_SCC)m68ki_set_ccr(s.sr);
 USE_CYCLES(cycles);
 n68d_native++;n68d_kinds[kind]++;n68d_bus+=s.used_move_bus;n68d_btst_bus+=s.used_btst_bus;n68d_rte_irq+=s.rte_irq_transition;n68d_clr_bus+=s.used_clr_bus;
 return 1;
}
uint64_t lotus_native_executions(void){return n68d_native;}
uint64_t lotus_native_fetched(void){return n68d_seen;}
int lotus_dispatch_report(void){
 printf("dispatch seen=%" PRIu64 " native=%" PRIu64 " interpreted=%" PRIu64 " guard=%" PRIu64 " misses=%" PRIu64 "\n",n68d_seen,n68d_native,n68d_seen-n68d_native,n68d_guard,n68d_miss);
 printf("dispatch_bus_moves=%" PRIu64 "\n",n68d_bus);
 printf("dispatch_bus_btst=%" PRIu64 "\n",n68d_btst_bus);
 printf("dispatch_rte_irq=%" PRIu64 "\n",n68d_rte_irq);
 printf("dispatch_clr_bus=%" PRIu64 "\n",n68d_clr_bus);
 printf("dispatch_fast_register=%" PRIu64 "\n",n68d_fast);
 printf("dispatch_direct_steps=%" PRIu64 "\n",n68d_direct_steps);
 printf("dispatch_miss_overflow=%" PRIu64 "\n",n68d_miss_overflow);
 for(unsigned i=0;i<N68_MISS_CAP;i++){
  const N68Miss *m=&n68d_miss_sites[i];
  if(m->count)printf("dispatch_miss_site %06x %04x %016" PRIx64 " %" PRIu64 "\n",m->pc,m->op,m->ext,m->count);
 }
 for(unsigned i=1;i<N68_KIND_COUNT;i++)printf("dispatch_kind %u native=%" PRIu64 "\n",i,n68d_kinds[i]);
 for(unsigned i=0;i<65536;i++){if(n68d_guard_op[i])printf("dispatch_guard_op %04x %" PRIu64 "\n",i,n68d_guard_op[i]);if(n68d_unsupported_op[i])printf("dispatch_unsupported_op %04x %" PRIu64 "\n",i,n68d_unsupported_op[i]);}
 return n68d_seen&&(n68d_enabled?n68d_native>0:n68d_native==0)?0:1;
}
#endif
