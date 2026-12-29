#define _POSIX_C_SOURCE 200809L
#include "lotus_as04_raster.h"
#include <assert.h>
#include <stdio.h>
#include <time.h>
static uint8_t ram[0x80000],out[960],ref[960];
static volatile unsigned sink;
static double now(void){struct timespec t;assert(clock_gettime(CLOCK_MONOTONIC,&t)==0);return t.tv_sec+t.tv_nsec/1e9;}
static double measure(OcsSnapshot s,bool candidate,unsigned n){
    double t=now();
    for(unsigned i=0;i<n;i++){
        /* Palette and addresses vary between lines. */
        s.palette[i&31]=(uint16_t)(i&0xfff);
        s.ptr[0]=0x10000+(i&127)*40;
        bool ok=candidate?lotus_as04_palette_render(&s,ram,sizeof ram,out,sizeof out,lotus_as04_neon):
                          ocs_render(&s,ram,sizeof ram,out,sizeof out,lotus_as04_neon);
        assert(ok);sink+=out[i%sizeof out];
    }
    return now()-t;
}
int main(void){
    lotus_as04_host_configure();
    for(size_t i=0;i<sizeof ram;i++)ram[i]=(uint8_t)((i*37u)^(i>>3));
    OcsSnapshot s={.width=320,.height=1,.bytes_per_row=40};
    for(unsigned p=0;p<5;p++){s.ptr[p]=0x10000+p*0x8000;s.stride[p]=40;}
    for(unsigned i=0;i<32;i++)s.palette[i]=(uint16_t)(i*127);
    for(unsigned p=1;p<=5;p++){
        s.planes=p;
        assert(ocs_render(&s,ram,sizeof ram,ref,sizeof ref,lotus_as04_neon));
        assert(lotus_as04_palette_render(&s,ram,sizeof ram,out,sizeof out,lotus_as04_neon));
        assert(!memcmp(ref,out,sizeof ref));
        (void)measure(s,false,1000);(void)measure(s,true,1000);
        for(unsigned trial=0;trial<5;trial++){
            double a,b;
            if(trial&1){b=measure(s,true,20000);a=measure(s,false,20000);}
            else{a=measure(s,false,20000);b=measure(s,true,20000);}
            printf("planes=%u trial=%u neon=%u old=%.6f palette=%.6f ratio=%.3f\n",p,trial,lotus_as04_neon,a,b,a/b);
        }
    }
    return 0;
}
