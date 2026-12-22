// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3v3 MI300X (gfx942) Fused gdnconv4_step + gdnqknorm kernel (decode).
// Grid: (80, 1), workgroup: 64 lanes (128 channels/wave = 1 head/wave across 10,240 ch).
// Eliminates 48 dispatches + 48 full-GPU barriers + 48 x 40 KB co L2/HBM roundtrips!
// Waves 0..15 (Q heads): conv4 + SiLU + L2-norm + 1/sqrt(128) -> write qkn directly.
// Waves 16..31 (K heads): conv4 + SiLU + L2-norm -> write qkn directly.
// Waves 32..79 (V heads): conv4 + SiLU -> write co (+16384..40959) directly.
// ABI (56 bytes): qkv(0:8), conv_w(8:8), s0(16:8), s1(24:8), qkn(32:8), co(40:8), pos(48:8).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text

.macro bf16_rne_cq reg
    v_lshrrev_b32 v28, 16, \reg
    v_and_b32 v28, 1, v28
    v_add_u32 v28, 0x7fff, v28
    v_add_u32 v28, \reg, v28
    v_and_b32 \reg, 0xffff0000, v28
.endm

.macro conv4_silu xreg, w0, w1, w2, w3, h0, h1, h2, outreg
    bf16_rne_cq \xreg
    v_mov_b32 \outreg, 0
    v_fmac_f32 \outreg, \w0, \h0
    v_fmac_f32 \outreg, \w1, \h1
    v_fmac_f32 \outreg, \w2, \h2
    v_fmac_f32 \outreg, \w3, \xreg
    bf16_rne_cq \outreg
    v_and_b32 v24, 0x7fffffff, \outreg
    v_xor_b32 v24, 0x80000000, v24
    v_mul_f32 v24, 0x3fb8aa3b, v24
    v_exp_f32 v24, v24
    s_nop 0
    v_add_f32 v25, 1.0, v24
    v_rcp_f32 v25, v25
    v_lshrrev_b32 v26, 31, \outreg
    v_mov_b32 v27, 0
    v_cmp_gt_u32 vcc, v26, v27
    s_and_saveexec_b64 s[22:23], vcc
    v_mul_f32 v25, v24, v25
    s_mov_b64 exec, s[22:23]
    v_mul_f32 \outreg, v25, \outreg
    bf16_rne_cq \outreg
.endm

.p2align 8
.globl gdnconv4_qknorm_step
.type gdnconv4_qknorm_step,@function
gdnconv4_qknorm_step:
    s_load_dwordx4 s[4:7], s[0:1], 0x0      // s[4:5]=qkv, s[6:7]=conv_w
    s_load_dwordx4 s[8:11], s[0:1], 0x10    // s[8:9]=s0, s[10:11]=s1
    s_load_dwordx4 s[12:15], s[0:1], 0x20   // s[12:13]=qkn, s[14:15]=co
    s_load_dwordx2 s[16:17], s[0:1], 0x30   // s[16:17]=pos
    s_waitcnt lgkmcnt(0)

    s_cmp_ge_u32 s2, 80
    s_cbranch_scc1 .Ldone

    // Ping-pong state slot: even pos -> read s0 write s1; odd pos -> read s1 write s0
    s_load_dword s18, s[16:17], 0 glc
    s_waitcnt lgkmcnt(0)
    s_and_b32 s18, s18, 1
    s_cmp_eq_u32 s18, 0
    s_cbranch_scc1 .Lno_swap
    s_mov_b32 s18, s8
    s_mov_b32 s19, s9
    s_mov_b32 s8, s10
    s_mov_b32 s9, s11
    s_mov_b32 s10, s18
    s_mov_b32 s11, s19
