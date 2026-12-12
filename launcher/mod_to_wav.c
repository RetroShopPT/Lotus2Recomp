// SPDX-License-Identifier: MIT
#include <xmp.h>
#include <stdint.h>
#include <stdio.h>
#include <sys/stat.h>
#include <string.h>
static void u32(FILE*f,uint32_t n){for(int i=0;i<4;i++)fputc((n>>(i*8))&255,f);}
static void u16(FILE*f,uint16_t n){fputc(n&255,f);fputc(n>>8,f);}
int main(int argc,char**argv){
 if(argc!=3)return 2;
 struct stat in,out;if(stat(argv[1],&in)||in.st_size>32*1024*1024)return 2;
 if(!stat(argv[2],&out)&&in.st_dev==out.st_dev&&in.st_ino==out.st_ino)return 2;
 xmp_context c=xmp_create_context();if(!c)return 1;
 if(xmp_load_module(c,argv[1])<0){xmp_free_context(c);return 3;}
 if(xmp_start_player(c,44100,0)<0){xmp_release_module(c);xmp_free_context(c);return 4;}
 FILE*f=fopen(argv[2],"wb");if(!f)return 1;
 fwrite("RIFF",1,4,f);u32(f,0);fwrite("WAVEfmt ",1,8,f);u32(f,16);u16(f,1);u16(f,2);u32(f,44100);u32(f,176400);u16(f,4);u16(f,16);fwrite("data",1,4,f);u32(f,0);
 uint32_t bytes=0;struct xmp_frame_info info;
 while(bytes<44100u*4*600 && xmp_play_frame(c)==0){
  xmp_get_frame_info(c,&info);if(info.loop_count>0)break;
  if(info.buffer_size<0||info.buffer_size>44100*4)break;
  if(fwrite(info.buffer,1,info.buffer_size,f)!=(size_t)info.buffer_size){fclose(f);return 1;}
  bytes+=info.buffer_size;
 }
 fseek(f,4,SEEK_SET);u32(f,36+bytes);fseek(f,40,SEEK_SET);u32(f,bytes);
 int ok=!ferror(f)&&bytes>0;fclose(f);xmp_end_player(c);xmp_release_module(c);xmp_free_context(c);return ok?0:5;
}
