/* CPU Lab C05: Original, public-domain-style synthetic 68000 micro-program.
 * No game assets, ROM images, system libraries or original game code.
 * This test deliberately uses the same Musashi API as the Lotus adapter.
 * It is NOT a cycle-accurate bus model or a hardware conformance suite. */
#include "m68k.h"
#include <assert.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define RAM_SIZE 65536u
#define DMA_REG 0x00dff096u
static uint8_t ram[RAM_SIZE];
static unsigned writes;
static uint64_t writes_hash;
static unsigned last_write;

static void raw16(unsigned addr, unsigned value)
{
    ram[(addr + 0) & 0xffffu] = (uint8_t)(value >> 8);
    ram[(addr + 1) & 0xffffu] = (uint8_t)value;
}
static void raw32(unsigned addr, unsigned value)
{
    raw16(addr, value >> 16);
    raw16(addr + 2, value);
}
unsigned int m68k_read_memory_8(unsigned int addr)
{
    if ((addr & 0xffffffu) == DMA_REG || (addr & 0xffffffu) == DMA_REG + 1) return 0;
    return ram[addr & 0xffffu];
}
unsigned int m68k_read_memory_16(unsigned int addr)
{
    return (m68k_read_memory_8(addr) << 8) | m68k_read_memory_8(addr + 1);
}
unsigned int m68k_read_memory_32(unsigned int addr)
{
    return (m68k_read_memory_16(addr) << 16) | m68k_read_memory_16(addr + 2);
}
void m68k_write_memory_8(unsigned int addr, unsigned int value)
{
    if ((addr & 0xffffffu) == DMA_REG || (addr & 0xffffffu) == DMA_REG + 1) {
        fputs("ERROR: unexpected byte MMIO write\n", stderr);
        abort();
    }
    ram[addr & 0xffffu] = (uint8_t)value;
}
void m68k_write_memory_16(unsigned int addr, unsigned int value)
{
    if ((addr & 0xffffffu) == DMA_REG) {
        last_write = value & 0xffffu;
        writes_hash = (writes_hash ^ last_write) * UINT64_C(1099511628211);
        writes++;
        return;
    }
    m68k_write_memory_8(addr, value >> 8);
    m68k_write_memory_8(addr + 1, value);
}
void m68k_write_memory_32(unsigned int addr, unsigned int value)
{
    m68k_write_memory_16(addr, value >> 16);
    m68k_write_memory_16(addr + 2, value);
}
unsigned int m68k_read_disassembler_8(unsigned int a) { return m68k_read_memory_8(a); }
unsigned int m68k_read_disassembler_16(unsigned int a) { return m68k_read_memory_16(a); }
unsigned int m68k_read_disassembler_32(unsigned int a) { return m68k_read_memory_32(a); }

