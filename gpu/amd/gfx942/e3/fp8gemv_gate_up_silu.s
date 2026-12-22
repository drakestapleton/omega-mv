// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3v2 MI300X (gfx942) 2-row/wave Fused gate_proj + up_proj + SiLU*up with v_pk_fma_f32.
// Grid: (ceil(M/2), 1), workgroup: 64 lanes, 64 VGPRs (100% occupancy), 56 SGPRs.
// Cuts 557k wave launches/tok and halves x/scale reads vs 1-row/wave; double-buffers Wg0,Wg1,Wu0,Wu1.
// ABI (56 bytes): Wg(0:8), Sg(8:8), Wu(16:8), Su(24:8), x(32:8), act(40:8), M(48:4), K(52:4).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text

.macro fp8_gu_dot4 w0, w1, w2, w3, sc, acc
    v_mov_b32 v8, 0
    v_mov_b32 v9, 0

    v_and_b32 v12, s43, \w0
    v_add_u32 v12, s43, v12
    v_or_b32  v12, s43, v12
    v_and_b32 \w0, \w0, v12
    v_cvt_pk_f32_fp8_e32 v[10:11], \w0
    v_pk_fma_f32 v[8:9], v[10:11], v[48:49], v[8:9]
    v_lshrrev_b32 v13, 16, \w0
    v_cvt_pk_f32_fp8_e32 v[10:11], v13
    v_pk_fma_f32 v[8:9], v[10:11], v[50:51], v[8:9]

    v_and_b32 v12, s43, \w1
    v_add_u32 v12, s43, v12
    v_or_b32  v12, s43, v12
    v_and_b32 \w1, \w1, v12
    v_cvt_pk_f32_fp8_e32 v[10:11], \w1
    v_pk_fma_f32 v[8:9], v[10:11], v[52:53], v[8:9]
    v_lshrrev_b32 v13, 16, \w1
    v_cvt_pk_f32_fp8_e32 v[10:11], v13
    v_pk_fma_f32 v[8:9], v[10:11], v[54:55], v[8:9]

    v_and_b32 v12, s43, \w2
    v_add_u32 v12, s43, v12
    v_or_b32  v12, s43, v12
    v_and_b32 \w2, \w2, v12
    v_cvt_pk_f32_fp8_e32 v[10:11], \w2
    v_pk_fma_f32 v[8:9], v[10:11], v[56:57], v[8:9]
    v_lshrrev_b32 v13, 16, \w2
    v_cvt_pk_f32_fp8_e32 v[10:11], v13
    v_pk_fma_f32 v[8:9], v[10:11], v[58:59], v[8:9]

    v_and_b32 v12, s43, \w3
    v_add_u32 v12, s43, v12
    v_or_b32  v12, s43, v12
    v_and_b32 \w3, \w3, v12
    v_cvt_pk_f32_fp8_e32 v[10:11], \w3
    v_pk_fma_f32 v[8:9], v[10:11], v[60:61], v[8:9]
    v_lshrrev_b32 v13, 16, \w3
    v_cvt_pk_f32_fp8_e32 v[10:11], v13
    v_pk_fma_f32 v[8:9], v[10:11], v[62:63], v[8:9]

    v_add_f32 v8, v8, v9
    v_fma_f32 \acc, \sc, v8, \acc
.endm

.macro silu_mul_reg greg, ureg
    v_and_b32 v10, 0x7fffffff, \greg
    v_xor_b32 v10, 0x80000000, v10
    v_mul_f32 v10, 0x3fb8aa3b, v10
    v_exp_f32 v10, v10
    s_nop 0
    v_add_f32 v11, 1.0, v10
    v_rcp_f32 v11, v11
    v_lshrrev_b32 v12, 31, \greg
    v_mov_b32 v13, 0
    v_cmp_gt_u32 vcc, v12, v13
    s_and_saveexec_b64 s[44:45], vcc
    v_mul_f32 v11, v10, v11
    s_mov_b64 exec, s[44:45]
    v_mul_f32 \greg, \greg, v11
    v_mul_f32 \greg, \greg, \ureg
