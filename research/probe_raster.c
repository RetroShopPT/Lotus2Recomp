/* Research-only 68000 loader trace. Not a native game runtime. */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <sys/stat.h>
#include "m68k.h"
#include "beam_clock.h"
#include "copper_model.h"
#include "cia_input.h"
#include "ocs_snapshot.h"
#include "blitter_area.h"
#include "joystick_model.h"
#include "raster_probe.h"
static unsigned char mem[1<<24];
static unsigned char disk[901120];
static BeamClock beam;
static unsigned beam_enabled,copper_enabled;
static CopperModel copper;
static unsigned blitter_enabled,blit_failed,menu_script,game_script;
static unsigned drive_script,drive_fire_only,raster_enabled;
static RasterProbe raster;
static unsigned joy_port[2];
static uint64_t joy_reads[2][16],drive_fire_reads,drive_input_frames;
static uint64_t last_drive_frame=UINT64_MAX;
static uint64_t menu_fire_frame=UINT64_MAX,menu_entry_hits,game_fire_frame=UINT64_MAX,game_entry_hits;
static BlitArea blit_area;
#define blit_stats blit_area.stats
static FireInput fire_input;
static unsigned cia_input_enabled,fire_script;
static uint64_t fire_reads,second_wait_hits,second_wait_exits,fire_start_frame=UINT64_MAX;
static uint64_t irq_entries[8],wait_hits,wait_exits;
static unsigned prev_pc;
static uint16_t copper_rd(void *ctx,uint32_t a){(void)ctx;return (mem[a]<<8)|mem[a+1];}
static uint64_t reads[256], writes[256];
static unsigned in_custom(unsigned a) { return a >= 0xdff000 && a < 0xdff200; }
static unsigned raw8(unsigned a) { return mem[a & 0xffffff]; }
unsigned int m68k_read_memory_8(unsigned int a){
 a &= 0xffffff;
 if(cia_input_enabled && a==0xbfe001){
  fire_reads++;
  if(drive_script && copper.frame>=2260 && fire_input.fire[1])drive_fire_reads++;
  return ciaa_fire_read(&fire_input,raw8(a),raw8(0xbfe201));
 }
 if(beam_enabled && in_custom(a)){
  reads[(a-0xdff000)/2]++;
  if(drive_script && a>=0xdff00a && a<=0xdff00d){
   unsigned port=(a-0xdff00a)/2,flags=joy_port[port]&15;
   if(!(a&1))joy_reads[port][flags]++;
   uint16_t value=joydat_encode(flags);
   return (a&1)?value&255:value>>8;
  }
  if(copper_enabled){
   uint16_t value;
   if(copper_reg_read(&copper,(a-0xdff000)&0x1fe,&value)){
    if(blitter_enabled&&((a-0xdff000)&0x1fe)==2&&blit_stats.completed&&blit_stats.zero)value|=0x2000;
    return (a&1)?value&255:value>>8;
   }
  }
  if(a>=0xdff004 && a<=0xdff007){
   unsigned v=(a<0xdff006)?beam_vposr(&beam):beam_vhposr(&beam);
   return (a&1)?v&255:v>>8;
  }
 }
 return raw8(a);
}
unsigned int m68k_read_memory_16(unsigned int a){
 if(copper_enabled && (a==0xdff088||a==0xdff08a))copper_jump(&copper,(a-0xdff088)/2);
 return (m68k_read_memory_8(a)<<8)|m68k_read_memory_8(a+1);}
