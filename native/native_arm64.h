#ifndef AMIGA_NATIVE_ARM64_H
#define AMIGA_NATIVE_ARM64_H
#include <stdint.h>
/* Native 32-bit ADD/SUB flags. ARM subtraction carry means no borrow;
 * 68000 carry means borrow. X is committed by the instruction adapter.
 * Portable C reference remains usable on non-AArch64 hosts. */
typedef struct {uint32_t value;unsigned flags;} N68Arithmetic32;
static inline N68Arithmetic32 n68_arith32_c(uint32_t a,uint32_t b,unsigned sub){
 uint32_t v=sub?a-b:a+b;
 unsigned c=sub?a<b:v<a;
 unsigned ov=sub?((a^b)&(a^v))>>31:((~(a^b))&(a^v))>>31;
 return (N68Arithmetic32){v,(v>>31)*8u|(!v)*4u|ov*2u|c};
}
static inline N68Arithmetic32 n68_arith32(uint32_t a,uint32_t b,unsigned sub){
#if defined(__aarch64__) && !defined(N68_PORTABLE_ARITH)
 uint32_t value,carry,overflow;
 if(sub){
  __asm__ volatile("subs %w0, %w3, %w4\n\tcset %w1, cc\n\tcset %w2, vs"
   : "=&r"(value),"=r"(carry),"=r"(overflow) : "r"(a),"r"(b) : "cc");
 }else{
  __asm__ volatile("adds %w0, %w3, %w4\n\tcset %w1, cs\n\tcset %w2, vs"
   : "=&r"(value),"=r"(carry),"=r"(overflow) : "r"(a),"r"(b) : "cc");
 }
 return (N68Arithmetic32){value,(value>>31)*8u|(!value)*4u|overflow*2u|carry};
#else
 return n68_arith32_c(a,b,sub);
#endif
}
#endif
