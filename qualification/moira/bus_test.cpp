#include <cassert>
#include <cstdint>
#include <cstdio>
static uint8_t ram[65536];
extern "C" unsigned m68k_read_memory_8(unsigned a){return ram[a&65535];}
extern "C" unsigned m68k_read_memory_16(unsigned a){return (m68k_read_memory_8(a)<<8)|m68k_read_memory_8(a+1);}
extern "C" void m68k_write_memory_8(unsigned a,unsigned v){ram[a&65535]=v;}
extern "C" void m68k_write_memory_16(unsigned a,unsigned v){m68k_write_memory_8(a,v>>8);m68k_write_memory_8(a+1,v);}
extern "C" void lotus_moira_reset(),lotus_moira_jump(uint32_t),lotus_moira_irq(unsigned);
extern "C" uint32_t lotus_moira_pc(),lotus_moira_d(unsigned);
extern "C" int64_t lotus_moira_step();
extern "C" uint16_t lotus_moira_sr();
extern "C" uint64_t lotus_moira_clock();
int main(){m68k_write_memory_16(2,0x8000);m68k_write_memory_16(6,0x400);m68k_write_memory_16(0x400,0x7005);m68k_write_memory_16(0x402,0x7203);m68k_write_memory_16(0x404,0xd081);m68k_write_memory_16(0x406,0x4e71);lotus_moira_reset();lotus_moira_irq(0);uint64_t t=lotus_moira_clock();assert(lotus_moira_pc()==0x400);assert(lotus_moira_step()>0);assert(lotus_moira_d(0)==5);assert(lotus_moira_step()>0);assert(lotus_moira_step()>0);assert(lotus_moira_d(0)==8);assert(lotus_moira_clock()>t);assert((lotus_moira_sr()&0x2000)!=0);lotus_moira_jump(0x400);assert(lotus_moira_step()>0);assert(lotus_moira_d(0)==5);puts("PASS Moira C ABI reset, bus, arithmetic and prefetch redirect");}
