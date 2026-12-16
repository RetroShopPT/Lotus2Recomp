/* Interactive preview CPU/MMIO: Musashi or a pinned NEO68K bus profile. */
#include "lotus_preview.h"
#include <CommonCrypto/CommonDigest.h>
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <sys/stat.h>
#include "m68k.h"
#include "beam_clock.h"
#include "copper_model.h"
#ifdef LOTUS_NC13
#include "lotus_nc13_copper.h"
#endif
#include "cia_input.h"
#include "ocs_snapshot.h"
#include "blitter_area.h"
#include "joystick_model.h"
#include "ocs_raster.h"
#include "paula_dma.h"
#ifdef LOTUS_ARK_PAULA
#include "ark_paula_bridge.h"
#endif
#ifdef LOTUS_NATIVE_RESEARCH
#include "../native/native_research.h"
#endif
static unsigned char mem[1<<24];
static unsigned char disk[901120];
static BeamClock beam;
static unsigned video_ntsc;
static unsigned beam_enabled,copper_enabled;
static CopperModel copper;
static unsigned blitter_enabled,blit_failed;
static BlitArea blit_area;
#define blit_stats blit_area.stats
static FireInput fire_input;
static unsigned cia_input_enabled,drive_script;
static unsigned joy_port[2];
static uint64_t fire_reads,joy_reads[2][16];
static uint16_t copper_rd(void *ctx,uint32_t a){(void)ctx;return (mem[a]<<8)|mem[a+1];}
static uint64_t reads[256], writes[256];
static unsigned in_custom(unsigned a) { return a >= 0xdff000 && a < 0xdff200; }
static unsigned raw8(unsigned a) { return mem[a & 0xffffff]; }
#ifdef LOTUS_NATIVE_STATE_CHECK
static uint64_t bus_events,bus_hash=UINT64_C(1469598103934665603);
static uint64_t byte_bus_events,byte_bus_hash=UINT64_C(1469598103934665603);
static void byte_bus_event(unsigned a,unsigned write,unsigned v){
 if(!in_custom(a)&&a!=0xbfe001u)return;
 uint64_t data[]={a,write,v&255u};
 for(unsigned k=0;k<3;k++)for(unsigned i=0;i<8;i++){byte_bus_hash=(byte_bus_hash^(data[k]&255))*UINT64_C(1099511628211);data[k]>>=8;}
 byte_bus_events++;
}

static void bus_event(unsigned a,unsigned width,unsigned write,unsigned v){
 if(!in_custom(a))return;
 uint64_t data[]={a,width,write,v};
 for(unsigned k=0;k<4;k++)for(unsigned i=0;i<8;i++){bus_hash=(bus_hash^(data[k]&255))*UINT64_C(1099511628211);data[k]>>=8;}
 bus_events++;
}
#else
#define bus_event(a,width,write,v) ((void)0)
#define byte_bus_event(a,write,v) ((void)0)
#endif

