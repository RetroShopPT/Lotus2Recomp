/* Research-only 68000 loader trace. Not a native game runtime. */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include "m68k.h"
static unsigned char mem[1<<24];
unsigned int m68k_read_memory_8(unsigned int a){return mem[a&0xffffff];}
unsigned int m68k_read_memory_16(unsigned int a){return (m68k_read_memory_8(a)<<8)|m68k_read_memory_8(a+1);}
unsigned int m68k_read_memory_32(unsigned int a){return(m68k_read_memory_16(a)<<16)|m68k_read_memory_16(a+2);}
void m68k_write_memory_8(unsigned int a,unsigned int v){mem[a&0xffffff]=v;}
void m68k_write_memory_16(unsigned int a,unsigned int v){m68k_write_memory_8(a,v>>8);m68k_write_memory_8(a+1,v);}
void m68k_write_memory_32(unsigned int a,unsigned int v){m68k_write_memory_16(a,v>>16);m68k_write_memory_16(a+2,v);}
unsigned int m68k_read_disassembler_8(unsigned int a){return m68k_read_memory_8(a);}
unsigned int m68k_read_disassembler_16(unsigned int a){return m68k_read_memory_16(a);}
unsigned int m68k_read_disassembler_32(unsigned int a){return m68k_read_memory_32(a);}
int main(int argc,char**argv){
 if(argc!=3 && argc!=4){fprintf(stderr,"usage: probe_loader disk.adf private-memory.bin [--relocate]\n");return 2;}
 FILE*f=fopen(argv[1],"rb");if(!f){perror("ADF");return 1;}unsigned char boot[1024];if(fread(boot,1,sizeof boot,f)!=sizeof boot){fclose(f);return 1;}memcpy(mem+0x104,boot+0x46,0x4c);fseek(f,0xd3200,SEEK_SET);if(fread(mem+0x60000,1,0x7600,f)!=0x7600){fclose(f);return 1;}fclose(f);
 m68k_init();m68k_set_cpu_type(M68K_CPU_TYPE_68000);m68k_pulse_reset();m68k_set_reg(M68K_REG_SR,0x2700);m68k_set_reg(M68K_REG_A7,0x40000); /* Avoid packer scratch 0x772bd..0x7f000. */m68k_set_reg(M68K_REG_PC,0x60008);
 unsigned int stop_pc=argc==4 && !strcmp(argv[3],"--relocate") ? 0x1800 : 0x5f10c;
 unsigned int old=0,repeated=0,pc=0,n;
 unsigned int visits[0x100000]={0};
 for(n=0;n<3000000;n++){
  pc=m68k_get_reg(NULL,M68K_REG_PC);
  if(pc<0x100000)visits[pc]++;
  if((pc>=0x7f500 && pc<0x7f870 && visits[pc]==1) || pc==0x104 || pc==0x5f10c){
   char line[256];m68k_disassemble(line,pc,M68K_CPU_TYPE_68000);
   printf("%u %06x %-36s D0=%08x D7=%08x A0=%08x A1=%08x A2=%08x A6=%08x SP=%08x\n",n,pc,line,m68k_get_reg(NULL,M68K_REG_D0),m68k_get_reg(NULL,M68K_REG_D7),m68k_get_reg(NULL,M68K_REG_A0),m68k_get_reg(NULL,M68K_REG_A1),m68k_get_reg(NULL,M68K_REG_A2),m68k_get_reg(NULL,M68K_REG_A6),m68k_get_reg(NULL,M68K_REG_A7));
  }
  if(pc==stop_pc||pc==0)break;
  if(pc==old)repeated++;else repeated=0;
  if(repeated>1000)break;
  old=pc;m68k_execute(1);
 }
 printf("steps=%u pc=0x%06x handoff=%d\n",n,pc,pc==stop_pc);
 char text[256];m68k_disassemble(text,pc,M68K_CPU_TYPE_68000);puts(text);
 f=fopen(argv[2],"wb");if(!f){perror("dump");return 1;}fwrite(mem,1,0x100000,f);fclose(f);return 0;
}
