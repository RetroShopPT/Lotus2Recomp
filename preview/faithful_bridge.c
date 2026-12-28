#include "faithful_bridge.h"
static NeoBusCpu core;
int lotus_faithful_ready(void){
    return core.identity==&core && core.strict_illegal==NEO_BCPU_PROFILE_TIMING_T3;
}
int lotus_faithful_init(const Neo68kRuntime *initial,NeoBusResponder fn){
    return neo_bcpu_init_profile(&core,initial,fn,NULL,0,NULL,NEO_BCPU_PROFILE_TIMING_T3)
        && lotus_faithful_ready();
}
Neo68kRuntime *lotus_faithful_runtime(void){return &core.runtime;}
NeoBusCpuPhase lotus_faithful_phase(void){return core.phase;}
int lotus_faithful_service_ready(void){
    return core.phase==NEO_BCPU_BOUNDARY && !core.running && !core.ex.active &&
           !core.ex.queue.pending && core.ex.port.phase==NEO_BUS_IDLE;
}
int lotus_faithful_flush(uint32_t pc,unsigned supervisor){
    return neo_prefetch_flush(&core.ex.queue,pc,supervisor);
}
NeoBusCpuBatchResult lotus_faithful_batch(NeoGuestClock *clock,unsigned cap,unsigned *guard){
    return neo_bcpu_run_guarded(&core,clock,cap,guard,*guard);
}
NeoBusCpuStatus lotus_faithful_address_error(NeoGuestClock *clock){
    return neo_bcpu_address_error_t3(&core,clock);
}
int lotus_faithful_irq(unsigned level){return neo_bcpu_irq(&core,level);}
