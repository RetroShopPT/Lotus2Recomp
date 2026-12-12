#include "lotus_preview.h"
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <assert.h>
#include <string.h>
static int16_t pcm[4096*2];
static uint8_t rgba[LOTUS_RGBA_BYTES];
static int compare_ppm(const char *path){
 FILE *f=fopen(path,"rb");if(!f)return 0;
 char header[64];
 if(!fgets(header,sizeof header,f)||strcmp(header,"P6\n")||!fgets(header,sizeof header,f)||strcmp(header,"320 200\n")||!fgets(header,sizeof header,f)||strcmp(header,"255\n")){fclose(f);return 0;}
 unsigned diff=0;
 for(unsigned i=0;i<LOTUS_WIDTH*LOTUS_HEIGHT;i++){
  for(unsigned j=0;j<3;j++)if(fgetc(f)!=rgba[i*4+j])diff++;
  if(rgba[i*4+3]!=255)diff++;
 }
 fclose(f);printf("pixel_compare %s differing_components=%u\n",path,diff);return diff==0;
}
int main(int argc,char **argv){
 if(argc!=3){fprintf(stderr,"usage: preview_audio_test reference.adf prior-raster-prefix\n");return 2;}
 int rc=lotus_preview_open(argv[1]);if(rc){fprintf(stderr,"open=%d\n",rc);return 2;}
 assert(lotus_preview_audio_enable());
 LotusPreviewStatus s={0};lotus_preview_status(&s);
 uint64_t samples=0,nonzero=0,left=0,right=0,prior_valid=0;
 uint64_t pcm_hash=1469598103934665603ULL;
 unsigned checked=0;int peak=0;
 while(s.frame<=3121){
  uint64_t f=s.frame;unsigned input=0;
  if(s.first_prompt!=UINT64_MAX&&f>=s.first_prompt+2&&f<s.first_prompt+5)input|=16;
  if(s.menu_prompt!=UINT64_MAX&&f>=s.menu_prompt+2&&f<s.menu_prompt+5)input|=16;
  if(s.game_prompt!=UINT64_MAX&&f>=s.game_prompt+150&&f<s.game_prompt+153)input|=16;
  if(f>=2260&&f<2720)input|=16;
  rc=lotus_preview_step(0,input,1);
  if(rc<0){fprintf(stderr,"fault %s at frame %llu\n",lotus_preview_fault(),(unsigned long long)f);return 1;}
  lotus_preview_status(&s);
  size_t n;
  while((n=lotus_preview_audio_drain(pcm,4096))){
   for(size_t i=0;i<n;i++){
    int l=pcm[2*i],r=pcm[2*i+1];
    samples++;nonzero+=(l||r);left+=l!=0;right+=r!=0;
    if(abs(l)>peak)peak=abs(l);if(abs(r)>peak)peak=abs(r);
    pcm_hash=(pcm_hash^(uint16_t)l)*1099511628211ULL;
    pcm_hash=(pcm_hash^(uint16_t)r)*1099511628211ULL;
   }
  }
  if(s.valid_frames>prior_valid){
   prior_valid=s.valid_frames;
   uint64_t image_frame=s.frame>=2?s.frame-2:0;
   if(image_frame==1080||image_frame==2280||image_frame==2400||image_frame==2700||image_frame==3000||image_frame==3120){
    assert(lotus_preview_copy_rgba(rgba,sizeof rgba));
    char name[1024];snprintf(name,sizeof name,"%s.raster-%06llu.ppm",argv[2],(unsigned long long)image_frame);
    if(!compare_ppm(name))return 1;
    checked++;
   }
  }
 }
 LotusAudioStatus a;lotus_preview_audio_status(&a);
 printf("preview steps=%llu frame=%llu reads=%u blits=%llu valid=%llu invalid=%llu checked=%u\n",
 (unsigned long long)s.steps,(unsigned long long)s.frame,s.disk_reads,(unsigned long long)s.blits,
 (unsigned long long)s.valid_frames,(unsigned long long)s.invalid_frames,checked);
 printf("PCM frames=%llu nonzero=%llu left_nonzero=%llu right_nonzero=%llu peak=%d drops=%llu hash=%016llx\n",
 (unsigned long long)samples,(unsigned long long)nonzero,(unsigned long long)left,(unsigned long long)right,peak,(unsigned long long)a.dropped_frames,(unsigned long long)pcm_hash);
 for(unsigned i=0;i<4;i++)printf("channel=%u starts=%llu bytes=%llu blocks=%llu nonzero=%llu oob=%llu\n",i,
 (unsigned long long)a.starts[i],(unsigned long long)a.bytes[i],(unsigned long long)a.blocks[i],(unsigned long long)a.nonzero_bytes[i],(unsigned long long)a.out_of_bounds[i]);
 printf("unsupported direct_data_writes=%llu modulation_writes=%llu\n",(unsigned long long)a.direct_data_writes,(unsigned long long)a.modulation_writes);
 if(checked!=6||samples!=a.frames||a.dropped_frames||nonzero!=a.nonzero_frames||!left||!right)return 1;
 for(unsigned i=0;i<4;i++)if(!a.starts[i]||!a.nonzero_bytes[i]||a.out_of_bounds[i])return 1;
 return 0;
}
