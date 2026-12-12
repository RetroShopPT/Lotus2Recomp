/* Integration test with original synthetic 68000 instructions, no game data. */
#define main probe_cli
#include "probe_beam.c"
#undef main
#include <assert.h>
int main(void) {
    const unsigned short code[]={
        0x2239,0x00df,0xf004, /* move.l $dff004.l,d1 */
        0x0281,0x0001,0xff00, /* andi.l #$1ff00,d1 */
        0x0c81,0x0001,0x0000, /* cmpi.l #$10000,d1 */
        0x66ec               /* bne.s back to start */
    };
    for(unsigned i=0;i<sizeof code/sizeof code[0];++i)
        m68k_write_memory_16(0x1000+i*2,code[i]);
    m68k_init();m68k_set_cpu_type(M68K_CPU_TYPE_68000);m68k_pulse_reset();
    m68k_set_reg(M68K_REG_SR,0x2700);
    m68k_set_reg(M68K_REG_A7,0x40000);
    m68k_set_reg(M68K_REG_PC,0x1000);
    beam_enabled=1;
    beam_advance(&beam, 2 * BEAM_HCLOCKS * 255);
    unsigned n;
    for(n=0;n<10000 && m68k_get_reg(NULL,M68K_REG_PC)!=0x1014;n++){
        int cycles=m68k_execute(1);
        assert(cycles>0);
        beam_advance(&beam,(unsigned)cycles);
    }
    assert(n<10000);
    assert(m68k_get_reg(NULL,M68K_REG_D1)==0x10000);
    assert(beam_vpos(&beam)==256);
    assert(reads[2]>0 && reads[3]>0);
    m68k_write_memory_16(0xdff180,0xabc);
    assert(writes[0xc0]==2);
    printf("PASS: synthetic 68000 beam wait escaped after %u instructions, line %u, %llu VPOSR/VHPOSR byte reads\\n",n,beam_vpos(&beam),(unsigned long long)(reads[2]+reads[3]));
}