unsigned int m68k_read_memory_32(unsigned int a){return(m68k_read_memory_16(a)<<16)|m68k_read_memory_16(a+2);}
void m68k_write_memory_8(unsigned int a,unsigned int v){
 a &= 0xffffff;
 if(beam_enabled && in_custom(a)) writes[(a-0xdff000)/2]++;
 mem[a]=v;
}
void m68k_write_memory_16(unsigned int a,unsigned int v){
 m68k_write_memory_8(a,v>>8);m68k_write_memory_8(a+1,v);
 if(copper_enabled && in_custom(a) && !(a&1)){
  if(blitter_enabled&&a==0xdff072)blit_area_bwrite(&blit_area,copper.regs,copper.regs[0x72/2],(uint16_t)v);
  copper_reg_write(&copper,a-0xdff000,(uint16_t)v);
  if(blitter_enabled&&a==0xdff058){
   unsigned con0=copper.regs[0x40/2],con1=copper.regs[0x42/2];
   BlitResult rc=blit_area_execute(copper.regs,copper.dmacon,mem,CHIP_RAM_LIMIT,&blit_area);
   if(rc==BLIT_OK)copper.intreq|=0x0040; /* Immediate completion in this diagnostic subset. */
   else {blit_failed=rc;printf("unsupported_blit reason=%u con0=%04x con1=%04x size=%04x\n",rc,con0,con1,v&0xffff);}
  }
 }
}
void m68k_write_memory_32(unsigned int a,unsigned int v){m68k_write_memory_16(a,v>>16);m68k_write_memory_16(a+2,v);}
unsigned int m68k_read_disassembler_8(unsigned int a){return raw8(a);}
unsigned int m68k_read_disassembler_16(unsigned int a){return (raw8(a)<<8)|raw8(a+1);}
unsigned int m68k_read_disassembler_32(unsigned int a){return (raw8(a)<<24)|(raw8(a+1)<<16)|(raw8(a+2)<<8)|raw8(a+3);}
/* Snapshot current register state and RAM at an approximate end-of-display
   checkpoint. Not actual raster DMA or a time-accurate framebuffer. */
