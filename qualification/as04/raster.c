/* Synthetic differential test; does not load a disk or any game data. */
#include "lotus_as04_raster.h"
#include <assert.h>
#include <stdio.h>
#include <time.h>
RasterResult as04_reference_line(OcsRaster *,const uint16_t[256],uint16_t,
    const uint8_t *,size_t,unsigned,uint8_t *,size_t);
static uint32_t rng=0x9ca56721;
static uint32_t next(void){rng^=rng<<13;rng^=rng>>17;rng^=rng<<5;return rng;}
static uint8_t ram[0x80000];
int main(void){
    for(size_t i=0;i<sizeof ram;i++)ram[i]=(uint8_t)next();
    const ARKCapabilities caps={ARK_CAP_ABI,sizeof caps,ARK_CAP_ARM64|ARK_CAP_NEON,0,0};
    const uint32_t bit=ARK_BACKEND_BIT(ARK_NEON);
    unsigned long rows=0,rendered=0;
    for(unsigned policy=0;policy<4;policy++){
        lotus_as04_configure(policy==3?NULL:&caps,policy==1?0:bit,policy==2?0:bit);
#if defined(__aarch64__)
        assert(lotus_as04_neon==(policy==0));
#else
        assert(!lotus_as04_neon);
#endif
        for(unsigned trial=0;trial<256;trial++){
            OcsRaster a={0},b={0};uint16_t regs[256]={0};
            unsigned planes=1+next()%5;
            regs[0x100/2]=(uint16_t)(planes<<12);
            regs[0x8e/2]=0x2c81;regs[0x90/2]=0xf4c1;
            regs[0x92/2]=0x38;regs[0x94/2]=0xd0;
            regs[0x108/2]=(uint16_t)((next()%9)*2-8);
            regs[0x10a/2]=(uint16_t)((next()%9)*2-8);
            for(unsigned p=0;p<planes;p++){
                a.ptr[p]=b.ptr[p]=0x10000+p*0x8000;
            }
            for(unsigned y=0;y<240;y++){
                for(unsigned p=0;p<32;p++)regs[0x180/2+p]=next()&0xfff;
                if(y==100)a.ptr[0]=b.ptr[0]=0x7fff0;
                if(y==110)a.ptr[0]=b.ptr[0]=0x10000;
                uint16_t dma=y%11?0x300:0x200;
                uint8_t x[960],z[960];memset(x,0xa5,sizeof x);memset(z,0xa5,sizeof z);
                size_t len=y%17?sizeof x:sizeof x-1;
                uint8_t *xp=y%13?x:NULL,*zp=y%13?z:NULL;
                RasterResult ra=as04_reference_line(&a,regs,dma,ram,sizeof ram,y+30,xp,len);
                RasterResult rb=raster_fetch_line(&b,regs,dma,ram,sizeof ram,y+30,zp,len);
                assert(ra==rb && !memcmp(x,z,sizeof x));
                assert(!memcmp(a.ptr,b.ptr,sizeof a.ptr));
                assert(a.pointer_writes==b.pointer_writes&&a.lines_advanced==b.lines_advanced&&
                    a.lines_rendered==b.lines_rendered&&a.invalid_lines==b.invalid_lines);
                rows++;rendered+=(ra==RASTER_RENDERED);
            }
        }
    }
    printf("PASS AS04 live raster: %lu observations, %lu rendered, four policies, exact pixels/state\n",rows,rendered);
    return 0;
}
