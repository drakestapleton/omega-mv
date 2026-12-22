// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3v3 MI300X (gfx942) 4-row/WG x 4-wave (256-thread) Split-K streaming FP8 b128f GEMV.
// Grid: (ceil(M/4), 1), workgroup: 256 threads (4 waves), 64 VGPRs (100% occ), 64 B LDS.
// Unlocks 4x wave parallelism on M=5120..12288 (down_proj, out_proj, o_proj, qkv, z, q/k/v)
// with 4x x/scale reuse, v_pk_fma_f32, double-buffered W nt, and deterministic LDS sum.
// ABI (40 bytes): W(0:8), x(8:8), scale_inv(16:8), y(24:8), M(32:4), K(36:4).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text

.macro fp8_sk_dot4 w0, w1, w2, w3, sc, acc
    v_mov_b32 v8, 0
    v_mov_b32 v9, 0

    v_and_b32 v12, s35, \w0
    v_add_u32 v12, s35, v12
    v_or_b32  v12, s35, v12
    v_and_b32 \w0, \w0, v12
    v_cvt_pk_f32_fp8_e32 v[10:11], \w0
    v_pk_fma_f32 v[8:9], v[10:11], v[48:49], v[8:9]
    v_lshrrev_b32 v13, 16, \w0
    v_cvt_pk_f32_fp8_e32 v[10:11], v13
    v_pk_fma_f32 v[8:9], v[10:11], v[50:51], v[8:9]

    v_and_b32 v12, s35, \w1
    v_add_u32 v12, s35, v12
    v_or_b32  v12, s35, v12
    v_and_b32 \w1, \w1, v12
    v_cvt_pk_f32_fp8_e32 v[10:11], \w1
    v_pk_fma_f32 v[8:9], v[10:11], v[52:53], v[8:9]
    v_lshrrev_b32 v13, 16, \w1
    v_cvt_pk_f32_fp8_e32 v[10:11], v13
    v_pk_fma_f32 v[8:9], v[10:11], v[54:55], v[8:9]

    v_and_b32 v12, s35, \w2
    v_add_u32 v12, s35, v12
    v_or_b32  v12, s35, v12
    v_and_b32 \w2, \w2, v12
    v_cvt_pk_f32_fp8_e32 v[10:11], \w2
    v_pk_fma_f32 v[8:9], v[10:11], v[56:57], v[8:9]
    v_lshrrev_b32 v13, 16, \w2
    v_cvt_pk_f32_fp8_e32 v[10:11], v13
    v_pk_fma_f32 v[8:9], v[10:11], v[58:59], v[8:9]

    v_and_b32 v12, s35, \w3
    v_add_u32 v12, s35, v12
    v_or_b32  v12, s35, v12
    v_and_b32 \w3, \w3, v12
    v_cvt_pk_f32_fp8_e32 v[10:11], \w3
    v_pk_fma_f32 v[8:9], v[10:11], v[60:61], v[8:9]
    v_lshrrev_b32 v13, 16, \w3
    v_cvt_pk_f32_fp8_e32 v[10:11], v13
    v_pk_fma_f32 v[8:9], v[10:11], v[62:63], v[8:9]

    v_add_f32 v8, v8, v9
    v_fma_f32 \acc, \sc, v8, \acc
.endm

.p2align 8
.globl fp8gemv_b128f_e3
.type fp8gemv_b128f_e3,@function
fp8gemv_b128f_e3:
    s_load_dwordx4 s[4:7], s[0:1], 0x0      // s[4:5]=W, s[6:7]=x
    s_load_dwordx4 s[8:11], s[0:1], 0x10    // s[8:9]=scale_inv, s[10:11]=y
    s_load_dwordx2 s[12:13], s[0:1], 0x20   // s12=M, s13=K
    s_waitcnt lgkmcnt(0)

    // XCD-swizzled row quad
    s_add_u32 s14, s12, 3
    s_lshr_b32 s14, s14, 2                  // n_quads
    s_and_b32 s15, s14, 7
    s_cmp_eq_u32 s15, 0
    s_cbranch_scc0 .Llin_q
    s_lshr_b32 s15, s14, 3
    s_and_b32 s16, s2, 7
    s_lshr_b32 s17, s2, 3
    s_mul_i32 s16, s16, s15
    s_add_u32 s16, s16, s17
    s_branch .Lhave_q
