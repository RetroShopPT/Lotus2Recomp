#include "Moira.h"
#include <cstdint>
using namespace moira;
extern "C" {
unsigned m68k_read_memory_8(unsigned); unsigned m68k_read_memory_16(unsigned); unsigned m68k_read_memory_32(unsigned);
void m68k_write_memory_8(unsigned,unsigned); void m68k_write_memory_16(unsigned,unsigned); void m68k_write_memory_32(unsigned,unsigned);
}
class LotusMoira final: public Moira {
public:
 LotusMoira(){setModel(CPUModel::M68000);}
 u8 read8(u32 a) const override{return m68k_read_memory_8(a&0xffffff);}
 u16 read16(u32 a) const override{return m68k_read_memory_16(a&0xffffff);}
 u32 read32(u32 a) const override{return (u32(read16(a))<<16)|read16(a+2);}
 void write8(u32 a,u8 v) const override{m68k_write_memory_8(a&0xffffff,v);}
 void write16(u32 a,u16 v) const override{m68k_write_memory_16(a&0xffffff,v);}
 void write32(u32 a,u32 v) const override{write16(a,v>>16);write16(a+2,v);}
};
static LotusMoira cpu;
extern "C" void lotus_moira_reset(){cpu.reset();}
extern "C" void lotus_moira_jump(uint32_t pc){cpu.jump(pc);}
extern "C" uint32_t lotus_moira_pc(){return cpu.getPC0();}
extern "C" void lotus_moira_irq(unsigned level){cpu.setIPL(level&7);}
extern "C" int64_t lotus_moira_step(){return cpu.execute();}
extern "C" uint16_t lotus_moira_sr(){return cpu.getSR();}
extern "C" uint32_t lotus_moira_usp(){return cpu.getUSP();}
extern "C" uint32_t lotus_moira_isp(){return cpu.getISP();}
extern "C" uint64_t lotus_moira_clock(){return static_cast<uint64_t>(cpu.getClock());}
extern "C" uint32_t lotus_moira_d(unsigned n){return cpu.getD(n&7);}
extern "C" uint32_t lotus_moira_a(unsigned n){return cpu.getA(n&7);}
extern "C" void lotus_moira_set_d(unsigned n,uint32_t v){cpu.setD(n&7,v);}
extern "C" void lotus_moira_set_a(unsigned n,uint32_t v){cpu.setA(n&7,v);}
extern "C" void lotus_moira_set_sr(uint16_t v){cpu.setSR(v);}
