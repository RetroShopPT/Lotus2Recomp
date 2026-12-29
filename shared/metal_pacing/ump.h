/* Ultimate Metal Pacing 1.0. Shared by the RetroShopPT experimental ports.
 * Keep display policy separate from the emulated clock and input sampling.
 * These pure functions have no platform or renderer dependency. */
#ifndef ULTIMATE_METAL_PACING_H
#define ULTIMATE_METAL_PACING_H

#include <float.h>
#include <stdint.h>

#ifdef __cplusplus
#define UMP_CONSTEXPR constexpr
#else
#define UMP_CONSTEXPR
#endif

/* Pass the display rate twice for an uncapped renderer. Zero tells the
 * caller to retain the host policy. The caller owns in-flight checks. */
static inline UMP_CONSTEXPR int ump_drawable_depth(double display_hz,
                                                    double requested_hz,
                                                    int sync, int low_latency)
{
    return !(display_hz > 0.0 && display_hz <= DBL_MAX &&
             requested_hz > 0.0 && requested_hz <= DBL_MAX) ? 0 :
           (sync && !low_latency && display_hz >= 90.0 && requested_hz >= 90.0 ? 3 : 2);
}

/* Zero-based nearest rank. Invalid input yields zero. Never index an
 * empty sample. Split the product to avoid overflow with large windows. */
static inline UMP_CONSTEXPR unsigned ump_percentile_index(unsigned count, unsigned pct)
{
    return !count || !pct || pct > 100 ? 0u :
           (count / 100u) * pct + ((count % 100u) * pct + 99u) / 100u - 1u;
}

/* Midpoint for even windows. Avoid an overflowing sum of integer ticks. */
static inline double ump_median_sorted(const uint64_t *a, unsigned count)
{
    if (!a || !count) return 0.0;
    return 0.5 * (double)a[(count - 1u) / 2u] + 0.5 * (double)a[count / 2u];
}

#undef UMP_CONSTEXPR
#endif
