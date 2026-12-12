#ifndef LOTUS2_RASTER_PROBE_H
#define LOTUS2_RASTER_PROBE_H
#include "ocs_raster.h"
#include "copper_model.h"
#include <stdio.h>
#include <inttypes.h>
typedef struct {
 OcsRaster dma;
 uint64_t next_sample,frame;
 unsigned row_count,captures,skipped,colors_written;
 bool selected;
 uint8_t pixels[RASTER_BYTES];
 const char *prefix;
} RasterProbe;
static inline void raster_observe_write(void *ctx,unsigned reg,uint16_t v){
 RasterProbe *r=ctx;
 raster_register_write(&r->dma,reg,v);
 if(r->selected&&reg>=0x180&&reg<=0x1be)r->colors_written++;
}
static inline bool raster_select(uint64_t f){
 return (f>=480&&f<=2040&&f%120==0)||(f>=2160&&f<=3120&&f%30==0);
}
static inline void raster_finish(RasterProbe *r){
 if(!r->selected)return;
 if(r->row_count!=RASTER_HEIGHT){r->skipped++;return;}
 char path[1024];int k=snprintf(path,sizeof path,"%s.raster-%06" PRIu64 ".ppm",r->prefix,r->frame);
 if(k<0||(size_t)k>=sizeof path){r->skipped++;return;}
 FILE *f=fopen(path,"wbx");if(!f){r->skipped++;return;}
 bool ok=fprintf(f,"P6\n320 200\n255\n")>0&&fwrite(r->pixels,1,sizeof r->pixels,f)==sizeof r->pixels;
 if(fclose(f)!=0)ok=false;
 if(ok){r->captures++;printf("raster_capture frame=%" PRIu64 " rows=%u palette_writes=%u\n",r->frame,r->row_count,r->colors_written);}
 else r->skipped++;
}
static inline void raster_begin(RasterProbe *r,const char *prefix){
 r->prefix=prefix;r->next_sample=2*0x40;r->frame=UINT64_MAX;
}
static inline void raster_probe_sample(RasterProbe *r,const CopperModel *c,const uint8_t *ram,uint64_t cycles){
 if(cycles<r->next_sample)return;
 const uint64_t line_cycles=2*BEAM_HCLOCKS;
 uint64_t line_number=r->next_sample/line_cycles;
 r->next_sample+=line_cycles;
 unsigned v=(unsigned)(line_number%BEAM_LINES);
 uint64_t frame=line_number/BEAM_LINES;
 if(frame!=r->frame){
  raster_finish(r);
  r->frame=frame;r->selected=raster_select(frame);
  r->row_count=0;r->colors_written=0;
 }
 uint8_t *row=NULL;
 if(r->selected&&v>=44&&v<244&&c->regs[0x8e/2]==0x2c81&&c->regs[0x90/2]==0xf4c1&&c->regs[0x92/2]==0x38&&c->regs[0x94/2]==0xd0)
  row=r->pixels+(v-44)*960;
 RasterResult rc=raster_fetch_line(&r->dma,c->regs,c->dmacon,ram,CHIP_RAM_LIMIT,v,row,row?960:0);
 if(rc==RASTER_RENDERED)r->row_count++;
}
static inline void raster_copper_advance(CopperModel *c,const BeamClock *b,CopperRead read,void *opaque,RasterProbe *r,const uint8_t *ram){
 while(c->next_tick<=b->cpu_cycles){
  BeamClock at={c->next_tick};
  copper_tick(c,&at,read,opaque);
  raster_probe_sample(r,c,ram,at.cpu_cycles);
  c->next_tick+=COPPER_TICK_CYCLES;
 }
}
#endif
