// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3v2 MI300X (gfx942) 4-row/wave double-buffered streaming BF16 GEMV with v_pk_fma_f32.
// Grid: (ceil(M/4), 1), workgroup: 64 lanes, 64 VGPRs (100% occupancy), 48 SGPRs.
// Cuts lm_head wave launches from 124,160 -> 62,080 and halves x reads vs 2-row/wave.
// ABI (32 bytes): W(0:8), x(8:8), y(16:8), M(24:4), K(28:4).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text

.macro bf16_pk_dot4 w0, w1, w2, w3, acc_lo, acc_hi
    v_lshlrev_b32 v12, 16, \w0
    v_and_b32     v13, 0xffff0000, \w0
    v_pk_fma_f32  v[\acc_lo:\acc_hi], v[12:13], v[48:49], v[\acc_lo:\acc_hi]
    v_lshlrev_b32 v12, 16, \w1
    v_and_b32     v13, 0xffff0000, \w1
    v_pk_fma_f32  v[\acc_lo:\acc_hi], v[12:13], v[50:51], v[\acc_lo:\acc_hi]
    v_lshlrev_b32 v12, 16, \w2
    v_and_b32     v13, 0xffff0000, \w2
    v_pk_fma_f32  v[\acc_lo:\acc_hi], v[12:13], v[52:53], v[\acc_lo:\acc_hi]
    v_lshlrev_b32 v12, 16, \w3
    v_and_b32     v13, 0xffff0000, \w3
    v_pk_fma_f32  v[\acc_lo:\acc_hi], v[12:13], v[54:55], v[\acc_lo:\acc_hi]
.endm

.p2align 8
.globl bf16gemv_e3
.type bf16gemv_e3,@function
bf16gemv_e3:
    s_load_dwordx4 s[4:7], s[0:1], 0x0      // s[4:5]=W, s[6:7]=x
    s_load_dwordx4 s[8:11], s[0:1], 0x10    // s[8:9]=y, s10=M, s11=K
    s_waitcnt lgkmcnt(0)

    // XCD-swizzled row quad
    s_add_u32 s12, s10, 3
    s_lshr_b32 s12, s12, 2                  // n_quads
    s_and_b32 s13, s12, 7
    s_cmp_eq_u32 s13, 0
    s_cbranch_scc0 .Llin_q
    s_lshr_b32 s13, s12, 3
    s_and_b32 s14, s2, 7
    s_lshr_b32 s15, s2, 3
    s_mul_i32 s14, s14, s13
    s_add_u32 s14, s14, s15
    s_branch .Lhave_q
.Llin_q:
    s_mov_b32 s14, s2
