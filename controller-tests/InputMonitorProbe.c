/* Bounded local diagnostic. No game, feature requests or raw input logging.
 * The 50/60 Hz clock is a stand-in for the host, never a USB polling claim. */
#include "classic_hid.h"
#include <CoreFoundation/CoreFoundation.h>
#include <stdio.h>
#include <string.h>
#include <time.h>

static void run_for(uint64_t until) {
    for (;;) {
        const uint64_t now = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
        if (now >= until) return;
        const double seconds = (double)(until-now) / 1e9;
        CFRunLoopRunInMode(kCFRunLoopDefaultMode, seconds, false);
    }
}
static int measure(unsigned hz) {
    if (!classic_hid_open()) {
        fputs("UNAVAILABLE: the non-exclusive HID manager could not open.\n", stderr);
        return 2;
    }
    run_for(clock_gettime_nsec_np(CLOCK_UPTIME_RAW) + UINT64_C(750000000));
    const unsigned found = classic_hid_count();
    printf("Classic HID endpoints: %u\n",found);
    if (!found) {
        puts("NOT RUN: no joystick or gamepad detected. No timing data.");
        classic_hid_close();
        return 3;
    }
    uint64_t ids[2] = {classic_hid_connection_id(0),classic_hid_connection_id(1)};
    const unsigned selected = found > 1 ? 2 : 1;
    printf("For 10 seconds, press and release buttons on each of the first %u devices. Host target %u Hz.\n",selected,hz);
    fflush(stdout);
    classic_hid_trace_reset();
    classic_hid_trace_frame(ids[0],ids[1]);
    const uint64_t start = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    const uint64_t second = UINT64_C(1000000000);
    uint64_t steps = 0, skipped = 0;
    for (uint64_t i=1;i<=10*hz;i++) {
        const uint64_t deadline = start + i*second/hz;
        const uint64_t now = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
        if (now >= deadline) { ++skipped; continue; }
        run_for(deadline);
        classic_hid_trace_frame(ids[0],ids[1]);
        ++steps;
    }
    classic_hid_trace_frame(0,0);
    printf("Host samples %llu, skipped deadlines %llu\n",(unsigned long long)steps,(unsigned long long)skipped);
    int result = 0;
    for (unsigned i=0;i<selected;i++) {
        ClassicHIDSnapshot info;
        if (!classic_hid_trace_read(ids[i],&info)) {
            printf("P%u disconnected. No replacement selected.\n",i+1);
            result = 4;
            continue;
        }
        printf("P%u observed axes %u/2, timing samples %u, superseded %llu, discarded %llu\n",
               i+1,!!(info.axes & 1u)+!!(info.axes & 2u),info.count,
               (unsigned long long)info.superseded,(unsigned long long)info.discarded);
        if (!info.count) {
            puts("NOT RUN: no sampled digital changes.");
            result = 4;
        } else {
            printf("Callback to host sample in ms: median %.3f, p95 %.3f, maximum %.3f\n",
                   info.median_ms,info.p95_ms,info.maximum_ms);
        }
    }
    classic_hid_close();
    return result;
}
int main(int argc,char **argv) {
    if (argc==1) { classic_hid_self_test(); return 0; }
    if (argc==2 && !strcmp(argv[1],"--live-50")) return measure(50);
    if (argc==2 && !strcmp(argv[1],"--live-60")) return measure(60);
    fputs("Usage: check-input-monitor.sh [--live-50|--live-60]\n",stderr);
    return 1;
}
