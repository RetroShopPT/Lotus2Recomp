/* Diagnostic translation unit only. Interpose in this private copy of the
 * Fusion preview. The normal preview, Hybrid and Musashi are unchanged. */
#include "m68k.h"
#include "neo68k_perf.h"
#include <inttypes.h>

static int observed_step(int budget);
#define m68k_execute observed_step
#define LOTUS_NATIVE_STATE_CHECK
#include "../preview/lotus_preview.c"
#undef m68k_execute
#define main run_reference_regression
#include "../preview/preview_audio_test.c"
#undef main

enum { WINDOW = 16 };
static NeoPerfCache steps, blocks;
static struct {
    uint64_t calls, reset, boundary, unmapped, skipped, checked, cycle_errors, state_errors;
    uint64_t windows, in_windows, window_errors, invalid;
} stats;

static Neo68kRuntime snapshot(void){
    Neo68kRuntime r = {0};
    Neo68kCpu *c = &r.cpu;
    for(unsigned i=0;i<8;i++) c->d[i]=m68k_get_reg(NULL,(m68k_register_t)(M68K_REG_D0+i));
    for(unsigned i=0;i<7;i++) c->a[i]=m68k_get_reg(NULL,(m68k_register_t)(M68K_REG_A0+i));
    c->usp=m68k_get_reg(NULL,M68K_REG_USP);
    c->ssp=m68k_get_reg(NULL,M68K_REG_ISP);
    c->sr=(uint16_t)m68k_get_reg(NULL,M68K_REG_SR);
    c->pc=m68k_get_reg(NULL,M68K_REG_PC);
    c->irq_level=(uint8_t)copper_irq(&copper);
    return r;
}
static int same_cpu(const Neo68kRuntime *a,const Neo68kRuntime *b){
    const Neo68kCpu *x=&a->cpu,*y=&b->cpu;
    return !memcmp(x->d,y->d,sizeof x->d)&&!memcmp(x->a,y->a,sizeof x->a)&&
           x->pc==y->pc&&x->sr==y->sr&&x->usp==y->usp&&x->ssp==y->ssp&&
           x->irq_level==y->irq_level&&x->nmi_pending==y->nmi_pending&&
           x->stopped==y->stopped&&x->halted==y->halted&&a->trace_due==b->trace_due;
}
/* Only direct memory in the two RAM banks already used by the Fusion
 * diagnostic. No wrapping, MMIO or calls through the device read path. */
static NeoPerfView view_for(uint32_t pc){
    if(pc<0x80000) return (NeoPerfView){mem,0,0x80000};
    if(pc>=0x200000&&pc<0x280000) return (NeoPerfView){mem+0x200000,0x200000,0x80000};
    return (NeoPerfView){0};
}

static struct {
    Neo68kRuntime start, end;
    NeoPerfView view;
    unsigned count;
    uint32_t low,high;
    uint64_t cycles;
} window;
#include "neo68k-window-bench.h"

/* Replay a contiguous series of individually checked register instructions.
 * Runs are cut before a device instruction, service, bank or IRQ change.
 * Count an unexpected replay stop or changed result as a failure. */
static void close_window(void){
    if(window.count>=2){
        Neo68kRuntime r=window.start;
        NeoPerfResult p=neo_perf_run(&blocks,&r,window.view,NEO_PERF_68000,
                                     window.count,UINT64_MAX);
        stats.windows++;
        stats.in_windows+=window.count;
        if(p.retired!=window.count||p.cycles!=window.cycles||!same_cpu(&r,&window.end))
            stats.window_errors++;
        else sample_window();
    }
    window.count=0;
}

