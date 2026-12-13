#ifndef LOTUS2_COPPER_MODEL_H
#define LOTUS2_COPPER_MODEL_H
#include "beam_clock.h"
#include <stdbool.h>
/* Research OCS subset. Approximate instruction timing; no bus arbitration,
 * blitter, audio DMA or rendering. Chip RAM limited to the baseline 512 KiB. */
enum { CHIP_RAM_LIMIT=0x80000, COPPER_TICK_CYCLES=8 };
typedef struct {
 uint16_t intena,intreq,dmacon,copcon,regs[256];
 uint32_t coplc[2],pc;
 uint64_t next_tick,frame,moves,waits,skips,restarts,copper_requests,blocked;
 bool active,waiting,blitter_busy;
 void (*write_observer)(void *,unsigned,uint16_t);
 void *observer_ctx;
} CopperModel;
typedef uint16_t (*CopperRead)(void *,uint32_t);
static inline uint16_t setclr(uint16_t prev,uint16_t v,uint16_t mask) {
 uint16_t bits=v&mask;
 return (v&0x8000)?(prev|bits):(prev&~bits);
}
static inline unsigned copper_irq(const CopperModel *c){
 if(!(c->intena&0x4000))return 0;
 uint16_t p=c->intena&c->intreq;
 if(p&0x2000)return 6;
 if(p&0x1800)return 5;
 if(p&0x0780)return 4;
 if(p&0x0070)return 3;
 if(p&0x0008)return 2;
 return (p&7)?1:0;
}
static inline void copper_jump(CopperModel *c,unsigned n){
 c->pc=c->coplc[n]&0x7fffe;
 c->active=true;c->waiting=false;c->restarts++;
}
static inline void copper_reg_write(CopperModel *c,unsigned reg,uint16_t v){
 if(reg>0x1fe || (reg&1))return;
 c->regs[reg/2]=v;
 switch(reg){
 case 0x02e:c->copcon=v;break;
 case 0x080:case 0x084:{
  unsigned n=(reg-0x80)/4;
  c->coplc[n]=(c->coplc[n]&0xffff)|((uint32_t)(v&7)<<16);break;}
 case 0x082:case 0x086:{
  unsigned n=(reg-0x82)/4;
  c->coplc[n]=(c->coplc[n]&0x70000)|(v&0xfffe);break;}
 case 0x088:copper_jump(c,0);break;
 case 0x08a:copper_jump(c,1);break;
 case 0x096:c->dmacon=setclr(c->dmacon,v,0x07ff);break;
 case 0x09a:c->intena=setclr(c->intena,v,0x7fff);break;
 case 0x09c:c->intreq=setclr(c->intreq,v,0x3fff);break;
 }
 if(c->write_observer)c->write_observer(c->observer_ctx,reg,v);
}
static inline bool copper_reg_read(const CopperModel *c,unsigned reg,uint16_t *v){
 switch(reg){
 case 0x002:*v=c->dmacon|(c->blitter_busy?0x4000:0);return true;
 case 0x01c:*v=c->intena;return true;
 case 0x01e:*v=c->intreq;return true;
 default:return false;
 }
}
static inline bool copper_compare_mode(const CopperModel *c,const BeamClock *b,uint16_t a,uint16_t maskword,unsigned ntsc){
 uint16_t mask=(maskword&0x7ffe)|0x8000;
 uint16_t beam=(uint16_t)(((beam_vpos_mode(b,ntsc)&255)<<8)|(beam_hpos_mode(b,ntsc)&0xfe));
 return (beam&mask)>=(a&mask) && ((maskword&0x8000)||!c->blitter_busy);
}
static inline bool copper_compare(const CopperModel *c,const BeamClock *b,uint16_t a,uint16_t maskword){
 return copper_compare_mode(c,b,a,maskword,0);
}
static inline void copper_tick_mode(CopperModel *c,const BeamClock *b,CopperRead read,void *opaque,unsigned ntsc){
 uint64_t frame=b->cpu_cycles/beam_frame_cycles(ntsc);
 if(frame!=c->frame){c->frame=frame;c->intreq|=0x20;copper_jump(c,0);}
 if((c->dmacon&0x0280)!=0x0280||!c->active)return;
 if(c->pc>=CHIP_RAM_LIMIT-3){c->active=false;c->blocked++;return;}
 uint16_t a=read(opaque,c->pc),v=read(opaque,c->pc+2);
 if(!(a&1)){
  unsigned reg=a&0x1fe;
  if(reg<((c->copcon&2)?0x40:0x80)){c->active=false;c->blocked++;return;}
  c->pc+=4;c->moves++;
  if(reg==0x09c&&(v&0x8010)==0x8010)c->copper_requests++;
  copper_reg_write(c,reg,v);
 }else if(v&1){
  c->pc+=copper_compare_mode(c,b,a,v,ntsc)?8:4;c->skips++;
 }else{
  if(!c->waiting){c->waits++;c->waiting=true;}
  if(copper_compare_mode(c,b,a,v,ntsc)){c->pc+=4;c->waiting=false;}
 }
}
static inline void copper_tick(CopperModel *c,const BeamClock *b,CopperRead read,void *opaque){
 copper_tick_mode(c,b,read,opaque,0);
}
static inline void copper_advance(CopperModel *c,const BeamClock *b,CopperRead read,void *opaque){
 while(c->next_tick<=b->cpu_cycles){
  BeamClock at={c->next_tick};copper_tick(c,&at,read,opaque);
  c->next_tick+=COPPER_TICK_CYCLES;
 }
}
#endif
