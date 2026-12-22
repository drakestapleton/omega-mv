// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3 MI300X (gfx942) Batched attn256_prep_batch: QK RMSNorm + partial RoPE + BF16 KV cache write.
// Grid: (24, B), workgroup: 64 lanes.
// ABI (84 bytes): Q_gate(0:8), K_raw(8:8), V_raw(16:8), Q_w(24:8), K_w(32:8),
//                 rope(40:8), Q_out(48:8), K_cache(56:8), V_cache(64:8), cap(72:4), B(76:4), pad(80:4).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text

.macro pack_bf16_pair rlo, rhi, dst
    v_lshrrev_b32 v28, 16, \rlo
    v_and_b32 v28, 1, v28
    v_add_u32 v28, 0x7fff, v28
    v_add_u32 v28, \rlo, v28
    v_lshrrev_b32 v29, 16, v28
    v_lshrrev_b32 v28, 16, \rhi
    v_and_b32 v28, 1, v28
    v_add_u32 v28, 0x7fff, v28
    v_add_u32 v28, \rhi, v28
    v_and_b32 v28, 0xffff0000, v28
    v_or_b32 \dst, v28, v29
.endm

.macro rope_rot reg, cosr, sinr
    v_xor_b32 v28, 32, v1
    ds_bpermute_b32 v34, v28, \reg
    s_waitcnt lgkmcnt(0)
    v_cmp_gt_u32 vcc, 8, v0
    s_and_saveexec_b64 s[28:29], vcc
    v_xor_b32 v34, 0x80000000, v34
    s_mov_b64 exec, s[28:29]
    v_mul_f32 \reg, \cosr, \reg
    v_mul_f32 v34, \sinr, v34
    v_add_f32 \reg, v34, \reg
.endm

