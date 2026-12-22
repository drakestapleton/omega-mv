// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3v2 MI300X (gfx942) Single-Pass Register-Resident Fused BF16 Residual + RMSNorm5120.
// Keeps all 80 h_new floats/lane in VGPRs v[32:111] — eliminates Pass-2 h_new re-read and
// removes the store-to-load stall across all 128 calls/token!
// Supports batched rows (grid_x = B, grid_y = 1) for both decode (B=1) and prefill (B>1).
// ABI (44 bytes): h(0:8), delta(8:8), weight(16:8), h_new(24:8), y(32:8), rows(40:4).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text

.macro bf16_add_sq_reg hreg, dreg
    v_lshrrev_b32 v28, 16, \hreg
    v_and_b32 v28, 1, v28
    v_add_u32 v28, 0x7fff, v28
    v_add_u32 v28, \hreg, v28
    v_and_b32 \hreg, 0xffff0000, v28
    v_lshrrev_b32 v28, 16, \dreg
    v_and_b32 v28, 1, v28
    v_add_u32 v28, 0x7fff, v28
    v_add_u32 v28, \dreg, v28
    v_and_b32 \dreg, 0xffff0000, v28
    v_add_f32 \hreg, \hreg, \dreg
    v_lshrrev_b32 v28, 16, \hreg
    v_and_b32 v28, 1, v28
    v_add_u32 v28, 0x7fff, v28
    v_add_u32 v28, \hreg, v28
    v_and_b32 \hreg, 0xffff0000, v28
    v_fmac_f32 v16, \hreg, \hreg
.endm

.macro norm_chunk4 h0, h1, h2, h3, w0, w1, w2, w3
    v_mul_f32 \h0, v17, \h0
    v_add_f32 \w0, 1.0, \w0
    v_mul_f32 \h0, \w0, \h0
    v_mul_f32 \h1, v17, \h1
    v_add_f32 \w1, 1.0, \w1
    v_mul_f32 \h1, \w1, \h1
    v_mul_f32 \h2, v17, \h2
    v_add_f32 \w2, 1.0, \w2
    v_mul_f32 \h2, \w2, \h2
    v_mul_f32 \h3, v17, \h3
    v_add_f32 \w3, 1.0, \w3
    v_mul_f32 \h3, \w3, \h3
.endm