static unsigned int read_memory_8_impl(unsigned int a){
 a &= 0xffffff;
 if(cia_input_enabled && a==0xbfe001){
  fire_reads++;
  return ciaa_fire_read(&fire_input,raw8(a),raw8(0xbfe201));
 }
 if(beam_enabled && in_custom(a)){
  reads[(a-0xdff000)/2]++;
  if(drive_script && a>=0xdff00a && a<=0xdff00d){
   unsigned port=(a-0xdff00a)/2,flags=joy_port[port]&15;
   if(!(a&1))joy_reads[port][flags]++;
   uint16_t value=joydat_encode(flags);
   return (a&1)?value&255:value>>8;
  }
  if(copper_enabled){
   uint16_t value;
   if(copper_reg_read(&copper,(a-0xdff000)&0x1fe,&value)){
    if(blitter_enabled&&((a-0xdff000)&0x1fe)==2&&blit_stats.completed&&blit_stats.zero)value|=0x2000;
    return (a&1)?value&255:value>>8;
   }
  }
  if(a>=0xdff004 && a<=0xdff007){
   unsigned v=(a<0xdff006)?beam_vposr_mode(&beam,video_ntsc):beam_vhposr_mode(&beam,video_ntsc);
   return (a&1)?v&255:v>>8;
  }
 }
 return raw8(a);
}
unsigned int m68k_read_memory_8(unsigned int a){
 unsigned v=read_memory_8_impl(a);byte_bus_event(a&0xffffffu,0,v);return v;
}
unsigned int m68k_read_memory_16(unsigned int a){
 a &= 0xffffffu; /* The host has a 24-bit board bus, including word MMIO. */
 if(copper_enabled && (a==0xdff088||a==0xdff08a))copper_jump(&copper,(a-0xdff088)/2);
 unsigned hi=m68k_read_memory_8(a),lo=m68k_read_memory_8(a+1);
 unsigned v=(hi<<8)|lo;bus_event(a,2,0,v);return v;}
unsigned int m68k_read_memory_32(unsigned int a){return(m68k_read_memory_16(a)<<16)|m68k_read_memory_16(a+2);}
void m68k_write_memory_8(unsigned int a,unsigned int v){
 a &= 0xffffff;
 byte_bus_event(a,1,v);
 if(beam_enabled && in_custom(a)) writes[(a-0xdff000)/2]++;
 mem[a]=v;
}
void m68k_write_memory_16(unsigned int a,unsigned int v){
 a &= 0xffffffu;
 bus_event(a,2,1,v&0xffffu);
 m68k_write_memory_8(a,v>>8);m68k_write_memory_8(a+1,v);
 if(copper_enabled && in_custom(a) && !(a&1)){
  if(blitter_enabled&&a==0xdff072)blit_area_bwrite(&blit_area,copper.regs,copper.regs[0x72/2],(uint16_t)v);
  copper_reg_write(&copper,a-0xdff000,(uint16_t)v);
  if(blitter_enabled&&a==0xdff058){
   unsigned con0=copper.regs[0x40/2],con1=copper.regs[0x42/2];
   BlitResult rc=blit_area_execute(copper.regs,copper.dmacon,mem,CHIP_RAM_LIMIT,&blit_area);
   if(rc==BLIT_OK)copper.intreq|=0x0040; /* Immediate completion in this diagnostic subset. */
   else {blit_failed=rc;printf("unsupported_blit reason=%u con0=%04x con1=%04x size=%04x\n",rc,con0,con1,v&0xffff);}
  }
 }
}
void m68k_write_memory_32(unsigned int a,unsigned int v){m68k_write_memory_16(a,v>>16);m68k_write_memory_16(a+2,v);}
unsigned int m68k_read_disassembler_8(unsigned int a){return raw8(a);}
unsigned int m68k_read_disassembler_16(unsigned int a){return (raw8(a)<<8)|raw8(a+1);}
unsigned int m68k_read_disassembler_32(unsigned int a){return (raw8(a)<<24)|(raw8(a+1)<<16)|(raw8(a+2)<<8)|raw8(a+3);}

/* Continuous line sampling is observational: does not modify CPU memory. */
static OcsRaster display_dma;
static uint64_t next_line=128,display_frame=UINT64_MAX;
static uint8_t working_rgb[RASTER_BYTES],latest_rgb[RASTER_BYTES];
static unsigned rows,opened,has_image;
enum { AUDIO_RING_FRAMES=16384 };
static PaulaDMA paula;
static unsigned audio_enabled,audio_read,audio_count;
static uint64_t audio_dropped;
static int16_t audio_ring[AUDIO_RING_FRAMES*2];
static uint64_t audio_write_cycle;
#ifdef LOTUS_ARK_PAULA
static ArkPaulaBridge *ark_audio;
static unsigned ark_requested=1;
static unsigned ark_raw4_active;
#endif
static void audio_sink(void *ctx,int16_t l,int16_t r){
 (void)ctx;
 if(audio_count==AUDIO_RING_FRAMES){
  audio_read=(audio_read+1)%AUDIO_RING_FRAMES;audio_count--;audio_dropped++;
 }
 unsigned i=(audio_read+audio_count)%AUDIO_RING_FRAMES;
 audio_ring[i*2]=l;audio_ring[i*2+1]=r;audio_count++;
}

