#include "ump.h"
#include <assert.h>
#include <limits.h>
#include <math.h>
#include <stdio.h>
#ifdef NDEBUG
#error Run the pacing tests with assertions enabled
#endif

int main(void)
{
    const double rates[] = { -1, 0, 23.976, 50, 59.94, 60, 75, 89.999, 90,
                             100, 119.88, 120, 144, 240, NAN, INFINITY };
    const unsigned n = (unsigned)(sizeof rates / sizeof rates[0]);
    unsigned cases = 0;
    for (unsigned i = 0; i < n; ++i) for (unsigned j = 0; j < n; ++j) {
        for (int flags = 0; flags < 4; ++flags) {
            double a = rates[i], b = rates[j];
            int expected = 0;
            if (isfinite(a) && isfinite(b) && a > 0 && b > 0) {
                double effective = a < b ? a : b;
                expected = flags == 1 && effective >= 90 ? 3 : 2;
            }
            assert(ump_drawable_depth(a, b, flags & 1, flags & 2) == expected);
            ++cases;
        }
    }
    const unsigned counts[] = {1, 2, 3, 99, 100, 101, 120, 239, 240, 241, UINT_MAX};
    for (unsigned i = 0; i < sizeof counts / sizeof counts[0]; ++i) {
        for (unsigned p = 1; p <= 100; ++p) {
            uint64_t rank = ((uint64_t)counts[i] * p + 99) / 100;
            assert(ump_percentile_index(counts[i], p) == rank - 1);
        }
    }
    assert(!ump_percentile_index(0, 99));
    assert(!ump_percentile_index(240, 0));
    assert(!ump_percentile_index(240, 101));
    const uint64_t values[] = {0, 1, 6, 9};
    const uint64_t high[] = {UINT64_MAX - 1, UINT64_MAX};
    assert(ump_median_sorted(values, 3) == 1);
    assert(ump_median_sorted(values, 4) == 3.5);
    assert(ump_median_sorted(high, 2) == (double)UINT64_MAX);
    assert(ump_median_sorted(values, 0) == 0);
    assert(ump_median_sorted(NULL, 4) == 0);
    printf("PASS %u depth decisions, 1100 ranks and median edge cases\n", cases);
    return 0;
}
