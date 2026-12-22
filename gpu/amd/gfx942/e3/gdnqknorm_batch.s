// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3 MI300X (gfx942) Batched gdnqknorm_batch: exact match with gdnqknorm across B tokens.
// Grid: (32, B), workgroup: 64 lanes.
// input (co) stride = 40960 B/tok (10240 f32); output (qkn) stride = 16384 B/tok (4096 f32).
// ABI (20 bytes): input(0:8), output(8:8), B(16:4).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text

.macro bf16_rne_qk reg
    v_lshrrev_b32 v28, 16, \reg
    v_and_b32 v28, 1, v28
    v_add_u32 v28, 0x7fff, v28
    v_add_u32 v28, \reg, v28
    v_and_b32 \reg, 0xffff0000, v28
.endm

.p2align 8
.globl gdnqknorm_batch
.type gdnqknorm_batch,@function
gdnqknorm_batch:
    s_load_dwordx4 s[4:7], s[0:1], 0x0      // s[4:5]=input, s[6:7]=output
    s_load_dword s8, s[0:1], 0x10           // s8=B
    s_waitcnt lgkmcnt(0)

    s_cmp_ge_u32 s2, 32
    s_cbranch_scc1 .Ldone
    s_cmp_ge_u32 s3, s8
    s_cbranch_scc1 .Ldone

    // input += s3 * 40960 + s2 * 512
    s_mov_b32 s9, 0xa000
    s_mul_i32 s10, s3, s9
    s_mul_hi_u32 s11, s3, s9
    s_lshl_b32 s12, s2, 9
    s_add_u32 s10, s10, s12
    s_addc_u32 s11, s11, 0
    s_add_u32 s4, s4, s10
    s_addc_u32 s5, s5, s11

    // output += s3 * 16384 + s2 * 512
    s_mov_b32 s9, 0x4000
    s_mul_i32 s10, s3, s9
    s_mul_hi_u32 s11, s3, s9
    s_add_u32 s10, s10, s12
    s_addc_u32 s11, s11, 0
    s_add_u32 s6, s6, s10
    s_addc_u32 s7, s7, s11

    v_and_b32 v0, 0x3ff, v0
    v_lshlrev_b32 v1, 2, v0
    global_load_dword v8, v1, s[4:5]
    global_load_dword v9, v1, s[4:5] offset:256
    s_waitcnt vmcnt(0)

    v_mul_f32 v10, v8, v8
    bf16_rne_qk v10
    v_mul_f32 v11, v9, v9
    bf16_rne_qk v11
    v_add_f32 v16, v10, v11

    // Wave64 DPP sum
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:8 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:4 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:2 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:1 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_readlane_b32 s12, v16, 15
    v_readlane_b32 s13, v16, 31
    v_readlane_b32 s14, v16, 47
    v_readlane_b32 s15, v16, 63
    v_mov_b32 v17, s12
    v_mov_b32 v18, s13
    v_add_f32 v17, v17, v18
    v_mov_b32 v18, s14
    v_mov_b32 v19, s15
    v_add_f32 v18, v18, v19
    v_add_f32 v16, v17, v18

    bf16_rne_qk v16
    v_add_f32 v16, 0x35860000, v16
    bf16_rne_qk v16
    v_rsq_f32 v16, v16
    s_nop 0
    bf16_rne_qk v16

    v_mul_f32 v8, v16, v8
    bf16_rne_qk v8
    v_mul_f32 v9, v16, v9
    bf16_rne_qk v9

    // Q heads (s2 < 16) scaled by 1/sqrt(128) = 0x3db504f3
    s_cmp_lt_u32 s2, 16
    s_cbranch_scc0 .Lstore
    v_mul_f32 v8, 0x3db504f3, v8
    v_mul_f32 v9, 0x3db504f3, v9
.Lstore:
    global_store_dword v1, v8, s[6:7]
    global_store_dword v1, v9, s[6:7] offset:256
.Ldone:
    s_endpgm
