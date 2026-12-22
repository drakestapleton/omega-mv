// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3v3 MI300X (gfx942) Double-Buffered CDNA3 MFMA 64x64 Matrix-Core Batched FP8 b128f GEMM.
// For B > 32 prompts: cuts W HBM/MALL loads & FP8->BF16 conversions in HALF vs 64x32!
// Grid: (ceil(M/64), ceil(B/64)), workgroup: 256 threads (4 waves), 96 VGPRs, 34816 B LDS.
// Each wave computes 32 rows x 32 tokens (4x v_mfma_f32_16x16x16_bf16 tiles) in VGPRs.
// ABI (44 bytes): W(0:8), X(8:8), scale_inv(16:8), Y(24:8), M(32:4), K(36:4), B(40:4).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text

.macro fp8_to_bf16x4_64 wreg, dlo, dhi
    v_and_b32 v84, s31, \wreg
    v_add_u32 v84, s31, v84
    v_or_b32  v84, s31, v84
    v_and_b32 \wreg, \wreg, v84
    v_cvt_pk_f32_fp8_e32 v[86:87], \wreg
    v_perm_b32 \dlo, v87, v86, s30
    v_lshrrev_b32 v85, 16, \wreg
    v_cvt_pk_f32_fp8_e32 v[86:87], v85
    v_perm_b32 \dhi, v87, v86, s30
.endm

.macro f32x2_to_bf16x2_64 rlo, rhi, dst
    v_lshrrev_b32 v84, 16, \rlo
    v_and_b32 v84, 1, v84
    v_add_u32 v84, 0x7fff, v84
    v_add_u32 v84, \rlo, v84
    v_lshrrev_b32 v85, 16, \rhi
    v_and_b32 v85, 1, v85
    v_add_u32 v85, 0x7fff, v85
    v_add_u32 v85, \rhi, v85
    v_perm_b32 \dst, v85, v84, s30
.endm

.p2align 8
.globl fp8gemm_mfma64_e3
.type fp8gemm_mfma64_e3,@function
fp8gemm_mfma64_e3:
    s_load_dwordx4 s[4:7], s[0:1], 0x0      // W, X
    s_load_dwordx4 s[8:11], s[0:1], 0x10    // scale_inv, Y
    s_load_dwordx2 s[12:13], s[0:1], 0x20   // M, K
    s_load_dword s14, s[0:1], 0x28          // B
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

    s_lshl_b32 s15, s15, 6                  // row_base = m_tile * 64
    s_lshl_b32 s16, s3, 6                   // tok_base = gy * 64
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

    // W base -> s[20:21], X0 base -> s[22:23], X1 base (tok_base+32) -> s[42:43]
    s_mul_i32 s34, s15, s13
    s_mul_hi_u32 s35, s15, s13
    s_add_u32 s20, s4, s34
    s_addc_u32 s21, s5, s35

    s_lshl_b32 s27, s13, 2                  // K * 4
    s_mul_i32 s34, s16, s27
    s_mul_hi_u32 s35, s16, s27
    s_add_u32 s22, s6, s34
    s_addc_u32 s23, s7, s35

    s_lshl_b32 s44, s27, 5                  // 32 * K * 4
    s_add_u32 s42, s22, s44
    s_addc_u32 s43, s23, 0

    s_mov_b32 s30, 0x07060302
    s_mov_b32 s31, 0x7f7f7f7f

    v_and_b32 v0, 0x3ff, v0
    v_lshrrev_b32 v84, 3, v0                // ld_r (0..31)
    v_and_b32 v85, 7, v0                    // ld_c (0..7)

    s_sub_u32 s34, s12, 1
    s_sub_u32 s34, s34, s15
    v_min_u32 v86, v84, s34
    v_mul_lo_u32 v77, v86, s13
    v_lshlrev_b32 v87, 4, v85
    v_add_u32 v77, v77, v87                 // v77 = W rel off row0

    v_add_u32 v86, 32, v84
    v_min_u32 v86, v86, s34
    v_mul_lo_u32 v78, v86, s13
    v_add_u32 v78, v78, v87                 // v78 = W rel off row1

    v_mul_lo_u32 v79, v84, s27
    v_lshlrev_b32 v87, 6, v85
    v_add_u32 v79, v79, v87                 // v79 = X rel off (for both 0..31 and 32..63)
    v_add_u32 v80, s16, v84                 // tok0 = tok_base + ld_r
    v_add_u32 v81, 32, v80                  // tok1 = tok_base + 32 + ld_r

    s_mov_b32 s38, 272
    v_mul_lo_u32 v82, s38, v84
    v_lshlrev_b32 v87, 5, v85
    v_add_u32 v82, v82, v87                 // v82 = LDS write off (W0:+0, W1:+8704, X0:+17408, X1:+26112)

    // Wave read addrs: wave_m = wave & 1 (32 rows), wave_n = wave >> 1 (32 toks)
    v_lshrrev_b32 v84, 6, v0
    v_and_b32 v85, 1, v84                   // wave_m
    v_lshrrev_b32 v86, 1, v84               // wave_n
    v_and_b32 v87, 15, v0                   // lr
    v_and_b32 v88, 63, v0
    v_lshrrev_b32 v88, 4, v88               // lg
    v_lshlrev_b32 v89, 3, v88               // lg * 8

    // v1 = X0_lds read addr = 17408 + (wave_n*32 + lr)*272 + lg*8; v76 = X1_lds = v1 + 4352
    v_lshlrev_b32 v1, 5, v86
    v_add_u32 v1, v1, v87
    v_mul_lo_u32 v1, s38, v1
    v_add_u32 v1, v1, v89
    v_add_u32 v1, 17408, v1
    v_add_u32 v76, 4352, v1

    // v2 = W0_lds read addr = (wave_m*32 + lr)*272 + lg*8; v3 = W1_lds = v2 + 4352
    v_lshlrev_b32 v2, 5, v85
    v_add_u32 v2, v2, v87
    v_mul_lo_u32 v2, s38, v2
    v_add_u32 v2, v2, v89
    v_add_u32 v3, 4352, v2

    // Zero 16 running FP32 accumulators v[4:19]
    .irp r, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19
        v_mov_b32 v\r, 0
    .endr

    // Prologue: prefetch k=0 W + scale from HBM
    global_load_dwordx4 v[36:39], v77, s[20:21] nt
    global_load_dwordx4 v[40:43], v78, s[20:21] nt
    s_and_b32 s40, s18, 2
    s_and_b32 s36, s18, 0xfffffffc
    s_mov_b32 s37, s19
    s_load_dword s39, s[36:37], 0
    s_add_u32 s20, s20, 128
    s_addc_u32 s21, s21, 0
    s_add_u32 s18, s18, 2
    s_addc_u32 s19, s19, 0

    s_mov_b32 s24, 0

