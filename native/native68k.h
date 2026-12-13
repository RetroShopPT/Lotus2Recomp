#ifndef LOTUS_NATIVE68K_H
#define LOTUS_NATIVE68K_H
#include <stdint.h>
#include "native_arm64.h"
/* Pure-register 68000 semantics for a restricted AOT research backend.
 * No bus accesses, IRQs, exception entry, self-modifying-code management or
 * CPU scheduling here. Each generated site is guarded by PC and words.
 * SR bits X,N,Z,V,C = 4,3,2,1,0. All arithmetic is unsigned, width masked.
 */
typedef struct {uint32_t addr,value;unsigned size,pd;} N68Store;
typedef struct {
 uint32_t d[8],pc; uint16_t sr;
 uint32_t a[8],store_addr,store_value;
 unsigned store_size,store_pd;
 N68Store *stores; unsigned store_count,irq;
 void *ctx;
 int (*allow)(void *,uint32_t,unsigned);
 uint32_t (*read)(void *,uint32_t,unsigned);
 int (*fetch)(void *,uint32_t,unsigned);
 /* Optional host-specific permission for ordered MOVE data-bus access.
    This is not a general RAM permission or an instruction-fetch permission.
    Callback must be pure; host bus operations must not fault or modify
    CPU state. Only the transfer implementation uses this permission. */
 int (*allow_move_bus)(void *,uint32_t,unsigned,int);
 unsigned used_move_bus;
 /* BTST may perform exactly one authorized byte read, never a write.
    RTE IRQ commit is optional: the host must restore PC/SR/SP and
    invoke its existing interrupt machinery before deducting RTE cycles. */
 int (*allow_btst_bus)(void *,uint32_t);
 unsigned used_btst_bus,rte_irq_commit,rte_irq_transition;
 /* A host may authorize CLR's single write-only data-bus access.
    This never extends the general read-modify-write RAM permission. */
 int (*allow_clr_bus)(void *,uint32_t,unsigned);
 unsigned used_clr_bus;
} Native68kState;
typedef unsigned (*Native68kFn)(Native68kState *);
enum { N68_NONE,N68_MOVEQ,N68_DBRA,N68_TST,N68_QUICK,
 N68_MOVE,N68_UNARY,N68_ALU,N68_SHIFT,N68_BRANCH,N68_TRANSFER,N68_ADDRESS,N68_EA_ALU,N68_IMMEDIATE,N68_MEM_UNARY,N68_EXTEND,N68_NEGX,N68_NOP,N68_CONTROL,N68_BIT,N68_MUL,N68_MEM_SHIFT,N68_CCR,N68_MOVEM,N68_DIV,N68_EXG,N68_CMPM,N68_SCC,N68_RTE,N68_AN_ALU,N68_KIND_COUNT };