.Lhave_q:
    s_cmp_ge_u32 s14, s12
    s_cbranch_scc1 .Ldone

    s_lshl_b32 s14, s14, 2                  // row0
    s_add_u32 s15, s14, 1
    s_cmp_lt_u32 s15, s10
    s_cselect_b32 s15, s15, s14             // safe_row1
    s_add_u32 s16, s14, 2
    s_cmp_lt_u32 s16, s10
    s_cselect_b32 s16, s16, s14             // safe_row2
    s_add_u32 s17, s14, 3
    s_cmp_lt_u32 s17, s10
    s_cselect_b32 s17, s17, s14             // safe_row3

    // 64-bit W bases: W + row * K * 2
    .macro mk_wbase rreg, dlo, dhi
        s_mul_i32 \dlo, \rreg, s11
        s_mul_hi_u32 \dhi, \rreg, s11
        s_lshr_b32 s38, \dlo, 31
        s_lshl_b32 \dlo, \dlo, 1
        s_lshl_b32 \dhi, \dhi, 1
        s_add_u32 \dhi, \dhi, s38
        s_add_u32 \dlo, s4, \dlo
        s_addc_u32 \dhi, s5, \dhi
    .endm
    mk_wbase s14, s18, s19
    mk_wbase s15, s20, s21
    mk_wbase s16, s22, s23
    mk_wbase s17, s24, s25

    s_mov_b32 s26, s6                       // x_base
    s_mov_b32 s27, s7

    v_and_b32 v0, 0x3ff, v0
    v_lshlrev_b32 v1, 4, v0                 // W off = lane * 16 (8 BF16)
    v_lshlrev_b32 v2, 5, v0                 // x off = lane * 32 (8 F32)

    // 4 packed F32 accumulators: v[4:5], v[6:7], v[8:9], v[10:11]
    v_mov_b32 v4, 0
    v_mov_b32 v5, 0
    v_mov_b32 v6, 0
    v_mov_b32 v7, 0
    v_mov_b32 v8, 0
    v_mov_b32 v9, 0
    v_mov_b32 v10, 0
    v_mov_b32 v11, 0

    s_mov_b32 s28, s11                      // rem_k
    s_mov_b32 s29, 512                      // K step = 512 (64*8)
    s_mov_b32 s30, 0x400                    // +1024 B (512 BF16)
    s_mov_b32 s31, 0x800                    // +2048 B (512 F32)

    s_cmp_lt_u32 s28, s29
    s_cbranch_scc1 .Ltail

    // Prologue: load Buffer A (W0..W3 nt) + x (2x dwordx4)
    global_load_dwordx4 v[16:19], v1, s[18:19] nt
    global_load_dwordx4 v[20:23], v1, s[20:21] nt
    global_load_dwordx4 v[24:27], v1, s[22:23] nt
    global_load_dwordx4 v[28:31], v1, s[24:25] nt
    global_load_dwordx4 v[48:51], v2, s[26:27]
    global_load_dwordx4 v[52:55], v2, s[26:27] offset:16

    s_add_u32 s18, s18, s30
    s_addc_u32 s19, s19, 0
    s_add_u32 s20, s20, s30
    s_addc_u32 s21, s21, 0
    s_add_u32 s22, s22, s30
    s_addc_u32 s23, s23, 0
    s_add_u32 s24, s24, s30
    s_addc_u32 s25, s25, 0
    s_add_u32 s26, s26, s31
    s_addc_u32 s27, s27, 0
    s_sub_u32 s28, s28, s29
    s_waitcnt vmcnt(0)

.LloopA:
    s_cmp_lt_u32 s28, s29
    s_cbranch_scc1 .LepilA

    // Prefetch Buffer B weights from HBM
    global_load_dwordx4 v[32:35], v1, s[18:19] nt
    global_load_dwordx4 v[36:39], v1, s[20:21] nt
    global_load_dwordx4 v[40:43], v1, s[22:23] nt
    global_load_dwordx4 v[44:47], v1, s[24:25] nt

    s_add_u32 s18, s18, s30
    s_addc_u32 s19, s19, 0
    s_add_u32 s20, s20, s30
    s_addc_u32 s21, s21, 0
    s_add_u32 s22, s22, s30
    s_addc_u32 s23, s23, 0
    s_add_u32 s24, s24, s30
    s_addc_u32 s25, s25, 0

    // Compute Buffer A
    bf16_pk_dot4 v16, v17, v18, v19, 4, 5
    bf16_pk_dot4 v20, v21, v22, v23, 6, 7
    bf16_pk_dot4 v24, v25, v26, v27, 8, 9
    bf16_pk_dot4 v28, v29, v30, v31, 10, 11

    // Load next x + wait cleanly
    global_load_dwordx4 v[48:51], v2, s[26:27]
    global_load_dwordx4 v[52:55], v2, s[26:27] offset:16
    s_add_u32 s26, s26, s31
    s_addc_u32 s27, s27, 0
    s_sub_u32 s28, s28, s29
    s_waitcnt vmcnt(0)

    s_cmp_lt_u32 s28, s29
    s_cbranch_scc1 .LepilB

    // Prefetch Buffer A weights from HBM
    global_load_dwordx4 v[16:19], v1, s[18:19] nt
    global_load_dwordx4 v[20:23], v1, s[20:21] nt
    global_load_dwordx4 v[24:27], v1, s[22:23] nt
    global_load_dwordx4 v[28:31], v1, s[24:25] nt

    s_add_u32 s18, s18, s30
    s_addc_u32 s19, s19, 0
    s_add_u32 s20, s20, s30
    s_addc_u32 s21, s21, 0
    s_add_u32 s22, s22, s30
    s_addc_u32 s23, s23, 0
    s_add_u32 s24, s24, s30
    s_addc_u32 s25, s25, 0

    // Compute Buffer B
    bf16_pk_dot4 v32, v33, v34, v35, 4, 5
    bf16_pk_dot4 v36, v37, v38, v39, 6, 7
    bf16_pk_dot4 v40, v41, v42, v43, 8, 9
    bf16_pk_dot4 v44, v45, v46, v47, 10, 11

    global_load_dwordx4 v[48:51], v2, s[26:27]
    global_load_dwordx4 v[52:55], v2, s[26:27] offset:16
    s_add_u32 s26, s26, s31
    s_addc_u32 s27, s27, 0
    s_sub_u32 s28, s28, s29
    s_waitcnt vmcnt(0)

    s_branch .LloopA