.Llin_q:
    s_mov_b32 s16, s2
.Lhave_q:
    s_cmp_ge_u32 s16, s14
    s_cbranch_scc1 .Ldone

    s_lshl_b32 s16, s16, 2                  // row0
    s_add_u32 s17, s16, 1
    s_cmp_lt_u32 s17, s12
    s_cselect_b32 s17, s17, s16             // safe_row1
    s_add_u32 s18, s16, 2
    s_cmp_lt_u32 s18, s12
    s_cselect_b32 s18, s18, s16             // safe_row2
    s_add_u32 s19, s16, 3
    s_cmp_lt_u32 s19, s12
    s_cselect_b32 s19, s19, s16             // safe_row3

    // Wave ID (0..3) and lane ID (0..63)
    v_and_b32 v0, 0x3ff, v0                 // tid 0..255
    v_lshrrev_b32 v12, 6, v0
    s_nop 1
    v_readfirstlane_b32 s42, v12            // s42 = wave_id (0..3)
    v_and_b32 v0, 63, v0                    // v0 = lane (0..63)
    v_lshlrev_b32 v1, 4, v0                 // W off = lane * 16
    v_lshlrev_b32 v2, 6, v0                 // x off = lane * 64
    v_lshrrev_b32 v3, 3, v0
    v_lshlrev_b32 v3, 1, v3                 // scale off = (lane >> 3) * 2

    // Per-wave starting K offset = wave_id * 1024
    s_lshl_b32 s43, s42, 10                 // k_start = wave * 1024

    // 64-bit W bases + k_start
    s_mul_i32 s20, s16, s13
    s_mul_hi_u32 s21, s16, s13
    s_add_u32 s20, s20, s43
    s_addc_u32 s21, s21, 0
    s_add_u32 s20, s4, s20
    s_addc_u32 s21, s5, s21

    s_mul_i32 s22, s17, s13
    s_mul_hi_u32 s23, s17, s13
    s_add_u32 s22, s22, s43
    s_addc_u32 s23, s23, 0
    s_add_u32 s22, s4, s22
    s_addc_u32 s23, s5, s23

    s_mul_i32 s24, s18, s13
    s_mul_hi_u32 s25, s18, s13
    s_add_u32 s24, s24, s43
    s_addc_u32 s25, s25, 0
    s_add_u32 s24, s4, s24
    s_addc_u32 s25, s5, s25

    s_mul_i32 s26, s19, s13
    s_mul_hi_u32 s27, s19, s13
    s_add_u32 s26, s26, s43
    s_addc_u32 s27, s27, 0
    s_add_u32 s26, s4, s26
    s_addc_u32 s27, s5, s27

    // Scale base + wave_id * 16
    s_add_u32 s38, s13, 127
    s_lshr_b32 s38, s38, 7                  // n_kblk
    s_lshr_b32 s39, s16, 7                  // row0 >> 7
    s_mul_i32 s40, s39, s38
    s_mul_hi_u32 s41, s39, s38
    s_lshr_b32 s38, s40, 31
    s_lshl_b32 s40, s40, 1
    s_lshl_b32 s41, s41, 1
    s_add_u32 s41, s41, s38
    s_lshl_b32 s38, s42, 4                  // wave * 16 bytes
    s_add_u32 s40, s40, s38
    s_addc_u32 s41, s41, 0
    s_add_u32 s28, s8, s40
    s_addc_u32 s29, s9, s41

    // x base + wave_id * 4096
    s_lshl_b32 s38, s42, 12                 // wave * 4096 bytes
    s_add_u32 s30, s6, s38
    s_addc_u32 s31, s7, 0

    v_mov_b32 v4, 0
    v_mov_b32 v5, 0
    v_mov_b32 v6, 0
    v_mov_b32 v7, 0

    // Stride across 4 waves: 4096 K (0x1000 W, 0x4000 x, 64 scale)
    s_mov_b32 s33, 0x1000                   // 4096 K stride
    s_mov_b32 s34, 0x4000                   // 16384 B x stride
    s_mov_b32 s35, 0x7f7f7f7f

    // Current k_pos = k_start; full chunks need k_pos + 1024 <= K
    s_mov_b32 s32, s43                      // k_pos
    s_add_u32 s38, s32, 0x400
    s_cmp_gt_u32 s38, s13
    s_cbranch_scc1 .Lreduce                 // wave has 0 full chunks

    // Prologue: load Buffer A
    global_load_dwordx4 v[16:19], v1, s[20:21] nt
    global_load_dwordx4 v[20:23], v1, s[22:23] nt
    global_load_dwordx4 v[24:27], v1, s[24:25] nt
    global_load_dwordx4 v[28:31], v1, s[26:27] nt
    v_mov_b32 v14, 0
    global_load_short_d16_hi v14, v3, s[28:29]
    global_load_dwordx4 v[48:51], v2, s[30:31]
    global_load_dwordx4 v[52:55], v2, s[30:31] offset:16
    global_load_dwordx4 v[56:59], v2, s[30:31] offset:32
    global_load_dwordx4 v[60:63], v2, s[30:31] offset:48

    s_add_u32 s20, s20, s33
    s_addc_u32 s21, s21, 0
    s_add_u32 s22, s22, s33
    s_addc_u32 s23, s23, 0
    s_add_u32 s24, s24, s33
    s_addc_u32 s25, s25, 0
    s_add_u32 s26, s26, s33
    s_addc_u32 s27, s27, 0
    s_add_u32 s28, s28, 64
    s_addc_u32 s29, s29, 0
    s_add_u32 s30, s30, s34
    s_addc_u32 s31, s31, 0
    s_add_u32 s32, s32, s33
    s_waitcnt vmcnt(0)