#ifdef LOTUS_ARK_PAULA
/* Original-only bridge for the qualified shared runtime. The original signed
 * 16-bit values are exactly representable in normalized Float32. Reject
 * a partial or out-of-range block before touching the existing ring. */
static int ark_original_sink(void *ctx,const float *pcm,size_t n,unsigned channels){
 (void)ctx;
 if(!pcm||channels!=2||n>AUDIO_RING_FRAMES-audio_count)return 0;
 for(size_t i=0;i<2*n;i++){
  const float v=pcm[i]*32768.f;
  if(!(v>=-32768.f&&v<=32767.f)||v!=(float)(int16_t)v)return 0;
 }
 for(size_t i=0;i<n;i++)audio_sink(NULL,(int16_t)(pcm[2*i]*32768.f),(int16_t)(pcm[2*i+1]*32768.f));
 return 1;
}
#endif

static LotusPreviewStatus status;
static const char *fault_text="none";
static void observe_display(void *opaque,unsigned reg,uint16_t value){
 (void)opaque;raster_register_write(&display_dma,reg,value);
 if(audio_enabled&&(reg==0x096||reg==0x09e||(reg>=0x0a0&&reg<=0x0da)))
  paula_write(&paula,audio_write_cycle,reg,value,mem,CHIP_RAM_LIMIT);

}
static void finish_frame(void){
 if(display_frame==UINT64_MAX)return;
 if(rows==200){if(status.valid_image&&memcmp(latest_rgb,working_rgb,sizeof latest_rgb))status.changed_rasters++;memcpy(latest_rgb,working_rgb,sizeof latest_rgb);status.valid_frames++;status.valid_image=1;}
 else{memset(latest_rgb,0,sizeof latest_rgb);status.invalid_frames++;status.valid_image=0;}
 has_image=1;
}
static void sample_display(uint64_t cycles){
 if(cycles<next_line)return;
 uint64_t line=beam_absolute_line(next_line,video_ntsc);
 next_line=beam_line_start(line+1,video_ntsc)+128;
 unsigned v=line%beam_lines(video_ntsc);
 uint64_t frame=line/beam_lines(video_ntsc);
 if(frame!=display_frame){finish_frame();display_frame=frame;rows=0;}
 uint8_t *row=NULL;
 if(v>=44&&v<244&&copper.regs[0x8e/2]==0x2c81&&copper.regs[0x90/2]==0xf4c1&&copper.regs[0x92/2]==0x38&&copper.regs[0x94/2]==0xd0)
  row=working_rgb+(v-44)*960;
 RasterResult rc=raster_fetch_line(&display_dma,copper.regs,copper.dmacon,mem,CHIP_RAM_LIMIT,v,row,row?960:0);
 if(rc==RASTER_RENDERED)rows++;
}
static void advance_display(void){
 while(copper.next_tick<=beam.cpu_cycles){
  BeamClock at={copper.next_tick};
  audio_write_cycle=at.cpu_cycles;
  copper_tick_mode(&copper,&at,copper_rd,NULL,video_ntsc);
  sample_display(at.cpu_cycles);
  copper.next_tick+=COPPER_TICK_CYCLES;
 }
 audio_write_cycle=beam.cpu_cycles;
 if(audio_enabled)paula_advance(&paula,beam.cpu_cycles,mem,CHIP_RAM_LIMIT);
}
static int fail(const char *reason){
 status.fault=1;fault_text=reason;return -1;
}
#ifdef LOTUS_NEO68K
#include "lotus_neo68k.inc"
#endif
unsigned lotus_preview_neo68k_available(void){
#ifdef LOTUS_NEO68K
 return 1;
#else
 return 0;
#endif
}
#ifdef LOTUS_MOIRA
extern void lotus_moira_reset(void),lotus_moira_jump(uint32_t),lotus_moira_irq(unsigned);
extern uint32_t lotus_moira_pc(void),lotus_moira_d(unsigned),lotus_moira_a(unsigned);
extern void lotus_moira_set_d(unsigned,uint32_t),lotus_moira_set_a(unsigned,uint32_t),lotus_moira_set_sr(uint16_t);
extern int64_t lotus_moira_step(void);
extern uint16_t lotus_moira_sr(void);
extern uint32_t lotus_moira_usp(void),lotus_moira_isp(void);
extern uint64_t lotus_moira_clock(void);
static int moira_selected;
int lotus_preview_select_moira(void){if(opened)return 0;moira_selected=1;return 1;}
static unsigned guest_get(m68k_register_t r){
 if(!moira_selected)return m68k_get_reg(NULL,r);
 if(r==M68K_REG_PC)return lotus_moira_pc();
 if(r>=M68K_REG_D0&&r<=M68K_REG_D7)return lotus_moira_d(r-M68K_REG_D0);
 if(r>=M68K_REG_A0&&r<=M68K_REG_A7)return lotus_moira_a(r-M68K_REG_A0);
 if(r==M68K_REG_SR)return lotus_moira_sr();
 if(r==M68K_REG_USP)return lotus_moira_usp();
 if(r==M68K_REG_ISP)return lotus_moira_isp();
 abort();
}
static void guest_set(m68k_register_t r,unsigned v){if(!moira_selected){m68k_set_reg(r,v);return;}if(r==M68K_REG_PC)lotus_moira_jump(v);else if(r>=M68K_REG_D0&&r<=M68K_REG_D7)lotus_moira_set_d(r-M68K_REG_D0,v);else if(r>=M68K_REG_A0&&r<=M68K_REG_A7)lotus_moira_set_a(r-M68K_REG_A0,v);else abort();}
#else
int lotus_preview_select_moira(void){return 0;}
#define guest_get(r) m68k_get_reg(NULL,r)
#define guest_set(r,v) m68k_set_reg(r,v)
#endif
static unsigned musashi_type=M68K_CPU_TYPE_68000;
int lotus_preview_select_musashi_model(unsigned model){
#if defined(LOTUS_NEO68K) && !defined(LOTUS_NATIVE_RESEARCH)
 if(opened || neo_profile)return 0;
 switch(model){
  case 68000:musashi_type=M68K_CPU_TYPE_68000;break;
  case 68010:musashi_type=M68K_CPU_TYPE_68010;break;
  case 68020:musashi_type=M68K_CPU_TYPE_68020;break;
  default:return 0;
 }
 return 1;
#else
 (void)model;return 0;
#endif
}
unsigned lotus_preview_musashi_model(void){
 if(!opened)return 0;
#ifdef LOTUS_NEO68K
 if(neo_profile)return 0;
#endif
 switch(m68k_get_reg(NULL,M68K_REG_CPU_TYPE)){
  case M68K_CPU_TYPE_68000:return 68000;
  case M68K_CPU_TYPE_68010:return 68010;
  case M68K_CPU_TYPE_68020:return 68020;
  default:return 0;
 }
}
int lotus_preview_select_rc1(void){
#ifdef LOTUS_NEO68K
 if(opened||musashi_type!=M68K_CPU_TYPE_68000)return 0;
 neo_profile=NEO_BCPU_PROFILE_CLASSIC_RC;return 1;
#else
 return 0;
#endif
}
int lotus_preview_select_t3(void){
#ifdef LOTUS_NEO68K
 if(opened||musashi_type!=M68K_CPU_TYPE_68000)return 0;
 neo_profile=NEO_BCPU_PROFILE_TIMING_T3;return 1;
#else
 return 0;
#endif
}
int lotus_preview_t3_active(void){
#ifdef LOTUS_NEO68K
 return opened && neo_profile==NEO_BCPU_PROFILE_TIMING_T3
     && cpu.strict_illegal==NEO_BCPU_PROFILE_TIMING_T3;
#else
 return 0;
#endif
}
uint64_t lotus_preview_neo68k_retired(void){
#ifdef LOTUS_NEO68K
 return neo_profile?retired:0;
#else
 return 0;
#endif
}
int lotus_preview_set_ntsc(unsigned ntsc){
 if(opened||ntsc>1)return 0;
 video_ntsc=ntsc;return 1;
}
unsigned lotus_preview_frame_cycles(void){return beam_frame_cycles(video_ntsc);}
unsigned lotus_preview_cpu_hz(void){return beam_cpu_hz(video_ntsc);}
int lotus_preview_open(const char *adf){
 if(opened)return 3;
 FILE *f=fopen(adf,"rb");if(!f)return 1;
 size_t count=fread(disk,1,sizeof disk,f);int extra=fgetc(f);fclose(f);
 if(count!=sizeof disk||extra!=EOF)return 1;
 uint8_t digest[CC_SHA256_DIGEST_LENGTH];
 static const uint8_t expected[32]={
  0x82,0xdc,0x1f,0xaf,0x56,0x82,0x36,0x53,0xcd,0x3b,0x0b,0x29,0x9e,0x17,0x99,0x32,
  0xc1,0xfa,0xe1,0x17,0xb0,0x3c,0xae,0x22,0x0e,0x12,0x1d,0x96,0xae,0x8b,0x3a,0x06};
 CC_SHA256(disk,(CC_LONG)sizeof disk,digest);
 if(memcmp(digest,expected,32))return 2;
 memcpy(mem+0x104,disk+0x46,0x4c);
 memcpy(mem+0x60000,disk+0xd3200,0x7600);
#ifdef LOTUS_NEO68K
 if(neo_profile){if(!neo_open())return 3;}
 else {
#endif
#ifdef LOTUS_MOIRA
 if(moira_selected){lotus_moira_reset();lotus_moira_set_sr(0x2000);lotus_moira_set_a(7,0x40000);lotus_moira_jump(0x60008);}else
#endif
 {
 m68k_init();m68k_set_cpu_type(musashi_type);m68k_pulse_reset();
 if(m68k_get_reg(NULL,M68K_REG_CPU_TYPE)!=musashi_type)return 4;
#ifdef LOTUS_NATIVE_RESEARCH
 n68_note_reset();
#endif
 m68k_set_reg(M68K_REG_SR,0x2000); /* same experimental boot assumption as previous probes */
 m68k_set_reg(M68K_REG_A7,0x40000);m68k_set_reg(M68K_REG_PC,0x60008);
 }
#ifdef LOTUS_NEO68K
 }
#endif
 copper_enabled=beam_enabled=blitter_enabled=cia_input_enabled=drive_script=1;
 copper.write_observer=observe_display;
 status.first_prompt=status.menu_prompt=status.game_prompt=UINT64_MAX;
 opened=1;return 0;
}
#ifdef LOTUS_NATIVE_STATE_CHECK
/* Independent reference/hybrid comparison: public CPU state and hardware
 * fields at each API frame boundary, plus final full RAM digest. */
