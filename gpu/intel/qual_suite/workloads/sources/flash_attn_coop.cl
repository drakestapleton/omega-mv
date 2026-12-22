// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// R5 Qualification Workload: flash_attn_coop (TI_OP_FLASH_ATTN_COOP / TI_OP_SDPA_TILE)
// OpenCL C online-softmax causal attention kernel for Intel IGC (ocloc).

__attribute__((intel_reqd_sub_group_size(16)))
__kernel void flash_attn_coop(
    __global const float *q_buf,
    __global const float *k_buf,
    __global const float *v_buf,
    __global float *o_buf,
    const uint seq,
    const uint d)
{
    uint row = get_global_id(0);
    if (row >= seq || d > 64u) return;

    float inv_sd = 1.0f / sqrt((float)d);
    float mx = -1.0e30f;
    float denom = 0.0f;
    float outv[64];
    for (uint j = 0; j < d; j++) outv[j] = 0.0f;

    for (uint col = 0; col <= row; col++) {
        float dot = 0.0f;
        for (uint j = 0; j < d; j++) {
            dot = fma(q_buf[row * d + j], k_buf[col * d + j], dot);
        }
        float sc = dot * inv_sd;
        float nmx = fmax(mx, sc);
        float corr = exp(mx - nmx);
        float p = exp(sc - nmx);
        denom = denom * corr + p;
        for (uint j = 0; j < d; j++) {
            outv[j] = outv[j] * corr + p * v_buf[col * d + j];
        }
        mx = nmx;
    }
    for (uint j = 0; j < d; j++) {
        o_buf[row * d + j] = outv[j] / denom;
    }
}