.LepilA:
    bf16_pk_dot4 v16, v17, v18, v19, 4, 5
    bf16_pk_dot4 v20, v21, v22, v23, 6, 7
    bf16_pk_dot4 v24, v25, v26, v27, 8, 9
    bf16_pk_dot4 v28, v29, v30, v31, 10, 11
    s_branch .Ltail

.LepilB:
    bf16_pk_dot4 v32, v33, v34, v35, 4, 5
    bf16_pk_dot4 v36, v37, v38, v39, 6, 7
    bf16_pk_dot4 v40, v41, v42, v43, 8, 9
    bf16_pk_dot4 v44, v45, v46, v47, 10, 11

.Ltail:
    // Collapse packed pairs into v4, v5, v6, v7
    v_add_f32 v4, v4, v5
    v_add_f32 v5, v6, v7
    v_add_f32 v6, v8, v9
    v_add_f32 v7, v10, v11

    s_cmp_eq_u32 s28, 0
    s_cbranch_scc1 .Lreduce
    s_mov_b32 s32, 0
.Ltloop:
    s_cmp_ge_u32 s32, s28
    s_cbranch_scc1 .Lreduce
    v_add_u32 v12, s32, v0
    v_cmp_lt_u32 vcc, v12, s28
    s_and_saveexec_b64 s[34:35], vcc
    v_lshlrev_b32 v13, 1, v12
    v_mov_b32 v16, 0
    global_load_short_d16_hi v16, v13, s[18:19] nt
    v_mov_b32 v17, 0
    global_load_short_d16_hi v17, v13, s[20:21] nt
    v_mov_b32 v18, 0
    global_load_short_d16_hi v18, v13, s[22:23] nt
    v_mov_b32 v19, 0
    global_load_short_d16_hi v19, v13, s[24:25] nt
    v_lshlrev_b32 v13, 2, v12
    global_load_dword v48, v13, s[26:27]
    s_waitcnt vmcnt(0)
    v_fma_f32 v4, v16, v48, v4
    v_fma_f32 v5, v17, v48, v5
    v_fma_f32 v6, v18, v48, v6
    v_fma_f32 v7, v19, v48, v7
    s_mov_b64 exec, s[34:35]
    s_add_u32 s32, s32, 64
    s_branch .Ltloop

.Lreduce:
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
        v_readlane_b32 s36, v\r, 15
        v_readlane_b32 s37, v\r, 31
        v_readlane_b32 s38, v\r, 47
        v_readlane_b32 s39, v\r, 63
        v_mov_b32 v8, s36
        v_mov_b32 v9, s37
        v_add_f32 v8, v8, v9
        v_mov_b32 v10, s38
        v_mov_b32 v11, s39
        v_add_f32 v10, v10, v11
        v_add_f32 v\r, v8, v10
    .endr

    v_cmp_eq_u32 vcc, v0, 0
    s_and_saveexec_b64 s[34:35], vcc
    s_lshl_b32 s18, s14, 2
    s_lshr_b32 s19, s14, 30
    s_add_u32 s18, s8, s18
    s_addc_u32 s19, s9, s19
    v_mov_b32 v12, 0
    s_add_u32 s36, s14, 3
    s_cmp_lt_u32 s36, s10
    s_cbranch_scc0 .Lstore_p
    global_store_dwordx4 v12, v[4:7], s[18:19]
    s_branch .Ldone
.Lstore_p:
    global_store_dword v12, v4, s[18:19]
    s_add_u32 s36, s14, 1
    s_cmp_lt_u32 s36, s10
    s_cbranch_scc0 .Ldone
    global_store_dword v12, v5, s[18:19] offset:4
    s_add_u32 s36, s14, 2
    s_cmp_lt_u32 s36, s10
    s_cbranch_scc0 .Ldone
    global_store_dword v12, v6, s[18:19] offset:8
.Ldone:
    s_endpgm
