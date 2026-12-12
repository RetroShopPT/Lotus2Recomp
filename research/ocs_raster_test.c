#include "ocs_raster.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
int main(void){
 static uint8_t ram[0x80000],image[RASTER_BYTES],old[RASTER_BYTES];
 uint16_t regs[256]={0};OcsRaster raster={0};
 regs[0x100/2]=0x1200;regs[0x8e/2]=0x2c81;regs[0x90/2]=0xf4c1;
 regs[0x92/2]=0x38;regs[0x94/2]=0xd0;
 regs[0x108/2]=2;regs[0x182/2]=0xf00;
 raster_register_write(&raster,0xe0,1);raster_register_write(&raster,0xe2,0);
 regs[0xe0/2]=1;
 for(unsigned y=0;y<200;y++)memset(ram+0x10000+y*42,0xff,40);
 for(unsigned y=0;y<200;y++){
  if(y==100)regs[0x182/2]=0x00f;
  assert(raster_fetch_line(&raster,regs,0x300,ram,sizeof ram,y+44,image+y*960,960)==RASTER_RENDERED);
 }
 assert(raster.ptr[0]==0x10000+200*42);
 assert(raster.lines_rendered==200);
 for(unsigned y=0;y<200;y++)for(unsigned x=0;x<320;x++){
  const uint8_t *p=image+(y*320+x)*3;
  assert(p[0]==(y<100?255:0)&&p[1]==0&&p[2]==(y<100?0:255));
 }
 OcsSnapshot snap;assert(ocs_config(regs,&snap));
 assert(ocs_render(&snap,ram,sizeof ram,old,sizeof old,false));
 assert(memcmp(image,old,sizeof old)!=0);
 /* A pointer write during display takes effect for subsequent lines. */
 raster_register_write(&raster,0xe0,2);raster_register_write(&raster,0xe2,0x10);
 memset(ram+0x20010,0x80,40);
 assert(raster_fetch_line(&raster,regs,0x300,ram,sizeof ram,144,image,960)==RASTER_RENDERED);
 assert(image[2]==255&&image[5]==0&&raster.ptr[0]==0x20010+42);
 uint32_t before=raster.ptr[0];
 assert(raster_fetch_line(&raster,regs,0x200,ram,sizeof ram,145,image,960)==RASTER_OUTSIDE);
 assert(raster.ptr[0]==before);
 assert(raster_fetch_line(&raster,regs,0x300,ram,sizeof ram,244,image,960)==RASTER_OUTSIDE);
 puts("PASS: dynamic per-line palette, bitplane DMA progression, modulo, pointer rewrite, DMA gating and vertical window");
}
