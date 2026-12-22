// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3 MI300X (gfx942) Batched BF16 Prefill GEMM (up to 32 tokens per weight pass).
// Grid: (M, ceil(B/32)), workgroup: 64 lanes, 128 VGPRs, v_pk_fma_f32.
// ABI (36 bytes): W(0:8), X(8:8), Y(16:8), M(24:4), K(28:4), B(32:4).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text

.macro btok_even tidx, alo, ahi
    s_cmp_gt_u32 s32, (\tidx + 1)
    s_cbranch_scc0 .Lb_ew_\tidx
    global_load_dwordx4 v[112:115], v2, s[34:35]
    global_load_dwordx4 v[116:119], v2, s[34:35] offset:16
    s_add_u32 s34, s34, s28
    s_addc_u32 s35, s35, s29
    s_waitcnt vmcnt(2)
    s_branch .Lb_ef_\tidx
.Lb_ew_\tidx:
    s_waitcnt vmcnt(0)
.Lb_ef_\tidx:
    v_pk_fma_f32 v[\alo:\ahi], v[16:17], v[32:33], v[\alo:\ahi]
    v_pk_fma_f32 v[\alo:\ahi], v[18:19], v[34:35], v[\alo:\ahi]
    v_pk_fma_f32 v[\alo:\ahi], v[20:21], v[36:37], v[\alo:\ahi]
    v_pk_fma_f32 v[\alo:\ahi], v[22:23], v[38:39], v[\alo:\ahi]
    s_cmp_le_u32 s32, (\tidx + 1)
    s_cbranch_scc1 .Ltok_done
.endm

.macro btok_odd tidx, alo, ahi
    s_cmp_gt_u32 s32, (\tidx + 1)
    s_cbranch_scc0 .Lb_ow_\tidx
    global_load_dwordx4 v[32:35], v2, s[34:35]
    global_load_dwordx4 v[36:39], v2, s[34:35] offset:16
    s_add_u32 s34, s34, s28
    s_addc_u32 s35, s35, s29
    s_waitcnt vmcnt(2)
    s_branch .Lb_of_\tidx
.Lb_ow_\tidx:
    s_waitcnt vmcnt(0)
.Lb_of_\tidx:
    v_pk_fma_f32 v[\alo:\ahi], v[16:17], v[112:113], v[\alo:\ahi]
    v_pk_fma_f32 v[\alo:\ahi], v[18:19], v[114:115], v[\alo:\ahi]
    v_pk_fma_f32 v[\alo:\ahi], v[20:21], v[116:117], v[\alo:\ahi]
    v_pk_fma_f32 v[\alo:\ahi], v[22:23], v[118:119], v[\alo:\ahi]
    s_cmp_le_u32 s32, (\tidx + 1)
    s_cbranch_scc1 .Ltok_done
.endm

.macro btok_last31 alo, ahi
    s_waitcnt vmcnt(0)
    v_pk_fma_f32 v[\alo:\ahi], v[16:17], v[112:113], v[\alo:\ahi]
    v_pk_fma_f32 v[\alo:\ahi], v[18:19], v[114:115], v[\alo:\ahi]
    v_pk_fma_f32 v[\alo:\ahi], v[20:21], v[116:117], v[\alo:\ahi]
    v_pk_fma_f32 v[\alo:\ahi], v[22:23], v[118:119], v[\alo:\ahi]
.endm

.macro bred_store tidx, alo, ahi
    s_cmp_ge_u32 s32, (\tidx + 1)
    s_cbranch_scc0 .Ldone
    v_add_f32 v4, v\alo, v\ahi
    s_nop 1
    v_add_f32_dpp v4, v4, v4 row_shr:8 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v4, v4, v4 row_shr:4 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v4, v4, v4 row_shr:2 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v4, v4, v4 row_shr:1 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_readlane_b32 s36, v4, 15
    v_readlane_b32 s37, v4, 31
    v_readlane_b32 s38, v4, 47
    v_readlane_b32 s39, v4, 63
    v_mov_b32 v5, s36
    v_mov_b32 v6, s37
    v_add_f32 v5, v5, v6
    v_mov_b32 v6, s38
    v_mov_b32 v7, s39
    v_add_f32 v6, v6, v7
    v_add_f32 v4, v5, v6
    v_cmp_eq_u32 vcc, v0, 0
    s_and_saveexec_b64 s[40:41], vcc
    global_store_dword v12, v4, s[34:35]
    s_mov_b64 exec, s[40:41]
    s_add_u32 s34, s34, s26
    s_addc_u32 s35, s35, s27
.endm

