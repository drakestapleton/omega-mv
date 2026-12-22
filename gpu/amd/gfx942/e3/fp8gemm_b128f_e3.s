// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3v3 MI300X (gfx942) Double-Buffered CDNA3 MFMA 64x32 Matrix-Core Batched FP8 b128f GEMM.
// Overlaps next-K HBM W + scale prefetch right behind all 16 v_mfma_f32_16x16x16_bf16 ops!
// Grid: (ceil(M/64), ceil(B/32)), workgroup: 256 threads (4 waves), 64 VGPRs, 26112 B LDS.
// ABI (44 bytes): W(0:8), X(8:8), scale_inv(16:8), Y(24:8), M(32:4), K(36:4), B(40:4).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text

.macro fp8_to_bf16x4 wreg, dlo, dhi
    v_and_b32 v53, s31, \wreg
    v_add_u32 v53, s31, v53
    v_or_b32  v53, s31, v53
    v_and_b32 \wreg, \wreg, v53
    v_cvt_pk_f32_fp8_e32 v[54:55], \wreg
    v_perm_b32 \dlo, v55, v54, s30
    v_lshrrev_b32 v56, 16, \wreg
    v_cvt_pk_f32_fp8_e32 v[54:55], v56
    v_perm_b32 \dhi, v55, v54, s30
.endm

.macro f32x2_to_bf16x2 rlo, rhi, dst
    v_lshrrev_b32 v53, 16, \rlo
    v_and_b32 v53, 1, v53
    v_add_u32 v53, 0x7fff, v53
    v_add_u32 v53, \rlo, v53
    v_lshrrev_b32 v54, 16, \rhi
    v_and_b32 v54, 1, v54
    v_add_u32 v54, 0x7fff, v54
    v_add_u32 v54, \rhi, v54
    v_perm_b32 \dst, v54, v53, s30
.endm

.p2align 8
.globl fp8gemm_b128f_e3
.type fp8gemm_b128f_e3,@function
fp8gemm_b128f_e3:
    s_load_dwordx4 s[4:7], s[0:1], 0x0      // s[4:5]=W, s[6:7]=X
    s_load_dwordx4 s[8:11], s[0:1], 0x10    // s[8:9]=scale_inv, s[10:11]=Y
    s_load_dwordx2 s[12:13], s[0:1], 0x20   // s12=M, s13=K
    s_load_dword s14, s[0:1], 0x28          // s14=B
    s_waitcnt lgkmcnt(0)

    // XCD-swizzled M-tile
    s_add_u32 s34, s12, 63
    s_lshr_b32 s34, s34, 6
    s_and_b32 s35, s34, 7
    s_cmp_eq_u32 s35, 0
    s_cbranch_scc0 .Llin_m
    s_lshr_b32 s35, s34, 3
    s_and_b32 s15, s2, 7
    s_lshr_b32 s36, s2, 3
    s_mul_i32 s15, s15, s35
    s_add_u32 s15, s15, s36
    s_branch .Lhave_m
.Llin_m:
    s_mov_b32 s15, s2