.LloopA:
    s_add_u32 s38, s32, 0x400
    s_cmp_gt_u32 s38, s13
    s_cbranch_scc1 .LepilA

    // Prefetch Buffer B weights + scale from HBM
    global_load_dwordx4 v[32:35], v1, s[20:21] nt
    global_load_dwordx4 v[36:39], v1, s[22:23] nt
    global_load_dwordx4 v[40:43], v1, s[24:25] nt
    global_load_dwordx4 v[44:47], v1, s[26:27] nt
    v_mov_b32 v15, 0
    global_load_short_d16_hi v15, v3, s[28:29]

    s_add_u32 s20, s20, s33
    s_addc_u32 s21, s21, 0
    s_add_u32 s22, s22, s33
    s_addc_u32 s23, s23, 0
    s_add_u32 s24, s24, s33
    s_addc_u32 s25, s25, 0
    s_add_u32 s26, s26, s33
    s_addc_u32 s27, s27, 0
    s_add_u32 s28, s28, 64
    s_addc_u32 s29, s29, 0

    // Compute Buffer A
    v_mul_f32 v14, 2.0, v14
    fp8_sk_dot4 v16, v17, v18, v19, v14, v4
    fp8_sk_dot4 v20, v21, v22, v23, v14, v5
    fp8_sk_dot4 v24, v25, v26, v27, v14, v6
    fp8_sk_dot4 v28, v29, v30, v31, v14, v7

    // Load next x + wait cleanly
    global_load_dwordx4 v[48:51], v2, s[30:31]
    global_load_dwordx4 v[52:55], v2, s[30:31] offset:16
    global_load_dwordx4 v[56:59], v2, s[30:31] offset:32
    global_load_dwordx4 v[60:63], v2, s[30:31] offset:48
    s_add_u32 s30, s30, s34
    s_addc_u32 s31, s31, 0
    s_add_u32 s32, s32, s33
    s_waitcnt vmcnt(0)

    s_add_u32 s38, s32, 0x400
    s_cmp_gt_u32 s38, s13
    s_cbranch_scc1 .LepilB

    // Prefetch Buffer A weights + scale from HBM
    global_load_dwordx4 v[16:19], v1, s[20:21] nt
    global_load_dwordx4 v[20:23], v1, s[22:23] nt
    global_load_dwordx4 v[24:27], v1, s[24:25] nt
    global_load_dwordx4 v[28:31], v1, s[26:27] nt
    v_mov_b32 v14, 0
    global_load_short_d16_hi v14, v3, s[28:29]

    s_add_u32 s20, s20, s33
    s_addc_u32 s21, s21, 0
    s_add_u32 s22, s22, s33
    s_addc_u32 s23, s23, 0
    s_add_u32 s24, s24, s33
    s_addc_u32 s25, s25, 0
    s_add_u32 s26, s26, s33
    s_addc_u32 s27, s27, 0
    s_add_u32 s28, s28, 64
    s_addc_u32 s29, s29, 0

    // Compute Buffer B
    v_mul_f32 v15, 2.0, v15
    fp8_sk_dot4 v32, v33, v34, v35, v15, v4
    fp8_sk_dot4 v36, v37, v38, v39, v15, v5
    fp8_sk_dot4 v40, v41, v42, v43, v15, v6
    fp8_sk_dot4 v44, v45, v46, v47, v15, v7

    global_load_dwordx4 v[48:51], v2, s[30:31]
    global_load_dwordx4 v[52:55], v2, s[30:31] offset:16
    global_load_dwordx4 v[56:59], v2, s[30:31] offset:32
    global_load_dwordx4 v[60:63], v2, s[30:31] offset:48
    s_add_u32 s30, s30, s34
    s_addc_u32 s31, s31, 0
    s_add_u32 s32, s32, s33
    s_waitcnt vmcnt(0)

    s_branch .LloopA