static int observed_step(int budget){
    stats.calls++;
    if(budget!=1){stats.invalid++;return m68k_execute(budget);}
    /* First call consumes reset cycles on the pinned 68000 reference. */
    if(stats.calls==1){stats.reset++;return m68k_execute(budget);}
    Neo68kRuntime before=snapshot(), predicted=before;
    NeoPerfView view=view_for(before.cpu.pc);
    if(window.count&&(window.view.bytes!=view.bytes||!same_cpu(&before,&window.end)))
        close_window();
    if(!view.bytes||(before.cpu.pc&1)){
        close_window();stats.unmapped++;return m68k_execute(budget);
    }
    if((before.cpu.sr&NEO68K_SR_T)||neo68k_pending_irq(&before.cpu)){
        close_window();stats.boundary++;return m68k_execute(budget);
    }
    NeoPerfResult p=neo_perf_run(&steps,&predicted,view,NEO_PERF_68000,1,UINT64_MAX);
    if(p.retired!=1){
        if(p.retired||p.cycles||p.stop==NEO_PERF_INVALID||!same_cpu(&predicted,&before))
            stats.invalid++;
        close_window();stats.skipped++;return m68k_execute(budget);
    }
    int clocks=m68k_execute(budget);
    Neo68kRuntime after=snapshot();
    stats.checked++;
    if(clocks<=0||p.cycles!=(uint64_t)clocks) stats.cycle_errors++;
    if(!same_cpu(&predicted,&after)) stats.state_errors++;
    if(!window.count){
        window.start=before;window.view=view;window.cycles=0;
        window.low=window.high=before.cpu.pc;
    }
    if(after.cpu.pc<window.low) window.low=after.cpu.pc;
    if(after.cpu.pc>window.high) window.high=after.cpu.pc;
    window.end=after;
    window.cycles+=(unsigned)clocks;
    if(++window.count==WINDOW) close_window();
    return clocks;
}

static int report(void){
    close_window();
    fprintf(stderr,"NEO68K calls=%"PRIu64" reset=%"PRIu64" boundary=%"PRIu64
            " unmapped=%"PRIu64" skipped=%"PRIu64" checked=%"PRIu64
            " state_errors=%"PRIu64" cycle_errors=%"PRIu64" invalid=%"PRIu64"\n",
            stats.calls,stats.reset,stats.boundary,stats.unmapped,stats.skipped,
            stats.checked,stats.state_errors,stats.cycle_errors,stats.invalid);
    fprintf(stderr,"NEO68K windows=%"PRIu64" in_windows=%"PRIu64
            " window_errors=%"PRIu64" step_hits=%"PRIu64" block_hits=%"PRIu64"\n",
            stats.windows,stats.in_windows,stats.window_errors,steps.hits,blocks.hits);
    return stats.calls!=stats.reset+stats.boundary+stats.unmapped+stats.skipped+stats.checked||
           stats.reset!=1||!stats.checked||!stats.windows||stats.in_windows>stats.checked||
           stats.state_errors||stats.cycle_errors||stats.window_errors||stats.invalid;
}
static int self_test(void){
    const uint8_t loop[]={0x4e,0x71,0x52,0x80,0x60,0xfa}; /* NOP, ADDQ.L, BRA.S */
    memcpy(mem+0x1000,loop,sizeof loop);
    m68k_init();m68k_set_cpu_type(M68K_CPU_TYPE_68000);m68k_pulse_reset();
    m68k_set_reg(M68K_REG_SR,0x2700);m68k_set_reg(M68K_REG_PC,0x1000);
    m68k_set_reg(M68K_REG_D0,0);
    for(unsigned i=0;i<1+WINDOW;i++) observed_step(1);
    if(report()||stats.checked!=WINDOW||stats.in_windows!=WINDOW||stats.windows!=1||
       m68k_get_reg(NULL,M68K_REG_PC)!=0x1002||m68k_get_reg(NULL,M68K_REG_D0)!=5||
       view_for(0x80000).bytes||view_for(0x280000).bytes||view_for(0xdff000).bytes)
        return 1;
    if(eligible!=1||!run_samples(0,1)||!run_samples(1,1))return 1;
    samples[0].end.cpu.d[0]^=1;
    if(run_samples(0,1)||run_samples(1,1))return 1;
    puts("PASS Fusion CPU observer, including 16-instruction block and RAM guards");
    return 0;
}
int main(int argc,char **argv){
    if(argc==2&&!strcmp(argv[1],"--self-test")) return self_test();
    int rc=run_reference_regression(argc,argv);
    if(rc) return rc;
    lotus_native_state_report();
    return report()||benchmark_windows();
}