.Lkloop:
    // Load X0 (toks 0..31)
    v_cmp_lt_u32 vcc, v80, s14
    s_and_saveexec_b64 s[32:33], vcc
    global_load_dwordx4 v[44:47], v79, s[22:23]
    global_load_dwordx4 v[48:51], v79, s[22:23] offset:16
    global_load_dwordx4 v[52:55], v79, s[22:23] offset:32
    global_load_dwordx4 v[56:59], v79, s[22:23] offset:48
    s_xor_b64 exec, exec, s[32:33]
    .irp r, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59
        v_mov_b32 v\r, 0
    .endr
    s_mov_b64 exec, s[32:33]
    s_add_u32 s22, s22, 512
    s_addc_u32 s23, s23, 0

    s_waitcnt vmcnt(0) lgkmcnt(0)

    // Unpack scale -> s29 = 2.0 * scale
    s_cmp_eq_u32 s40, 0
    s_cbranch_scc0 .Lsc_hi
    s_lshl_b32 s29, s39, 16
    s_branch .Lsc_ok
.Lsc_hi:
    s_and_b32 s29, s39, 0xffff0000
.Lsc_ok:
    v_mul_f32 v89, 2.0, s29
    s_nop 1
    v_readfirstlane_b32 s29, v89

    // Convert X0 -> X_lds (+17408)
    f32x2_to_bf16x2_64 v44, v45, v60
    f32x2_to_bf16x2_64 v46, v47, v61
    f32x2_to_bf16x2_64 v48, v49, v62
    f32x2_to_bf16x2_64 v50, v51, v63
    ds_write_b128 v82, v[60:63] offset:17408
    f32x2_to_bf16x2_64 v52, v53, v64
    f32x2_to_bf16x2_64 v54, v55, v65
    f32x2_to_bf16x2_64 v56, v57, v66
    f32x2_to_bf16x2_64 v58, v59, v67
    ds_write_b128 v82, v[64:67] offset:17424

    // Issue X1 (toks 32..63) load WHILE converting W -> W_lds!
    v_cmp_lt_u32 vcc, v81, s14
    s_and_saveexec_b64 s[32:33], vcc
    global_load_dwordx4 v[44:47], v79, s[42:43]
    global_load_dwordx4 v[48:51], v79, s[42:43] offset:16
    global_load_dwordx4 v[52:55], v79, s[42:43] offset:32
    global_load_dwordx4 v[56:59], v79, s[42:43] offset:48
    s_xor_b64 exec, exec, s[32:33]
    .irp r, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59
        v_mov_b32 v\r, 0
    .endr
    s_mov_b64 exec, s[32:33]
    s_add_u32 s42, s42, 512
    s_addc_u32 s43, s43, 0

    // Convert W -> W_lds (+0, +8704) while X1 loads return!
    fp8_to_bf16x4_64 v36, v60, v61
    fp8_to_bf16x4_64 v37, v62, v63
    ds_write_b128 v82, v[60:63]
    fp8_to_bf16x4_64 v38, v64, v65
    fp8_to_bf16x4_64 v39, v66, v67
    ds_write_b128 v82, v[64:67] offset:16

    fp8_to_bf16x4_64 v40, v60, v61
    fp8_to_bf16x4_64 v41, v62, v63
    ds_write_b128 v82, v[60:63] offset:8704
    fp8_to_bf16x4_64 v42, v64, v65
    fp8_to_bf16x4_64 v43, v66, v67
    ds_write_b128 v82, v[64:67] offset:8720

    s_waitcnt vmcnt(0)

    // Convert X1 -> X_lds (+26112)
    f32x2_to_bf16x2_64 v44, v45, v60
    f32x2_to_bf16x2_64 v46, v47, v61
    f32x2_to_bf16x2_64 v48, v49, v62
    f32x2_to_bf16x2_64 v50, v51, v63
    ds_write_b128 v82, v[60:63] offset:26112
    f32x2_to_bf16x2_64 v52, v53, v64
    f32x2_to_bf16x2_64 v54, v55, v65
    f32x2_to_bf16x2_64 v56, v57, v66
    f32x2_to_bf16x2_64 v58, v59, v67
    ds_write_b128 v82, v[64:67] offset:26128

    s_waitcnt lgkmcnt(0)
    s_barrier

    // OVERLAPPED PREFETCH: issue next k+128 W (HBM nt) + next scale right BEFORE all 32 MFMAs!
    s_add_u32 s24, s24, 128
    s_cmp_lt_u32 s24, s13
    s_cbranch_scc0 .Lno_pf
    global_load_dwordx4 v[36:39], v77, s[20:21] nt
    global_load_dwordx4 v[40:43], v78, s[20:21] nt
    s_and_b32 s40, s18, 2
    s_and_b32 s36, s18, 0xfffffffc
    s_mov_b32 s37, s19
    s_load_dword s39, s[36:37], 0
    s_add_u32 s20, s20, 128
    s_addc_u32 s21, s21, 0
    s_add_u32 s18, s18, 2
    s_addc_u32 s19, s19, 0
