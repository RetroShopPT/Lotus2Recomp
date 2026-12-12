#ifndef LOTUS_NATIVE_RESEARCH_H
#define LOTUS_NATIVE_RESEARCH_H
#include "native68k.h"
#include "m68k.h"
#include <stdio.h>
#include <inttypes.h>
#include <string.h>
/* Shadow only. Never changes the Musashi state or game memory. */
static uint64_t n68_seen,n68_eligible,n68_checked,n68_mismatch,n68_irq_skip,n68_table_full;
static uint64_t n68_counts[N68_KIND_COUNT],n68_checked_kind[N68_KIND_COUNT];
#ifndef LOTUS_NATIVE_SHADOW
typedef struct { uint32_t pc;uint16_t op,ext;uint64_t count; } NativeSite;
enum { N68_TABLE_SIZE=32768 };
static NativeSite n68_sites[N68_TABLE_SIZE];
static void n68_record(uint32_t pc,uint16_t op,uint16_t ext){
 unsigned k=((pc*2654435761u)^(op*40503u)^ext)&(N68_TABLE_SIZE-1);
 for(unsigned n=0;n<N68_TABLE_SIZE;n++,k=(k+1)&(N68_TABLE_SIZE-1)){
  NativeSite *s=&n68_sites[k];
  if(!s->count){*s=(NativeSite){pc,op,ext,1};return;}
  if(s->pc==pc&&s->op==op&&s->ext==ext){s->count++;return;}
 }
 n68_table_full++;
}
#endif
static inline uint16_t n68_word(const uint8_t *mem,uint32_t pc){return (uint16_t)((mem[pc]<<8)|mem[pc+1]);}
#ifdef LOTUS_NATIVE_SHADOW
#include "native_generated.h"
static Native68kState n68_expected;
static unsigned n68_expected_cycles,n68_current_kind;
static uint32_t n68_current_pc;
#endif
static void n68_before(const uint8_t *mem,uint32_t pc,unsigned irq){
 n68_seen++;
#ifdef LOTUS_NATIVE_SHADOW
 n68_expected_cycles=0;
#endif
 if(pc>=0xfffffc||(pc&1))return;
 uint16_t op=n68_word(mem,pc);unsigned kind=n68_kind(op);
 if(!kind)return;
 uint16_t ext=n68_has_ext(op,kind)?n68_word(mem,pc+2):0;
 if(!n68_words_valid(op,kind,ext))return;
 uint16_t sr=(uint16_t)m68k_get_reg(NULL,M68K_REG_SR);
 if((sr&0xc000)||irq>((sr>>8)&7)){n68_irq_skip++;return;}
 n68_eligible++;n68_counts[kind]++;
#ifdef LOTUS_NATIVE_SHADOW
 Native68kFn fn=n68_lookup(pc,op,ext);
 if(!fn)return;
 n68_expected.pc=pc;n68_expected.sr=sr;
 for(unsigned i=0;i<8;i++)n68_expected.d[i]=m68k_get_reg(NULL,(m68k_register_t)(M68K_REG_D0+i));
 n68_current_kind=kind;n68_current_pc=pc;
 n68_expected_cycles=fn(&n68_expected);
#else
 n68_record(pc,op,ext);
#endif
}
static void n68_after(int cycles){
#ifdef LOTUS_NATIVE_SHADOW
 if(!n68_expected_cycles)return;
 n68_checked++;n68_checked_kind[n68_current_kind]++;
 unsigned pc=m68k_get_reg(NULL,M68K_REG_PC),sr=m68k_get_reg(NULL,M68K_REG_SR);
 int bad=pc!=n68_expected.pc||sr!=n68_expected.sr||cycles!=(int)n68_expected_cycles;
 for(unsigned i=0;i<8;i++)bad|=m68k_get_reg(NULL,(m68k_register_t)(M68K_REG_D0+i))!=n68_expected.d[i];
 if(bad){
  if(n68_mismatch<5)fprintf(stderr,"shadow mismatch site=%06x pc=%08x/%08x sr=%04x/%04x cycles=%d/%u\n",n68_current_pc,pc,n68_expected.pc,sr,n68_expected.sr,cycles,n68_expected_cycles);
  n68_mismatch++;
 }
#else
 (void)cycles;
#endif
}
int lotus_native_report(void){
 printf("native seen=%" PRIu64 " eligible=%" PRIu64 " checked=%" PRIu64 " mismatch=%" PRIu64 " irq_skip=%" PRIu64 " table_full=%" PRIu64 "\n",n68_seen,n68_eligible,n68_checked,n68_mismatch,n68_irq_skip,n68_table_full);
 for(unsigned k=1;k<N68_KIND_COUNT;k++)printf("native_kind %u eligible=%" PRIu64 " checked=%" PRIu64 "\n",k,n68_counts[k],n68_checked_kind[k]);
#ifndef LOTUS_NATIVE_SHADOW
 for(unsigned i=0;i<N68_TABLE_SIZE;i++){const NativeSite *s=&n68_sites[i];if(s->count)printf("native_site %06x %04x %04x %" PRIu64 "\n",s->pc,s->op,s->ext,s->count);}
#endif
 return n68_mismatch||n68_table_full?1:0;
}
#endif