static unsigned frame_capture_enabled,captures,skipped_captures;
static uint64_t next_capture=120ULL*2*BEAM_HCLOCKS*BEAM_LINES+246ULL*2*BEAM_HCLOCKS;
static uint8_t frame_rgb[512*312*3];
static void capture_check(const char *prefix){
 if(!frame_capture_enabled||beam.cpu_cycles<next_capture||captures>=80)return;
 const uint64_t frame_cycles=2ULL*BEAM_HCLOCKS*BEAM_LINES;
 uint64_t frame=next_capture/frame_cycles;
 next_capture+=(drive_script&&frame>=2160&&frame<3120?30:120)*frame_cycles;
 OcsSnapshot s;
 if((copper.dmacon&0x0300)!=0x0300||!ocs_config(copper.regs,&s)||
    !ocs_render(&s,mem,CHIP_RAM_LIMIT,frame_rgb,sizeof frame_rgb,true)){skipped_captures++;return;}
 char path[1024];int k=snprintf(path,sizeof path,"%s.frame-%06llu.ppm",prefix,(unsigned long long)frame);
 if(k<0||(size_t)k>=sizeof path){skipped_captures++;return;}
 FILE *f=fopen(path,"wbx");if(!f){skipped_captures++;return;}
 size_t size=(size_t)s.width*s.height*3;
 int ok=fprintf(f,"P6\n%u %u\n255\n",s.width,s.height)>0&&fwrite(frame_rgb,1,size,f)==size;
 if(fclose(f)!=0)ok=0;
 if(!ok){skipped_captures++;return;}
 captures++;
 printf("frame_capture frame=%llu size=%ux%u planes=%u\n",(unsigned long long)frame,s.width,s.height,s.planes);
}
int main(int argc,char**argv){
 if(argc!=3 && argc!=4){fprintf(stderr,"usage: probe_loader disk.adf private-memory.bin [--relocate|--game-entry|--first-load|--trace-loads|--trace-beam|--trace-copper|--trace-copper-sr0|--trace-input-idle|--trace-input-fire|--trace-frames|--trace-blitter|--trace-menu|--trace-game|--trace-drive|--trace-drive-fire|--trace-raster]\n");return 2;}
 if(argc==4 && strcmp(argv[3],"--relocate") && strcmp(argv[3],"--game-entry") && strcmp(argv[3],"--first-load") && strcmp(argv[3],"--trace-loads") && strcmp(argv[3],"--trace-beam") && strcmp(argv[3],"--trace-copper") && strcmp(argv[3],"--trace-copper-sr0") && strcmp(argv[3],"--trace-input-idle") && strcmp(argv[3],"--trace-input-fire") && strcmp(argv[3],"--trace-frames") && strcmp(argv[3],"--trace-blitter") && strcmp(argv[3],"--trace-menu") && strcmp(argv[3],"--trace-game") && strcmp(argv[3],"--trace-drive") && strcmp(argv[3],"--trace-drive-fire") && strcmp(argv[3],"--trace-raster")){fprintf(stderr,"Unknown mode\n");return 2;}
 struct stat input_st,output_st;
 if(!stat(argv[1],&input_st) && !stat(argv[2],&output_st) && input_st.st_dev==output_st.st_dev && input_st.st_ino==output_st.st_ino){fprintf(stderr,"Refusing to overwrite input disk\n");return 2;}
 FILE*f=fopen(argv[1],"rb");if(!f){perror("ADF");return 1;}if(fread(disk,1,sizeof disk,f)!=sizeof disk){fclose(f);return 1;}if(fgetc(f)!=EOF){fclose(f);fprintf(stderr,"Expected standard 880 KiB ADF\n");return 2;}
 /* Restrict this prototype to the observed CPY boot path. Trainer variants
    have different boot paths and require separate investigation. */
 #define DISK32(a) (((unsigned int)disk[a]<<24)|((unsigned int)disk[(a)+1]<<16)|((unsigned int)disk[(a)+2]<<8)|disk[(a)+3])
 if(DISK32(0x14)!=0x7600 || DISK32(0x1c)!=0x60000 || DISK32(0x24)!=0xd3200 || DISK32(0x52)!=0x5f10c){fclose(f);fprintf(stderr,"Unsupported boot path; original disk left unchanged\n");return 2;}
 rewind(f);unsigned char boot[1024];if(fread(boot,1,sizeof boot,f)!=sizeof boot){fclose(f);return 1;}memcpy(mem+0x104,boot+0x46,0x4c);fseek(f,0xd3200,SEEK_SET);if(fread(mem+0x60000,1,0x7600,f)!=0x7600){fclose(f);return 1;}fclose(f);
 raster_enabled=argc==4 && !strcmp(argv[3],"--trace-raster");
 drive_fire_only=raster_enabled || (argc==4 && !strcmp(argv[3],"--trace-drive-fire"));
 drive_script=drive_fire_only || (argc==4 && !strcmp(argv[3],"--trace-drive"));
 game_script=drive_script || (argc==4 && !strcmp(argv[3],"--trace-game"));
 menu_script=game_script || (argc==4 && !strcmp(argv[3],"--trace-menu"));
 blitter_enabled=menu_script || (argc==4 && !strcmp(argv[3],"--trace-blitter"));
 frame_capture_enabled=blitter_enabled || (argc==4 && !strcmp(argv[3],"--trace-frames"));
 fire_script=frame_capture_enabled || (argc==4 && !strcmp(argv[3],"--trace-input-fire"));
 cia_input_enabled=fire_script || (argc==4 && !strcmp(argv[3],"--trace-input-idle"));
 int sr0=cia_input_enabled || (argc==4 && !strcmp(argv[3],"--trace-copper-sr0"));
 m68k_init();m68k_set_cpu_type(M68K_CPU_TYPE_68000);m68k_pulse_reset();m68k_set_reg(M68K_REG_SR,sr0?0x2000:0x2700);m68k_set_reg(M68K_REG_A7,0x40000); /* Avoid packer scratch 0x772bd..0x7f000. */m68k_set_reg(M68K_REG_PC,0x60008);
 copper_enabled=sr0 || (argc==4 && !strcmp(argv[3],"--trace-copper"));
 beam_enabled=copper_enabled || (argc==4 && !strcmp(argv[3],"--trace-beam"));
 int trace_loads=beam_enabled || (argc==4 && !strcmp(argv[3],"--trace-loads")); unsigned int load_count=0;
 unsigned int stop_pc=trace_loads ? 0xffffffff : argc==4 && !strcmp(argv[3],"--first-load") ? 0xbb6 : argc==4 && !strcmp(argv[3],"--relocate") ? 0x1800 : argc==4 && !strcmp(argv[3],"--game-entry") ? 0x727d8 : 0x5f10c;
 unsigned int old=0,repeated=0,pc=0,n;
 const char *reason="step_budget";
 const unsigned max_steps=game_script?100000000:menu_script?85000000:frame_capture_enabled?60000000:copper_enabled?30000000:beam_enabled?20000000:10000000;
 unsigned last_mask=sr0?0:7,mask_changes=0;
 uint64_t irq_observed[8]={0};
 printf("initial_sr=%04x\n",m68k_get_reg(NULL,M68K_REG_SR));
 if(raster_enabled){raster_begin(&raster,argv[2]);copper.write_observer=raster_observe_write;copper.observer_ctx=&raster;}
 for(n=0;n<max_steps;n++){
  pc=m68k_get_reg(NULL,M68K_REG_PC);
  if(blit_failed){reason="unsupported_blit";break;}
  if(drive_fire_only&&copper.frame>3120){reason="comparison_window";break;}
  if(copper_enabled){
   unsigned mask=(m68k_get_reg(NULL,M68K_REG_SR)>>8)&7;
   if(mask!=last_mask){
    if(mask_changes<50)printf("sr_mask_change step=%u pc=%06x prev=%06x old=%u new=%u\n",n,pc,prev_pc,last_mask,mask);
    mask_changes++;last_mask=mask;
   }
   for(unsigned i=1;i<=6;i++){
    unsigned v=m68k_read_disassembler_32((24+i)*4);
    if(v && pc==v && prev_pc!=v)irq_entries[i]++;
    if(v && pc==v+4 && mask==i && prev_pc!=v+4)irq_observed[i]++;
   }
   if(pc==0x20df18)wait_hits++;
   if(pc==0x20df54){
    second_wait_hits++;
    if(fire_script && fire_start_frame==UINT64_MAX){
     fire_start_frame=copper.frame+2;
     printf("fire_schedule frame=%llu duration=3\n",(unsigned long long)fire_start_frame);
    }
   }
   if(pc==0x20df5a&&prev_pc==0x20df58)second_wait_exits++;
   if(fire_script && fire_start_frame!=UINT64_MAX)
    fire_input.fire[1]=copper.frame>=fire_start_frame && copper.frame<fire_start_frame+3;
   if(menu_script&&pc==0x20dfcc&&menu_fire_frame==UINT64_MAX){
    menu_fire_frame=copper.frame+2;
    printf("menu_fire_schedule frame=%llu duration=3\n",(unsigned long long)menu_fire_frame);
   }
   if(menu_script&&menu_fire_frame!=UINT64_MAX&&copper.frame>=menu_fire_frame&&copper.frame<menu_fire_frame+3)fire_input.fire[1]=true;
   if(menu_script&&pc==0x20e254)menu_entry_hits++;
   if(game_script&&pc==0x20e302&&game_fire_frame==UINT64_MAX){
    unsigned a3=m68k_get_reg(NULL,M68K_REG_A3);
    unsigned selected=m68k_read_disassembler_16(a3+0x2daa);
    if(selected==7){
     game_fire_frame=copper.frame+150;
     printf("game_fire_schedule frame=%llu duration=3 menu_selection=%u\n",(unsigned long long)game_fire_frame,selected);
    }
   }
   if(game_script&&game_fire_frame!=UINT64_MAX&&copper.frame>=game_fire_frame&&copper.frame<game_fire_frame+3)fire_input.fire[1]=true;
   if(game_script&&pc==0x20e310)game_entry_hits++;
   if(drive_script&&game_entry_hits&&copper.frame>=2260){
    DriveInput in=drive_test_input(copper.frame);
    joy_port[1]=drive_fire_only?0:in.directions;
    fire_input.fire[1]=in.fire;
    if(last_drive_frame!=copper.frame){
     if(in.fire||joy_port[1])drive_input_frames++;
     if(copper.frame==2260||copper.frame==2370||copper.frame==2400||copper.frame==2490||copper.frame==2520||copper.frame==2720||copper.frame==2820||copper.frame==2920||copper.frame==3020)
      printf("drive_event frame=%llu joy1=%04x fire=%u\n",(unsigned long long)copper.frame,joydat_encode(joy_port[1]),in.fire);
     last_drive_frame=copper.frame;
    }
   }


   if(pc==0x20df1e&&prev_pc==0x20df1c)wait_exits++;
   prev_pc=pc;
   m68k_set_irq(copper_irq(&copper));
  }
  if(pc==stop_pc||pc==0){reason=pc==0?"null_pc":"handoff";break;}
  if(trace_loads && pc==0xbb6){
   unsigned int logical=m68k_get_reg(NULL,M68K_REG_D0),length=m68k_get_reg(NULL,M68K_REG_D1),dest=m68k_get_reg(NULL,M68K_REG_A0);
   unsigned int base=m68k_read_memory_32(0x100),offset=logical-base,sp=m68k_get_reg(NULL,M68K_REG_A7);
   if(logical<base || length>sizeof disk || offset>sizeof disk-length || dest>sizeof mem-length){fprintf(stderr,"out-of-bounds disk request\n");reason="invalid_disk_read";break;}
   printf("disk_read logical=%08x base=%08x offset=%08x length=%08x dest=%08x signature=%02x%02x\n",logical,base,offset,length,dest,length?disk[offset]:0,length>1?disk[offset+1]:0);
   memcpy(mem+dest,disk+offset,length);
   /* CPY service epilogue at 0xc72: A0 advances, D7=size, D0=0. */
   m68k_set_reg(M68K_REG_A0,dest+length);m68k_set_reg(M68K_REG_D7,length);m68k_set_reg(M68K_REG_D0,0);
   m68k_set_reg(M68K_REG_PC,m68k_read_memory_32(sp));m68k_set_reg(M68K_REG_A7,sp+4);
   if(++load_count>=128){reason="disk_limit";break;}continue;
  }
  /* Research-only: skip physical floppy motor / head homing services.
     These addresses are confirmed in this CPY loader and WHDLoad's reference.
     Not a replacement for Amiga hardware or disk emulation. */
  if((trace_loads || stop_pc==0x727d8 || stop_pc==0xbb6) && (pc==0xafe || pc==0xad6 || pc==0xb2e)) {
   unsigned int sp=m68k_get_reg(NULL,M68K_REG_A7);
   m68k_set_reg(M68K_REG_PC,m68k_read_memory_32(sp));
   m68k_set_reg(M68K_REG_A7,sp+4);continue;
  }
  if(pc==old)repeated++;else repeated=0;
  /* A DBRA self-loop is a real delay, not a hang. Experimental mode uses a bounded instruction budget. */
  if(!beam_enabled && repeated>1000){reason="repeated_pc";break;}
  old=pc;int cycles=m68k_execute(1);if(beam_enabled && cycles>0){
   beam_advance(&beam,(unsigned)cycles);
   if(raster_enabled)raster_copper_advance(&copper,&beam,copper_rd,NULL,&raster,mem);
   else if(copper_enabled)copper_advance(&copper,&beam,copper_rd,NULL);
   capture_check(argv[2]);
  }
 }
 printf("steps=%u pc=0x%06x handoff=%d disk_requests=%u\n",n,pc,pc==stop_pc,load_count);
 printf("stop_reason=%s\n",reason);
 if(raster_enabled)raster_finish(&raster);
 if(raster_enabled)printf("raster captures=%u skipped=%u ptr_writes=%llu advanced=%llu rendered=%llu invalid=%llu\n",raster.captures,raster.skipped,(unsigned long long)raster.dma.pointer_writes,(unsigned long long)raster.dma.lines_advanced,(unsigned long long)raster.dma.lines_rendered,(unsigned long long)raster.dma.invalid_lines);
 if(menu_script)printf("menu_entry_hits=%llu game_entry_hits=%llu\n",(unsigned long long)menu_entry_hits,(unsigned long long)game_entry_hits);
 if(drive_script){
  printf("drive_frames=%llu drive_fire_reads=%llu\n",(unsigned long long)drive_input_frames,(unsigned long long)drive_fire_reads);
  for(unsigned p=0;p<2;p++)for(unsigned j=0;j<16;j++)if(joy_reads[p][j])
   printf("joy_read port=%u flags=%x count=%llu\n",p,j,(unsigned long long)joy_reads[p][j]);
 }
 if(blitter_enabled)for(unsigned i=0;i<256;i++)if(blit_area.minterms[i])printf("minterm %02x count=%llu\n",i,(unsigned long long)blit_area.minterms[i]);
 if(blitter_enabled)printf("blitter completed=%llu copies=%llu clears=%llu fills=%llu masked=%llu words=%llu unsupported=%u zero=%u\n",(unsigned long long)blit_stats.completed,(unsigned long long)blit_stats.copies,(unsigned long long)blit_stats.clears,(unsigned long long)blit_stats.fills,(unsigned long long)blit_stats.masked,(unsigned long long)blit_stats.words,blit_failed,blit_stats.zero);
 if(beam_enabled){
  printf("beam_cycles=%llu vpos=%u hpos=%u\n",(unsigned long long)beam.cpu_cycles,beam_vpos(&beam),beam_hpos(&beam));
  for(unsigned i=0;i<256;i++)if(reads[i]||writes[i])
   printf("mmio reg=%03x read_bytes=%llu write_bytes=%llu\n",i*2,(unsigned long long)reads[i],(unsigned long long)writes[i]);
 }
 if(copper_enabled){
  printf("copper moves=%llu waits=%llu skips=%llu restarts=%llu requests=%llu blocked=%llu pc=%06x cop1=%06x intena=%04x intreq=%04x dmacon=%04x sr=%04x\n",(unsigned long long)copper.moves,(unsigned long long)copper.waits,(unsigned long long)copper.skips,(unsigned long long)copper.restarts,(unsigned long long)copper.copper_requests,(unsigned long long)copper.blocked,copper.pc,copper.coplc[0],copper.intena,copper.intreq,copper.dmacon,m68k_get_reg(NULL,M68K_REG_SR));
  printf("mask_changes=%u irq2_observed=%llu irq3_observed=%llu irq5_observed=%llu\n",mask_changes,(unsigned long long)irq_observed[2],(unsigned long long)irq_observed[3],(unsigned long long)irq_observed[5]);
  if(frame_capture_enabled)printf("captures=%u skipped_captures=%u\n",captures,skipped_captures);
  printf("cia_input=%u fire_script=%u fire_reads=%llu second_wait_hits=%llu second_wait_exits=%llu\n",cia_input_enabled,fire_script,(unsigned long long)fire_reads,(unsigned long long)second_wait_hits,(unsigned long long)second_wait_exits);
  printf("wait_hits=%llu wait_exits=%llu irq2_entries=%llu irq3_entries=%llu irq5_entries=%llu\n",(unsigned long long)wait_hits,(unsigned long long)wait_exits,(unsigned long long)irq_entries[2],(unsigned long long)irq_entries[3],(unsigned long long)irq_entries[5]);
 }
 char text[256];m68k_disassemble(text,pc,M68K_CPU_TYPE_68000);puts(text);
 printf("D0=%08x D1=%08x A0=%08x A3=%08x A4=%08x SP=%08x\n",m68k_get_reg(NULL,M68K_REG_D0),m68k_get_reg(NULL,M68K_REG_D1),m68k_get_reg(NULL,M68K_REG_A0),m68k_get_reg(NULL,M68K_REG_A3),m68k_get_reg(NULL,M68K_REG_A4),m68k_get_reg(NULL,M68K_REG_A7));
 f=fopen(argv[2],"wb");if(!f){perror("dump");return 1;}size_t dump_size=trace_loads ? sizeof mem : 0x100000;
 if(fwrite(mem,1,dump_size,f)!=dump_size){fclose(f);return 1;}if(fclose(f))return 1;return pc==stop_pc ? 0 : 3;
}