.Lhave_m:
    s_cmp_ge_u32 s15, s34
    s_cbranch_scc1 .Ldone

    s_lshl_b32 s15, s15, 6                  // row_base
    s_lshl_b32 s16, s3, 5                   // tok_base
    s_cmp_ge_u32 s16, s14
    s_cbranch_scc1 .Ldone

    // Scale base -> s[18:19]
    s_add_u32 s17, s13, 127
    s_lshr_b32 s17, s17, 7
    s_lshr_b32 s34, s15, 7
    s_mul_i32 s35, s34, s17
    s_mul_hi_u32 s36, s34, s17
    s_lshr_b32 s37, s35, 31
    s_lshl_b32 s35, s35, 1
    s_lshl_b32 s36, s36, 1
    s_add_u32 s36, s36, s37
    s_add_u32 s18, s8, s35
    s_addc_u32 s19, s9, s36

    // W base -> s[20:21], X base -> s[22:23]
    s_mul_i32 s34, s15, s13
    s_mul_hi_u32 s35, s15, s13
    s_add_u32 s20, s4, s34
    s_addc_u32 s21, s5, s35

    s_lshl_b32 s27, s13, 2
    s_mul_i32 s34, s16, s27
    s_mul_hi_u32 s35, s16, s27
    s_add_u32 s22, s6, s34
    s_addc_u32 s23, s7, s35

    s_mov_b32 s30, 0x07060302
    s_mov_b32 s31, 0x7f7f7f7f

    v_and_b32 v0, 0x3ff, v0
    v_lshrrev_b32 v53, 3, v0                // ld_r (0..31)
    v_and_b32 v54, 7, v0                    // ld_c (0..7)

    s_sub_u32 s34, s12, 1
    s_sub_u32 s34, s34, s15
    v_min_u32 v55, v53, s34
    v_mul_lo_u32 v28, v55, s13
    v_lshlrev_b32 v56, 4, v54
    v_add_u32 v28, v28, v56

    v_add_u32 v55, 32, v53
    v_min_u32 v55, v55, s34
    v_mul_lo_u32 v29, v55, s13
    v_add_u32 v29, v29, v56

    v_mul_lo_u32 v30, v53, s27
    v_lshlrev_b32 v56, 6, v54
    v_add_u32 v30, v30, v56
    v_add_u32 v52, s16, v53

    s_mov_b32 s38, 272
    v_mul_lo_u32 v31, s38, v53
    v_lshlrev_b32 v56, 5, v54
    v_add_u32 v31, v31, v56

    v_lshrrev_b32 v53, 6, v0
    v_and_b32 v54, 1, v53
    v_lshrrev_b32 v55, 1, v53
    v_and_b32 v56, 15, v0
    v_and_b32 v57, 63, v0
    v_lshrrev_b32 v57, 4, v57
    v_lshlrev_b32 v58, 3, v57

    v_lshlrev_b32 v1, 4, v55
    v_add_u32 v1, v1, v56
    v_mul_lo_u32 v1, s38, v1
    v_add_u32 v1, v1, v58
    v_add_u32 v1, 17408, v1

    v_lshlrev_b32 v2, 5, v54
    v_add_u32 v2, v2, v56
    v_mul_lo_u32 v2, s38, v2
    v_add_u32 v2, v2, v58
    v_add_u32 v3, 4352, v2

    v_mov_b32 v4, 0
    v_mov_b32 v5, 0
    v_mov_b32 v6, 0
    v_mov_b32 v7, 0
    v_mov_b32 v8, 0
    v_mov_b32 v9, 0
    v_mov_b32 v10, 0
    v_mov_b32 v11, 0

    // Prologue: prefetch k=0 W + scale from HBM!
    global_load_dwordx4 v[20:23], v28, s[20:21] nt
    global_load_dwordx4 v[24:27], v29, s[20:21] nt
    s_and_b32 s40, s18, 2                   // s40 = current scale bit1
    s_and_b32 s36, s18, 0xfffffffc
    s_mov_b32 s37, s19
    s_load_dword s39, s[36:37], 0           // s39 = raw scale dword
    s_add_u32 s20, s20, 128
    s_addc_u32 s21, s21, 0
    s_add_u32 s18, s18, 2
    s_addc_u32 s19, s19, 0

    s_mov_b32 s24, 0                        // k = 0

.Lkloop:
    // Load X for current k (cached L2/MALL)
    v_cmp_lt_u32 vcc, v52, s14
    s_and_saveexec_b64 s[32:33], vcc
    global_load_dwordx4 v[36:39], v30, s[22:23]
    global_load_dwordx4 v[40:43], v30, s[22:23] offset:16
    global_load_dwordx4 v[44:47], v30, s[22:23] offset:32
    global_load_dwordx4 v[48:51], v30, s[22:23] offset:48
    s_xor_b64 exec, exec, s[32:33]
    v_mov_b32 v36, 0
    v_mov_b32 v37, 0
    v_mov_b32 v38, 0
    v_mov_b32 v39, 0
    v_mov_b32 v40, 0
    v_mov_b32 v41, 0
    v_mov_b32 v42, 0
    v_mov_b32 v43, 0
    v_mov_b32 v44, 0
    v_mov_b32 v45, 0
    v_mov_b32 v46, 0
    v_mov_b32 v47, 0
    v_mov_b32 v48, 0
    v_mov_b32 v49, 0
    v_mov_b32 v50, 0
    v_mov_b32 v51, 0
    s_mov_b64 exec, s[32:33]
    s_add_u32 s22, s22, 512
    s_addc_u32 s23, s23, 0

    s_waitcnt vmcnt(0) lgkmcnt(0)

    // Unpack current BF16 scale -> s29 = 2.0 * scale
    s_cmp_eq_u32 s40, 0
    s_cbranch_scc0 .Lsc_hi
    s_lshl_b32 s29, s39, 16
    s_branch .Lsc_ok
