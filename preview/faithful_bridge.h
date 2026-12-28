#ifndef LOTUS_FAITHFUL_BRIDGE_H
#define LOTUS_FAITHFUL_BRIDGE_H
#include "neo68k_bus_cpu.h"
/* The two engines share the pinned runtime and bus protocols only.
 * Each translation unit owns its private sequencer and prefetch queue. */
int lotus_faithful_init(const Neo68kRuntime *,NeoBusResponder);
int lotus_faithful_ready(void);
Neo68kRuntime *lotus_faithful_runtime(void);
NeoBusCpuPhase lotus_faithful_phase(void);
int lotus_faithful_service_ready(void);
int lotus_faithful_flush(uint32_t,unsigned);
NeoBusCpuBatchResult lotus_faithful_batch(NeoGuestClock *,unsigned,unsigned *);
NeoBusCpuStatus lotus_faithful_address_error(NeoGuestClock *);
int lotus_faithful_irq(unsigned);
#endif