.endm

.p2align 8
.globl fp8gemv_gate_up_silu
.type fp8gemv_gate_up_silu,@function
fp8gemv_gate_up_silu:
    s_load_dwordx4 s[4:7], s[0:1], 0x0      // s[4:5]=Wg, s[6:7]=Sg
    s_load_dwordx4 s[8:11], s[0:1], 0x10    // s[8:9]=Wu, s[10:11]=Su
    s_load_dwordx4 s[12:15], s[0:1], 0x20   // s[12:13]=x, s[14:15]=act
    s_load_dwordx2 s[16:17], s[0:1], 0x30   // s16=M, s17=K
    s_waitcnt lgkmcnt(0)

    // XCD-swizzled row pair
    s_add_u32 s18, s16, 1
    s_lshr_b32 s18, s18, 1                  // n_pairs
    s_and_b32 s19, s18, 7
    s_cmp_eq_u32 s19, 0
    s_cbranch_scc0 .Llin_p
    s_lshr_b32 s19, s18, 3
    s_and_b32 s20, s2, 7
    s_lshr_b32 s21, s2, 3
    s_mul_i32 s20, s20, s19
    s_add_u32 s20, s20, s21
    s_branch .Lhave_p
.Llin_p:
    s_mov_b32 s20, s2
.Lhave_p:
    s_cmp_ge_u32 s20, s18
    s_cbranch_scc1 .Ldone

    s_lshl_b32 s20, s20, 1                  // s20 = row0 (even)
    s_add_u32 s21, s20, 1
    s_cmp_lt_u32 s21, s16
    s_cselect_b32 s21, s21, s20             // s21 = safe_row1

    // Wg0 -> s[22:23], Wg1 -> s[24:25], Wu0 -> s[26:27], Wu1 -> s[28:29]
    s_mul_i32 s46, s20, s17
    s_mul_hi_u32 s47, s20, s17
    s_add_u32 s22, s4, s46
    s_addc_u32 s23, s5, s47
    s_add_u32 s26, s8, s46
    s_addc_u32 s27, s9, s47

    s_mul_i32 s46, s21, s17
    s_mul_hi_u32 s47, s21, s17
    s_add_u32 s24, s4, s46
    s_addc_u32 s25, s5, s47
    s_add_u32 s28, s8, s46
    s_addc_u32 s29, s9, s47

    // Sg -> s[30:31], Su -> s[32:33] (row0 & row1 share same b128 scale row since row0 even!)
    s_add_u32 s46, s17, 127
    s_lshr_b32 s46, s46, 7                  // n_kblk
    s_lshr_b32 s47, s20, 7                  // row0 >> 7
    s_mul_i32 s48, s47, s46
    s_mul_hi_u32 s49, s47, s46
    s_lshr_b32 s46, s48, 31
    s_lshl_b32 s48, s48, 1
    s_lshl_b32 s49, s49, 1
    s_add_u32 s49, s49, s46
    s_add_u32 s30, s6, s48
    s_addc_u32 s31, s7, s49
    s_add_u32 s32, s10, s48
    s_addc_u32 s33, s11, s49

    // x -> s[34:35]
    s_mov_b32 s34, s12
    s_mov_b32 s35, s13

    v_and_b32 v0, 0x3ff, v0
    v_lshlrev_b32 v1, 4, v0
    v_lshlrev_b32 v2, 6, v0
    v_lshrrev_b32 v3, 3, v0
    v_lshlrev_b32 v3, 1, v3

    v_mov_b32 v4, 0                         // acc_g0
    v_mov_b32 v5, 0                         // acc_g1
    v_mov_b32 v6, 0                         // acc_u0
    v_mov_b32 v7, 0                         // acc_u1

    s_mov_b32 s40, s17                      // rem_k
    s_mov_b32 s41, 0x400                    // 1024
    s_mov_b32 s42, 0x1000                   // 4096
    s_mov_b32 s43, 0x7f7f7f7f

    s_cmp_lt_u32 s40, s41
    s_cbranch_scc1 .Lreduce

    // Prologue: load Buffer A (Wg0, Wg1, Wu0, Wu1 nt) + Sg, Su + x
    global_load_dwordx4 v[16:19], v1, s[22:23] nt
    global_load_dwordx4 v[20:23], v1, s[24:25] nt
    global_load_dwordx4 v[24:27], v1, s[26:27] nt
    global_load_dwordx4 v[28:31], v1, s[28:29] nt
    v_mov_b32 v14, 0
    global_load_short_d16_hi v14, v3, s[30:31]
    v_mov_b32 v15, 0
    global_load_short_d16_hi v15, v3, s[32:33]
    global_load_dwordx4 v[48:51], v2, s[34:35]
    global_load_dwordx4 v[52:55], v2, s[34:35] offset:16
    global_load_dwordx4 v[56:59], v2, s[34:35] offset:32
    global_load_dwordx4 v[60:63], v2, s[34:35] offset:48

    s_add_u32 s22, s22, s41
    s_addc_u32 s23, s23, 0
    s_add_u32 s24, s24, s41
    s_addc_u32 s25, s25, 0
    s_add_u32 s26, s26, s41
    s_addc_u32 s27, s27, 0
    s_add_u32 s28, s28, s41
    s_addc_u32 s29, s29, 0
    s_add_u32 s30, s30, 16
    s_addc_u32 s31, s31, 0
    s_add_u32 s32, s32, 16
    s_addc_u32 s33, s33, 0
    s_add_u32 s34, s34, s42
    s_addc_u32 s35, s35, 0
    s_sub_u32 s40, s40, s41
    s_waitcnt vmcnt(0)

