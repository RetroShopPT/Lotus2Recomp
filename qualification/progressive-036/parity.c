/* Compare independently linked releases at 60-field boundaries. No game
 * images or machine memory are exported, only local comparison digests. */
#include "lotus_preview.h"
#include <assert.h>
#include <inttypes.h>
#include <stdio.h>
#include <string.h>
int main(int argc,char **argv){
 assert(argc==4);
 assert(lotus_preview_set_ntsc(!strcmp(argv[2],"ntsc")));
 assert(!strcmp(argv[3],"rc1")?lotus_preview_select_rc1():
        !strcmp(argv[3],"musashi")?1:lotus_preview_select_t3());
 assert(!lotus_preview_open(argv[1])&&lotus_preview_audio_enable());
 uint64_t pcm=UINT64_C(1469598103934665603), pixels=pcm;
 static uint8_t rgba[LOTUS_RGBA_BYTES]; uint8_t digest[32]; int16_t samples[8192];
 for(unsigned field=1;field<=600;field++){
  assert(!lotus_preview_step(0,0,1));
  LotusPreviewStatus s;lotus_preview_status(&s);
  assert(!s.fault&&s.frame==field);
  size_t n;while((n=lotus_preview_audio_drain(samples,4096)))
   for(size_t i=0;i<2*n;i++)pcm=(pcm^(uint16_t)samples[i])*UINT64_C(1099511628211);
  if(lotus_preview_copy_rgba(rgba,sizeof rgba))
   for(size_t i=0;i<sizeof rgba;i++)pixels=(pixels^rgba[i])*UINT64_C(1099511628211);
  if(field%60==0){
   lotus_preview_ram_digest(digest);
   printf("%u %"PRIu64" %"PRIu64" %"PRIu64" %"PRIu64" %"PRIu64" %"PRIx64" %"PRIx64" ",
    field,s.cycles,s.steps,s.blits,s.valid_frames,lotus_preview_neo68k_retired(),pcm,pixels);
   for(unsigned i=0;i<32;i++)printf("%02x",digest[i]);puts("");
  }
 }
 assert(lotus_preview_audio_finish());
}
