// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// R5 Qualification Workload: matmul_dpas_bf16 (TI_OP_XMX_DPAS_BF16)
// OpenCL C reference kernel for Intel IGC (ocloc) across xe2 / xe2-b60 / xe3-ptl / xe3p-cri.

__attribute__((intel_reqd_sub_group_size(16)))
__kernel void matmul_dpas_bf16(
    __global const ushort *A,
    __global const ushort *B,
    __global float *C,
    const uint M,
    const uint N,
    const uint K)
{
    uint row = get_global_id(0);
    uint col = get_global_id(1);
    if (row >= M || col >= N) return;

    float acc = 0.0f;
    for (uint k = 0; k < K; k++) {
        uint a_bits = ((uint)A[row * K + k]) << 16;
        uint b_bits = ((uint)B[k * N + col]) << 16;
        acc += as_float(a_bits) * as_float(b_bits);
    }
    C[row * N + col] = acc;
}