.LloopA:
    s_cmp_lt_u32 s40, s41
    s_cbranch_scc1 .LepilA

    // Prefetch Buffer B weights from HBM while computing Buffer A
    global_load_dwordx4 v[32:35], v1, s[22:23] nt
    global_load_dwordx4 v[36:39], v1, s[24:25] nt
    global_load_dwordx4 v[40:43], v1, s[26:27] nt
    global_load_dwordx4 v[44:47], v1, s[28:29] nt

    s_add_u32 s22, s22, s41
    s_addc_u32 s23, s23, 0
    s_add_u32 s24, s24, s41
    s_addc_u32 s25, s25, 0
    s_add_u32 s26, s26, s41
    s_addc_u32 s27, s27, 0
    s_add_u32 s28, s28, s41
    s_addc_u32 s29, s29, 0

    v_mul_f32 v14, 2.0, v14
    v_mul_f32 v15, 2.0, v15
    fp8_gu_dot4 v16, v17, v18, v19, v14, v4
    fp8_gu_dot4 v20, v21, v22, v23, v14, v5
    fp8_gu_dot4 v24, v25, v26, v27, v15, v6
    fp8_gu_dot4 v28, v29, v30, v31, v15, v7

    // Load next cached scales + x, wait cleanly
    v_mov_b32 v14, 0
    global_load_short_d16_hi v14, v3, s[30:31]
    v_mov_b32 v15, 0
    global_load_short_d16_hi v15, v3, s[32:33]
    global_load_dwordx4 v[48:51], v2, s[34:35]
    global_load_dwordx4 v[52:55], v2, s[34:35] offset:16
    global_load_dwordx4 v[56:59], v2, s[34:35] offset:32
    global_load_dwordx4 v[60:63], v2, s[34:35] offset:48
    s_add_u32 s30, s30, 16
    s_addc_u32 s31, s31, 0
    s_add_u32 s32, s32, 16
    s_addc_u32 s33, s33, 0
    s_add_u32 s34, s34, s42
    s_addc_u32 s35, s35, 0
    s_sub_u32 s40, s40, s41
    s_waitcnt vmcnt(0)

    s_cmp_lt_u32 s40, s41
    s_cbranch_scc1 .LepilB

    // Prefetch Buffer A weights from HBM while computing Buffer B
    global_load_dwordx4 v[16:19], v1, s[22:23] nt
    global_load_dwordx4 v[20:23], v1, s[24:25] nt
    global_load_dwordx4 v[24:27], v1, s[26:27] nt
    global_load_dwordx4 v[28:31], v1, s[28:29] nt

    s_add_u32 s22, s22, s41
    s_addc_u32 s23, s23, 0
    s_add_u32 s24, s24, s41
    s_addc_u32 s25, s25, 0
    s_add_u32 s26, s26, s41
    s_addc_u32 s27, s27, 0
    s_add_u32 s28, s28, s41
    s_addc_u32 s29, s29, 0

    v_mul_f32 v14, 2.0, v14
    v_mul_f32 v15, 2.0, v15
    fp8_gu_dot4 v32, v33, v34, v35, v14, v4
    fp8_gu_dot4 v36, v37, v38, v39, v14, v5
    fp8_gu_dot4 v40, v41, v42, v43, v15, v6
    fp8_gu_dot4 v44, v45, v46, v47, v15, v7

    v_mov_b32 v14, 0
    global_load_short_d16_hi v14, v3, s[30:31]
    v_mov_b32 v15, 0
    global_load_short_d16_hi v15, v3, s[32:33]
    global_load_dwordx4 v[48:51], v2, s[34:35]
    global_load_dwordx4 v[52:55], v2, s[34:35] offset:16
    global_load_dwordx4 v[56:59], v2, s[34:35] offset:32
    global_load_dwordx4 v[60:63], v2, s[34:35] offset:48
    s_add_u32 s30, s30, 16
    s_addc_u32 s31, s31, 0
    s_add_u32 s32, s32, 16
    s_addc_u32 s33, s33, 0
    s_add_u32 s34, s34, s42
    s_addc_u32 s35, s35, 0
    s_sub_u32 s40, s40, s41
    s_waitcnt vmcnt(0)

    s_branch .LloopA

