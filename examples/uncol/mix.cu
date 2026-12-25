// SPDX-License-Identifier: LicenseRef-SRCL-1.3
#include <stdint.h>

__device__ uint64_t helper(uint64_t x, uint64_t y) {
    uint64_t a = ((x * 3 + y) ^ (x >> 2));
    if (a > 100) {
        return a - 17;
    } else {
        return a + 5;
    }
}

__device__ uint64_t mix(uint64_t a, uint64_t b, uint64_t c) {
    uint64_t s = 0;
    for (uint64_t i = 0; i < c; i++) {
        s = s + helper(a + i, b ^ i);
    }
    return s;
}

int main(void) {
    return (int)(mix(7, 13, 10) & 255);
}