.LepilA:
    v_mul_f32 v14, 2.0, v14
    fp8_sk_dot4 v16, v17, v18, v19, v14, v4
    fp8_sk_dot4 v20, v21, v22, v23, v14, v5
    fp8_sk_dot4 v24, v25, v26, v27, v14, v6
    fp8_sk_dot4 v28, v29, v30, v31, v14, v7
    s_branch .Lreduce

.LepilB:
    v_mul_f32 v15, 2.0, v15
    fp8_sk_dot4 v32, v33, v34, v35, v15, v4
    fp8_sk_dot4 v36, v37, v38, v39, v15, v5
    fp8_sk_dot4 v40, v41, v42, v43, v15, v6
    fp8_sk_dot4 v44, v45, v46, v47, v15, v7

.Lreduce:
    // Per-wave 4-way interleaved DPP reduction
    s_nop 1
    v_add_f32_dpp v4, v4, v4 row_shr:8 row_mask:0xf bank_mask:0xf
    v_add_f32_dpp v5, v5, v5 row_shr:8 row_mask:0xf bank_mask:0xf
    v_add_f32_dpp v6, v6, v6 row_shr:8 row_mask:0xf bank_mask:0xf
    v_add_f32_dpp v7, v7, v7 row_shr:8 row_mask:0xf bank_mask:0xf
    v_add_f32_dpp v4, v4, v4 row_shr:4 row_mask:0xf bank_mask:0xf
    v_add_f32_dpp v5, v5, v5 row_shr:4 row_mask:0xf bank_mask:0xf
    v_add_f32_dpp v6, v6, v6 row_shr:4 row_mask:0xf bank_mask:0xf
    v_add_f32_dpp v7, v7, v7 row_shr:4 row_mask:0xf bank_mask:0xf
    v_add_f32_dpp v4, v4, v4 row_shr:2 row_mask:0xf bank_mask:0xf
    v_add_f32_dpp v5, v5, v5 row_shr:2 row_mask:0xf bank_mask:0xf
    v_add_f32_dpp v6, v6, v6 row_shr:2 row_mask:0xf bank_mask:0xf
    v_add_f32_dpp v7, v7, v7 row_shr:2 row_mask:0xf bank_mask:0xf
    v_add_f32_dpp v4, v4, v4 row_shr:1 row_mask:0xf bank_mask:0xf
    v_add_f32_dpp v5, v5, v5 row_shr:1 row_mask:0xf bank_mask:0xf
    v_add_f32_dpp v6, v6, v6 row_shr:1 row_mask:0xf bank_mask:0xf
    v_add_f32_dpp v7, v7, v7 row_shr:1 row_mask:0xf bank_mask:0xf
    s_nop 1

    .irp r, 4, 5, 6, 7
        v_readlane_b32 s38, v\r, 15
        v_readlane_b32 s39, v\r, 31
        v_readlane_b32 s40, v\r, 47
        v_readlane_b32 s41, v\r, 63
        v_mov_b32 v8, s38
        v_mov_b32 v9, s39
        v_add_f32 v8, v8, v9
        v_mov_b32 v10, s40
        v_mov_b32 v11, s41
        v_add_f32 v10, v10, v11
        v_add_f32 v\r, v8, v10
    .endr

    // Write each wave's 4 row partials to LDS (64 B total: wave_id * 16)
    v_cmp_eq_u32 vcc, v0, 0
    s_and_saveexec_b64 s[36:37], vcc
    s_lshl_b32 s38, s42, 4
    v_mov_b32 v12, s38
    ds_write_b128 v12, v[4:7]
    s_mov_b64 exec, s[36:37]

    s_waitcnt lgkmcnt(0)
    s_barrier

    // Wave 0, lane 0 sums all 4 waves deterministically (w0 + w1 + w2 + w3) and stores
    s_cmp_eq_u32 s42, 0
    s_cbranch_scc0 .Ldone
    v_cmp_eq_u32 vcc, v0, 0
    s_and_saveexec_b64 s[36:37], vcc
    v_mov_b32 v12, 0
    ds_read_b128 v[16:19], v12 offset:16
    ds_read_b128 v[20:23], v12 offset:32
    ds_read_b128 v[24:27], v12 offset:48
    s_waitcnt lgkmcnt(0)
    v_add_f32 v4, v4, v16
    v_add_f32 v5, v5, v17
    v_add_f32 v6, v6, v18
    v_add_f32 v7, v7, v19
    v_add_f32 v20, v20, v24
    v_add_f32 v21, v21, v25
    v_add_f32 v22, v22, v26
    v_add_f32 v23, v23, v27
    v_add_f32 v4, v4, v20
    v_add_f32 v5, v5, v21
    v_add_f32 v6, v6, v22
    v_add_f32 v7, v7, v23

    s_lshl_b32 s20, s16, 2
    s_lshr_b32 s21, s16, 30
    s_add_u32 s20, s10, s20
    s_addc_u32 s21, s11, s21
    s_add_u32 s38, s16, 3
    s_cmp_lt_u32 s38, s12
    s_cbranch_scc0 .Lstore_part
    global_store_dwordx4 v12, v[4:7], s[20:21]
    s_branch .Ldone
.Lstore_part:
    global_store_dword v12, v4, s[20:21]
    s_add_u32 s38, s16, 1
    s_cmp_lt_u32 s38, s12
    s_cbranch_scc0 .Ldone
    global_store_dword v12, v5, s[20:21] offset:4
    s_add_u32 s38, s16, 2
    s_cmp_lt_u32 s38, s12
    s_cbranch_scc0 .Ldone
    global_store_dword v12, v6, s[20:21] offset:8
.Ldone:
    s_endpgm
