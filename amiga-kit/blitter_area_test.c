#include "blitter_area.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
int main(void){
 /* Each of the 8 source truth-table combinations appears twice per word. */
 for(unsigned mt=0;mt<256;mt++){
  uint16_t out=blit_logic(mt,0xf0f0,0xcccc,0xaaaa);
  assert(out==(uint16_t)(mt|(mt<<8)));
 }
 uint16_t r[256]={0};uint8_t ram[128]={0};BlitArea s={0};
 r[0x40/2]=0x09fc;r[0x42/2]=0;r[0x44/2]=r[0x46/2]=0xffff;r[0x58/2]=66;
 blit_setptr(r,0x50,0);blit_setptr(r,0x54,32);
 blit_store(ram,0,0x1234);blit_store(ram,2,0xa0b0);
 blit_area_bwrite(&s,r,0,0x00ff);r[0x72/2]=0x00ff;
 assert(blit_area_execute(r,0x240,ram,sizeof ram,&s)==BLIT_OK);
 assert(blit_load(ram,32)==0x12ff&&blit_load(ram,34)==0xa0ff&&s.minterms[0xfc]==1);
 /* B shift is latched at write, not changed by a subsequent BLTCON1 write. */
 r[0x42/2]=0x4000;blit_area_bwrite(&s,r,0x1234,0xabcd);r[0x72/2]=0xabcd;
 assert(s.bhold==0x4abc);r[0x42/2]=0;
 r[0x40/2]=0x01cc;r[0x58/2]=65;blit_setptr(r,0x54,40);
 assert(blit_area_execute(r,0x240,ram,sizeof ram,&s)==BLIT_OK&&blit_load(ram,40)==0x4abc);
 /* Disabled A and C, independent masks, no pointer movement. */
 r[0x40/2]=0x01f0;r[0x74/2]=0xffff;r[0x44/2]=0xff00;r[0x46/2]=0x0fff;
 blit_setptr(r,0x54,42);
 assert(blit_area_execute(r,0x240,ram,sizeof ram,&s)==BLIT_OK&&blit_load(ram,42)==0x0f00);
 assert(blit_ptr(r,0x50)==4);
 r[0x40/2]=0x01aa;r[0x70/2]=0xa55a;blit_setptr(r,0x54,44);
 assert(blit_area_execute(r,0x240,ram,sizeof ram,&s)==BLIT_OK&&blit_load(ram,44)==0xa55a);
 /* D-disabled logic still updates the zero flag without a memory write. */
 r[0x40/2]=0x00ff;uint8_t before[128];memcpy(before,ram,128);
 assert(blit_area_execute(r,0x240,ram,sizeof ram,&s)==BLIT_OK&&!s.stats.zero&&!memcmp(before,ram,128));
 /* Overlapping forward copy: next source is fetched before pending D. */
 r[0x40/2]=0x09f0;r[0x44/2]=r[0x46/2]=0xffff;r[0x58/2]=67;
 blit_setptr(r,0x50,64);blit_setptr(r,0x54,66);
 blit_store(ram,64,1);blit_store(ram,66,2);blit_store(ram,68,3);
 assert(blit_area_execute(r,0x240,ram,sizeof ram,&s)==BLIT_OK);
 assert(blit_load(ram,66)==1&&blit_load(ram,68)==2&&blit_load(ram,70)==3);
 r[0x42/2]=1;assert(blit_area_execute(r,0x240,ram,sizeof ram,&s)==BLIT_UNSUPPORTED);
 r[0x42/2]=0;blit_setptr(r,0x54,126);memcpy(before,ram,128);
 assert(blit_area_execute(r,0x240,ram,sizeof ram,&s)==BLIT_BOUNDS&&!memcmp(before,ram,128));
 puts("PASS: all 256 minterms, 09FC, held B shift, disabled A/C/D, overlapping D pipeline and bounds");
}