.Lsc_hi:
    s_and_b32 s29, s39, 0xffff0000
.Lsc_ok:
    v_mul_f32 v59, 2.0, s29
    s_nop 1
    v_readfirstlane_b32 s29, v59

    // Convert X -> X_lds (+17408)
    f32x2_to_bf16x2 v36, v37, v36
    f32x2_to_bf16x2 v38, v39, v37
    f32x2_to_bf16x2 v40, v41, v38
    f32x2_to_bf16x2 v42, v43, v39
    ds_write_b128 v31, v[36:39] offset:17408
    f32x2_to_bf16x2 v44, v45, v40
    f32x2_to_bf16x2 v46, v47, v41
    f32x2_to_bf16x2 v48, v49, v42
    f32x2_to_bf16x2 v50, v51, v43
    ds_write_b128 v31, v[40:43] offset:17424

    // Convert W -> W_lds (+0, +8704)
    fp8_to_bf16x4 v20, v36, v37
    fp8_to_bf16x4 v21, v38, v39
    ds_write_b128 v31, v[36:39]
    fp8_to_bf16x4 v22, v40, v41
    fp8_to_bf16x4 v23, v42, v43
    ds_write_b128 v31, v[40:43] offset:16

    fp8_to_bf16x4 v24, v36, v37
    fp8_to_bf16x4 v25, v38, v39
    ds_write_b128 v31, v[36:39] offset:8704
    fp8_to_bf16x4 v26, v40, v41
    fp8_to_bf16x4 v27, v42, v43
    ds_write_b128 v31, v[40:43] offset:8720

    s_waitcnt lgkmcnt(0)
    s_barrier

    // OVERLAPPED PREFETCH: issue next k+128 W (HBM nt) + next scale right BEFORE the 16 MFMAs!
    s_add_u32 s24, s24, 128
    s_cmp_lt_u32 s24, s13
    s_cbranch_scc0 .Lno_pf
    global_load_dwordx4 v[20:23], v28, s[20:21] nt
    global_load_dwordx4 v[24:27], v29, s[20:21] nt
    s_and_b32 s40, s18, 2
    s_and_b32 s36, s18, 0xfffffffc
    s_mov_b32 s37, s19
    s_load_dword s39, s[36:37], 0
    s_add_u32 s20, s20, 128
    s_addc_u32 s21, s21, 0
    s_add_u32 s18, s18, 2
    s_addc_u32 s19, s19, 0