.Lno_swap:
    // Channel base = s2 * 128 -> byte off = s2 * 512 (f32), s2 * 1024 (4x bf16 = 8 B)
    s_lshl_b32 s18, s2, 9                   // s2 * 512
    s_lshl_b32 s19, s2, 10                  // s2 * 1024
    s_add_u32 s4, s4, s18
    s_addc_u32 s5, s5, 0
    s_add_u32 s6, s6, s19
    s_addc_u32 s7, s7, 0
    s_add_u32 s8, s8, s19
    s_addc_u32 s9, s9, 0
    s_add_u32 s10, s10, s19
    s_addc_u32 s11, s11, 0
    s_add_u32 s12, s12, s18
    s_addc_u32 s13, s13, 0
    s_add_u32 s14, s14, s18
    s_addc_u32 s15, s15, 0

    v_and_b32 v0, 0x3ff, v0                 // lane 0..63
    v_lshlrev_b32 v1, 2, v0                 // lane * 4 (ch0 f32 off; ch1 = +256)
    v_lshlrev_b32 v2, 3, v0                 // lane * 8 (ch0 8B off; ch1 = +512)

    // Load ch0 & ch1 inputs, conv weights (4x bf16), and 3-tap BF16 state (even-aligned dwordx2!)
    global_load_dword v3, v1, s[4:5]
    global_load_dword v4, v1, s[4:5] offset:256
    global_load_dwordx2 v[6:7], v2, s[6:7]
    global_load_dwordx2 v[8:9], v2, s[6:7] offset:512
    global_load_dwordx2 v[10:11], v2, s[8:9]
    global_load_dwordx2 v[12:13], v2, s[8:9] offset:512
    s_waitcnt vmcnt(0)

    // Unpack ch0: w0..w3 -> v[14:17], h0..h2 -> v[18:20]
    v_lshlrev_b32 v14, 16, v6
    v_and_b32 v15, 0xffff0000, v6
    v_lshlrev_b32 v16, 16, v7
    v_and_b32 v17, 0xffff0000, v7
    v_and_b32 v18, 0xffff0000, v10          // h0 (hi16 of dw0)
    v_lshlrev_b32 v19, 16, v11              // h1 (lo16 of dw1)
    v_and_b32 v20, 0xffff0000, v11          // h2 (hi16 of dw1)

    conv4_silu v3, v14, v15, v16, v17, v18, v19, v20, v21
    // Write new ch0 state: (h1, h2, x0) -> dw0 = h1(hi16), dw1 = (h2>>16) | x0
    v_lshrrev_b32 v24, 16, v20
    v_or_b32 v25, v3, v24
    global_store_dword v2, v19, s[10:11]
    global_store_dword v2, v25, s[10:11] offset:4

    // Unpack ch1: w0..w3 -> v[14:17], h0..h2 -> v[18:20]
    v_lshlrev_b32 v14, 16, v8
    v_and_b32 v15, 0xffff0000, v8
    v_lshlrev_b32 v16, 16, v9
    v_and_b32 v17, 0xffff0000, v9
    v_and_b32 v18, 0xffff0000, v12          // h0
    v_lshlrev_b32 v19, 16, v13              // h1
    v_and_b32 v20, 0xffff0000, v13          // h2

    conv4_silu v4, v14, v15, v16, v17, v18, v19, v20, v22
    // Write new ch1 state
    v_lshrrev_b32 v24, 16, v20
    v_or_b32 v25, v4, v24
    global_store_dword v2, v19, s[10:11] offset:512
    global_store_dword v2, v25, s[10:11] offset:516

    // Branch: waves 32..79 are V heads -> write directly to co!
    s_cmp_lt_u32 s2, 32
    s_cbranch_scc0 .Lstore_v

    // Waves 0..31 (Q & K heads): exact BF16 L2-norm across 128 channels (v21, v22)
    v_mul_f32 v14, v21, v21
    bf16_rne_cq v14
    v_mul_f32 v15, v22, v22
    bf16_rne_cq v15
    v_add_f32 v16, v14, v15

    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:8 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:4 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:2 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:1 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_readlane_b32 s18, v16, 15
    v_readlane_b32 s19, v16, 31
    v_readlane_b32 s20, v16, 47
    v_readlane_b32 s21, v16, 63
    v_mov_b32 v17, s18
    v_mov_b32 v18, s19
    v_add_f32 v17, v17, v18
    v_mov_b32 v18, s20
    v_mov_b32 v19, s21
    v_add_f32 v18, v18, v19
    v_add_f32 v16, v17, v18

    bf16_rne_cq v16
    v_add_f32 v16, 0x35860000, v16
    bf16_rne_cq v16
    v_rsq_f32 v16, v16
    s_nop 0
    bf16_rne_cq v16

    v_mul_f32 v21, v16, v21
    bf16_rne_cq v21
    v_mul_f32 v22, v16, v22
    bf16_rne_cq v22

    // Q heads (s2 < 16) scaled by 1/sqrt(128) = 0x3db504f3
    s_cmp_lt_u32 s2, 16
    s_cbranch_scc0 .Lstore_qk
    v_mul_f32 v21, 0x3db504f3, v21
    v_mul_f32 v22, 0x3db504f3, v22
.Lstore_qk:
    global_store_dword v1, v21, s[12:13]
    global_store_dword v1, v22, s[12:13] offset:256
    s_branch .Ldone

.Lstore_v:
    global_store_dword v1, v21, s[14:15]
    global_store_dword v1, v22, s[14:15] offset:256
.Ldone:
    s_endpgm
