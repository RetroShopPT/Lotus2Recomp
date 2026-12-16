// Experimental test-only adapter for the existing Lotus CPU API.
#include "Moira.h"
extern "C" {
#include "m68k.h"
}
class LotusMoira final : public moira::Moira {
public:
    LotusMoira(){setModel(moira::CPUModel::M68000);}
    moira::u8 read8(moira::u32 a) const override{return m68k_read_memory_8(a);}
    moira::u16 read16(moira::u32 a) const override{return m68k_read_memory_16(a);}
    moira::u32 read32(moira::u32 a) const override{return m68k_read_memory_32(a);}
    void write8(moira::u32 a,moira::u8 v) const override{m68k_write_memory_8(a,v);}
    void write16(moira::u32 a,moira::u16 v) const override{m68k_write_memory_16(a,v);}
    void write32(moira::u32 a,moira::u32 v) const override{m68k_write_memory_32(a,v);}
};
static LotusMoira cpu;
extern "C" {
void m68k_init(void){}
void m68k_set_cpu_type(unsigned int type){if(type!=M68K_CPU_TYPE_68000)std::abort();}
void m68k_pulse_reset(void){cpu.reset();}
void m68k_set_irq(unsigned int level){cpu.setIPL(level);}
int m68k_execute(int cycles){if(cycles!=1)std::abort();return int(cpu.execute());}
unsigned int m68k_get_reg(void*,m68k_register_t r){
 if(r>=M68K_REG_D0&&r<=M68K_REG_D7)return cpu.getD(r-M68K_REG_D0);
 if(r>=M68K_REG_A0&&r<=M68K_REG_A7)return cpu.getA(r-M68K_REG_A0);
 switch(r){case M68K_REG_PC:return cpu.getPC0();case M68K_REG_SR:return cpu.getSR();
 case M68K_REG_PPC:return cpu.getPrevPC0();case M68K_REG_IR:return cpu.getIRD();
 case M68K_REG_USP:return cpu.getUSP();case M68K_REG_ISP:return cpu.getISP();default:std::abort();}
}
void m68k_set_reg(m68k_register_t r,unsigned int v){
 if(r>=M68K_REG_D0&&r<=M68K_REG_D7){cpu.setD(r-M68K_REG_D0,v);return;}
 if(r>=M68K_REG_A0&&r<=M68K_REG_A7){cpu.setA(r-M68K_REG_A0,v);return;}
 switch(r){case M68K_REG_PC:cpu.jump(v);break;case M68K_REG_SR:cpu.setSR(v);break;default:std::abort();}
}
}
