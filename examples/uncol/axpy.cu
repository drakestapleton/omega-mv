// SPDX-License-Identifier: LicenseRef-SRCL-1.3
#include <cuda_runtime.h>

__global__ void axpy(const float *a, const float *b, float *c, float alpha, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < n) {
        c[idx] = fmaf(alpha, a[idx], b[idx]);
    }
}
