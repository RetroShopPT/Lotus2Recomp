/* Standalone pixel equivalence and optional paired CPU benchmark. */
#define _POSIX_C_SOURCE 200809L
#include "lotus_scanline.h"
#include <assert.h>
#include <stdio.h>
#include <time.h>

static uint8_t ram[8192], actual[1922], reference[1922];
static uint32_t rng = 0x1627b895;
static uint32_t next(void) {
    rng ^= rng << 13;
    rng ^= rng >> 17;
    rng ^= rng << 5;
    return rng;
}

static void check(const OcsSnapshot *s, size_t size, size_t capacity) {
    for (unsigned neon = 0; neon <= 1; ++neon) {
        memset(reference, 0x53, sizeof reference);
        memset(actual, 0x53, sizeof actual);
        bool expected = ocs_render(s, ram, size, reference + 1, capacity, false);
        bool ok = lotus_render_scanline(s, ram, size, actual + 1, capacity, neon);
        assert(ok == expected && !memcmp(actual, reference, sizeof actual));
    }
}

static volatile unsigned sink;
static double now(void) {
    struct timespec t;
    assert(clock_gettime(CLOCK_MONOTONIC, &t) == 0);
    return t.tv_sec + t.tv_nsec / 1e9;
}
static double measure(OcsSnapshot s, bool fast) {
    const unsigned count = 20000;
    double start = now();
    for (unsigned i = 0; i < count; ++i) {
        s.palette[i & 31] = (uint16_t)(i & 4095);
        s.ptr[0] = (i & 127) * 40;
        bool ok = fast ? lotus_render_scanline(&s, ram, sizeof ram, actual, 960, true)
                       : ocs_render(&s, ram, sizeof ram, actual, 960, true);
        assert(ok);
        sink += actual[i % 960];
    }
    return (now() - start) * 1e9 / count;
}

int main(int argc, char **argv) {
    for (size_t i = 0; i < sizeof ram; ++i) ram[i] = (uint8_t)next();
    for (unsigned planes = 1; planes <= 5; ++planes) {
        OcsSnapshot s = {.width=320, .height=1, .planes=planes, .bytes_per_row=40};
        for (unsigned i = 0; i < 2048; ++i) {
            for (unsigned j = 0; j < 32; ++j) s.palette[j] = (uint16_t)next();
            for (unsigned p = 0; p < planes; ++p) {
                s.ptr[p] = next() % (sizeof ram - 80);
                s.stride[p] = 40;
            }
            check(&s, sizeof ram, 960);
        }
        check(&s, sizeof ram, 959);
        s.height = 2;
        check(&s, sizeof ram, 1920);
        s.height = 1;
        s.width = 304;
        s.bytes_per_row = 38;
        check(&s, sizeof ram, 960);
        s.width = 320;
        s.bytes_per_row = 40;
        s.ptr[planes-1] = sizeof ram - 40;
        check(&s, sizeof ram, 960);
        check(&s, sizeof ram - 1, 960);
        if (argc == 2 && !strcmp(argv[1], "--bench")) {
            for (unsigned i = 0; i < 8; ++i) {
                double a = measure(s, i & 1);
                double b = measure(s, !(i & 1));
                if (i) printf("planes=%u old_ns=%.2f new_ns=%.2f\n", planes, (i&1)?b:a, (i&1)?a:b);
            }
        }
    }
    puts("PASS 10240 random scanlines plus bounds, fallback and sentinel checks");
    return 0;
}
