// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// R5 Qualification Workload: quant_int4_gemm (TI_OP_QUANT_INT4_GEMM)
// OpenCL C INT4 nibble-dequantized GEMM for Intel IGC (ocloc).

__attribute__((intel_reqd_sub_group_size(16)))
__kernel void quant_int4_gemm(
    __global const uint *q_w,
    __global const float *q_sc,
    __global const float *q_x,
    __global float *q_y,
    const uint M,
    const uint N,
    const uint K)
{
    uint r = get_global_id(0);
    uint c = get_global_id(1);
    if (r >= M || c >= N) return;

    float acc = 0.0f;
    float sc = q_sc[r];
    for (uint ki = 0; ki < K; ki++) {
        uint idx = r * K + ki;
        uint word = q_w[idx >> 3u];
        uint nib = (word >> ((idx & 7u) * 4u)) & 15u;
        float w = ((float)nib - 8.0f) * sc;
        acc = fma(w, q_x[ki * N + c], acc);
    }
    q_y[r * N + c] = acc;
}
