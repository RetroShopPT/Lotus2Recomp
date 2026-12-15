#ifndef LOTUS2_OCS_RASTER_H
#define LOTUS2_OCS_RASTER_H
#include "ocs_snapshot.h"
/* Scanline-sampled OCS research renderer. Track DMA pointers and current
 * palette independently of the write-only register image. One sample per
 * line at H=$40; no per-word DMA, mid-line color changes or sprites.
 * Amiga HRM: https://amigadev.elowar.com/read/ADCD_2.1/Hardware_Manual_guide/node0072.html
 */
enum { RASTER_WIDTH=320,RASTER_HEIGHT=200,RASTER_BYTES=320*200*3 };
typedef struct {
 uint32_t ptr[6];
 uint64_t pointer_writes,lines_advanced,lines_rendered,invalid_lines;
} OcsRaster;
typedef enum { RASTER_OUTSIDE,RASTER_ADVANCED,RASTER_RENDERED,RASTER_INVALID } RasterResult;
static inline void raster_register_write(OcsRaster *s,unsigned reg,uint16_t v){
 if(reg<0xe0||reg>0xf6||(reg&1))return;
 unsigned n=(reg-0xe0)/4;
 if(reg&2)s->ptr[n]=(s->ptr[n]&0x70000)|(v&0xfffe);
 else s->ptr[n]=(s->ptr[n]&0xfffe)|((uint32_t)(v&7)<<16);
 s->pointer_writes++;
}
static inline RasterResult raster_fetch_line(OcsRaster *r,const uint16_t regs[256],uint16_t dma,
                                             const uint8_t *ram,size_t size,unsigned vpos,
                                             uint8_t *row,size_t row_size){
 if((dma&0x0300)!=0x0300)return RASTER_OUTSIDE;
 unsigned start=regs[0x8e/2]>>8,end=regs[0x90/2]>>8;
 if(!(end&0x80))end+=256;
 if(vpos<start||vpos>=end)return RASTER_OUTSIDE;
#ifdef LOTUS_OCS_BACKGROUND
 /* OCS BPU=000 selects the backdrop. Restrict the shortcut to the same
    fixed low-resolution window used by the preview. No bitplane fetch
    or pointer increment occurs on this line. */
 if(row && row_size>=RASTER_WIDTH*3 && (regs[0x100/2]&0xfc04)==0 &&
    regs[0x8e/2]==0x2c81 && regs[0x90/2]==0xf4c1 &&
    regs[0x92/2]==0x38 && regs[0x94/2]==0xd0){
  uint32_t color=ocs_rgb12(regs[0x180/2]);
  for(unsigned x=0;x<RASTER_WIDTH;x++){
   row[3*x]=(uint8_t)(color>>16);
   row[3*x+1]=(uint8_t)(color>>8);
   row[3*x+2]=(uint8_t)color;
  }
  r->lines_rendered++;
  return RASTER_RENDERED;
 }
#endif
 OcsSnapshot s;
 if(!ocs_config(regs,&s)){r->invalid_lines++;return RASTER_INVALID;}
 for(unsigned i=0;i<s.planes;i++)s.ptr[i]=r->ptr[i];
 s.height=1;
 bool ok=ocs_bounds(&s,size);
 RasterResult result=ok?RASTER_ADVANCED:RASTER_INVALID;
 if(ok&&row){
  if(ocs_render(&s,ram,size,row,row_size,true)){r->lines_rendered++;result=RASTER_RENDERED;}
  else result=RASTER_INVALID;
 }
 for(unsigned i=0;i<s.planes;i++)r->ptr[i]=(r->ptr[i]+(uint32_t)s.stride[i])&0x7fffe;
 r->lines_advanced++;
 if(result==RASTER_INVALID)r->invalid_lines++;
 return result;
}
#endif