static void setup(void)
{
    memset(ram, 0, sizeof ram);
    writes = last_write = 0;
    writes_hash = UINT64_C(1469598103934665603);
    raw32(0, 0x8000);          /* reset SP */
    raw32(4, 0x1000);          /* reset PC */
    raw32(27 * 4, 0x1100);    /* IRQ3 autovector */
    unsigned a = 0x1000;
#define WORD(value) do { raw16(a, (value)); a += 2; } while (0)
    WORD(0x46fc); WORD(0x2000);                     /* MOVE #$2000,SR */
    WORD(0x33fc); WORD(0x8200); WORD(0x00df); WORD(0xf096); /* MOVE.W #$8200,DMACON */
    WORD(0x7000);                                   /* MOVEQ #0,D0 */
    WORD(0x5240);                                   /* ADDQ.W #1,D0 */
    WORD(0x33c0); WORD(0x00df); WORD(0xf096);      /* MOVE.W D0,DMACON */
    WORD(0x4e71);                                   /* NOP */
    WORD(0x60f4);                                   /* BRA.S to ADDQ */
#undef WORD
    raw16(0x1100, 0x5241); /* ADDQ.W #1,D1 */
    raw16(0x1102, 0x4e73); /* RTE */
}
int main(int argc, char **argv)
{
    if (argc != 2) {
        fprintf(stderr, "usage: cpu_lab_synthetic_{musashi,moira} plain|irq|irqcycle:<0..65535>\n");
        return 2;
    }
    const int irq = !strcmp(argv[1], "irq");
    const int irq_cycle = !strncmp(argv[1], "irqcycle:", 9);
    unsigned target = 0;
    if (irq_cycle) {
        char *end = NULL;
        unsigned long parsed = strtoul(argv[1] + 9, &end, 10);
        if (end == argv[1] + 9 || *end != '\0' || parsed > 65535ul) return 2;
        target = (unsigned)parsed;
    } else if (!irq && strcmp(argv[1], "plain")) return 2;
    setup();
    m68k_init();
    m68k_set_cpu_type(M68K_CPU_TYPE_68000);
    m68k_pulse_reset();
    m68k_set_reg(M68K_REG_D1, 0);
    /* Musashi initially spends one execute() call on CPU reset timing,
       whereas Moira reset() fills the prefetch immediately. Synchronize at
       the first *executed* instruction rather than comparing reset API calls. */
    unsigned init_steps = 0;
    while (m68k_get_reg(NULL, M68K_REG_PC) != 0x1004 ||
           m68k_get_reg(NULL, M68K_REG_SR) != 0x2000) {
        if (++init_steps > 4 || m68k_execute(1) <= 0) {
            fprintf(stderr, "Failed to reach synthetic starting PC/SR\n");
            return 1;
        }
    }
    uint64_t host_cycles = 0;
    int asserted = 0, accepted = 0;
    unsigned entry_pc = 0;
    for (unsigned i = 0; i < 80; i++) {
        if (irq && i == 8) m68k_set_irq(3);
        if (irq && i == 11) m68k_set_irq(0);
        if (irq_cycle && !asserted && host_cycles >= target) {
            m68k_set_irq(3);
            asserted = 1;
            printf("IRQ_ASSERT step=%u cycle=%llu pc=%06x\n", i,
                   (unsigned long long)host_cycles, m68k_get_reg(NULL,M68K_REG_PC));
        }
        const unsigned before = writes;
        const int cycles = m68k_execute(1);
        if (cycles <= 0) {
            fprintf(stderr, "CPU stopped at step %u (cycles %d) pc=%06x sr=%04x sp=%06x d1=%08x writes=%u\n", i, cycles,
                    m68k_get_reg(NULL,M68K_REG_PC),m68k_get_reg(NULL,M68K_REG_SR),
                    m68k_get_reg(NULL,M68K_REG_A7),m68k_get_reg(NULL,M68K_REG_D1),writes);
            return 1;
        }
        host_cycles += (unsigned)cycles;
        unsigned sp = m68k_get_reg(NULL, M68K_REG_A7);
        if (irq_cycle && asserted && !accepted && sp == 0x7ffau) {
            accepted = 1;
            entry_pc = (m68k_read_memory_16(0x7ffc) << 16) |
                       m68k_read_memory_16(0x7ffe);
            printf("IRQ_ENTRY step=%u cycle=%llu savedpc=%06x pc=%06x\n", i,
                   (unsigned long long)host_cycles, entry_pc,
                   m68k_get_reg(NULL,M68K_REG_PC));
            m68k_set_irq(0);
        }
        unsigned saved_pc = sp == 0x7ffau ?
            (unsigned)((m68k_read_memory_16(0x7ffc) << 16) | m68k_read_memory_16(0x7ffe)) : 0;
        printf("STEP %u pc=%06x sr=%04x d0=%08x d1=%08x sp=%06x cycles=%d newwrites=%u last=%04x savedpc=%06x\n",
            i, m68k_get_reg(NULL, M68K_REG_PC),
            m68k_get_reg(NULL, M68K_REG_SR),
            m68k_get_reg(NULL, M68K_REG_D0),
            m68k_get_reg(NULL, M68K_REG_D1),
            m68k_get_reg(NULL, M68K_REG_A7),
            cycles, writes - before, last_write, saved_pc);
    }
    printf("RESULT writes=%u hash=%016llx d0=%08x d1=%08x\n",
        writes, (unsigned long long)writes_hash,
        m68k_get_reg(NULL, M68K_REG_D0), m68k_get_reg(NULL, M68K_REG_D1));
    if (irq_cycle && (!asserted || !accepted)) {
        fprintf(stderr, "IRQ cycle scenario not accepted target=%u asserted=%d accepted=%d\n", target, asserted, accepted);
        return 1;
    }
    assert(writes > 0);
    return 0;
}