.p2align 8
.globl attn256_prep_batch
.type attn256_prep_batch,@function
attn256_prep_batch:
    s_load_dwordx4 s[4:7], s[0:1], 0x0      // s[4:5]=Q_gate, s[6:7]=K_raw
    s_load_dwordx4 s[8:11], s[0:1], 0x10    // s[8:9]=V_raw, s[10:11]=Q_w
    s_load_dwordx4 s[12:15], s[0:1], 0x20   // s[12:13]=K_w, s[14:15]=rope
    s_load_dwordx4 s[16:19], s[0:1], 0x30   // s[16:17]=Q_out, s[18:19]=K_cache
    s_load_dwordx2 s[20:21], s[0:1], 0x40   // s[20:21]=V_cache
    s_load_dwordx2 s[22:23], s[0:1], 0x48   // s22=cap, s23=B
    s_waitcnt lgkmcnt(0)

    s_cmp_ge_u32 s2, 24
    s_cbranch_scc1 .Ldone
    s_cmp_ge_u32 s3, s23
    s_cbranch_scc1 .Ldone
    s_cmp_ge_u32 s3, s22
    s_cbranch_scc1 .Ldone

    // rope_row = rope + s3 * 256
    s_lshl_b32 s24, s3, 8
    s_add_u32 s14, s14, s24
    s_addc_u32 s15, s15, 0

    // Q_gate ptr = Q_gate + s3 * 49152 (0xc000) + s2 * 2048
    s_mov_b32 s24, 0xc000
    s_mul_i32 s25, s3, s24
    s_mul_hi_u32 s26, s3, s24
    s_lshl_b32 s27, s2, 11
    s_add_u32 s25, s25, s27
    s_addc_u32 s26, s26, 0
    s_add_u32 s4, s4, s25
    s_addc_u32 s5, s5, s26

    // Q_out ptr = Q_out + s3 * 24576 (0x6000) + s2 * 1024
    s_mov_b32 s24, 0x6000
    s_mul_i32 s25, s3, s24
    s_mul_hi_u32 s26, s3, s24
    s_lshl_b32 s27, s2, 10
    s_add_u32 s25, s25, s27
    s_addc_u32 s26, s26, 0
    s_add_u32 s16, s16, s25
    s_addc_u32 s17, s17, s26

    v_and_b32 v0, 0x3ff, v0
    v_lshlrev_b32 v1, 2, v0                 // lane * 4
    v_lshlrev_b32 v2, 4, v0                 // lane * 16

    // Load Q (4 floats) and Q_w (4 floats)
    global_load_dwordx4 v[8:11], v2, s[4:5]
    global_load_dwordx4 v[12:15], v2, s[10:11]
    s_waitcnt vmcnt(0)

    // RMSNorm(Q) with zero-centered (1 + Q_w)
    v_mov_b32 v16, 0
    v_fmac_f32 v16, v8, v8
    v_fmac_f32 v16, v9, v9
    v_fmac_f32 v16, v10, v10
    v_fmac_f32 v16, v11, v11

    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:8 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:4 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:2 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:1 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_readlane_b32 s24, v16, 15
    v_readlane_b32 s25, v16, 31
    v_readlane_b32 s26, v16, 47
    v_readlane_b32 s27, v16, 63
    v_mov_b32 v17, s24
    v_mov_b32 v28, s25
    v_add_f32 v17, v17, v28
    v_mov_b32 v28, s26
    v_mov_b32 v29, s27
    v_add_f32 v28, v28, v29
    v_add_f32 v16, v17, v28

    v_mul_f32 v16, 0x3b800000, v16          // /256
    v_add_f32 v16, 0x358637bd, v16          // +1e-6
    v_rsq_f32 v16, v16
    s_nop 0
    v_add_f32 v12, 1.0, v12
    v_mul_f32 v8, v16, v8
    v_mul_f32 v8, v12, v8
    v_add_f32 v13, 1.0, v13
    v_mul_f32 v9, v16, v9
    v_mul_f32 v9, v13, v9
    v_add_f32 v14, 1.0, v14
    v_mul_f32 v10, v16, v10
    v_mul_f32 v10, v14, v10
    v_add_f32 v15, 1.0, v15
    v_mul_f32 v11, v16, v11
    v_mul_f32 v11, v15, v11

    // Partial RoPE on first 64 dims (lanes 0..15)
    v_cmp_gt_u32 vcc, 16, v0
    s_and_saveexec_b64 s[30:31], vcc
    v_and_b32 v30, 7, v0
    v_lshlrev_b32 v30, 4, v30
    global_load_dwordx4 v[18:21], v30, s[14:15]
    global_load_dwordx4 v[22:25], v30, s[14:15] offset:128
    s_waitcnt vmcnt(0)
    rope_rot v8, v18, v22
    rope_rot v9, v19, v23
    rope_rot v10, v20, v24
    rope_rot v11, v21, v25
    s_mov_b64 exec, s[30:31]

    global_store_dwordx4 v2, v[8:11], s[16:17]

    // KV heads (s2 < 4): K RMSNorm + RoPE + BF16 pack -> K_cache, V BF16 pack -> V_cache
    s_cmp_ge_u32 s2, 4
    s_cbranch_scc1 .Ldone

    // K_raw/V_raw ptr += s3 * 4096 (0x1000) + s2 * 1024
    s_lshl_b32 s24, s3, 12
    s_lshl_b32 s25, s2, 10
    s_add_u32 s24, s24, s25
    s_add_u32 s6, s6, s24
    s_addc_u32 s7, s7, 0
    s_add_u32 s8, s8, s24
    s_addc_u32 s9, s9, 0

    global_load_dwordx4 v[8:11], v2, s[6:7]
    global_load_dwordx4 v[12:15], v2, s[12:13]
    global_load_dwordx4 v[40:43], v2, s[8:9]
    s_waitcnt vmcnt(0)

    v_mov_b32 v16, 0
    v_fmac_f32 v16, v8, v8
    v_fmac_f32 v16, v9, v9
    v_fmac_f32 v16, v10, v10
    v_fmac_f32 v16, v11, v11

    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:8 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:4 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:2 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:1 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_readlane_b32 s24, v16, 15
    v_readlane_b32 s25, v16, 31
    v_readlane_b32 s26, v16, 47
    v_readlane_b32 s27, v16, 63
    v_mov_b32 v17, s24
    v_mov_b32 v28, s25
    v_add_f32 v17, v17, v28
    v_mov_b32 v28, s26
    v_mov_b32 v29, s27
    v_add_f32 v28, v28, v29
    v_add_f32 v16, v17, v28

    v_mul_f32 v16, 0x3b800000, v16
    v_add_f32 v16, 0x358637bd, v16
    v_rsq_f32 v16, v16
    s_nop 0
    v_add_f32 v12, 1.0, v12
    v_mul_f32 v8, v16, v8
    v_mul_f32 v8, v12, v8
    v_add_f32 v13, 1.0, v13
    v_mul_f32 v9, v16, v9
    v_mul_f32 v9, v13, v9
    v_add_f32 v14, 1.0, v14
    v_mul_f32 v10, v16, v10
    v_mul_f32 v10, v14, v10
    v_add_f32 v15, 1.0, v15
    v_mul_f32 v11, v16, v11
    v_mul_f32 v11, v15, v11

    // Partial RoPE on K (reuse cos/sin already in v[18:25] for lanes 0..15!)
    v_cmp_gt_u32 vcc, 16, v0
    s_and_saveexec_b64 s[30:31], vcc
    rope_rot v8, v18, v22
    rope_rot v9, v19, v23
    rope_rot v10, v20, v24
    rope_rot v11, v21, v25
    s_mov_b64 exec, s[30:31]

    // KV cache slot offset = (s2 * cap + s3) * 512
    s_mul_i32 s24, s2, s22
    s_mul_hi_u32 s25, s2, s22
    s_add_u32 s24, s24, s3
    s_addc_u32 s25, s25, 0
    s_lshr_b32 s26, s24, 23
    s_lshl_b32 s24, s24, 9
    s_lshl_b32 s25, s25, 9
    s_add_u32 s25, s25, s26

    s_add_u32 s18, s18, s24
    s_addc_u32 s19, s19, s25
    s_add_u32 s20, s20, s24
    s_addc_u32 s21, s21, s25

    v_lshlrev_b32 v3, 3, v0                 // lane * 8 (4 BF16)
    pack_bf16_pair v8, v9, v36
    pack_bf16_pair v10, v11, v37
    global_store_dwordx2 v3, v[36:37], s[18:19]

    pack_bf16_pair v40, v41, v38
    pack_bf16_pair v42, v43, v39
    global_store_dwordx2 v3, v[38:39], s[20:21]
.Ldone:
    s_endpgm