.p2align 8
.globl addnorm5120_e3
.type addnorm5120_e3,@function
addnorm5120_e3:
    s_load_dwordx4 s[4:7], s[0:1], 0x0      // s[4:5]=h, s[6:7]=delta
    s_load_dwordx4 s[8:11], s[0:1], 0x10    // s[8:9]=weight, s[10:11]=h_new
    s_load_dwordx2 s[12:13], s[0:1], 0x20   // s[12:13]=y
    s_load_dword s14, s[0:1], 0x28          // s14=rows
    s_waitcnt lgkmcnt(0)

    s_cmp_ge_u32 s2, s14
    s_cbranch_scc1 .Ldone

    s_mov_b32 s15, 0x5000
    s_mul_i32 s16, s2, s15
    s_mul_hi_u32 s17, s2, s15

    s_add_u32 s4, s4, s16
    s_addc_u32 s5, s5, s17
    s_add_u32 s6, s6, s16
    s_addc_u32 s7, s7, s17
    s_add_u32 s10, s10, s16
    s_addc_u32 s11, s11, s17
    s_add_u32 s12, s12, s16
    s_addc_u32 s13, s13, s17

    v_and_b32 v0, 0x3ff, v0
    v_lshlrev_b32 v1, 4, v0                 // lane * 16
    v_mov_b32 v16, 0

    // Load & BF16-add 5 blocks of 4096 B (20 dwordx4 = 80 floats/lane kept in v[32:111])
    .irp blk, 0, 1, 2, 3, 4
        .set base_v, 32 + \blk * 16
        global_load_dwordx4 v[base_v:base_v+3],     v1, s[4:5]
        global_load_dwordx4 v[2:5],                 v1, s[6:7]
        global_load_dwordx4 v[base_v+4:base_v+7],   v1, s[4:5] offset:1024
        global_load_dwordx4 v[6:9],                 v1, s[6:7] offset:1024
        global_load_dwordx4 v[base_v+8:base_v+11],  v1, s[4:5] offset:2048
        global_load_dwordx4 v[10:13],               v1, s[6:7] offset:2048
        global_load_dwordx4 v[base_v+12:base_v+15], v1, s[4:5] offset:3072
        global_load_dwordx4 v[20:23],               v1, s[6:7] offset:3072
        s_waitcnt vmcnt(0)

        bf16_add_sq_reg v[base_v+0], v2
        bf16_add_sq_reg v[base_v+1], v3
        bf16_add_sq_reg v[base_v+2], v4
        bf16_add_sq_reg v[base_v+3], v5
        global_store_dwordx4 v1, v[base_v:base_v+3], s[10:11]

        bf16_add_sq_reg v[base_v+4], v6
        bf16_add_sq_reg v[base_v+5], v7
        bf16_add_sq_reg v[base_v+6], v8
        bf16_add_sq_reg v[base_v+7], v9
        global_store_dwordx4 v1, v[base_v+4:base_v+7], s[10:11] offset:1024

        bf16_add_sq_reg v[base_v+8],  v10
        bf16_add_sq_reg v[base_v+9],  v11
        bf16_add_sq_reg v[base_v+10], v12
        bf16_add_sq_reg v[base_v+11], v13
        global_store_dwordx4 v1, v[base_v+8:base_v+11], s[10:11] offset:2048

        bf16_add_sq_reg v[base_v+12], v20
        bf16_add_sq_reg v[base_v+13], v21
        bf16_add_sq_reg v[base_v+14], v22
        bf16_add_sq_reg v[base_v+15], v23
        global_store_dwordx4 v1, v[base_v+12:base_v+15], s[10:11] offset:3072

        .if \blk < 4
            s_add_u32 s4, s4, 0x1000
            s_addc_u32 s5, s5, 0
            s_add_u32 s6, s6, 0x1000
            s_addc_u32 s7, s7, 0
            s_add_u32 s10, s10, 0x1000
            s_addc_u32 s11, s11, 0
        .endif
    .endr

    // Wave64 DPP sum of squares (overlaps in-flight h_new stores!)
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:8 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:4 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:2 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:1 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_readlane_b32 s20, v16, 15
    v_readlane_b32 s21, v16, 31
    v_readlane_b32 s22, v16, 47
    v_readlane_b32 s23, v16, 63
    v_mov_b32 v18, s20
    v_mov_b32 v19, s21
    v_add_f32 v18, v18, v19
    v_mov_b32 v19, s22
    v_mov_b32 v28, s23
    v_add_f32 v19, v19, v28
    v_add_f32 v16, v18, v19

    v_mul_f32 v16, 0x394ccccd, v16
    v_add_f32 v16, 0x358637bd, v16
    v_rsq_f32 v17, v16
    s_nop 0

    // Pass 2: load ONLY weight (h_new already hot in v[32:111]!), normalize & store y!
    .irp blk, 0, 1, 2, 3, 4
        .set base_v, 32 + \blk * 16
        global_load_dwordx4 v[2:5],   v1, s[8:9]
        global_load_dwordx4 v[6:9],   v1, s[8:9] offset:1024
        global_load_dwordx4 v[10:13], v1, s[8:9] offset:2048
        global_load_dwordx4 v[20:23], v1, s[8:9] offset:3072
        s_waitcnt vmcnt(0)

        norm_chunk4 v[base_v+0],  v[base_v+1],  v[base_v+2],  v[base_v+3],  v2,  v3,  v4,  v5
        global_store_dwordx4 v1, v[base_v:base_v+3], s[12:13]

        norm_chunk4 v[base_v+4],  v[base_v+5],  v[base_v+6],  v[base_v+7],  v6,  v7,  v8,  v9
        global_store_dwordx4 v1, v[base_v+4:base_v+7], s[12:13] offset:1024

        norm_chunk4 v[base_v+8],  v[base_v+9],  v[base_v+10], v[base_v+11], v10, v11, v12, v13
        global_store_dwordx4 v1, v[base_v+8:base_v+11], s[12:13] offset:2048

        norm_chunk4 v[base_v+12], v[base_v+13], v[base_v+14], v[base_v+15], v20, v21, v22, v23
        global_store_dwordx4 v1, v[base_v+12:base_v+15], s[12:13] offset:3072

        .if \blk < 4
            s_add_u32 s8, s8, 0x1000
            s_addc_u32 s9, s9, 0
            s_add_u32 s12, s12, 0x1000
            s_addc_u32 s13, s13, 0
        .endif
    .endr

.Ldone:
    s_endpgm
