// SPDX-License-Identifier: LicenseRef-SRCL-1.3
#include <stdint.h>

__device__ uint64_t gcd(uint64_t a, uint64_t b) {
    while (b != 0) {
        uint64_t t = a % b;
        a = b;
        b = t;
    }
    return a;
}

int main(void) {
    return (int)(gcd(1071, 462) & 255);
}
