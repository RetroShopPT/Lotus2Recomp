#define LOTUS_OCS_BACKGROUND 1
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
 /* The Copper can disable the bitplanes mid-field. Adjacent backdrop
    lines sample independent COLOR00 values and must leave DMA intact. */
 const uint64_t advanced=raster.lines_advanced, rendered=raster.lines_rendered;
 uint8_t bounded[962];
 memset(bounded,0x55,sizeof bounded);
 regs[0x100/2]=0x0200;
 for(unsigned y=0;y<2;y++){
  regs[0x180/2]=y?0x0f30:0x01ae;
  assert(raster_fetch_line(&raster,regs,0x300,NULL,0,145+y,bounded+1,960)==RASTER_RENDERED);
  assert(bounded[0]==0x55 && bounded[961]==0x55);
  for(unsigned x=0;x<320;x++){
   const uint8_t *p=bounded+1+3*x;
   assert(p[0]==(y?255:17) && p[1]==(y?51:170) && p[2]==(y?0:238));
  }
 }
 assert(raster.lines_rendered==rendered+2 && raster.lines_advanced==advanced && raster.ptr[0]==before);
 assert(raster_fetch_line(&raster,regs,0x300,NULL,0,147,bounded+1,959)==RASTER_INVALID);
 assert(raster_fetch_line(&raster,regs,0x300,NULL,0,147,NULL,0)==RASTER_INVALID);
 assert(raster_fetch_line(&raster,regs,0x200,NULL,0,147,bounded+1,960)==RASTER_OUTSIDE);
 assert(raster_fetch_line(&raster,regs,0x300,NULL,0,244,bounded+1,960)==RASTER_OUTSIDE);
 regs[0x92/2]=0x40;
 assert(raster_fetch_line(&raster,regs,0x300,NULL,0,147,bounded+1,960)==RASTER_INVALID);
 regs[0x92/2]=0x38;
 regs[0x100/2]=0x8200;
 assert(raster_fetch_line(&raster,regs,0x300,NULL,0,147,bounded+1,960)==RASTER_INVALID);
 regs[0x100/2]=0x1200;
 assert(raster_fetch_line(&raster,regs,0x300,ram,sizeof ram,147,image,960)==RASTER_RENDERED);
 assert(raster.ptr[0]==before+42 && raster.lines_advanced==advanced+1);
 puts("PASS COLOR00 rows, palette changes, guard bytes, pointer continuity and unsupported modes");
 puts("PASS: dynamic per-line palette, bitplane DMA progression, modulo, pointer rewrite, DMA gating and vertical window");
}
