#ifndef LOTUS_NC13_COPPER_H
#define LOTUS_NC13_COPPER_H
#ifdef LOTUS_NC29
#include "nc29_slots.h"
#endif
/* The NC13 decoder separates fetch and issue; retain the Lotus legacy
 * pair-fetch calendar and host PAL/NTSC field boundary. */
static inline void copper_tick_mode(CopperModel *c,const BeamClock *b,CopperRead read,void *opaque,unsigned ntsc){
#ifdef LOTUS_NC29
 const uint64_t slot=b->cpu_cycles/2;
 uint64_t frame=nc29_field(slot,ntsc);
#else
 uint64_t frame=b->cpu_cycles/beam_frame_cycles(ntsc);
#endif
 if(frame!=c->frame){c->frame=frame;c->intreq|=0x20;copper_jump(c,0);}
 if((c->dmacon&0x0280)!=0x0280||!c->active)return;
 if(c->pc>=CHIP_RAM_LIMIT-3){c->active=false;c->blocked++;return;}
 uint16_t a=read(opaque,c->pc),v=read(opaque,c->pc+2);
#ifdef LOTUS_NC29
 /* Even pending WAITs must re-read both words on the host calendar.
  * Self-modified lists and BFD must see current RAM and busy state. */
 if((a&1u)&&!(v&1u)) {
  if(!c->waiting){c->waits++;c->waiting=true;}
  if(a==0xffffu&&v==0xfffeu)return;
  NeoOcsDma w;
  w.first=a;w.second=v;w.copper.blitter_busy=c->blitter_busy;
  if(nc29_wait(&w,nc29_beam(slot,ntsc))){c->pc+=4;c->waiting=false;}
  return;
 }
#endif
 copper_issue(c,b,a,v,ntsc);
}
#endif
