/* Synthetic host-calendar tests. Use only the portable hardware headers. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "copper_model.h"

#define copper_tick_mode old_tick
#include "lotus_nc13_copper.h"
#undef copper_tick_mode
#undef LOTUS_NC13_COPPER_H
#define LOTUS_NC29 1
#include "lotus_nc13_copper.h"

#define REQUIRE(x) do { if(!(x)) {fprintf(stderr,"failed at %d: %s\n",__LINE__,#x);return 1;} } while(0)
typedef struct { uint16_t a,v; unsigned reads; } Pair;
static uint16_t read_pair(void *opaque,uint32_t address) {
    Pair *p=opaque;
    p->reads++;
    return address&2 ? p->v : p->a;
}
int main(void) {
    unsigned cases=0;
    for(unsigned audio=0;audio<=1;audio++) for(unsigned t=0;t<16;t++)
    for(unsigned next=0;next<16;next++) for(unsigned now=0;now<16;now++)
    for(unsigned due=0;due<16;due++) {
        bool event=next<=t || (audio && (t<now || due<=t));
        REQUIRE(nc29_quiet_projection(t,next,audio!=0,now,due)==!event);
    }
    for(unsigned m=0;m<2;m++) {
        unsigned length=beam_frame_cycles(m);
        for(unsigned n=0;n<=length;n++) {
            BeamClock clock={n};
            CopperModel old={0},current={0};
            old.dmacon=(n%31==1)?0x200:0x280;
            old.active=(n%43)!=1;
            old.blitter_busy=(n&2)!=0;
            old.waiting=(n&4)!=0;
            old.pc=n%47==1?CHIP_RAM_LIMIT-2:0;
            if(n%7==1)clock.cpu_cycles=UINT64_MAX-n;
            memcpy(&current,&old,sizeof old);
            Pair src={(uint16_t)((n*623u)|1),(uint16_t)((n*1297u)&0xfffe),0};
            if(n%11==0)src=(Pair){0xffff,0xfffe,0};
            if(n%13==0)src=(Pair){1,0x7ffe,0};
            if(n%17==0)src=(Pair){0x180,0x05a5,0};
            if(n%19==0)src.v|=1;
            Pair dst=src;
            for(unsigned pass=0;pass<2;pass++) {
                old_tick(&old,&clock,read_pair,&src,m);
                copper_tick_mode(&current,&clock,read_pair,&dst,m);
                REQUIRE(src.reads==dst.reads);
                REQUIRE(!memcmp(&old,&current,sizeof old));
                /* Change both list words between adjacent ticks. */
                src.a=dst.a=1;src.v=dst.v=0x7ffe;
                current.blitter_busy=old.blitter_busy=false;
                clock.cpu_cycles+=COPPER_TICK_CYCLES;
                cases++;
            }
        }
    }
    for(unsigned mt=0;mt<256;mt++) for(unsigned n=0;n<256;n++) {
        uint16_t a=(uint16_t)(n*0x731),b=(uint16_t)(n*0x227+117),c=(uint16_t)(n*0x983+37);
        REQUIRE(blit_logic(mt,a,b,c)==nc29_logic(mt,a,b,c));
    }
    printf("PASS %u Copper ticks, 65536 Blitter cases, 131072 clock cases\n",cases);
    return 0;
}
