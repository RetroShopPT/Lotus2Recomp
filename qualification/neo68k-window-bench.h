/* Included only in the private Fusion shadow diagnostic. Never serialize
 * these samples. Benchmark detached CPU work after playback has ended. */
#include "neo68k_bus_cpu.h"
#include <time.h>

enum { CAPACITY=1024, SPAN=512, PASSES=128, TRIALS=7 };
typedef struct {
    Neo68kRuntime start,end;
    unsigned count;
    uint64_t cycles;
    uint32_t base;
    uint8_t bytes[SPAN];
} WindowSample;
static WindowSample samples[CAPACITY];
static unsigned eligible;
static uint64_t seed=UINT64_C(0xe7037ed1a0b428db);
static void sample_window(void){
    if(window.high-window.low>SPAN-16||window.low-window.view.base>window.view.size-SPAN)
        return;
    /* Deterministic reservoir over dynamic windows, including repeats. */
    seed^=seed>>12;seed^=seed<<25;seed^=seed>>27;
    uint32_t random=(uint32_t)((seed*UINT64_C(2685821657736338717))>>32);
    ++eligible;
    unsigned slot=eligible<=CAPACITY?eligible-1:(unsigned)(((uint64_t)random*eligible)>>32);
    if(slot>=CAPACITY)return;
    WindowSample *s=&samples[slot];
    s->start=window.start;s->end=window.end;s->count=window.count;
    s->cycles=window.cycles;s->base=window.low;
    memcpy(s->bytes,window.view.bytes+(window.low-window.view.base),SPAN);
}
static NeoBusReply fetch_sample(void *context,const NeoBusCycle *cycle,uint64_t tick){
    const WindowSample *s=context;
    uint32_t i=cycle->physical-s->base;
    (void)tick;
    if(cycle->request.kind!=NEO_BUS_FETCH||cycle->request.width!=2||(i&1)||i>SPAN-2)
        return (NeoBusReply){NEO_REPLY_BERR,0,0};
    return (NeoBusReply){NEO_REPLY_ACK,(uint16_t)(s->bytes[i]*256u+s->bytes[i+1]),0};
}
static uint64_t nanoseconds(void){
    struct timespec t;
    if(clock_gettime(CLOCK_MONOTONIC,&t))exit(1);
    return (uint64_t)t.tv_sec*UINT64_C(1000000000)+(uint64_t)t.tv_nsec;
}
static struct {
    NeoBusCpu ref;
    NeoGuestClock clock;
} classic[CAPACITY];
static Neo68kRuntime candidate[CAPACITY];
static NeoPerfCache warm;
static uint64_t run_samples(int fast,unsigned n){
    /* Both engines start at instruction boundaries. Leave the two
     * unrelated cold RC1 fetches and all state setup outside the timer. */
    for(unsigned i=0;i<n;i++){
        WindowSample *s=&samples[i];
        if(fast){candidate[i]=s->start;continue;}
        NeoBusCpu *r=&classic[i].ref;
        NeoGuestClock *g=&classic[i].clock;
        *g=(NeoGuestClock){0,UINT64_MAX};
        if(!neo_bcpu_init_profile(r,&s->start,fetch_sample,s,0,NULL,NEO_BCPU_PROFILE_CLASSIC_RC))
            return 0;
        for(unsigned j=0;r->phase!=NEO_BCPU_BOUNDARY||r->ex.queue.count<2;j++)
            if(j>=16||neo_bcpu_run(r,g)!=NEO_BCPU_PROGRESS)return 0;
        if(g->now!=2*NEO_BUS_BASE_TICKS)return 0;
    }
    uint64_t start=nanoseconds();
    for(unsigned i=0;i<n;i++){
        const WindowSample *s=&samples[i];
        if(fast){
            NeoPerfView view={s->bytes,s->base,SPAN};
            NeoPerfResult p=neo_perf_run(&warm,&candidate[i],view,NEO_PERF_68000,s->count,UINT64_MAX);
            if(p.retired!=s->count||p.cycles!=s->cycles)return 0;
        }else{
            for(unsigned j=0,done=0;done<s->count;j++){
                if(j>=128*s->count)return 0;
                NeoBusCpuStatus st=neo_bcpu_run(&classic[i].ref,&classic[i].clock);
                if(st==NEO_BCPU_RETIRED)done++;
                else if(st!=NEO_BCPU_PROGRESS)return 0;
            }
            if(classic[i].clock.now!=2*NEO_BUS_BASE_TICKS+4*s->cycles)return 0;
        }
    }
    uint64_t duration=nanoseconds()-start;
    for(unsigned i=0;i<n;i++){
        const Neo68kRuntime *r=fast?&candidate[i]:&classic[i].ref.runtime;
        if(!same_cpu(r,&samples[i].end))return 0;
    }
    return duration;
}
static int benchmark_windows(void){
    unsigned n=eligible<CAPACITY?eligible:CAPACITY,retired=0;
    if(!n||!run_samples(0,n)||!run_samples(1,n))return 1;
    for(unsigned i=0;i<n;i++)retired+=samples[i].count;
    fprintf(stderr,"NEO68K eligible_windows=%u sampled=%u instructions=%u passes=%u trials=%u\n",
            eligible,n,retired,PASSES,TRIALS);
    double rates[2][TRIALS];
    for(unsigned t=0;t<TRIALS;t++)for(unsigned j=0;j<2;j++){
        unsigned fast=(t+j)%2;
        uint64_t ns=0;
        for(unsigned k=0;k<PASSES;k++){
            uint64_t elapsed=run_samples(fast,n);
            if(!elapsed)return 1;
            ns+=elapsed;
        }
        double rate=(double)retired*PASSES*1000.0/ns;
        unsigned p=t;
        while(p&&rates[fast][p-1]>rate){rates[fast][p]=rates[fast][p-1];p--;}
        rates[fast][p]=rate;
    }
    for(unsigned i=0;i<2;i++)
        fprintf(stderr,"NEO68K replay %s median=%.3f MIPS range=[%.3f,%.3f]\n",
                i?"1.0-performance":"1.0-RC1",rates[i][TRIALS/2],rates[i][0],rates[i][TRIALS-1]);
    return 0;
}
