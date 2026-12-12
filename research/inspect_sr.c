#define main probe_cli
#include "probe_beam.c"
#undef main
int main(int argc,char **argv){
 if(argc!=2)return 2;
 FILE *f=fopen(argv[1],"rb");if(!f)return 1;
 if(fread(mem,1,sizeof mem,f)!=sizeof mem){fclose(f);return 1;}fclose(f);
 unsigned ranges[][2]={{0x20d280,0x20d2b0},{0x20f762,0x20f890},{0x5f10c,0x5f168},{0x1800,0x1890},{0x727d8,0x72870}};
 char s[256];
 for(unsigned i=0;i<sizeof ranges/sizeof ranges[0];i++){
  unsigned pc=ranges[i][0];printf("range %x\n",pc);
  while(pc<ranges[i][1]){unsigned len=m68k_disassemble(s,pc,M68K_CPU_TYPE_68000);printf("%06x %s\n",pc,s);if(!len)break;pc+=len;}
 }
}