static uint64_t native_state_hash=UINT64_C(1469598103934665603),native_state_count;
static void native_mix(uint64_t x){
 for(unsigned i=0;i<8;i++){native_state_hash=(native_state_hash^(x&255))*UINT64_C(1099511628211);x>>=8;}
}
static void native_checkpoint(void){
 native_state_count++;
 for(unsigned i=0;i<16;i++)native_mix(m68k_get_reg(NULL,(m68k_register_t)(M68K_REG_D0+i)));
 native_mix(m68k_get_reg(NULL,M68K_REG_PC));native_mix(m68k_get_reg(NULL,M68K_REG_SR));
 native_mix(m68k_get_reg(NULL,M68K_REG_PPC));native_mix(m68k_get_reg(NULL,M68K_REG_IR));
 native_mix(m68k_get_reg(NULL,M68K_REG_USP));native_mix(m68k_get_reg(NULL,M68K_REG_ISP));
 native_mix(beam.cpu_cycles);native_mix(copper.frame);native_mix(copper.pc);
 native_mix(copper.intena);native_mix(copper.intreq);native_mix(copper.dmacon);
 native_mix(copper.moves);native_mix(copper.waits);native_mix(copper.restarts);
 for(unsigned i=0;i<256;i++)native_mix(copper.regs[i]);
 for(unsigned i=0;i<6;i++)native_mix(display_dma.ptr[i]);
 native_mix(status.steps);native_mix(status.disk_reads);native_mix(blit_stats.completed);
 native_mix(status.valid_frames);native_mix(status.invalid_frames);
 native_mix(paula.output_frames);native_mix(paula.nonzero_frames);
}
void lotus_native_state_report(void){
 uint8_t digest[CC_SHA256_DIGEST_LENGTH];CC_SHA256(mem,(CC_LONG)sizeof mem,digest);
 printf("state_checkpoints=%llu hash=%016llx RAM_SHA256=",(unsigned long long)native_state_count,(unsigned long long)native_state_hash);
 for(unsigned i=0;i<sizeof digest;i++)printf("%02x",digest[i]);
 putchar('\n');
 printf("custom_bus_word_events=%llu hash=%016llx\n",(unsigned long long)bus_events,(unsigned long long)bus_hash);
 printf("custom_cia_byte_events=%llu hash=%016llx\n",(unsigned long long)byte_bus_events,(unsigned long long)byte_bus_hash);
}
#endif
int lotus_preview_step(uint32_t port1,uint32_t port2,uint32_t frames){
 if(!opened||status.fault)return -1;
 if(frames<1||frames>8)return fail("invalid frame step");
#ifdef LOTUS_NEO68K
 if(neo_profile){
  int result=neo_step(port1,port2,frames);
#ifdef LOTUS_ARK_PAULA
  if(ark_audio&&ark_paula_stats(ark_audio).failed)return fail("ARK audio consumer failed");
#endif
  return result;
 }
#endif
 joy_port[0]=port1&15;joy_port[1]=port2&15;
 fire_input.fire[0]=(port1&16)!=0;fire_input.fire[1]=(port2&16)!=0;
 uint64_t target=copper.frame+frames;
 const unsigned budget=250000;
 for(unsigned i=0;i<budget&&copper.frame<target;i++){
  unsigned pc=guest_get(M68K_REG_PC);status.pc=pc;status.steps++;
  if(blit_failed)return fail("unsupported Blitter operation");
  if(pc==0)return fail("null CPU program counter");
  /* These are read-only diagnostic observations, not control patches. */
  if(pc==0x20df54&&status.first_prompt==UINT64_MAX)status.first_prompt=copper.frame;
  if(pc==0x20dfcc&&status.menu_prompt==UINT64_MAX)status.menu_prompt=copper.frame;
  if(pc==0x20e302&&status.game_prompt==UINT64_MAX){
   unsigned a3=guest_get(M68K_REG_A3);
   if(m68k_read_disassembler_16(a3+0x2daa)==7)status.game_prompt=copper.frame;
  }
#ifdef LOTUS_MOIRA
  if(moira_selected)lotus_moira_irq(copper_irq(&copper));else
#endif
  m68k_set_irq(copper_irq(&copper));
  if(pc==0xbb6){
   unsigned logical=guest_get(M68K_REG_D0),length=guest_get(M68K_REG_D1);
   unsigned dest=guest_get(M68K_REG_A0),base=m68k_read_memory_32(0x100),offset=logical-base;
   unsigned sp=guest_get(M68K_REG_A7);
   if(logical<base||length>sizeof disk||offset>sizeof disk-length||dest>sizeof mem-length)
    return fail("invalid disk read");
   memcpy(mem+dest,disk+offset,length);
   guest_set(M68K_REG_A0,dest+length);guest_set(M68K_REG_D7,length);guest_set(M68K_REG_D0,0);
   guest_set(M68K_REG_PC,m68k_read_memory_32(sp));guest_set(M68K_REG_A7,sp+4);
   status.disk_reads++;continue;
  }
  if(pc==0xafe||pc==0xad6||pc==0xb2e){
   unsigned sp=guest_get(M68K_REG_A7);
   guest_set(M68K_REG_PC,m68k_read_memory_32(sp));guest_set(M68K_REG_A7,sp+4);continue;
  }
#ifdef LOTUS_NATIVE_RESEARCH
  n68_before(mem,pc,copper_irq(&copper));
#endif
  int cycles;
#ifdef LOTUS_MOIRA
  if(moira_selected)cycles=(int)lotus_moira_step();else
#endif
  cycles=m68k_execute(1);
#ifdef LOTUS_NATIVE_RESEARCH
  n68_after(cycles);
#endif
  if(cycles>0){beam_advance(&beam,(unsigned)cycles);advance_display();}
 }
 if(blit_failed)return fail("unsupported Blitter operation");
#ifdef LOTUS_ARK_PAULA
 if(ark_audio&&ark_paula_stats(ark_audio).failed)return fail("ARK audio consumer failed");
#endif
#ifdef LOTUS_NATIVE_STATE_CHECK
 native_checkpoint();
#endif
 return copper.frame>=target?0:1;
}
void lotus_preview_ram_digest(uint8_t *out){
 CC_SHA256(mem,(CC_LONG)sizeof mem,out);
}
void lotus_preview_status(LotusPreviewStatus *out){
 status.frame=copper.frame;status.cycles=beam.cpu_cycles;status.blits=blit_stats.completed;
#ifdef LOTUS_NEO68K
 if(neo_profile)status.pc=cpu.runtime.cpu.pc;
 else
#endif
 status.pc=guest_get(M68K_REG_PC);
 *out=status;
}
int lotus_preview_copy_rgba(uint8_t *out,size_t bytes){
 if(!has_image||!out||bytes<LOTUS_RGBA_BYTES)return 0;
 for(unsigned i=0;i<LOTUS_WIDTH*LOTUS_HEIGHT;i++){
  out[i*4]=latest_rgb[i*3];out[i*4+1]=latest_rgb[i*3+1];out[i*4+2]=latest_rgb[i*3+2];out[i*4+3]=255;
 }
 return 1;
}
const char *lotus_preview_fault(void){return fault_text;}