.p2align 8
.globl bf16gemm_e3
.type bf16gemm_e3,@function
bf16gemm_e3:
    s_load_dwordx4 s[4:7], s[0:1], 0x0      // s[4:5]=W, s[6:7]=X
    s_load_dwordx4 s[8:11], s[0:1], 0x10    // s[8:9]=Y, s10=M, s11=K
    s_load_dword s12, s[0:1], 0x20          // s12=B
    s_waitcnt lgkmcnt(0)

    s_mov_b32 s16, s2                       // row = wg_x
    s_cmp_ge_u32 s16, s10
    s_cbranch_scc1 .Ldone

    s_lshl_b32 s17, s3, 5                   // t0 = wg_y * 32
    s_cmp_ge_u32 s17, s12
    s_cbranch_scc1 .Ldone
    s_sub_u32 s32, s12, s17
    s_min_u32 s32, s32, 32                  // ntok

    // W base = W + row * K * 2
    s_mul_i32 s18, s16, s11
    s_mul_hi_u32 s19, s16, s11
    s_lshr_b32 s24, s18, 31
    s_lshl_b32 s18, s18, 1
    s_lshl_b32 s19, s19, 1
    s_add_u32 s19, s19, s24
    s_add_u32 s18, s4, s18
    s_addc_u32 s19, s5, s19

    // X token stride = K * 4 -> s[28:29]
    s_lshl_b32 s28, s11, 2
    s_lshr_b32 s29, s11, 30

    // X base = X + t0 * K * 4 -> s[22:23]
    s_mul_i32 s22, s17, s11
    s_mul_hi_u32 s23, s17, s11
    s_lshr_b32 s24, s22, 30
    s_lshl_b32 s22, s22, 2
    s_lshl_b32 s23, s23, 2
    s_add_u32 s23, s23, s24
    s_add_u32 s22, s6, s22
    s_addc_u32 s23, s7, s23

    v_and_b32 v0, 0x3ff, v0
    v_lshlrev_b32 v1, 4, v0                 // W off = lane * 16 (8 BF16)
    v_lshlrev_b32 v2, 5, v0                 // X off = lane * 32 (8 F32)
    v_mov_b32 v12, 0

    .irp r, 48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71,72,73,74,75,76,77,78,79,80,81,82,83,84,85,86,87,88,89,90,91,92,93,94,95,96,97,98,99,100,101,102,103,104,105,106,107,108,109,110,111
        v_mov_b32 v\r, 0
    .endr

    s_mov_b32 s30, s11                      // rem_k = K
    s_mov_b32 s31, 512                      // step = 512

.Lkloop:
    s_cmp_lt_u32 s30, s31
    s_cbranch_scc1 .Lreduce

    global_load_dwordx4 v[4:7], v1, s[18:19] nt
    s_waitcnt vmcnt(0)

    s_mov_b32 s34, s22
    s_mov_b32 s35, s23
    global_load_dwordx4 v[32:35], v2, s[34:35]
    global_load_dwordx4 v[36:39], v2, s[34:35] offset:16
    s_add_u32 s34, s34, s28
    s_addc_u32 s35, s35, s29

    // Unpack 8 BF16 weights -> wf[0..7] (v[16:23])
    v_lshlrev_b32 v16, 16, v4
    v_and_b32 v17, 0xffff0000, v4
    v_lshlrev_b32 v18, 16, v5
    v_and_b32 v19, 0xffff0000, v5
    v_lshlrev_b32 v20, 16, v6
    v_and_b32 v21, 0xffff0000, v6
    v_lshlrev_b32 v22, 16, v7
    v_and_b32 v23, 0xffff0000, v7

    btok_even 0, 48, 49
    btok_odd  1, 50, 51
    btok_even 2, 52, 53
    btok_odd  3, 54, 55
    btok_even 4, 56, 57
    btok_odd  5, 58, 59
    btok_even 6, 60, 61
    btok_odd  7, 62, 63
    btok_even 8, 64, 65
    btok_odd  9, 66, 67
    btok_even 10, 68, 69
    btok_odd  11, 70, 71
    btok_even 12, 72, 73
    btok_odd  13, 74, 75
    btok_even 14, 76, 77
    btok_odd  15, 78, 79
    btok_even 16, 80, 81
    btok_odd  17, 82, 83
    btok_even 18, 84, 85
    btok_odd  19, 86, 87
    btok_even 20, 88, 89
    btok_odd  21, 90, 91
    btok_even 22, 92, 93
    btok_odd  23, 94, 95
    btok_even 24, 96, 97
    btok_odd  25, 98, 99
    btok_even 26, 100, 101
    btok_odd  27, 102, 103
    btok_even 28, 104, 105
    btok_odd  29, 106, 107
    btok_even 30, 108, 109
    btok_last31 110, 111

.Ltok_done:
    s_add_u32 s18, s18, 0x400               // W += 1024 B (512 BF16)
    s_addc_u32 s19, s19, 0
    s_add_u32 s22, s22, 0x800               // X += 2048 B (512 F32)
    s_addc_u32 s23, s23, 0
    s_sub_u32 s30, s30, s31
    s_branch .Lkloop

.Lreduce:
    s_lshl_b32 s26, s10, 2
    s_lshr_b32 s27, s10, 30

    s_mul_i32 s34, s17, s10
    s_mul_hi_u32 s35, s17, s10
    s_add_u32 s34, s34, s16
    s_addc_u32 s35, s35, 0
    s_lshr_b32 s36, s34, 30
    s_lshl_b32 s34, s34, 2
    s_lshl_b32 s35, s35, 2
    s_add_u32 s35, s35, s36
    s_add_u32 s34, s8, s34
    s_addc_u32 s35, s9, s35

    bred_store 0, 48, 49
    bred_store 1, 50, 51
    bred_store 2, 52, 53
    bred_store 3, 54, 55
    bred_store 4, 56, 57
    bred_store 5, 58, 59
    bred_store 6, 60, 61
    bred_store 7, 62, 63
    bred_store 8, 64, 65
    bred_store 9, 66, 67
    bred_store 10, 68, 69
    bred_store 11, 70, 71
    bred_store 12, 72, 73
    bred_store 13, 74, 75
    bred_store 14, 76, 77
    bred_store 15, 78, 79
    bred_store 16, 80, 81
    bred_store 17, 82, 83
    bred_store 18, 84, 85
    bred_store 19, 86, 87
    bred_store 20, 88, 89
    bred_store 21, 90, 91
    bred_store 22, 92, 93
    bred_store 23, 94, 95
    bred_store 24, 96, 97
    bred_store 25, 98, 99
    bred_store 26, 100, 101
    bred_store 27, 102, 103
    bred_store 28, 104, 105
    bred_store 29, 106, 107
    bred_store 30, 108, 109
    bred_store 31, 110, 111

.Ldone:
    s_endpgm
