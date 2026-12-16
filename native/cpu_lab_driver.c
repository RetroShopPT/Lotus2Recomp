#include "../preview/lotus_preview.h"
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <time.h>
int main(int argc,char **argv){
 if(argc!=3)return 2;
 unsigned limit=(unsigned)strtoul(argv[2],0,10);
 if(!limit||limit>4000||lotus_preview_open(argv[1]))return 2;
 if(!lotus_preview_audio_enable())return 2;
 FILE *dump=NULL; const char *path=getenv("LOTUS_LAB_PCM"); if(path){dump=fopen(path,"wb");if(!dump)return 2;}
 LotusPreviewStatus s={0};lotus_preview_status(&s);
 int16_t pcm[8192];uint64_t samples=0,hash=1469598103934665603ULL; static uint8_t rgba[LOTUS_RGBA_BYTES]; uint64_t video=1469598103934665603ULL;clock_t start=clock();
 while(s.frame<limit){
  uint64_t f=s.frame;unsigned input=0;
  if(s.first_prompt!=UINT64_MAX&&f>=s.first_prompt+2&&f<s.first_prompt+5)input|=16;
  if(s.menu_prompt!=UINT64_MAX&&f>=s.menu_prompt+2&&f<s.menu_prompt+5)input|=16;
  if(s.game_prompt!=UINT64_MAX&&f>=s.game_prompt+150&&f<s.game_prompt+153)input|=16;
  if(f>=2260&&f<2720)input|=16;
  int rc=lotus_preview_step(0,input,1);lotus_preview_status(&s);
  if(rc||s.frame<=f){fprintf(stderr,"stop frame=%llu rc=%d\n",(unsigned long long)s.frame,rc);return 1;}
  size_t n;while((n=lotus_preview_audio_drain(pcm,4096))){if(dump&&fwrite(pcm,sizeof(int16_t)*2,n,dump)!=n)return 2;samples+=n;for(size_t j=0;j<2*n;j++)hash=(hash^(uint16_t)pcm[j])*1099511628211ULL;}
  if(lotus_preview_copy_rgba(rgba,sizeof rgba))for(size_t j=0;j<sizeof rgba;j++)video=(video^rgba[j])*1099511628211ULL;
  if(getenv("LOTUS_LAB_TRACE"))printf("frame=%llu audio=%016llx video=%016llx cycles=%llu steps=%llu samples=%llu\n",(unsigned long long)s.frame,(unsigned long long)hash,(unsigned long long)video,(unsigned long long)s.cycles,(unsigned long long)s.steps,(unsigned long long)samples);
 }
 printf("frames=%llu steps=%llu cycles=%llu disk_reads=%u pcm=%llu audio_hash=%016llx video_hash=%016llx cpu_seconds=%.3f\n",(unsigned long long)s.frame,(unsigned long long)s.steps,(unsigned long long)s.cycles,s.disk_reads,(unsigned long long)samples,(unsigned long long)hash,(unsigned long long)video,(double)(clock()-start)/CLOCKS_PER_SEC);
 if(dump&&fclose(dump))return 2;
 return 0;
}