.Lno_pf:

    // Pipelined 8-step CDNA3 MFMA over 128-K block (overlaps next-K HBM W fetch!)
    ds_read_b64 v[32:33], v1
    ds_read_b64 v[34:35], v2
    ds_read_b64 v[36:37], v3

    ds_read_b64 v[38:39], v1 offset:32
    ds_read_b64 v[40:41], v2 offset:32
    ds_read_b64 v[42:43], v3 offset:32
    s_waitcnt lgkmcnt(3)
    v_mfma_f32_16x16x16_bf16 v[12:15], v[32:33], v[34:35], 0
    v_mfma_f32_16x16x16_bf16 v[16:19], v[32:33], v[36:37], 0

    ds_read_b64 v[32:33], v1 offset:64
    ds_read_b64 v[34:35], v2 offset:64
    ds_read_b64 v[36:37], v3 offset:64
    s_waitcnt lgkmcnt(3)
    v_mfma_f32_16x16x16_bf16 v[12:15], v[38:39], v[40:41], v[12:15]
    v_mfma_f32_16x16x16_bf16 v[16:19], v[38:39], v[42:43], v[16:19]

    ds_read_b64 v[38:39], v1 offset:96
    ds_read_b64 v[40:41], v2 offset:96
    ds_read_b64 v[42:43], v3 offset:96
    s_waitcnt lgkmcnt(3)
    v_mfma_f32_16x16x16_bf16 v[12:15], v[32:33], v[34:35], v[12:15]
    v_mfma_f32_16x16x16_bf16 v[16:19], v[32:33], v[36:37], v[16:19]

    ds_read_b64 v[32:33], v1 offset:128
    ds_read_b64 v[34:35], v2 offset:128
    ds_read_b64 v[36:37], v3 offset:128
    s_waitcnt lgkmcnt(3)
    v_mfma_f32_16x16x16_bf16 v[12:15], v[38:39], v[40:41], v[12:15]
    v_mfma_f32_16x16x16_bf16 v[16:19], v[38:39], v[42:43], v[16:19]

    ds_read_b64 v[38:39], v1 offset:160
    ds_read_b64 v[40:41], v2 offset:160
    ds_read_b64 v[42:43], v3 offset:160
    s_waitcnt lgkmcnt(3)
    v_mfma_f32_16x16x16_bf16 v[12:15], v[32:33], v[34:35], v[12:15]
    v_mfma_f32_16x16x16_bf16 v[16:19], v[32:33], v[36:37], v[16:19]

    ds_read_b64 v[32:33], v1 offset:192
    ds_read_b64 v[34:35], v2 offset:192
    ds_read_b64 v[36:37], v3 offset:192
    s_waitcnt lgkmcnt(3)
    v_mfma_f32_16x16x16_bf16 v[12:15], v[38:39], v[40:41], v[12:15]
    v_mfma_f32_16x16x16_bf16 v[16:19], v[38:39], v[42:43], v[16:19]

    ds_read_b64 v[38:39], v1 offset:224
    ds_read_b64 v[40:41], v2 offset:224
    ds_read_b64 v[42:43], v3 offset:224
    s_waitcnt lgkmcnt(3)
    v_mfma_f32_16x16x16_bf16 v[12:15], v[32:33], v[34:35], v[12:15]
    v_mfma_f32_16x16x16_bf16 v[16:19], v[32:33], v[36:37], v[16:19]

    s_waitcnt lgkmcnt(0)
    v_mfma_f32_16x16x16_bf16 v[12:15], v[38:39], v[40:41], v[12:15]
    v_mfma_f32_16x16x16_bf16 v[16:19], v[38:39], v[42:43], v[16:19]
    s_nop 10

    v_fma_f32 v4,  s29, v12, v4
    v_fma_f32 v5,  s29, v13, v5
    v_fma_f32 v6,  s29, v14, v6
    v_fma_f32 v7,  s29, v15, v7
    v_fma_f32 v8,  s29, v16, v8
    v_fma_f32 v9,  s29, v17, v9
    v_fma_f32 v10, s29, v18, v10
    v_fma_f32 v11, s29, v19, v11

    s_barrier
    s_cmp_lt_u32 s24, s13
    s_cbranch_scc1 .Lkloop

    // Epilogue: store coalesced Y[tok, row]
    v_lshrrev_b32 v53, 6, v0
    v_and_b32 v54, 1, v53
    v_lshrrev_b32 v55, 1, v53
    v_and_b32 v56, 15, v0
    v_and_b32 v57, 63, v0
    v_lshrrev_b32 v57, 4, v57

    v_lshlrev_b32 v20, 5, v54
    v_add_u32 v20, v20, v56
    v_add_u32 v20, s15, v20
    v_add_u32 v21, 16, v20

    v_lshlrev_b32 v22, 4, v55
    v_lshlrev_b32 v23, 2, v57
    v_add_u32 v22, v22, v23
    v_add_u32 v22, s16, v22

    s_lshl_b32 s28, s12, 2

    .irp idx, 0, 1, 2, 3
        v_add_u32 v24, \idx, v22
        v_cmp_lt_u32 vcc, v24, s14
        s_and_saveexec_b64 s[32:33], vcc
        v_mul_lo_u32 v26, v24, s28
        v_mul_hi_u32 v27, v24, s28
        v_lshlrev_b32 v25, 2, v20
        v_add_co_u32 v26, vcc, v26, v25
        v_addc_co_u32 v27, vcc, 0, v27, vcc
        v_mov_b32 v58, s11
        v_add_co_u32 v26, vcc, s10, v26
        v_addc_co_u32 v27, vcc, v58, v27, vcc
        v_cmp_lt_u32 vcc, v20, s12
        s_and_saveexec_b64 s[34:35], vcc
        global_store_dword v[26:27], v[4+\idx], off
        s_mov_b64 exec, s[34:35]
        v_cmp_lt_u32 vcc, v21, s12
        s_and_saveexec_b64 s[34:35], vcc
        global_store_dword v[26:27], v[8+\idx], off offset:64
        s_mov_b64 exec, s[34:35]
        s_mov_b64 exec, s[32:33]
    .endr

.Ldone:
    s_endpgm
