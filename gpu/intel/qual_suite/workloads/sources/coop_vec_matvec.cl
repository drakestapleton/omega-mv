// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// R5 Qualification Workload: coop_vec_matvec (TI_OP_COOP_VEC_MATVEC)
// OpenCL C cooperative matrix-vector multiply + bias kernel for Intel IGC (ocloc).

__attribute__((intel_reqd_sub_group_size(16)))
__kernel void coop_vec_matvec(
    __global const float *mat_a,
    __global const float *vec_x,
    __global const float *vec_b,
    __global float *vec_y,
    const uint m,
    const uint k)
{
    uint r = get_global_id(0);
    if (r >= m) return;
    float acc = vec_b[r];
    for (uint c = 0; c < k; c++) {
        acc = fma(mat_a[c * m + r], vec_x[c], acc);
    }
    vec_y[r] = acc;
}