int lotus_preview_audio_enable(void){
 if(!opened||status.steps||audio_enabled)return 0;
#ifdef LOTUS_ARK_PAULA
 if(ark_requested){
  if(!paula_init_clock(&paula,NULL,NULL,beam_cpu_hz(video_ntsc)))return 0;
  ark_audio=ark_paula_create(&paula,2,128,ark_original_sink,NULL);
  if(!ark_audio)return 0;
 }else if(!paula_init_clock(&paula,audio_sink,NULL,beam_cpu_hz(video_ntsc)))return 0;
#else
 paula_init_clock(&paula,audio_sink,NULL,beam_cpu_hz(video_ntsc));
#endif
 audio_enabled=1;return 1;
}
size_t lotus_preview_audio_drain(int16_t *out,size_t cap){
 if(!audio_enabled||!out)return 0;
#ifdef LOTUS_ARK_PAULA
 if(ark_audio&&!ark_paula_flush(ark_audio)){fail("ARK audio flush failed");return 0;}
#endif
 size_t n=cap<audio_count?cap:audio_count;
 for(size_t i=0;i<n;i++){
  unsigned k=(audio_read+(unsigned)i)%AUDIO_RING_FRAMES;
  out[i*2]=audio_ring[k*2];out[i*2+1]=audio_ring[k*2+1];
 }
 audio_read=(audio_read+(unsigned)n)%AUDIO_RING_FRAMES;audio_count-=(unsigned)n;
 return n;
}
void lotus_preview_audio_status(LotusAudioStatus *out){
 memset(out,0,sizeof *out);if(!audio_enabled)return;
 out->frames=paula.output_frames;out->nonzero_frames=paula.nonzero_frames;out->dropped_frames=audio_dropped;
 out->direct_data_writes=paula.dat_writes;out->modulation_writes=paula.modulation_writes;
 for(unsigned i=0;i<4;i++){
  out->starts[i]=paula.ch[i].starts;out->bytes[i]=paula.ch[i].bytes;out->blocks[i]=paula.ch[i].blocks;
  out->nonzero_bytes[i]=paula.ch[i].nonzero;out->out_of_bounds[i]=paula.ch[i].oob;
 }
}

