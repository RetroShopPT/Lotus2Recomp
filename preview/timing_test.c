#include "lotus_preview.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include "beam_clock.h"
#include "paula_dma.h"
#include "copper_model.h"
#ifdef LOTUS_ARK_QUALIFICATION
extern void lotus_native_state_report(void);
#endif
#ifdef LOTUS_HYBRID
extern void lotus_native_set_enabled(int);
extern uint64_t lotus_native_executions(void),lotus_native_fetched(void);
#endif
static int16_t pcm[4096*2];
#ifdef LOTUS_ARK_CAPTURE_RC1
extern int lotus_ark_apple_probe(const float *raw4,size_t frames);
static float raw4[4096*4],probe4[8192*4];
static size_t probe_frames;
static uint64_t captured;
static unsigned active_mask;
static void check_raw(size_t n){
 assert(lotus_preview_ark_capture_pop(raw4,n)==n);
 for(size_t i=0;i<n;++i){
  const float *v=raw4+i*4;
  assert((v[0]+v[3])*.5f==(float)pcm[2*i]/32768.f);
  assert((v[1]+v[2])*.5f==(float)pcm[2*i+1]/32768.f);
  for(unsigned c=0;c<4;++c)if(v[c]!=0.f)active_mask|=1u<<c;
  if(probe_frames<8192 && (probe_frames||v[0]!=0.f||v[1]!=0.f||v[2]!=0.f||v[3]!=0.f)){
   memcpy(probe4+4*probe_frames,v,4*sizeof(float)); ++probe_frames;
  }
 }
 captured+=n;
}
#endif
static uint8_t rgba[LOTUS_RGBA_BYTES];
static uint16_t blank(void *ctx,uint32_t addr){(void)ctx;(void)addr;return 0;}
static void test_clocks(void){
 for(unsigned mode=0;mode<2;mode++){
  PaulaDMA p;paula_init_clock(&p,NULL,NULL,beam_cpu_hz(mode));
  paula_advance(&p,beam_cpu_hz(mode),NULL,0);assert(p.output_frames==48000);
  CopperModel c={0};BeamClock b={beam_frame_cycles(mode)-1};
  copper_tick_mode(&c,&b,blank,NULL,mode);assert(c.frame==0&&!(c.intreq&0x20));
  b.cpu_cycles++;copper_tick_mode(&c,&b,blank,NULL,mode);assert(c.frame==1&&(c.intreq&0x20));
 }
 puts("PASS: PAL/NTSC exact modeled frame boundaries, VBlank and 48000 PCM samples per CPU-clock second");
}
int main(int argc,char **argv){
 test_clocks();
 if(argc==1)return 0;
 if(argc!=4)return 2;
 unsigned ntsc=!strcmp(argv[2],"ntsc"),limit=(unsigned)strtoul(argv[3],NULL,10);
 assert(limit>0&&limit<=5000);
 assert(!lotus_preview_set_ntsc(2));
 assert(lotus_preview_set_ntsc(ntsc));
#ifdef LOTUS_HYBRID
 lotus_native_set_enabled(1);
#endif
 assert(lotus_preview_open(argv[1])==0);
 assert(!lotus_preview_set_ntsc(!ntsc));
 assert(lotus_preview_audio_enable());
#ifdef LOTUS_ARK_CAPTURE_RC1
 assert(lotus_preview_ark_capture_start());
#endif
 LotusPreviewStatus s={0};
 lotus_preview_status(&s);
 uint64_t samples=0,nonzero=0,hash=1469598103934665603ULL,image_hash=1469598103934665603ULL;
 unsigned inputs=0,stalls=0;
 uint64_t prior=s.frame;
 while(s.frame<limit){
  uint64_t f=s.frame;unsigned input=0;
  if(s.first_prompt!=UINT64_MAX&&f>=s.first_prompt+2&&f<s.first_prompt+5)input|=16;
  if(s.menu_prompt!=UINT64_MAX&&f>=s.menu_prompt+2&&f<s.menu_prompt+5)input|=16;
  if(s.game_prompt!=UINT64_MAX){
   uint64_t elapsed=f-s.game_prompt;
   if(elapsed>=150&&elapsed<153)input|=16;
   if(elapsed>=1250&&elapsed<1720)input|=16;
   if(elapsed>=1390&&elapsed<1420)input|=1;
   if(elapsed>=1500&&elapsed<1530)input|=2;
   if(elapsed>=1750&&elapsed<1800)input|=8;
   if(elapsed>=1950&&elapsed<2000)input|=4;
  }
  inputs|=input;
  if(lotus_preview_step(0,input,1)<0){printf("FAULT %s frame=%llu\n",lotus_preview_fault(),(unsigned long long)f);return 1;}
  lotus_preview_status(&s);
  if(s.frame==prior){if(++stalls>10){puts("FAULT no frame progress");return 1;}}else{stalls=0;prior=s.frame;}
  size_t n;while((n=lotus_preview_audio_drain(pcm,4096))){
#ifdef LOTUS_ARK_CAPTURE_RC1
   check_raw(n);
#endif
   for(size_t i=0;i<n;i++){nonzero+=(pcm[2*i]!=0||pcm[2*i+1]!=0);hash=(hash^(uint16_t)pcm[2*i])*1099511628211ULL;hash=(hash^(uint16_t)pcm[2*i+1])*1099511628211ULL;}samples+=n;
  }
  if(s.valid_image&&lotus_preview_copy_rgba(rgba,sizeof rgba))for(unsigned i=0;i<sizeof rgba;i+=257)image_hash=(image_hash^rgba[i])*1099511628211ULL;
  if(s.frame%500==0){printf("progress %s frame=%llu pc=%06x valid=%llu prompt=%llu\n",argv[2],(unsigned long long)s.frame,s.pc,(unsigned long long)s.valid_frames,(unsigned long long)s.game_prompt);fflush(stdout);}
 }
 LotusAudioStatus a;lotus_preview_audio_status(&a);
 uint64_t expected=s.cycles*48000/lotus_preview_cpu_hz();
 printf("TIMING %s frame=%llu cycles=%llu framecycles=%u clock=%u fps=%.6f pc=%06x valid=%llu invalid=%llu first=%llu menu=%llu game=%llu reads=%u inputs=%u PCM=%llu expected=%llu nonzero=%llu drops=%llu hash=%016llx images=%016llx\n",argv[2],(unsigned long long)s.frame,(unsigned long long)s.cycles,lotus_preview_frame_cycles(),lotus_preview_cpu_hz(),(double)lotus_preview_cpu_hz()/lotus_preview_frame_cycles(),s.pc,(unsigned long long)s.valid_frames,(unsigned long long)s.invalid_frames,(unsigned long long)s.first_prompt,(unsigned long long)s.menu_prompt,(unsigned long long)s.game_prompt,s.disk_reads,inputs,(unsigned long long)samples,(unsigned long long)expected,(unsigned long long)nonzero,(unsigned long long)a.dropped_frames,(unsigned long long)hash,(unsigned long long)image_hash);
#ifdef LOTUS_HYBRID
 printf("NATIVE %llu/%llu\n",(unsigned long long)lotus_native_executions(),(unsigned long long)lotus_native_fetched());
#endif
 assert(samples==a.frames&&nonzero==a.nonzero_frames&&!a.dropped_frames&&!s.fault);
 assert(samples>=expected&&samples<=expected+1);
 for(unsigned i=0;i<4;i++)assert(!a.out_of_bounds[i]);
#ifdef LOTUS_ARK_QUALIFICATION
 lotus_native_state_report();
#endif
#ifdef LOTUS_ARK_CAPTURE_RC1
 assert(captured==samples&&lotus_preview_ark_capture_finish(captured));
 assert(probe_frames==8192&&active_mask==15);
 printf("PASS: RAW4 reconstructed all %llu original stereo frames; four active voices; no capture losses\n",(unsigned long long)captured);
 assert(lotus_ark_apple_probe(probe4,probe_frames));
#endif
#ifdef LOTUS_ARK_PAULA
 assert(lotus_preview_ark_audio_finish());
 puts("PASS: ARK Original audio bridge drained and detached");
#endif
 return s.game_prompt==UINT64_MAX||s.valid_frames<100||!nonzero?3:0;
}
