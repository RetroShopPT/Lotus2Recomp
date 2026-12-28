/* Portable, synthetic host workload. No disk, game memory, audio or GUI.
 * Exercise the same bridge under a guest field deadline and pulsed IRQ3. */
#include "faithful_bridge.h"
#include <assert.h>
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static unsigned guard,acks,writes;
static uint16_t ram[4096];
static NeoBusReply respond(void *ctx,const NeoBusCycle *cycle,uint64_t tick){
    (void)ctx;(void)tick;
    guard++;
    const NeoBusRequest *r=&cycle->request;
    if(r->kind==NEO_BUS_IACK){
        assert(r->irq_level==3);
        acks++;
        return (NeoBusReply){NEO_REPLY_AUTO,0,0};
    }
    assert(!(r->address&1)&&r->width==2&&r->address<sizeof ram);
    unsigned i=r->address/2;
    if(r->kind==NEO_BUS_WRITE){
        ram[i]=r->value;
        writes++;
        return (NeoBusReply){NEO_REPLY_ACK,0,0};
    }
    return (NeoBusReply){NEO_REPLY_ACK,ram[i],0};
}
int main(int argc,char **argv){
    if(argc!=4||(strcmp(argv[1],"pal")&&strcmp(argv[1],"ntsc")))return 2;
    unsigned cap=(unsigned)atoi(argv[2]),fields=(unsigned)atoi(argv[3]);
    if(!cap||cap>256||!fields||fields>10000)return 2;
    const unsigned period=4u*(!strcmp(argv[1],"pal")?141648:119210);
    Neo68kRuntime r={0};
    r.cpu.pc=0x200;r.cpu.ssp=0x1800;r.cpu.sr=0x2000;
    ram[0x100]=0x5280;ram[0x101]=0x60fc; /* ADDQ.L #1,D0 / BRA.S */
    ram[27*2+1]=0x400;ram[0x200]=0x4e73;
    assert(lotus_faithful_init(&r,respond)&&lotus_faithful_ready());
    NeoGuestClock g={0,period};
    unsigned exceptions=0;
    uint64_t retired=0;
    for(unsigned field=1;field<=fields;field++){
        for(;;){
            NeoBusCpuBatchResult b=lotus_faithful_batch(&g,cap,&guard);
            assert(b.operations&&b.operations<=cap);
            if(b.status==NEO_BCPU_RETIRED)retired++;
            else if(b.status==NEO_BCPU_EXCEPTED){exceptions++;assert(lotus_faithful_irq(0));}
            else assert(b.status==NEO_BCPU_PROGRESS||b.status==NEO_BCPU_EVENT);
            if(g.now==g.next_event)break;
            assert(g.now<g.next_event&&b.status!=NEO_BCPU_EVENT);
        }
        assert(lotus_faithful_irq(field&1?3:0));
        g.next_event+=period;
    }
    const Neo68kCpu *c=&lotus_faithful_runtime()->cpu;
    assert(fields%2==0&&acks==fields/2&&exceptions==fields&&writes==3*acks);
    assert(c->ssp==r.cpu.ssp&&c->sr==0x2000&&!c->halted&&retired>0);
    assert(c->d[0]==(retired+1)/2);
    printf("%s %u ticks=%"PRIu64" retired=%"PRIu64" irq=%u writes=%u d0=%u pc=%x\n",
           argv[1],fields,g.now,retired,acks,writes,c->d[0],c->pc);
}
