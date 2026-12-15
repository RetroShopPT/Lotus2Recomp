/* Controller Engine Dev 12. One state per live connection, one serial owner.
 * The caller supplies both timestamps in nanoseconds from the same clock.
 * This measures digital callback-to-host-sample time only. */
#ifndef AMIGA_CE_INPUT_TRACE_H
#define AMIGA_CE_INPUT_TRACE_H
#include <stdint.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>

enum { CE_WINDOW = 128 };
#define CE_MAX_AGE_NS UINT64_C(1000000000)

typedef struct {
    uint64_t ticks[CE_WINDOW];
    uint64_t sampled_buttons, current_buttons, pending_ns;
    uint64_t superseded, discarded;
    uint32_t sampled_dpad, current_dpad;
    unsigned count, cursor, armed, pending;
} CEInputTrace;

typedef struct {
    double median_ms, p95_ms, maximum_ms;
    uint64_t superseded, discarded;
    unsigned count;
} CEInputStats;

static inline void ce_increment(uint64_t *value) {
    if (*value < UINT64_MAX) ++*value;
}
static inline void ce_trace_clear(CEInputTrace *t) {
    memset(t, 0, sizeof(*t));
}
/* Keep the last gameplay window available for paused inspection. */
static inline void ce_trace_interrupt(CEInputTrace *t) {
    if (t->pending) ce_increment(&t->discarded);
    t->pending = t->armed = 0;
}
static inline void ce_trace_change(CEInputTrace *t, uint64_t buttons, uint32_t dpad, uint64_t now_ns) {
    if (!t->armed || (buttons == t->current_buttons && dpad == t->current_dpad)) return;
    if (t->pending) ce_increment(&t->superseded);
    t->current_buttons = buttons;
    t->current_dpad = dpad;
    t->pending = buttons != t->sampled_buttons || dpad != t->sampled_dpad;
    if (!t->pending) {
        /* A complete press and release between samples is never a measured hit. */
        ce_increment(&t->superseded);
        return;
    }
    t->pending_ns = now_ns;
}
static inline void ce_trace_sample(CEInputTrace *t, uint64_t buttons, uint32_t dpad, uint64_t now_ns) {
    if (t->armed && t->pending) {
        if (buttons != t->current_buttons || dpad != t->current_dpad ||
            now_ns < t->pending_ns || now_ns - t->pending_ns > CE_MAX_AGE_NS) {
            ce_increment(&t->discarded);
        } else {
            t->ticks[t->cursor] = now_ns - t->pending_ns;
            t->cursor = (t->cursor + 1) % CE_WINDOW;
            if (t->count < CE_WINDOW) ++t->count;
        }
    }
    t->pending = 0;
    t->armed = 1;
    t->sampled_buttons = t->current_buttons = buttons;
    t->sampled_dpad = t->current_dpad = dpad;
}
static inline int ce_trace_compare(const void *a, const void *b) {
    uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
    return (x > y) - (x < y);
}
/* Copy and sort only on an explicit diagnostic snapshot, never on a frame. */
static inline CEInputStats ce_trace_read(const CEInputTrace *t) {
    CEInputStats out = {0};
    out.superseded = t->superseded;
    out.discarded = t->discarded;
    if (!t->count || t->count > CE_WINDOW) return out;
    uint64_t sorted[CE_WINDOW];
    const unsigned n = t->count;
    memcpy(sorted, t->ticks, n * sizeof(sorted[0]));
    qsort(sorted, n, sizeof(sorted[0]), ce_trace_compare);
    out.count = n;
    out.median_ms = ((double)sorted[(n - 1) / 2] + (double)sorted[n / 2]) / 2000000.0;
    out.p95_ms = (double)sorted[(95 * n + 99) / 100 - 1] / 1000000.0;
    out.maximum_ms = (double)sorted[n-1] / 1000000.0;
    return out;
}
#endif
