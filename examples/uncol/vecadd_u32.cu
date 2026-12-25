// SPDX-License-Identifier: LicenseRef-SRCL-1.3
#include <stdint.h>

__global__ void vecadd_u32(const uint32_t *a, const uint32_t *b, uint32_t *c, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < n) {
        c[idx] = a[idx] + b[idx];
    }
}
