// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3 MI300X (gfx942) Causal Flash-Attention Prefill (single dispatch for all 24 heads x B tokens).
// Grid: (24, B), workgroup: 64 lanes (head_dim = 256, 4 floats/lane).
// For each (q_h=s2, t=s3), attends causally over p=0..t using exact online softmax,
// writing ao[t * 24576 + q_h * 1024 + 16*lane] directly (replaces part + merge).
// ABI (40 bytes): Q(0:8), K_cache(8:8), V_cache(16:8), ao(24:8), cap(32:4), B(36:4).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text
.p2align 8
.globl attn256_causal_prefill
.type attn256_causal_prefill,@function
attn256_causal_prefill:
    s_load_dwordx4 s[4:7], s[0:1], 0x0      // s[4:5]=Q, s[6:7]=K_cache
    s_load_dwordx4 s[8:11], s[0:1], 0x10    // s[8:9]=V_cache, s[10:11]=ao
    s_load_dwordx2 s[12:13], s[0:1], 0x20   // s12=cap, s13=B
    s_waitcnt lgkmcnt(0)

    s_cmp_ge_u32 s2, 24
    s_cbranch_scc1 .Ldone
    s_cmp_ge_u32 s3, s13
    s_cbranch_scc1 .Ldone

    // kv_h = q_h / 6 (exact for 0..23: (q_h * 0xaaaaaaab) >> 34)
    s_mov_b32 s14, 0xaaaaaaab
    s_mul_hi_u32 s14, s2, s14
    s_lshr_b32 s14, s14, 2                  // s14 = kv_h (0..3)

    // K_cache, V_cache base = kv_h * cap * 512
    s_mul_i32 s16, s14, s12
    s_mul_hi_u32 s17, s14, s12
    s_lshr_b32 s18, s16, 23
    s_lshl_b32 s16, s16, 9
    s_lshl_b32 s17, s17, 9
    s_add_u32 s17, s17, s18
    s_add_u32 s6, s6, s16
    s_addc_u32 s7, s7, s17
    s_add_u32 s8, s8, s16
    s_addc_u32 s9, s9, s17

    // Q and ao base = s3 * 24576 (0x6000) + s2 * 1024
    s_mov_b32 s15, 0x6000
    s_mul_i32 s16, s3, s15
    s_mul_hi_u32 s17, s3, s15
    s_lshl_b32 s18, s2, 10
    s_add_u32 s16, s16, s18
    s_addc_u32 s17, s17, 0
    s_add_u32 s4, s4, s16
    s_addc_u32 s5, s5, s17
    s_add_u32 s10, s10, s16
    s_addc_u32 s11, s11, s17

    v_and_b32 v0, 0x3ff, v0
    v_lshlrev_b32 v1, 4, v0                 // Q/ao off = lane * 16
    v_lshlrev_b32 v2, 3, v0                 // KV off = lane * 8

    global_load_dwordx4 v[8:11], v1, s[4:5]
    s_waitcnt vmcnt(0)

    v_mov_b32 v12, 0                        // acc0
    v_mov_b32 v13, 0                        // acc1
    v_mov_b32 v14, 0                        // acc2
    v_mov_b32 v15, 0                        // acc3
    v_mov_b32 v16, 0xff800000               // m = -inf
    v_mov_b32 v17, 0                        // l = 0
    v_mov_b32 v29, 0x3fb8aa3b               // log2(e)
    v_mov_b32 v30, 0x3d800000               // 1/sqrt(256) = 0.0625

    s_mov_b32 s20, 0                        // p = 0
    s_add_u32 s21, s3, 1                    // limit = t + 1

.Lploop:
    global_load_dwordx2 v[22:23], v2, s[6:7]
    global_load_dwordx2 v[24:25], v2, s[8:9]
    s_waitcnt vmcnt(0)

    // score = dot(Q, K_p)
    v_mov_b32 v18, 0
    v_lshlrev_b32 v26, 16, v22
    v_fmac_f32 v18, v26, v8
    v_and_b32 v26, 0xffff0000, v22
    v_fmac_f32 v18, v26, v9
    v_lshlrev_b32 v26, 16, v23
    v_fmac_f32 v18, v26, v10
    v_and_b32 v26, 0xffff0000, v23
    v_fmac_f32 v18, v26, v11

    // Wave64 DPP sum -> uniform score across all 64 lanes
    s_nop 1
    v_add_f32_dpp v18, v18, v18 row_shr:8 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v18, v18, v18 row_shr:4 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v18, v18, v18 row_shr:2 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v18, v18, v18 row_shr:1 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_readlane_b32 s24, v18, 15
    v_readlane_b32 s25, v18, 31
    v_readlane_b32 s26, v18, 47
    v_readlane_b32 s27, v18, 63
    v_mov_b32 v27, s24
    v_mov_b32 v28, s25
    v_add_f32 v27, v27, v28
    v_mov_b32 v28, s26
    v_mov_b32 v31, s27
    v_add_f32 v28, v28, v31
    v_add_f32 v18, v27, v28

    // Online softmax update (exact match with attn256_part_step)
    v_mul_f32 v18, v30, v18
    v_max_f32 v19, v16, v18
    v_sub_f32 v20, v16, v19
    v_mul_f32 v20, v29, v20
    v_exp_f32 v20, v20
    s_nop 0
    v_sub_f32 v21, v18, v19
    v_mul_f32 v21, v29, v21
    v_exp_f32 v21, v21
    s_nop 0
    v_mul_f32 v17, v20, v17
    v_add_f32 v17, v17, v21

    v_lshlrev_b32 v26, 16, v24
    v_mul_f32 v12, v20, v12
    v_fmac_f32 v12, v21, v26
    v_and_b32 v26, 0xffff0000, v24
    v_mul_f32 v13, v20, v13
    v_fmac_f32 v13, v21, v26
    v_lshlrev_b32 v26, 16, v25
    v_mul_f32 v14, v20, v14
    v_fmac_f32 v14, v21, v26
    v_and_b32 v26, 0xffff0000, v25
    v_mul_f32 v15, v20, v15
    v_fmac_f32 v15, v21, v26
    v_mov_b32 v16, v19

    s_add_u32 s6, s6, 0x200
    s_addc_u32 s7, s7, 0
    s_add_u32 s8, s8, 0x200
    s_addc_u32 s9, s9, 0
    s_add_u32 s20, s20, 1
    s_cmp_lt_u32 s20, s21
    s_cbranch_scc1 .Lploop

    v_rcp_f32 v17, v17
    s_nop 0
    v_mul_f32 v12, v12, v17
    v_mul_f32 v13, v13, v17
    v_mul_f32 v14, v14, v17
    v_mul_f32 v15, v15, v17
    global_store_dwordx4 v1, v[12:15], s[10:11]
.Ldone:
    s_endpgm
