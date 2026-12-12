#define main probe_cli
#include "probe_beam.c"
#undef main
int main(int argc,char **argv){
 if(argc!=2)return 2;
 FILE *f=fopen(argv[1],"rb");if(!f)return 1;
 if(fread(mem,1,sizeof mem,f)!=sizeof mem){fclose(f);return 1;}fclose(f);
 unsigned ranges[][2]={{0x20dfc0,0x20e060},{0x20f788,0x20f7b0},{0x211814,0x211878}};
 char s[256];
 for(unsigned i=0;i<sizeof ranges/sizeof ranges[0];i++){
  unsigned pc=ranges[i][0];printf("range %x\n",pc);
  while(pc<ranges[i][1]){unsigned len=m68k_disassemble(s,pc,M68K_CPU_TYPE_68000);printf("%06x %s\n",pc,s);if(!len)break;pc+=len;}
 }
}
