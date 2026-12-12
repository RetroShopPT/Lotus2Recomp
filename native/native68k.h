#ifndef LOTUS_NATIVE68K_H
#define LOTUS_NATIVE68K_H
#include <stdint.h>
/* Pure-register 68000 semantics for a restricted AOT research backend.
 * No bus accesses, IRQs, exception entry, self-modifying-code management or
 * CPU scheduling here. Each generated site is guarded by PC and words.
 * SR bits X,N,Z,V,C = 4,3,2,1,0. All arithmetic is unsigned, width masked.
 */
typedef struct { uint32_t d[8],pc; uint16_t sr; } Native68kState;
typedef unsigned (*Native68kFn)(Native68kState *);
enum { N68_NONE,N68_MOVEQ,N68_DBRA,N68_TST,N68_QUICK };
static inline unsigned n68_kind(uint16_t op) {
 if((op&0xf100)==0x7000)return N68_MOVEQ;
 if((op&0xfff8)==0x51c8)return N68_DBRA;
 if((op&0xff38)==0x4a00&&((op>>6)&3)!=3)return N68_TST;
 if((op&0xf038)==0x5000&&((op>>6)&3)!=3)return N68_QUICK;
 return N68_NONE;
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
#endif
