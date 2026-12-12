#define main probe_cli
#include "probe_beam.c"
#undef main
int main(int argc,char **argv){
 if(argc!=2)return 2;
 FILE *f=fopen(argv[1],"rb");if(!f)return 1;
 if(fread(mem+0x10000,1,1024,f)!=1024){fclose(f);return 1;}fclose(f);
 unsigned pc=0x1000c;char s[256];
 while(pc<0x10092){unsigned len=m68k_disassemble(s,pc,M68K_CPU_TYPE_68000);printf("%06x %s\n",pc,s);if(!len)break;pc+=len;}
}
