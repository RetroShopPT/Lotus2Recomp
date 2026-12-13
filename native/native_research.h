#ifndef LOTUS_NATIVE_RESEARCH_H
#define LOTUS_NATIVE_RESEARCH_H
#include "native68k.h"
#include "m68k.h"
#include <stdio.h>
#include <inttypes.h>
#include <string.h>
/* Shadow only. Never changes the Musashi state or game memory. */
static uint64_t n68_seen,n68_eligible,n68_checked,n68_mismatch,n68_irq_skip,n68_table_full,n68_reset_skip;
static int n68_reset_pending;
/* With the pinned 68000 and m68k_execute(1), the first call after
 * reset consumes reset cycles and does not fetch an opcode. */
static void n68_note_reset(void){n68_reset_pending=1;}
static uint64_t n68_counts[N68_KIND_COUNT],n68_checked_kind[N68_KIND_COUNT];
#ifndef LOTUS_NATIVE_SHADOW
typedef struct { uint32_t pc;uint16_t op;uint64_t ext,count; } NativeSite;
enum { N68_TABLE_SIZE=32768 };
static NativeSite n68_sites[N68_TABLE_SIZE];
static uint64_t n68_unsupported[65536];
static void n68_record(uint32_t pc,uint16_t op,uint64_t ext){
 unsigned k=((pc*2654435761u)^(op*40503u)^(uint32_t)ext^(uint32_t)(ext>>32))&(N68_TABLE_SIZE-1);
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
static N68Store n68_expected_stores[16];
static const uint8_t *n68_mem;
static uint64_t n68_ram_skip;
static int n68s_allow(void *ctx,uint32_t a,unsigned n){
 (void)ctx;return n&&n<=4&&(a<=0x80000u-n||(a>=0x200000u&&a<=0x280000u-n));
}
static uint32_t n68s_read(void *ctx,uint32_t a,unsigned n){
 const uint8_t *p=ctx;uint32_t v=0;
 for(unsigned i=0;i<n;i++)v=(v<<8)|p[a+i];
 return v;
}
static unsigned n68_expected_cycles,n68_current_kind;
static uint32_t n68_current_pc;
#endif
static void n68_before(const uint8_t *mem,uint32_t pc,unsigned irq){
 n68_seen++;
#ifdef LOTUS_NATIVE_SHADOW
 n68_expected_cycles=0;
#endif
 if(n68_reset_pending){n68_reset_pending=0;n68_reset_skip++;return;}
 if(pc>=0xfffffc||(pc&1))return;
 uint16_t op=n68_word(mem,pc);unsigned kind=n68_kind(op);
 if(!kind){
#ifndef LOTUS_NATIVE_SHADOW
  n68_unsupported[op]++;
#endif
  return;
 }
 unsigned words=n68_extension_count(op,kind);
 if(words>4||pc>0x1000000u-2u-2u*words)return;
 uint64_t ext=0;
 for(unsigned i=0;i<words;i++)ext=(ext<<16)|n68_word(mem,pc+2+2*i);
 if(!n68_words_valid(op,kind,ext))return;
 uint16_t sr=(uint16_t)m68k_get_reg(NULL,M68K_REG_SR);
 if((sr&0xc000)||irq>((sr>>8)&7)){n68_irq_skip++;return;}
 n68_eligible++;n68_counts[kind]++;
#ifdef LOTUS_NATIVE_SHADOW
 Native68kFn fn=n68_lookup(pc,op,ext);
 if(!fn)return;
 memset(&n68_expected,0,sizeof n68_expected);
 n68_expected.pc=pc;n68_expected.sr=sr;n68_expected.irq=irq;n68_expected.stores=n68_expected_stores;
 n68_mem=mem;n68_expected.ctx=(void*)mem;n68_expected.allow=n68s_allow;n68_expected.read=n68s_read;
 for(unsigned i=0;i<8;i++)n68_expected.a[i]=m68k_get_reg(NULL,(m68k_register_t)(M68K_REG_A0+i));
 for(unsigned i=0;i<8;i++)n68_expected.d[i]=m68k_get_reg(NULL,(m68k_register_t)(M68K_REG_D0+i));
 n68_current_kind=kind;n68_current_pc=pc;
 n68_expected_cycles=fn(&n68_expected);
 if(!n68_expected_cycles)n68_ram_skip++;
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
 for(unsigned i=0;i<8;i++)bad|=m68k_get_reg(NULL,(m68k_register_t)(M68K_REG_A0+i))!=n68_expected.a[i];
 for(unsigned i=0;i<n68_expected.store_count;i++){N68Store v=n68_expected.stores[i];bad|=n68s_read((void*)n68_mem,v.addr,v.size)!=v.value;}
 if(n68_expected.store_size)bad|=n68s_read((void*)n68_mem,n68_expected.store_addr,n68_expected.store_size)!=n68_expected.store_value;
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
#ifdef LOTUS_NATIVE_SHADOW
 printf("native_ram_guard_skips=%" PRIu64 "\n",n68_ram_skip);
#endif
 printf("native_reset_skips=%" PRIu64 "\n",n68_reset_skip);
 for(unsigned k=1;k<N68_KIND_COUNT;k++)printf("native_kind %u eligible=%" PRIu64 " checked=%" PRIu64 "\n",k,n68_counts[k],n68_checked_kind[k]);
#ifndef LOTUS_NATIVE_SHADOW
 for(unsigned i=0;i<65536;i++)if(n68_unsupported[i])printf("native_unsupported %04x %" PRIu64 "\n",i,n68_unsupported[i]);
 for(unsigned i=0;i<N68_TABLE_SIZE;i++){const NativeSite *s=&n68_sites[i];if(s->count)printf("native_site %06x %04x %016" PRIx64 " %" PRIu64 "\n",s->pc,s->op,s->ext,s->count);}
#endif
 return n68_mismatch||n68_table_full?1:0;
}
#endif