enum { N68_CLR,N68_NEG,N68_NOT,N68_SWAP,N68_EXTW,N68_EXTL };
enum { N68_OR,N68_SUB,N68_CMP,N68_AND,N68_ADD,N68_EOR };
static inline int n68_move_valid(uint16_t op);
static inline int n68_addr_valid(uint16_t op);
static inline int n68_ea_alu_valid(uint16_t op);
static inline int n68_immediate_valid(uint16_t op);
static inline int n68_mem_unary_valid(uint16_t op);
static inline int n68_negx_valid(uint16_t op);
static inline int n68_control_valid(uint16_t op);
static inline int n68_bit_valid(uint16_t op);
static inline int n68_mul_valid(uint16_t op);
static inline int n68_mem_shift_valid(uint16_t op);
static inline int n68_ccr_valid(uint16_t op);
static inline int n68_movem_valid(uint16_t op);
static inline int n68_div_valid(uint16_t op);
static inline int n68_exg_valid(uint16_t op);
static inline int n68_cmpm_valid(uint16_t op);
static inline int n68_scc_valid(uint16_t op);
static inline int n68_an_alu_valid(uint16_t op);
static inline unsigned n68_extension_count(uint16_t op,unsigned kind);
static inline unsigned n68_kind(uint16_t op) {
 if(op==0x4e71)return N68_NOP;
 if(op==0x4e73)return N68_RTE;
 if(n68_movem_valid(op))return N68_MOVEM;
 if(n68_div_valid(op))return N68_DIV;
 if(n68_exg_valid(op))return N68_EXG;
 if(n68_cmpm_valid(op))return N68_CMPM;
 if(n68_scc_valid(op))return N68_SCC;
 if(n68_an_alu_valid(op))return N68_AN_ALU;
 if(n68_control_valid(op))return N68_CONTROL;
 if(n68_bit_valid(op))return N68_BIT;
 if(n68_mul_valid(op))return N68_MUL;
 if(n68_mem_shift_valid(op))return N68_MEM_SHIFT;
 if(n68_ccr_valid(op))return N68_CCR;
 if((op&0xb130)==0x9100&&((op>>6)&3)!=3)return N68_EXTEND;
 if(n68_negx_valid(op))return N68_NEGX;
 if((op&0xf100)==0x7000)return N68_MOVEQ;
 if((op&0xfff8)==0x51c8)return N68_DBRA;
 if((op&0xff38)==0x4a00&&((op>>6)&3)!=3)return N68_TST;
 if((op&0xf038)==0x5000&&((op>>6)&3)!=3)return N68_QUICK;
 unsigned top=op>>12,mode=(op>>6)&7;
 if((op&0x01f8)==0&&top>=1&&top<=3)return N68_MOVE;
 if(((op&0xff38)==0x4200||(op&0xff38)==0x4400||(op&0xff38)==0x4600)&&((op>>6)&3)!=3)return N68_UNARY;
 if((op&0xfff8)==0x4840||(op&0xfff8)==0x4880||(op&0xfff8)==0x48c0)return N68_UNARY;
 if((op&0x38)==0&&((mode<=2&&(top==8||top==9||top==11||top==12||top==13))||(top==11&&mode>=4&&mode<=6)))return N68_ALU;
 if(top==14&&((op>>6)&3)!=3)return N68_SHIFT;
 if(top==6&&((op>>8)&15)!=1&&!(op&1)&&((op&0xffff)!=0x60fe))return N68_BRANCH;
 if(n68_move_valid(op))return N68_TRANSFER;
 if(n68_addr_valid(op))return N68_ADDRESS;
 if(n68_ea_alu_valid(op))return N68_EA_ALU;
 if(n68_immediate_valid(op))return N68_IMMEDIATE;
 if(n68_mem_unary_valid(op))return N68_MEM_UNARY;
 return N68_NONE;
}
static inline int n68_has_ext(uint16_t op,unsigned kind){return n68_extension_count(op,kind)!=0;}
static inline int n68_words_valid(uint16_t op,unsigned kind,uint64_t ext){
 unsigned words=n68_extension_count(op,kind);
 if(words>4||(words<4&&(ext>>(16*words))))return 0;
 if(kind==N68_CONTROL&&(op&0xff00)==0x6100&&words&&(ext&1))return 0;
 return (kind!=N68_DBRA&&kind!=N68_BRANCH)||!words||(!(ext&1)&&!(op==0x6000&&ext==0xfffe));
}
static inline uint32_t n68_mask(unsigned width){return width==32?UINT32_MAX:((UINT32_C(1)<<width)-1);}
static inline unsigned n68_nz(uint32_t x,unsigned width){
 return (x&(UINT32_C(1)<<(width-1))?8u:0u)|(x==0?4u:0u);
}
static inline unsigned n68_moveq(Native68kState *s,unsigned reg,unsigned imm) {
 uint32_t v=imm<128?imm:(UINT32_C(0xffffff00)|imm);
 s->d[reg]=v;s->sr=(uint16_t)((s->sr&~15u)|n68_nz(v,32));s->pc+=2;return 4;
}
static inline unsigned n68_dbra(Native68kState *s,unsigned reg,int32_t displacement){
 uint32_t low=(s->d[reg]-1u)&0xffffu;
 s->d[reg]=(s->d[reg]&0xffff0000u)|low;
 if(low==0xffff){s->pc+=4;return 14;}
 s->pc+=2u+(uint32_t)displacement;return 10;
}
static inline unsigned n68_tst(Native68kState *s,unsigned reg,unsigned width){
 uint32_t v=s->d[reg]&n68_mask(width);
 s->sr=(uint16_t)((s->sr&~15u)|n68_nz(v,width));s->pc+=2;return 4;
}
static inline unsigned n68_quick(Native68kState *s,unsigned reg,unsigned width,unsigned imm,unsigned sub){
 uint32_t mask=n68_mask(width),sign=UINT32_C(1)<<(width-1),v=s->d[reg]&mask;
 uint32_t out=(sub?v-imm:v+imm)&mask;
 unsigned carry=sub?v<imm:((uint64_t)v+imm)>mask;
 unsigned ov=sub?((v^imm)&(v^out)&sign)!=0:((~(v^imm))&(v^out)&sign)!=0;
 s->d[reg]=(s->d[reg]&~mask)|out;
 s->sr=(uint16_t)((s->sr&~31u)|n68_nz(out,width)|(ov?2u:0u)|(carry?17u:0u));
 s->pc+=2;return width==32?8:4;
}
static inline unsigned n68_move(Native68kState *s,unsigned dst,unsigned src,unsigned width){
 uint32_t mask=n68_mask(width),v=s->d[src]&mask;
 s->d[dst]=(s->d[dst]&~mask)|v;
 s->sr=(uint16_t)((s->sr&~15u)|n68_nz(v,width));s->pc+=2;return 4;
}
static inline unsigned n68_unary(Native68kState *s,unsigned reg,unsigned width,unsigned operation){
 uint32_t mask=n68_mask(width),v=s->d[reg]&mask,out=0;
 unsigned flags=0,clear=15;
 switch(operation){
 case N68_CLR:out=0;break;
 case N68_NEG:
  out=(0u-v)&mask;clear=31;
  flags=(v?17u:0u)|(v==(UINT32_C(1)<<(width-1))?2u:0u);break;
 case N68_NOT:out=(~v)&mask;break;
 case N68_SWAP:out=(v<<16)|(v>>16);break;
 case N68_EXTW:out=(v&128)?((v&255u)|0xff00u):(v&255u);break;
 case N68_EXTL:out=(v&32768)?((v&65535u)|0xffff0000u):(v&65535u);break;
 }
 s->d[reg]=(s->d[reg]&~mask)|out;
 s->sr=(uint16_t)((s->sr&~clear)|flags|n68_nz(out,width));s->pc+=2;
 return width==32&&operation<=N68_NOT?6:4;
}
static inline uint32_t n68_alu_value(Native68kState *s,uint32_t a,uint32_t b,unsigned width,unsigned operation){
 uint32_t mask=n68_mask(width),sign=UINT32_C(1)<<(width-1),out=0;
 a&=mask;b&=mask;
 unsigned flags=0,clear=15;
 if(width==32&&(operation==N68_ADD||operation==N68_SUB||operation==N68_CMP)){
  N68Arithmetic32 r=n68_arith32(a,b,operation!=N68_ADD);
  unsigned cmp=operation==N68_CMP;
  s->sr=(uint16_t)((s->sr&~(cmp?15u:31u))|r.flags|(!cmp&& (r.flags&1u)?16u:0u));
  return r.value;
 }
 switch(operation){
 case N68_OR:out=a|b;break;
 case N68_AND:out=a&b;break;
 case N68_EOR:out=a^b;break;
 case N68_SUB:case N68_CMP:
  out=(a-b)&mask;
  flags=(a<b?1u:0u)|(((a^b)&(a^out)&sign)?2u:0u);
  if(operation==N68_SUB){clear=31;if(flags&1)flags|=16;}
  break;
 case N68_ADD:
  out=(a+b)&mask;clear=31;
  flags=(((uint64_t)a+b)>mask?17u:0u)|((~(a^b)&(a^out)&sign)?2u:0u);
  break;
 }
 s->sr=(uint16_t)((s->sr&~clear)|flags|n68_nz(out,width));
 return out;
}
static inline unsigned n68_alu(Native68kState *s,unsigned dst,unsigned src,unsigned width,unsigned operation){
 uint32_t mask=n68_mask(width),out=n68_alu_value(s,s->d[dst],s->d[src],width,operation);
 if(operation!=N68_CMP)s->d[dst]=(s->d[dst]&~mask)|out;
 s->pc+=2;return width==32?(operation==N68_EOR?8:6):4;
}
/* Extended arithmetic: X is carry/borrow input; Z is cumulative across
 * multi-precision operations. Use a wide intermediate even for long operands. */
