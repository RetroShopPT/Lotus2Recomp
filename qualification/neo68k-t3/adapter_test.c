/* Synthetic profile and deadline tests. Use a fresh process for each
 * single-owner machine. No disk image, game instructions or private data. */
#include <assert.h>
#include "../../preview/lotus_preview.c"

int main(int argc, char **argv) {
    assert(argc == 2 && lotus_preview_neo68k_available());
    int faithful = 0;
#ifdef LOTUS_FAITHFUL
    if (!strncmp(argv[1], "faithful-", 9)) {
        faithful = 1;
        argv[1] += 9;
    }
    assert(lotus_preview_select_faithful() && !lotus_preview_faithful_active());
#else
    assert(!lotus_preview_select_faithful());
#endif
    int fault = !strcmp(argv[1], "odd"), irq = !strcmp(argv[1], "irq");
    int t3 = fault || irq || !strcmp(argv[1], "t3");
    assert(t3 || !strcmp(argv[1], "rc1"));
    if (faithful) assert(t3);
    else assert(t3 ? lotus_preview_select_t3() : lotus_preview_select_rc1());
    assert(!lotus_preview_t3_active() && !lotus_preview_neo68k_retired());
    assert(neo_open());
    opened = 1;
    assert(lotus_preview_t3_active() == (t3 && !faithful));
    assert(lotus_preview_faithful_active() == faithful);
    assert(!lotus_preview_select_faithful());
    assert((active_runtime() != &cpu.runtime) == faithful);
    if (!faithful) assert(cpu.strict_illegal == (t3 ? NEO_BCPU_PROFILE_TIMING_T3 :
                                     NEO_BCPU_PROFILE_CLASSIC_RC));
    assert(!lotus_preview_select_t3() && !lotus_preview_select_rc1());

    if (fault || irq) {
        /* MOVE.W (A0)+,D0 with odd A0 or an IRQ3 from the host.
         * Both handlers mark D0 and loop. No private inputs are needed. */
        const unsigned pc = active_runtime()->cpu.pc, sp = active_runtime()->cpu.ssp;
        const unsigned handler = 0x1200;
        active_runtime()->cpu.a[0] = 0x1601;
        m68k_write_memory_16(pc, fault ? 0x3018 : 0x4e71);
        m68k_write_memory_16(pc + 2, 0x60fe);
        m68k_write_memory_32((fault ? 3 : 27) * 4, handler);
        m68k_write_memory_16(handler, 0x7001);
        m68k_write_memory_16(handler + 2, 0x60fe);
        if (irq) {
            copper.intena = 0x4020;
            copper.intreq = 0x20;
        }
        assert(neo_step(0, 0, 1) == 0 && exceptions == 1 && retired > 0);
        assert(active_runtime()->cpu.d[0] == 1 && active_runtime()->cpu.pc == handler + 2);
        assert(active_runtime()->cpu.ssp == sp - (fault ? 14 : 6));
        assert(active_runtime()->cpu.a[0] == (fault ? 0x1603u : 0x1601u));
        if (faithful) assert(cpu.identity == NULL && cpu.runtime.cpu.pc == 0);
        else assert(cpu.ex.vector == (fault ? 3 : 27));
        puts(fault ? "PASS T3 vector 3, seven-word frame and postincrement" :
                     "PASS T3 IRQ3 autovector, stack and handler");
        return 0;
    }

    /* A synthetic word transfer at an exact Copper deadline. Before T3
     * only, the host already advanced its calendar inside the callback. */
    const uint64_t deadline = COPPER_TICK_CYCLES;
    clock_state.next_event = 4 * deadline;
    copper.next_tick = deadline;
    NeoBusCycle access = {.physical = 0x200,
        .request = {.kind=NEO_BUS_WRITE, .width=2, .value=0x5a87, .address=0x200}};
    assert(respond(NULL, &access, clock_state.next_event).kind == NEO_REPLY_ACK);
    assert(m68k_read_disassembler_16(0x200) == 0x5a87);
    assert(beam.cpu_cycles == deadline && audio_write_cycle == deadline);
    assert(copper.next_tick == (t3 ? deadline : 2 * deadline));
    assert(project_time(clock_state.next_event));
    assert(copper.next_tick == 2 * deadline);
    assert(project_time(clock_state.next_event) && copper.next_tick == 2 * deadline);
    assert(!project_time(clock_state.next_event - 1));
    puts(t3 ? "PASS Timing T3 deadline and profile lock" :
              "PASS Classic RC1 legacy deadline and profile lock");
    return 0;
}
