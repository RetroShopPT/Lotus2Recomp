/* Offline diagnostic view of a locally supplied memory snapshot. Not a raster capture. */
#include "ocs_snapshot.h"
#include <stdio.h>
#include <stdlib.h>
#include <sys/stat.h>
enum { RAM_SIZE=0x1000000,CHIP_SIZE=0x80000 };
static uint8_t ram[RAM_SIZE];
static uint8_t rgb[512*312*3],check[512*312*3];
static bool output_distinct(const char *in,const char *out){
 struct stat a,b;return stat(in,&a)==0&&(stat(out,&b)!=0||a.st_dev!=b.st_dev||a.st_ino!=b.st_ino);
}
int main(int argc,char **argv){
 if(argc!=3){fprintf(stderr,"usage: snapshot_from_dump private-memory.bin output.ppm\n");return 2;}
 if(!output_distinct(argv[1],argv[2])){fprintf(stderr,"refusing to overwrite source\n");return 2;}
 FILE *f=fopen(argv[1],"rb");if(!f)return 1;
 size_t n=fread(ram,1,sizeof ram,f);int extra=fgetc(f);fclose(f);
 if(n!=sizeof ram||extra!=EOF){fprintf(stderr,"expected 16 MiB probe dump\n");return 2;}
 unsigned cop=((ocs_be16(ram+0xdff080)&7u)<<16)|(ocs_be16(ram+0xdff082)&0xfffe);
 uint16_t regs[256]={0};
 unsigned moves=0,last_wait=0,late_moves=0;
 bool end=false;
 /* Support the observed static COP1 list only: initial WAIT line 0, setup
    MOVE instructions, then a later WAIT and only non-display writes. */
 for(unsigned pc=cop;pc+3<CHIP_SIZE&&pc<cop+4096;pc+=4){
  unsigned a=ocs_be16(ram+pc),v=ocs_be16(ram+pc+2);
  if(a==0xffff&&v==0xfffe){end=true;break;}
  if(a&1){
   if(v!=0xfffe||(a&0xfe)||((a>>8)<last_wait)){fprintf(stderr,"unsupported WAIT/SKIP\n");return 2;}
   last_wait=a>>8;
  }else{
   unsigned reg=a&0x1fe;
   if(a!=reg||reg<0x80||reg==0x88||reg==0x8a){fprintf(stderr,"unsupported COP1 move\n");return 2;}
   bool display=(reg>=0xe0&&reg<=0x11e)||(reg>=0x180&&reg<=0x1be)||(reg>=0x8e&&reg<=0x94);
   if(last_wait&&display){fprintf(stderr,"raster-dependent display writes not supported\n");return 2;}
   if(last_wait)late_moves++;
   regs[reg/2]=(uint16_t)v;moves++;
  }
 }
 if(!end){fprintf(stderr,"COP1 list not bounded/terminated\n");return 2;}
 OcsSnapshot s;
 if(!ocs_config(regs,&s)||!ocs_render(&s,ram,CHIP_SIZE,rgb,sizeof rgb,true)||!ocs_render(&s,ram,CHIP_SIZE,check,sizeof check,false)){
  fprintf(stderr,"unsupported display config or out-of-range plane data\n");return 2;
 }
 n=(size_t)s.width*s.height*3;
 if(memcmp(rgb,check,n)){fprintf(stderr,"scalar/NEON mismatch\n");return 1;}
 f=fopen(argv[2],"wb");if(!f)return 1;
 if(fprintf(f,"P6\n%u %u\n255\n",s.width,s.height)<0||fwrite(rgb,1,n,f)!=n||fclose(f))return 1;
 unsigned nonblack=0;uint32_t colors[32]={0};unsigned unique=0;
 for(size_t i=0;i<n;i+=3){
  uint32_t c=(rgb[i]<<16)|(rgb[i+1]<<8)|rgb[i+2];
  nonblack+=(c!=0);unsigned j=0;while(j<unique&&colors[j]!=c)j++;
  if(j==unique&&unique<32)colors[unique++]=c;
 }
 printf("snapshot=%ux%u planes=%u COP1=%06x moves=%u late_non_display_moves=%u distinct_rgb=%u nonblack=%u/%zu scalar_neon=identical\n",s.width,s.height,s.planes,cop,moves,late_moves,unique,nonblack,n/3);
 for(unsigned p=0;p<s.planes;p++)printf("plane %u pointer=%06x stride=%d\n",p+1,s.ptr[p],s.stride[p]);
 return 0;
}
