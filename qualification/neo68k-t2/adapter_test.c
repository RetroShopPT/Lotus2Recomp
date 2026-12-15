/* Synthetic profile and deadline tests. Use a fresh process for each
 * single-owner machine. No disk image, game instructions or private data. */
#include <assert.h>
#include "../../preview/lotus_preview.c"

int main(int argc, char **argv) {
    assert(argc == 2 && lotus_preview_neo68k_available());
    int t2 = !strcmp(argv[1], "t2");
    assert(t2 || !strcmp(argv[1], "rc1"));
    assert(t2 ? lotus_preview_select_t2() : lotus_preview_select_rc1());
    assert(!lotus_preview_t2_active() && !lotus_preview_neo68k_retired());
    assert(neo_open());
    opened = 1;
    assert(lotus_preview_t2_active() == t2);
    assert(cpu.strict_illegal == (t2 ? NEO_BCPU_PROFILE_TIMING_T2 :
                                     NEO_BCPU_PROFILE_CLASSIC_RC));
    assert(!lotus_preview_select_t2() && !lotus_preview_select_rc1());

    /* A synthetic word transfer at an exact Copper deadline. Before T2
     * only, the host already advanced its calendar inside the callback. */
    const uint64_t deadline = COPPER_TICK_CYCLES;
    clock_state.next_event = 4 * deadline;
    copper.next_tick = deadline;
    NeoBusCycle access = {.physical = 0x200,
        .request = {.kind=NEO_BUS_WRITE, .width=2, .value=0x5a87, .address=0x200}};
    assert(respond(NULL, &access, clock_state.next_event).kind == NEO_REPLY_ACK);
    assert(m68k_read_disassembler_16(0x200) == 0x5a87);
    assert(beam.cpu_cycles == deadline && audio_write_cycle == deadline);
    assert(copper.next_tick == (t2 ? deadline : 2 * deadline));
    assert(project_time(clock_state.next_event));
    assert(copper.next_tick == 2 * deadline);
    assert(project_time(clock_state.next_event) && copper.next_tick == 2 * deadline);
    assert(!project_time(clock_state.next_event - 1));
    puts(t2 ? "PASS Timing T2 deadline and profile lock" :
              "PASS Classic RC1 legacy deadline and profile lock");
    return 0;
}