.Lno_pf:

    // Pipelined 8-step CDNA3 MFMA (32x v_mfma_f32_16x16x16_bf16 per wave per 128-K!)
    ds_read_b64 v[60:61], v1
    ds_read_b64 v[62:63], v76
    ds_read_b64 v[64:65], v2
    ds_read_b64 v[66:67], v3

    ds_read_b64 v[68:69], v1  offset:32
    ds_read_b64 v[70:71], v76 offset:32
    ds_read_b64 v[72:73], v2  offset:32
    ds_read_b64 v[74:75], v3  offset:32
    s_waitcnt lgkmcnt(4)
    v_mfma_f32_16x16x16_bf16 v[20:23], v[60:61], v[64:65], 0
    v_mfma_f32_16x16x16_bf16 v[24:27], v[60:61], v[66:67], 0
    v_mfma_f32_16x16x16_bf16 v[28:31], v[62:63], v[64:65], 0
    v_mfma_f32_16x16x16_bf16 v[32:35], v[62:63], v[66:67], 0

    .irp step, 1, 2, 3, 4, 5, 6
        .set nxt_off, (\step + 1) * 32
        .if \step & 1
            ds_read_b64 v[60:61], v1  offset:nxt_off
            ds_read_b64 v[62:63], v76 offset:nxt_off
            ds_read_b64 v[64:65], v2  offset:nxt_off
            ds_read_b64 v[66:67], v3  offset:nxt_off
            s_waitcnt lgkmcnt(4)
            v_mfma_f32_16x16x16_bf16 v[20:23], v[68:69], v[72:73], v[20:23]
            v_mfma_f32_16x16x16_bf16 v[24:27], v[68:69], v[74:75], v[24:27]
            v_mfma_f32_16x16x16_bf16 v[28:31], v[70:71], v[72:73], v[28:31]
            v_mfma_f32_16x16x16_bf16 v[32:35], v[70:71], v[74:75], v[32:35]
        .else
            ds_read_b64 v[68:69], v1  offset:nxt_off
            ds_read_b64 v[70:71], v76 offset:nxt_off
            ds_read_b64 v[72:73], v2  offset:nxt_off
            ds_read_b64 v[74:75], v3  offset:nxt_off
            s_waitcnt lgkmcnt(4)
            v_mfma_f32_16x16x16_bf16 v[20:23], v[60:61], v[64:65], v[20:23]
            v_mfma_f32_16x16x16_bf16 v[24:27], v[60:61], v[66:67], v[24:27]
            v_mfma_f32_16x16x16_bf16 v[28:31], v[62:63], v[64:65], v[28:31]
            v_mfma_f32_16x16x16_bf16 v[32:35], v[62:63], v[66:67], v[32:35]
        .endif
    .endr

    s_waitcnt lgkmcnt(0)
    v_mfma_f32_16x16x16_bf16 v[20:23], v[68:69], v[72:73], v[20:23]
    v_mfma_f32_16x16x16_bf16 v[24:27], v[68:69], v[74:75], v[24:27]
    v_mfma_f32_16x16x16_bf16 v[28:31], v[70:71], v[72:73], v[28:31]
    v_mfma_f32_16x16x16_bf16 v[32:35], v[70:71], v[74:75], v[32:35]
    s_nop 10

    // Scale ONCE per 128-K block into v[4:19]
    .irp i, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15
        v_fma_f32 v[4+\i], s29, v[20+\i], v[4+\i]
    .endr

    s_barrier
    s_cmp_lt_u32 s24, s13
    s_cbranch_scc1 .Lkloop

    // Epilogue: store coalesced Y[tok, row] for both n0 (toks +0..15) and n1 (toks +16..31)
    v_lshrrev_b32 v84, 6, v0
    v_and_b32 v85, 1, v84                   // wave_m
    v_lshrrev_b32 v86, 1, v84               // wave_n
    v_and_b32 v87, 15, v0                   // lr
    v_and_b32 v88, 63, v0
    v_lshrrev_b32 v88, 4, v88               // lg

    v_lshlrev_b32 v20, 5, v85
    v_add_u32 v20, v20, v87
    v_add_u32 v20, s15, v20                 // r0
    v_add_u32 v21, 16, v20                  // r1

    v_lshlrev_b32 v22, 5, v86               // wave_n * 32
    v_lshlrev_b32 v23, 2, v88               // lg * 4
    v_add_u32 v22, v22, v23
    v_add_u32 v22, s16, v22                 // t0 (n0)
    v_add_u32 v23, 16, v22                  // t1 (n1)

    s_lshl_b32 s28, s12, 2                  // M * 4

    .irp idx, 0, 1, 2, 3
        // n0 tile (v[4+idx], v[8+idx])
        v_add_u32 v24, \idx, v22
        v_cmp_lt_u32 vcc, v24, s14
        s_and_saveexec_b64 s[32:33], vcc
        v_mul_lo_u32 v26, v24, s28
        v_mul_hi_u32 v27, v24, s28
        v_lshlrev_b32 v25, 2, v20
        v_add_co_u32 v26, vcc, v26, v25
        v_addc_co_u32 v27, vcc, 0, v27, vcc
        v_mov_b32 v89, s11
        v_add_co_u32 v26, vcc, s10, v26
        v_addc_co_u32 v27, vcc, v89, v27, vcc
        v_cmp_lt_u32 vcc, v20, s12
        s_and_saveexec_b64 s[34:35], vcc
        global_store_dword v[26:27], v[4+\idx], off
        s_mov_b64 exec, s[34:35]
        v_cmp_lt_u32 vcc, v21, s12
        s_and_saveexec_b64 s[34:35], vcc
        global_store_dword v[26:27], v[8+\idx], off offset:64
        s_mov_b64 exec, s[34:35]
        s_mov_b64 exec, s[32:33]

        // n1 tile (v[12+idx], v[16+idx])
        v_add_u32 v24, \idx, v23
        v_cmp_lt_u32 vcc, v24, s14
        s_and_saveexec_b64 s[32:33], vcc
        v_mul_lo_u32 v26, v24, s28
        v_mul_hi_u32 v27, v24, s28
        v_lshlrev_b32 v25, 2, v20
        v_add_co_u32 v26, vcc, v26, v25
        v_addc_co_u32 v27, vcc, 0, v27, vcc
        v_mov_b32 v89, s11
        v_add_co_u32 v26, vcc, s10, v26
        v_addc_co_u32 v27, vcc, v89, v27, vcc
        v_cmp_lt_u32 vcc, v20, s12
        s_and_saveexec_b64 s[34:35], vcc
        global_store_dword v[26:27], v[12+\idx], off
        s_mov_b64 exec, s[34:35]
        v_cmp_lt_u32 vcc, v21, s12
        s_and_saveexec_b64 s[34:35], vcc
        global_store_dword v[26:27], v[16+\idx], off offset:64
        s_mov_b64 exec, s[34:35]
        s_mov_b64 exec, s[32:33]
    .endr

.Ldone:
    s_endpgm
