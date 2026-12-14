/* Dedicated, non-shipping Classic RC1 host-adapter feasibility probe.
 * Uses the existing restricted Lotus memory/OCS/CIA model. No claim of
 * physical chipset arbitration, no fabricated RESET/TAS, no live handoff.
 * Stop before a game-specific host trap; the RC has no qualified trap API.
 * Run with a private local ADF; never publish game data or dumps. */
#include "../../preview/lotus_preview.c"
#include "neo68k_bus_cpu.h"
static NeoBusCpu cpu;
static NeoGuestClock clock_state;
static uint64_t retired,exceptions;
static int project_time(uint64_t tick) {
 uint64_t cycles=tick/4;
 if(cycles<beam.cpu_cycles)return 0;
 beam.cpu_cycles=cycles;advance_display();
 return !blit_failed&&!status.fault;
}
static NeoBusReply respond(void *context,const NeoBusCycle *cycle,uint64_t tick) {
 (void)context;
 if(!project_time(tick))return (NeoBusReply){NEO_REPLY_BERR,0,0};
 const NeoBusRequest *q=&cycle->request;
 unsigned a=cycle->physical;
 if(q->kind==NEO_BUS_IACK)return (NeoBusReply){NEO_REPLY_AUTO,0,0};
 if(q->width!=1&&q->width!=2)return (NeoBusReply){NEO_REPLY_BERR,0,0};
 /* This reproduces the existing flat reference memory mapping, with its
  * explicit MMIO callbacks. It is not a general Amiga board decoder. */
 if(q->kind==NEO_BUS_WRITE){
  if(q->width==1)m68k_write_memory_8(a,q->value);
  else m68k_write_memory_16(a,q->value);
  return (NeoBusReply){NEO_REPLY_ACK,0,0};
 }
 if(q->kind==NEO_BUS_FETCH||q->kind==NEO_BUS_READ||q->kind==NEO_BUS_PROGRAM_READ)
  return (NeoBusReply){NEO_REPLY_ACK,(uint16_t)(q->width==1?m68k_read_memory_8(a):m68k_read_memory_16(a)),0};
 return (NeoBusReply){NEO_REPLY_BERR,0,0};
}
/* The prototype can only emulate the existing host service at an idle
 * instruction boundary. This is intentionally outside the RC1 API;
 * qualification of a reusable transition remains required. */
