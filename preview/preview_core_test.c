#include "lotus_preview.h"
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <assert.h>
/* Exercises the same public frame/input API that the Swift frontend uses. */
static uint8_t rgba[LOTUS_RGBA_BYTES];
static int compare_ppm(const char *path){
 FILE *f=fopen(path,"rb");if(!f)return 0;
 char header[64];if(!fgets(header,sizeof header,f)||strcmp(header,"P6\n")||!fgets(header,sizeof header,f)||strcmp(header,"320 200\n")||!fgets(header,sizeof header,f)||strcmp(header,"255\n")){fclose(f);return 0;}
 unsigned diff=0;
 for(unsigned i=0;i<LOTUS_WIDTH*LOTUS_HEIGHT;i++){
  for(unsigned j=0;j<3;j++){int c=fgetc(f);if(c!=rgba[i*4+j])diff++;}
  if(rgba[i*4+3]!=255)diff++;
 }
 fclose(f);printf("pixel_compare %s differing_components=%u\n",path,diff);return diff==0;
}
int main(int argc,char **argv){
 if(argc!=3){fprintf(stderr,"usage: preview_core_test reference.adf prior-raster-prefix\n");return 2;}
 int rc=lotus_preview_open(argv[1]);if(rc){fprintf(stderr,"open=%d\n",rc);return 2;}
 LotusPreviewStatus s={0};lotus_preview_status(&s);
 unsigned checked=0;uint64_t prior_valid=0;
 while(s.frame<=3121){
  uint64_t f=s.frame;unsigned input=0;
  if(s.first_prompt!=UINT64_MAX&&f>=s.first_prompt+2&&f<s.first_prompt+5)input|=16;
  if(s.menu_prompt!=UINT64_MAX&&f>=s.menu_prompt+2&&f<s.menu_prompt+5)input|=16;
  if(s.game_prompt!=UINT64_MAX&&f>=s.game_prompt+150&&f<s.game_prompt+153)input|=16;
  if(f>=2260&&f<2720)input|=16;
  rc=lotus_preview_step(0,input,1);
  if(rc<0){fprintf(stderr,"fault %s at frame %llu\n",lotus_preview_fault(),(unsigned long long)f);return 1;}
  lotus_preview_status(&s);
  /* sample renderer finalizes a frame at line 0, H=0x40 of next frame,
     so most recently finished image at this boundary is frame f-1. */
  if(s.valid_frames>prior_valid){
   prior_valid=s.valid_frames;
   uint64_t image_frame=s.frame>=2?s.frame-2:0;
   if(image_frame==1080||image_frame==2280||image_frame==2400||image_frame==2700||image_frame==3000||image_frame==3120){
    assert(lotus_preview_copy_rgba(rgba,sizeof rgba));
    char name[1024];snprintf(name,sizeof name,"%s.raster-%06llu.ppm",argv[2],(unsigned long long)image_frame);
    if(!compare_ppm(name))return 1;checked++;
   }
  }
  if(s.frame%500==0&&s.frame!=f)printf("progress frame=%llu reads=%u valid=%llu\n",(unsigned long long)s.frame,s.disk_reads,(unsigned long long)s.valid_frames);
 }
 printf("preview steps=%llu frame=%llu reads=%u blits=%llu valid=%llu invalid=%llu checked=%u prompts=%llu,%llu,%llu\n",
 (unsigned long long)s.steps,(unsigned long long)s.frame,s.disk_reads,(unsigned long long)s.blits,
 (unsigned long long)s.valid_frames,(unsigned long long)s.invalid_frames,checked,
 (unsigned long long)s.first_prompt,(unsigned long long)s.menu_prompt,(unsigned long long)s.game_prompt);
 return checked==6&&s.game_prompt!=UINT64_MAX?0:1;
}
