/* Standalone Faithful + NC13 input test. No disk, game or captured data.
 * The guest samples both physical ports in its autovectored IRQ3 handler. */
#include "faithful_bridge.h"
#include "cia_input.h"
#include "joystick_model.h"
#include <assert.h>
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static unsigned guard, irq, writes, reads, buttons[2];
static uint16_t ram[4096];

static NeoBusReply respond(void *ctx, const NeoBusCycle *cycle, uint64_t tick) {
    (void)ctx;
    (void)tick;
    ++guard;
    const NeoBusRequest *r = &cycle->request;
    if (r->kind == NEO_BUS_IACK) {
        assert(r->irq_level == 3 && reads == 3 * irq);
        ++irq;
        return (NeoBusReply){NEO_REPLY_AUTO, 0, 0};
    }
    unsigned a = cycle->physical;
    if (a == 0xdff00a || a == 0xdff00c) {
        unsigned port = (a - 0xdff00a) / 2;
        assert(r->kind == NEO_BUS_READ && r->width == 2 && reads % 3 == port);
        ++reads;
        return (NeoBusReply){NEO_REPLY_ACK, joydat_encode(buttons[port] & 15), 0};
    }
    if (a == 0xbfe001) {
        assert(r->kind == NEO_BUS_READ && r->width == 1 && reads % 3 == 2);
        ++reads;
        FireInput in = {{(buttons[0] & 16) != 0, (buttons[1] & 16) != 0}};
        return (NeoBusReply){NEO_REPLY_ACK, ciaa_fire_read(&in, 0x25, 0x3f), 0};
    }
    assert(!(a & 1) && r->width == 2 && a < sizeof ram);
    if (r->kind == NEO_BUS_WRITE) {
        assert(a >= 0x17fa && a < 0x1800);
        ram[a/2] = r->value;
        ++writes;
        return (NeoBusReply){NEO_REPLY_ACK, 0, 0};
    }
    return (NeoBusReply){NEO_REPLY_ACK, ram[a/2], 0};
}

int main(int argc, char **argv) {
    if (argc != 3 || (strcmp(argv[1], "pal") && strcmp(argv[1], "ntsc"))) return 2;
    unsigned cap = (unsigned)atoi(argv[2]);
    if (cap < 1 || cap > 256) return 2;
    unsigned period = 4u * (!strcmp(argv[1], "pal") ? 141648 : 119210);
    Neo68kRuntime r = {0};
    r.cpu.pc = 0x200;
    r.cpu.ssp = 0x1800;
    r.cpu.sr = 0x2000;
    ram[0x100] = 0x5280; /* ADDQ.L #1,D0 */
    ram[0x101] = 0x60fc; /* BRA.S to ADDQ */
    ram[27*2+1] = 0x400;
    const uint16_t handler[] = {
        0x3239, 0x00df, 0xf00a, /* MOVE.W JOY0DAT,D1 */
        0x3439, 0x00df, 0xf00c, /* MOVE.W JOY1DAT,D2 */
        0x1639, 0x00bf, 0xe001, /* MOVE.B CIAA PRA,D3 */
        0x4e73                  /* RTE */
    };
    memcpy(&ram[0x200], handler, sizeof handler);
    assert(lotus_faithful_init(&r, respond));
    NeoGuestClock clock = {0, period};
    const Neo68kCpu *c = &lotus_faithful_runtime()->cpu;
    uint64_t retired = 0;
    unsigned exceptions = 0;
    for (unsigned field = 0; field < 2048; ++field) {
        if (!(field & 1)) {
            buttons[0] = (field >> 1) & 31;
            buttons[1] = field >> 6;
        }
        assert(lotus_faithful_irq(field & 1 ? 3 : 0));
        do {
            NeoBusCpuBatchResult b = lotus_faithful_batch(&clock, cap, &guard);
            assert(b.operations && b.operations <= cap && clock.now <= clock.next_event);
            if (b.status == NEO_BCPU_RETIRED) ++retired;
            else if (b.status == NEO_BCPU_EXCEPTED) {
                ++exceptions;
                assert(lotus_faithful_irq(0));
            } else assert(b.status == NEO_BCPU_PROGRESS || b.status == NEO_BCPU_EVENT);
        } while (clock.now < clock.next_event);
        clock.next_event += period;
        if (!(field & 1)) continue;
        assert(irq == field / 2 + 1 && writes == 3*irq && reads == 3*irq);
        assert(exceptions == 2*irq && !c->halted && c->ssp == r.cpu.ssp && c->sr == r.cpu.sr);
        assert((c->d[3] & 63) == 0x25);
        for (unsigned port = 0; port < 2; ++port) {
            unsigned pressed = !(c->d[3] & (0x40u << port));
            assert((joydat_decode(c->d[port+1]) | (pressed << 4)) == buttons[port]);
        }
    }
    assert(retired > 3*irq && c->d[0] == (retired - 3*irq + 1)/2);
    printf("%s pairs=%u reads=%u writes=%u retired=%"PRIu64" ticks=%"PRIu64"\n",
           argv[1], irq, reads, writes, retired, clock.now);
}
