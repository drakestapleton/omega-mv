// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// R5 Qualification Workload: tsnc_mlp_decode (TI_OP_TSNC_MLP_DECODE)
// OpenCL C 3-layer MLP kernel (12 -> 32 -> 32 -> 9) for Intel IGC (ocloc).

__attribute__((intel_reqd_sub_group_size(16)))
__kernel void tsnc_mlp_decode(
    __global const float *net_w,
    __global const float *lat_in,
    __global float *out_buf,
    const uint n_pixels)
{
    uint gid = get_global_id(0);
    if (gid >= n_pixels) return;

    float x[12];
    for (uint i = 0; i < 12; i++) {
        x[i] = lat_in[gid * 12u + i];
    }
    float h0[32];
    for (uint r = 0; r < 32; r++) {
        float acc = net_w[384u + r];
        for (uint c = 0; c < 12; c++) {
            acc = fma(net_w[c * 32u + r], x[c], acc);
        }
        h0[r] = fmax(acc, 0.0f);
    }
    float h1[32];
    for (uint r = 0; r < 32; r++) {
        float acc = net_w[1440u + r];
        for (uint c = 0; c < 32; c++) {
            acc = fma(net_w[416u + c * 32u + r], h0[c], acc);
        }
        h1[r] = fmax(acc, 0.0f);
    }
    for (uint r = 0; r < 9; r++) {
        float acc = net_w[1760u + r];
        for (uint c = 0; c < 32; c++) {
            acc = fma(net_w[1472u + c * 9u + r], h1[c], acc);
        }
        out_buf[gid * 9u + r] = acc;
    }
}