#ifdef LOTUS_ARK_PAULA
/* Qualification ends on the owning thread after draining the last frame.
 * The existing preview is a process-lifetime singleton, not a session API. */
int lotus_preview_ark_audio_finish(void){
 if(!ark_audio||status.fault||audio_count||!ark_paula_flush(ark_audio)||audio_count)return 0;
 ArkPaulaStats stats=ark_paula_stats(ark_audio);
 if(stats.failed||stats.pending_frames||stats.emitted_frames!=paula.output_frames)return 0;
 if(!ark_paula_destroy(ark_audio,0))return 0;
 ark_audio=NULL;audio_enabled=0;return 1;
}
#endif

// Select the original compatibility sink before the guest starts, without
// changing the hardware clock. Shared is the default when linked.
int lotus_preview_audio_select_legacy(void){
 if(opened||audio_enabled)return 0;
#ifdef LOTUS_ARK_PAULA
 ark_requested=0;
#endif
 return 1;
}
unsigned lotus_preview_audio_backend(void){
#ifdef LOTUS_ARK_PAULA
 return audio_enabled&&ark_audio?1u:0u;
#else
 return 0;
#endif
}
int lotus_preview_audio_finish(void){
#ifdef LOTUS_ARK_PAULA
 if(ark_audio)return lotus_preview_ark_audio_finish();
#endif
 return audio_enabled&&!status.fault&&!audio_count&&!audio_dropped;
}
int lotus_preview_audio_raw4_start(void){
#ifdef LOTUS_ARK_PAULA
 if(!audio_enabled||!ark_audio||ark_raw4_active||audio_count||
    ark_paula_stats(ark_audio).pending_frames)return 0;
 if(!ark_paula_capture_start(ark_audio,PAULA_TAP_RAW4,32768))return 0;
 ark_raw4_active=1;return 1;
#else
 return 0;
#endif
}
size_t lotus_preview_audio_raw4_pop(float *out,size_t frames){
#ifdef LOTUS_ARK_PAULA
 if(ark_raw4_active&&ark_audio&&out&&frames)return ark_paula_capture_pop(ark_audio,out,frames);
#else
 (void)out;(void)frames;
#endif
 return 0;
}
void lotus_preview_audio_raw4_stop(void){
#ifdef LOTUS_ARK_PAULA
 if(ark_audio&&ark_raw4_active){
  /* This is a monitor, not an archival recording. The owner has stopped
     the producer; explicit discard also recovers an overflowed tap. */
  (void)ark_paula_capture_discard(ark_audio);ark_raw4_active=0;
 }
#endif
}
