/* Local private-media diagnostic: no guest state is published. */
#include "lotus_preview.h"
#include <assert.h>
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static uint8_t rgba[LOTUS_RGBA_BYTES];
static uint8_t memdigest[32];
static int16_t pcm[8192];
static uint64_t mix(uint64_t hash,const void *data,size_t bytes){
 const uint8_t *p=data;
 for(size_t i=0;i<bytes;i++)hash=(hash^p[i])*UINT64_C(1099511628211);
 return hash;
}
int main(int argc,char **argv){
 if(argc!=5){fprintf(stderr,"Usage: compare_checkpoint PRIVATE_ADF (pal|ntsc) (musashi|moira) max_fields\n");return 2;}
 unsigned ntsc=strcmp(argv[2],"ntsc")==0;
 if(strcmp(argv[2],"pal")&& !ntsc)return 2;
 unsigned moira=!strcmp(argv[3],"moira");
 if(!moira&&strcmp(argv[3],"musashi"))return 2;
 char *end=NULL;unsigned long max=strtoul(argv[4],&end,10);
 if(!end||*end||max<1||max>600)return 2;
 if(!lotus_preview_set_ntsc(ntsc))return 3;
 if(moira&&!lotus_preview_select_moira())return 3;
 if(lotus_preview_open(argv[1])||!lotus_preview_audio_enable())return 4;
 uint64_t pcmhash=UINT64_C(1469598103934665603),rasterhash=pcmhash;
 for(unsigned f=1;f<=max;f++){
  if(lotus_preview_step(0,0,1)!=0){fprintf(stderr,"step %u: %s\n",f,lotus_preview_fault());return 5;}
  LotusPreviewStatus s;lotus_preview_status(&s);
  if(s.fault||s.frame!=f)return 6;
  size_t n;while((n=lotus_preview_audio_drain(pcm,4096)))
   pcmhash=mix(pcmhash,pcm,n*2*sizeof(int16_t));
  if(lotus_preview_copy_rgba(rgba,sizeof rgba))rasterhash=mix(rasterhash,rgba,sizeof rgba);
  if(f%10==0||f==1){
   lotus_preview_ram_digest(memdigest);
   printf("field=%u cycles=%"PRIu64" steps=%"PRIu64" blits=%"PRIu64" valid=%"PRIu64" invalid=%"PRIu64" reads=%u pc=%08x pcm=%016"PRIx64" pixel=%016"PRIx64" ram=",f,s.cycles,s.steps,s.blits,s.valid_frames,s.invalid_frames,s.disk_reads,s.pc,pcmhash,rasterhash);
   for(size_t j=0;j<sizeof memdigest;j++)printf("%02x",memdigest[j]);puts("");
  }
 }
 return !lotus_preview_audio_finish();
}
