/* NEO68K MC68000 Timing T3 and Classic RC1 profiles for the Lotus chipset. */
#include "neo68k_bus_cpu.h"
static NeoBusCpu cpu;
static NeoGuestClock clock_state;
static uint64_t retired,exceptions;
#ifdef LOTUS_C14
static unsigned projection_guard;
#endif
/* Zero leaves the compatibility CPU in control. Only the two explicit
 * 68000 profiles can be selected before the machine is opened. */
static NeoBusCpuProfile neo_profile;
#ifdef LOTUS_FAITHFUL
#include "faithful_bridge.h"
static int use_faithful;
static Neo68kRuntime *active_runtime(void){
 return use_faithful?lotus_faithful_runtime():&cpu.runtime;
}
static NeoBusCpuPhase active_phase(void){
 return use_faithful?lotus_faithful_phase():cpu.phase;
}
#else
#define active_runtime() (&cpu.runtime)
#define active_phase() (cpu.phase)
#endif
static int project_time(uint64_t tick) {
 uint64_t cycles=tick/4;
 if(cycles<beam.cpu_cycles)return 0;
 beam.cpu_cycles=cycles;advance_display();
 return !blit_failed&&!status.fault;
}
static NeoBusReply respond(void *context,const NeoBusCycle *cycle,uint64_t tick) {
 (void)context;
#ifdef LOTUS_C14
 /* Never batch across a host bus callback. */
 ++projection_guard;
#endif
 /* The T3 scheduler completes a transfer at the deadline before the
  * matching host event. Expose the correct MMIO time now, then project
  * Copper, raster and IRQ after neo_bcpu_run returns. RC1 retains its
  * previous ordering. There are no earlier unserved Copper deadlines. */
 if(neo_profile==NEO_BCPU_PROFILE_TIMING_T3 && tick==clock_state.next_event){
  if(tick/4<beam.cpu_cycles || tick!=copper.next_tick*4)
   return (NeoBusReply){NEO_REPLY_BERR,0,0};
  beam.cpu_cycles=audio_write_cycle=tick/4;
 }else if(!project_time(tick))return (NeoBusReply){NEO_REPLY_BERR,0,0};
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
 * instruction boundary. This is intentionally outside the CPU API;
 * qualification of a reusable transition remains required. */
static int service(void){
 Neo68kRuntime next=*active_runtime();
 Neo68kCpu *c=&next.cpu;
 if(next.trace_due||c->halted||c->stopped)return 0;
#ifdef LOTUS_FAITHFUL
 if(use_faithful){
  if(!lotus_faithful_service_ready())return 0;
 }else
#endif
 if(cpu.phase!=NEO_BCPU_BOUNDARY||cpu.running||cpu.ex.active||
    cpu.ex.queue.pending||cpu.ex.port.phase!=NEO_BUS_IDLE)return 0;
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
#ifdef LOTUS_FAITHFUL
 if(use_faithful){
  if(!lotus_faithful_flush(c->pc,!!(c->sr&NEO68K_SR_S)))return 0;
 }else
#endif
 if(!neo_prefetch_flush(&cpu.ex.queue,c->pc,!!(c->sr&NEO68K_SR_S)))return 0;
 if(pc==0xbb6){memcpy(mem+dest,disk+offset,length);status.disk_reads++;}
 *active_runtime()=next;
 return 1;
}
static int neo_open(void){
 Neo68kRuntime initial={0};
 initial.cpu.sr=0x2000;initial.cpu.ssp=0x40000;initial.cpu.pc=0x60008;
 clock_state=(NeoGuestClock){0,0};
 /* Neither profile may simulate TAS ownership or peripheral RESET
  * without a qualified host implementation. Missing capabilities stop. */
#ifdef LOTUS_FAITHFUL
 if(use_faithful)return lotus_faithful_init(&initial,respond);
#endif
 return neo_bcpu_init_profile(&cpu,&initial,respond,NULL,0,NULL,neo_profile)
     && cpu.strict_illegal==neo_profile;
}
static int neo_step(uint32_t p1,uint32_t p2,uint32_t frames){
 if(!project_time(clock_state.now))return fail("NEO68K chipset projection failed");
 if(clock_state.next_event<=clock_state.now)clock_state.next_event=copper.next_tick*4;
 uint64_t target=copper.frame+frames;
 const unsigned budget=2000000;
 unsigned applied=0;
 for(unsigned i=0;i<budget;i++){
  NeoBusCpuPhase phase=active_phase();
  unsigned pc=active_runtime()->cpu.pc;
  if(phase==NEO_BCPU_BOUNDARY){
   if(copper.frame>=target)return 0;
   if(!applied){
    joy_port[0]=p1&15;joy_port[1]=p2&15;
    fire_input.fire[0]=(p1&16)!=0;fire_input.fire[1]=(p2&16)!=0;applied=1;
   }
   status.pc=pc;status.steps++;
   if(!pc)return fail("NEO68K null program counter");
   if(pc==0x20df54&&status.first_prompt==UINT64_MAX)status.first_prompt=copper.frame;
   if(pc==0x20dfcc&&status.menu_prompt==UINT64_MAX)status.menu_prompt=copper.frame;
   if(pc==0x20e302&&status.game_prompt==UINT64_MAX&&m68k_read_disassembler_16(active_runtime()->cpu.a[3]+0x2daa)==7)status.game_prompt=copper.frame;
   if(pc==0xbb6||pc==0xafe||pc==0xad6||pc==0xb2e){
    if(!service())return fail("NEO68K loader service boundary rejected");
    continue;
   }
  }
  NeoBusCpuStatus s;
#ifdef LOTUS_C14
  /* The host still owns its calendar. Batch only internal progress up
   * to the next bus observation, retirement or declared deadline. */
  /* PRIME can return PROGRESS at an architectural boundary.
   * Keep both phases single-stepped so every host boundary visit,
   * input/loader hook and replay counter remains identical. */
  unsigned cap=(phase==NEO_BCPU_BOUNDARY||phase==NEO_BCPU_PRIME)?1:(budget-i<8?budget-i:8);
  NeoBusCpuBatchResult batch=
#ifdef LOTUS_FAITHFUL
      use_faithful?lotus_faithful_batch(&clock_state,cap,&projection_guard):
#endif
      neo_bcpu_run_guarded(&cpu,&clock_state,cap,&projection_guard,projection_guard);
  if(!batch.operations)return fail("NEO68K guard rejected");
  i+=batch.operations-1;
  s=batch.status;
#else
  s=neo_bcpu_run(&cpu,&clock_state);
#endif
  retired+=s==NEO_BCPU_RETIRED;exceptions+=s==NEO_BCPU_EXCEPTED;
  if(!project_time(clock_state.now))return fail("NEO68K chipset projection failed");
  /* A rejected odd access consumes no ticks. At equality the Copper
   * event is now serviced. Advance the deadline before the T3 handoff.
   * The failed phase cannot sample IRQ until the exception is active. */
  int at_event=clock_state.now==clock_state.next_event;
  if(at_event){
   clock_state.next_event=copper.next_tick*4;
   if(clock_state.next_event<=clock_state.now)return fail("NEO68K deadline failed");
  }
  if(s==NEO_BCPU_FAULT && neo_profile==NEO_BCPU_PROFILE_TIMING_T3 &&
     (
#ifdef LOTUS_FAITHFUL
      use_faithful?lotus_faithful_address_error(&clock_state):
#endif
      neo_bcpu_address_error_t3(&cpu,&clock_state))==NEO_BCPU_PROGRESS)
   s=NEO_BCPU_PROGRESS;
  if(s==NEO_BCPU_UNSUPPORTED||s==NEO_BCPU_FAULT||s==NEO_BCPU_INVALID)
   return fail("NEO68K CPU stopped. Restart with Musashi.");
  if(at_event){
   unsigned level=copper_irq(&copper);
   int accepted=
#ifdef LOTUS_FAITHFUL
       use_faithful?lotus_faithful_irq(level):
#endif
       neo_bcpu_irq(&cpu,level);
   if(!accepted)return fail("NEO68K IRQ rejected");
  }
 }
 return fail("NEO68K operation budget exceeded");
}