.LepilA:
    v_mul_f32 v14, 2.0, v14
    v_mul_f32 v15, 2.0, v15
    fp8_gu_dot4 v16, v17, v18, v19, v14, v4
    fp8_gu_dot4 v20, v21, v22, v23, v14, v5
    fp8_gu_dot4 v24, v25, v26, v27, v15, v6
    fp8_gu_dot4 v28, v29, v30, v31, v15, v7
    s_branch .Lreduce

.LepilB:
    v_mul_f32 v14, 2.0, v14
    v_mul_f32 v15, 2.0, v15
    fp8_gu_dot4 v32, v33, v34, v35, v14, v4
    fp8_gu_dot4 v36, v37, v38, v39, v14, v5
    fp8_gu_dot4 v40, v41, v42, v43, v15, v6
    fp8_gu_dot4 v44, v45, v46, v47, v15, v7

.Lreduce:
    // 4-way interleaved DPP reduction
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
        v_readlane_b32 s46, v\r, 15
        v_readlane_b32 s47, v\r, 31
        v_readlane_b32 s48, v\r, 47
        v_readlane_b32 s49, v\r, 63
        v_mov_b32 v8, s46
        v_mov_b32 v9, s47
        v_add_f32 v8, v8, v9
        v_mov_b32 v10, s48
        v_mov_b32 v11, s49
        v_add_f32 v10, v10, v11
        v_add_f32 v\r, v8, v10
    .endr

    // Exact SiLU(g0)*u0 -> v4, SiLU(g1)*u1 -> v5
    silu_mul_reg v4, v6
    silu_mul_reg v5, v7

    v_cmp_eq_u32 vcc, v0, 0
    s_and_saveexec_b64 s[44:45], vcc
    s_lshl_b32 s22, s20, 2
    s_lshr_b32 s23, s20, 30
    s_add_u32 s22, s14, s22
    s_addc_u32 s23, s15, s23
    v_mov_b32 v12, 0
    s_add_u32 s46, s20, 1
    s_cmp_lt_u32 s46, s16
    s_cbranch_scc0 .Lstore1
    global_store_dwordx2 v12, v[4:5], s[22:23]
    s_branch .Ldone
.Lstore1:
    global_store_dword v12, v4, s[22:23]
.Ldone:
    s_endpgm
