/* Host-side helper: interleave both DMG cores on one virtual link cable. */
#include <stdint.h>

void advance_pair(unsigned (*run)(void *), void *a, void *b,
                  uint64_t *cycles, uint64_t deadline)
{
    while (cycles[0] < deadline || cycles[1] < deadline) {
        unsigned i = cycles[1] < cycles[0];
        cycles[i] += run(i ? b : a);
    }
}
