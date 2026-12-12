/* Local research only: inspect user-provided dump, no embedded game data. */
#define main probe_cli
#include "probe_beam.c"
#undef main
int main(int argc,char **argv){
 if(argc!=2)return 2;
 FILE *f=fopen(argv[1],"rb");if(!f)return 1;
 if(fread(mem,1,sizeof mem,f)!=sizeof mem){fclose(f);return 1;}fclose(f);
 unsigned pc=0x20def0;
 char s[256];
 while(pc<0x20df50){unsigned len=m68k_disassemble(s,pc,M68K_CPU_TYPE_68000);printf("%06x %s\n",pc,s);if(!len)break;pc+=len;}
 for(unsigned i=24;i<=31;i++)printf("vector %u $%02x -> %08x\n",i,i*4,m68k_read_disassembler_32(i*4));
 printf("flag $20afd8=%04x\n",m68k_read_disassembler_16(0x20afd8));
 printf("INTENA last write=%04x INTREQ last write=%04x DMACON last write=%04x\n",m68k_read_disassembler_16(0xdff09a),m68k_read_disassembler_16(0xdff09c),m68k_read_disassembler_16(0xdff096));
 for(unsigned i=25;i<=31;i++){
  pc=m68k_read_disassembler_32(i*4);
  if(pc<0x100||pc>0x2fffff)continue;
  printf("vector %u handler:\n",i);
  unsigned end=pc+0x40;while(pc<end){unsigned len=m68k_disassemble(s,pc,M68K_CPU_TYPE_68000);printf("%06x %s\n",pc,s);if(!len||!strcmp(s,"rte"))break;pc+=len;}
 }
}
