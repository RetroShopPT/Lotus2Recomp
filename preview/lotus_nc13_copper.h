#ifndef LOTUS_NC13_COPPER_H
#define LOTUS_NC13_COPPER_H
/* The NC13 decoder separates fetch and issue; retain the Lotus legacy
 * pair-fetch calendar and host PAL/NTSC field boundary. */
static inline void copper_tick_mode(CopperModel *c,const BeamClock *b,CopperRead read,void *opaque,unsigned ntsc){
 uint64_t frame=b->cpu_cycles/beam_frame_cycles(ntsc);
 if(frame!=c->frame){c->frame=frame;c->intreq|=0x20;copper_jump(c,0);}
 if((c->dmacon&0x0280)!=0x0280||!c->active)return;
 if(c->pc>=CHIP_RAM_LIMIT-3){c->active=false;c->blocked++;return;}
 uint16_t a=read(opaque,c->pc),v=read(opaque,c->pc+2);
 copper_issue(c,b,a,v,ntsc);
}
#endif
