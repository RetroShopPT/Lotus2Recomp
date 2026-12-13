#ifndef AMIGA_PAULA_DMA_H
#define AMIGA_PAULA_DMA_H
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>
#include <string.h>
/* Experimental OCS PCM subset. Clocked by the caller's emulated CPU time.
 * See Amiga HRM ch. 5: AUDxLC/LEN/PER/VOL, DMACON, audio state machine.
 * DMA startup/stop and block reload are simplified. No bus arbitration,
 * direct AUDxDAT playback, ADKCON modulation or analog filtering.
 * Interrupt events are reported as counters, not asserted on a CPU.
 * PAL clock 3546895 Hz; one color clock = two modeled CPU cycles. */
enum { PAULA_CPU_HZ=7093790, PAULA_OUTPUT_HZ=48000, PAULA_MIN_PERIOD=124,
       PAULA_CHIP_SIZE=0x80000, PAULA_CHANNELS=4 };
typedef void (*PaulaSink)(void *ctx,int16_t left,int16_t right);
typedef struct {
 uint32_t location,ptr,remaining;
 uint16_t length,period,volume;
 uint64_t next,starts,bytes,blocks,nonzero,oob;
 int sample;
 bool active;
} PaulaChannel;
typedef struct {
 PaulaChannel ch[4];
 uint64_t now,next_output,next_event,output_frames,nonzero_frames;
 uint64_t dat_writes,modulation_writes,backward_calls;
 uint32_t output_remainder,cpu_hz;
 uint16_t dma,adkcon;
 PaulaSink sink;
 void *sink_ctx;
} PaulaDMA;
static inline uint32_t paula_period(const PaulaChannel *c){
 unsigned p=c->period?c->period:65536u;
 return (p<PAULA_MIN_PERIOD?PAULA_MIN_PERIOD:p)*2u;
}
static inline void paula_schedule(PaulaDMA *p){
 p->next_event=p->next_output;
 for(unsigned i=0;i<4;i++)if(p->ch[i].active&&p->ch[i].next<p->next_event)p->next_event=p->ch[i].next;
}
static inline void paula_init_clock(PaulaDMA *p,PaulaSink sink,void *ctx,unsigned cpu_hz){
 memset(p,0,sizeof *p);p->sink=sink;p->sink_ctx=ctx;p->cpu_hz=cpu_hz;
 p->next_output=p->cpu_hz/PAULA_OUTPUT_HZ;
 p->output_remainder=p->cpu_hz%PAULA_OUTPUT_HZ;
 paula_schedule(p);
}
static inline void paula_init(PaulaDMA *p,PaulaSink sink,void *ctx){
 paula_init_clock(p,sink,ctx,PAULA_CPU_HZ);
}
static inline void paula_reload(PaulaChannel *c){
 c->ptr=c->location&0x7fffe;
 c->remaining=2u*(c->length?c->length:65536u);
}
static inline void paula_fetch(PaulaChannel *c,const uint8_t *ram,size_t size){
 if(!c->remaining){c->blocks++;paula_reload(c);}
 unsigned x=0;
 if(c->ptr<size&&c->ptr<PAULA_CHIP_SIZE)x=ram[c->ptr];else c->oob++;
 c->sample=x>=128?(int)x-256:(int)x;
 c->nonzero+=(c->sample!=0);
 c->ptr=(c->ptr+1)&0x7ffff;c->remaining--;c->bytes++;
}
static inline void paula_mix(PaulaDMA *p){
 int v[4]={0};
 for(unsigned i=0;i<4;i++){
  PaulaChannel *c=&p->ch[i];
  if(c->active && !(p->adkcon&(0x11u<<i)))v[i]=c->sample*c->volume;
 }
 /* Two channels per side; full scale remains within signed 16-bit. */
 int16_t l=(int16_t)(2*(v[0]+v[3])),r=(int16_t)(2*(v[1]+v[2]));
 p->output_frames++;p->nonzero_frames+=(l!=0||r!=0);
 if(p->sink)p->sink(p->sink_ctx,l,r);
}
static inline void paula_advance(PaulaDMA *p,uint64_t cycles,const uint8_t *ram,size_t size){
 if(cycles<p->now){p->backward_calls++;return;}
 while(p->next_event<=cycles){
  uint64_t at=p->next_event;
  for(unsigned i=0;i<4;i++){
   PaulaChannel *c=&p->ch[i];
   if(c->active&&c->next==at){paula_fetch(c,ram,size);c->next=at+paula_period(c);}
  }
  if(p->next_output==at){
   paula_mix(p);
   p->next_output+=p->cpu_hz/PAULA_OUTPUT_HZ;
   p->output_remainder+=p->cpu_hz%PAULA_OUTPUT_HZ;
   if(p->output_remainder>=PAULA_OUTPUT_HZ){p->output_remainder-=PAULA_OUTPUT_HZ;p->next_output++;}
  }
  paula_schedule(p);
 }
 p->now=cycles;
}
static inline void paula_write(PaulaDMA *p,uint64_t at,unsigned reg,uint16_t value,const uint8_t *ram,size_t size){
 /* Advance old state up to this register-write boundary. */
 if(at<p->now)at=p->now;
 paula_advance(p,at,ram,size);
 if(reg==0x096){
  uint16_t bits=value&0x020f;
  p->dma=(value&0x8000)?(p->dma|bits):(p->dma&~bits);
  for(unsigned i=0;i<4;i++){
   PaulaChannel *c=&p->ch[i];bool on=(p->dma&0x0200)&&(p->dma&(1u<<i));
   if(on&&!c->active){c->active=true;c->starts++;paula_reload(c);paula_fetch(c,ram,size);c->next=at+paula_period(c);}
   else if(!on&&c->active){c->active=false;c->sample=0;}
  }
 }else if(reg==0x09e){
  uint16_t bits=value&255;
  p->adkcon=(value&0x8000)?(p->adkcon|bits):(p->adkcon&~bits);
  if(p->adkcon)p->modulation_writes++;
 }else if(reg>=0x0a0&&reg<=0x0da){
  unsigned n=(reg-0x0a0)/16,off=(reg-0x0a0)%16;PaulaChannel *c=&p->ch[n];
  switch(off){
  case 0:c->location=(c->location&0xffff)|((uint32_t)(value&7)<<16);break;
  case 2:c->location=(c->location&0x70000)|(value&0xfffe);break;
  case 4:c->length=value;break;
  case 6:c->period=value;break;
  case 8:c->volume=(value&64)?64:(value&63);break;
  case 10:p->dat_writes++;break;
  default:break;
  }
 }
 paula_schedule(p);
}
#endif