static inline uint32_t n68_extend_value(Native68kState *s,uint32_t dst,uint32_t src,unsigned w,unsigned sub){
 uint32_t mask=n68_mask(w),sign=UINT32_C(1)<<(w-1);
 dst&=mask;src&=mask;
 unsigned x=(s->sr>>4)&1u;
 uint64_t rhs=(uint64_t)src+x;
 uint64_t sum=(uint64_t)dst+rhs;
 uint32_t out=(uint32_t)(sub?(uint64_t)dst-rhs:sum)&mask;
 unsigned carry=sub?(uint64_t)dst<rhs:sum>mask;
 unsigned overflow=sub?!!((src^dst)&(out^dst)&sign):!!((src^out)&(dst^out)&sign);
 unsigned flags=(out&sign?8u:0u)|(out==0&&(s->sr&4)?4u:0u)|(overflow?2u:0u)|(carry?17u:0u);
 s->sr=(uint16_t)((s->sr&~31u)|flags);
 return out;
}
static inline unsigned n68_nop(Native68kState *s){s->pc+=2;return 4;}
/* AS/LS/ROX/RO register shifts, with no C undefined oversized shifts. */
static inline uint32_t n68_shift_value(Native68kState *s,uint32_t v,unsigned width,unsigned type,unsigned left,unsigned count){
 uint32_t mask=n68_mask(width),sign=UINT32_C(1)<<(width-1);
 v&=mask;
 unsigned x=(s->sr>>4)&1u,c=type==2?x:0,overflow=0;
 for(unsigned i=0;i<count;i++){
  uint32_t previous=v;
  if(left){
   c=!!(v&sign);
   v=(v<<1)&mask;
   if(type==2)v|=x;else if(type==3)v|=c;
   if(type==0&&((v^previous)&sign))overflow=1;
  }else{
   c=v&1u;v>>=1;
   if(type==0)v|=previous&sign;
   else if(type==2&&x)v|=sign;
   else if(type==3&&c)v|=sign;
  }
  if(type!=3)x=c;
 }
 s->sr=(uint16_t)((s->sr&~31u)|(x<<4)|n68_nz(v,width)|(overflow<<1)|c);
 return v;
}
static inline unsigned n68_shift(Native68kState *s,unsigned dst,unsigned width,unsigned type,unsigned left,unsigned reg_count,unsigned arg){
 unsigned count=reg_count?(s->d[arg]&63u):(arg?arg:8u);
 uint32_t v=n68_shift_value(s,s->d[dst],width,type,left,count);
 s->d[dst]=(s->d[dst]&~n68_mask(width))|v;
 s->pc+=2;return (width==32?8:6)+2*count;
}
static inline int n68_condition(uint16_t sr,unsigned cc){
 unsigned c=sr&1u,v=(sr>>1)&1u,z=(sr>>2)&1u,n=(sr>>3)&1u;
 switch(cc){
 case 0:return 1;case 1:return 0;case 2:return !c&&!z;case 3:return c||z;
 case 4:return !c;case 5:return c;case 6:return !z;case 7:return z;
 case 8:return !v;case 9:return v;case 10:return !n;case 11:return n;
 case 12:return n==v;case 13:return n!=v;case 14:return !z&&n==v;default:return z||n!=v;
 }
}
static inline unsigned n68_branch(Native68kState *s,unsigned cc,int32_t displacement,unsigned word){
 if(n68_condition(s->sr,cc)){s->pc+=2u+(uint32_t)displacement;return 10;}
 s->pc+=word?4:2;return word?12:8;
}
#include "native_ea.h"
#endif