#ifdef LOTUS_RC1_SERVICE_EXPERIMENT
static int service(void){
 Neo68kRuntime next=cpu.runtime;
 Neo68kCpu *c=&next.cpu;
 if(cpu.phase!=NEO_BCPU_BOUNDARY||cpu.running||cpu.ex.active||
    cpu.ex.queue.pending||cpu.ex.port.phase!=NEO_BUS_IDLE||
    next.trace_due||c->halted||c->stopped)return 0;
 uint32_t *sp=(c->sr&NEO68K_SR_S)?&c->ssp:&c->usp;
 if((*sp&1)||*sp>sizeof mem-4)return 0;
 uint32_t ret=m68k_read_disassembler_32(*sp);
 if(!ret||(ret&1)||ret>sizeof mem-2)return 0;
 unsigned pc=c->pc,offset=0,length=0,dest=0;
 if(pc==0xbb6){
  unsigned logical=c->d[0],base=m68k_read_disassembler_32(0x100);
  length=c->d[1];dest=c->a[0];offset=logical-base;
  if(logical<base||length>sizeof disk||offset>sizeof disk-length||dest>sizeof mem-length)return 0;
  c->a[0]=dest+length;c->d[7]=length;c->d[0]=0;
 }else if(pc!=0xafe&&pc!=0xad6&&pc!=0xb2e)return 0;
 c->pc=ret;*sp+=4;
 if(!neo_prefetch_flush(&cpu.ex.queue,c->pc,!!(c->sr&NEO68K_SR_S)))return 0;
 if(pc==0xbb6){memcpy(mem+dest,disk+offset,length);status.disk_reads++;}
 cpu.runtime=next;
 return 1;
}
#endif
int main(int argc,char **argv){
 if(argc!=2||lotus_preview_open(argv[1])!=0||!lotus_preview_audio_enable())return 2;
 Neo68kRuntime initial={0};initial.cpu.sr=0x2000;initial.cpu.ssp=0x40000;initial.cpu.pc=0x60008;
 clock_state=(NeoGuestClock){0,4u*COPPER_TICK_CYCLES};
 if(!neo_bcpu_init_profile(&cpu,&initial,respond,NULL,0,NULL,NEO_BCPU_PROFILE_CLASSIC_RC))return 2;
 /* Deadline at the model's next copper tick. Projection preserves the
  * reference device calendar; it does not emulate exact hardware slots. */
 clock_state.next_event=copper.next_tick*4;
 if(clock_state.next_event==0){if(!project_time(0))return 2;clock_state.next_event=copper.next_tick*4;}
 const uint64_t max_operations=480000000;
 uint64_t input_field=UINT64_MAX;unsigned inputs=0;
 uint64_t pcm_hash=UINT64_C(1469598103934665603),pcm_frames=0;
 int16_t pcm[8192];
 for(uint64_t n=0;n<max_operations;n++){
  unsigned pc=cpu.runtime.cpu.pc;
  if(cpu.phase==NEO_BCPU_BOUNDARY){
#ifdef LOTUS_RC1_SERVICE_EXPERIMENT
   if(pc==0x20df54&&status.first_prompt==UINT64_MAX)status.first_prompt=copper.frame;
   if(pc==0x20dfcc&&status.menu_prompt==UINT64_MAX)status.menu_prompt=copper.frame;
   if(pc==0x20e302&&status.game_prompt==UINT64_MAX&&m68k_read_disassembler_16(cpu.runtime.cpu.a[3]+0x2daa)==7)status.game_prompt=copper.frame;
   if(input_field!=copper.frame){
    uint64_t f=copper.frame;unsigned in=0;
    input_field=f;
    if(status.first_prompt!=UINT64_MAX&&f>=status.first_prompt+2&&f<status.first_prompt+5)in|=16;
    if(status.menu_prompt!=UINT64_MAX&&f>=status.menu_prompt+2&&f<status.menu_prompt+5)in|=16;
    if(status.game_prompt!=UINT64_MAX&&f>=status.game_prompt+150&&f<status.game_prompt+153)in|=16;
    if(f>=2260&&f<2720)in|=16;
    if(f>=2370&&f<2400)in|=1;
    if(f>=2490&&f<2520)in|=2;
    if(f>=2720&&f<2820)in|=8;
    if(f>=2920&&f<3020)in|=4;
    joy_port[1]=in&15;fire_input.fire[1]=(in&16)!=0;inputs|=in;
   }
#endif
   if(pc==0xbb6||pc==0xafe||pc==0xad6||pc==0xb2e){
#ifdef LOTUS_RC1_SERVICE_EXPERIMENT
    if(!service()){puts("RC1_HOST_SERVICE_REJECTED");return 3;}
    continue;
#else
    printf("RC1_HOST_SERVICE_GATE retired=%llu exceptions=%llu fields=%llu operations=%llu\n",(unsigned long long)retired,(unsigned long long)exceptions,(unsigned long long)copper.frame,(unsigned long long)n);
    return 3;
#endif
   }
   if(!pc){puts("RC1_NULL_PC");return 4;}
  }
  NeoBusCpuStatus s=neo_bcpu_run(&cpu,&clock_state);
  retired+=s==NEO_BCPU_RETIRED;exceptions+=s==NEO_BCPU_EXCEPTED;
  if(!project_time(clock_state.now)){puts("RC1_MODEL_STOP");return 4;}
  if(s==NEO_BCPU_UNSUPPORTED||s==NEO_BCPU_FAULT||s==NEO_BCPU_INVALID){
   printf("RC1_TERMINAL status=%d retired=%llu exceptions=%llu fields=%llu operations=%llu\n",(int)s,(unsigned long long)retired,(unsigned long long)exceptions,(unsigned long long)copper.frame,(unsigned long long)(n+1));
   return 4;
  }
  if(clock_state.now==clock_state.next_event){
   if(!neo_bcpu_irq(&cpu,copper_irq(&copper)))return 4;
   clock_state.next_event=copper.next_tick*4;
   if(clock_state.next_event<=clock_state.now)return 4;
  }
  if(audio_count>=4096){
   size_t count;
   while((count=lotus_preview_audio_drain(pcm,4096))>0){
    pcm_frames+=count;
    for(size_t i=0;i<count*2;i++)pcm_hash=(pcm_hash^(uint16_t)pcm[i])*UINT64_C(1099511628211);
   }
  }
  if(copper.frame>=3128){
   size_t count;while((count=lotus_preview_audio_drain(pcm,4096))>0){
    pcm_frames+=count;for(size_t i=0;i<count*2;i++)pcm_hash=(pcm_hash^(uint16_t)pcm[i])*UINT64_C(1099511628211);
   }
   printf("RC1_SCRIPT fields=%llu retired=%llu exceptions=%llu valid=%llu changed=%llu first=%llu menu=%llu game=%llu inputs=%u disks=%u pcm=%llu hash=%016llx drops=%llu\n",
     (unsigned long long)copper.frame,(unsigned long long)retired,(unsigned long long)exceptions,(unsigned long long)status.valid_frames,(unsigned long long)status.changed_rasters,(unsigned long long)status.first_prompt,(unsigned long long)status.menu_prompt,(unsigned long long)status.game_prompt,inputs,status.disk_reads,(unsigned long long)pcm_frames,(unsigned long long)pcm_hash,(unsigned long long)audio_dropped);
   return 5; /* Diagnostic only; no equivalence claim. */
  }
 }
 puts("RC1_BUDGET_LIMIT");return 5;
}
