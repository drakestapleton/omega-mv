// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3 MI300X (gfx942) Batched mlpsilu_batch: exact match with mlpsilu across B tokens.
// Grid: (272, B), workgroup: 64 lanes.
// ABI (32 bytes): gate(0:8), up(8:8), out(16:8), count(24:4), B(28:4).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text
.p2align 8
.globl mlpsilu_batch
.type mlpsilu_batch,@function
mlpsilu_batch:
    s_load_dwordx4 s[4:7], s[0:1], 0x0      // s[4:5]=gate, s[6:7]=up
    s_load_dwordx4 s[8:11], s[0:1], 0x10    // s[8:9]=out, s10=count, s11=B
    s_waitcnt lgkmcnt(0)

    s_cmp_ge_u32 s3, s11
    s_cbranch_scc1 .Ldone

    v_and_b32 v0, 0x3ff, v0
    v_mov_b32 v1, s2
    v_lshlrev_b32 v1, 6, v1
    v_add_u32 v1, v0, v1
    v_cmp_lt_u32 vcc, v1, s10
    s_and_saveexec_b64 s[26:27], vcc
    s_cbranch_execz .Ldone

    // token byte offset = s3 * count * 4
    s_mul_i32 s12, s3, s10
    s_mul_hi_u32 s13, s3, s10
    s_lshr_b32 s14, s12, 30
    s_lshl_b32 s12, s12, 2
    s_lshl_b32 s13, s13, 2
    s_add_u32 s13, s13, s14
    s_add_u32 s4, s4, s12
    s_addc_u32 s5, s5, s13
    s_add_u32 s6, s6, s12
    s_addc_u32 s7, s7, s13
    s_add_u32 s8, s8, s12
    s_addc_u32 s9, s9, s13

    v_lshlrev_b32 v2, 2, v1
    global_load_dword v8, v2, s[4:5]
    global_load_dword v9, v2, s[6:7]
    s_waitcnt vmcnt(0)

    v_and_b32 v10, 0x7fffffff, v8
    v_xor_b32 v10, 0x80000000, v10
    v_mul_f32 v10, 0x3fb8aa3b, v10
    v_exp_f32 v10, v10
    s_nop 0
    v_add_f32 v11, 1.0, v10
    v_rcp_f32 v11, v11
    v_lshrrev_b32 v12, 31, v8
    v_mov_b32 v13, 0
    v_cmp_gt_u32 vcc, v12, v13
    s_and_saveexec_b64 s[24:25], vcc
    v_mul_f32 v11, v10, v11
    s_mov_b64 exec, s[24:25]
    v_mul_f32 v8, v8, v11
    v_mul_f32 v8, v8, v9
    global_store_dword v2, v8, s[8:9]
.Ldone:
    s_endpgm
