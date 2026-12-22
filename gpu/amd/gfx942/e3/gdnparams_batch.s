// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3 MI300X (gfx942) Batched gdnparams_batch: exact match with gdnparams over B tokens.
// Grid: (1, B), workgroup: 64 lanes (first 48 active).
// ABI (52 bytes): a(0:8), b(8:8), A_log(16:8), dt_bias(24:8), decay(32:8), beta(40:8), B(48:4).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text

.macro bf16_rne reg
    v_lshrrev_b32 v28, 16, \reg
    v_and_b32 v28, 1, v28
    v_add_u32 v28, 0x7fff, v28
    v_add_u32 v28, \reg, v28
    v_and_b32 \reg, 0xffff0000, v28
.endm

.p2align 8
.globl gdnparams_batch
.type gdnparams_batch,@function
gdnparams_batch:
    s_load_dwordx4 s[4:7], s[0:1], 0x0      // s[4:5]=a, s[6:7]=b
    s_load_dwordx4 s[8:11], s[0:1], 0x10    // s[8:9]=A_log, s[10:11]=dt_bias
    s_load_dwordx4 s[12:15], s[0:1], 0x20   // s[12:13]=decay, s[14:15]=beta
    s_load_dword s16, s[0:1], 0x30          // s16=B
    s_waitcnt lgkmcnt(0)

    s_cmp_ge_u32 s2, 1
    s_cbranch_scc1 .Ldone
    s_cmp_ge_u32 s3, s16
    s_cbranch_scc1 .Ldone

    // token byte offset = s3 * 192 (48 floats)
    s_mul_i32 s17, s3, 192
    s_add_u32 s4, s4, s17
    s_addc_u32 s5, s5, 0
    s_add_u32 s6, s6, s17
    s_addc_u32 s7, s7, 0
    s_add_u32 s12, s12, s17
    s_addc_u32 s13, s13, 0
    s_add_u32 s14, s14, s17
    s_addc_u32 s15, s15, 0

    v_and_b32 v0, 0x3ff, v0
    v_cmp_gt_u32 vcc, 48, v0
    s_and_saveexec_b64 s[26:27], vcc
    s_cbranch_execz .Ldone

    v_lshlrev_b32 v1, 2, v0
    global_load_dword v8, v1, s[4:5]        // a
    global_load_dword v9, v1, s[6:7]        // b
    global_load_dword v10, v1, s[8:9]       // A_log
    global_load_dword v11, v1, s[10:11]     // dt_bias
    s_waitcnt vmcnt(0)

    bf16_rne v8
    bf16_rne v9

    // beta = bf16(sigmoid(b))
    v_and_b32 v20, 0x7fffffff, v9
    v_xor_b32 v20, 0x80000000, v20
    v_mul_f32 v20, 0x3fb8aa3b, v20
    v_exp_f32 v20, v20
    s_nop 0
    v_add_f32 v18, 1.0, v20
    v_rcp_f32 v18, v18
    v_lshrrev_b32 v21, 31, v9
    v_mov_b32 v22, 0
    v_cmp_gt_u32 vcc, v21, v22
    s_and_saveexec_b64 s[24:25], vcc
    v_mul_f32 v18, v20, v18
    s_mov_b64 exec, s[24:25]
    bf16_rne v18
    global_store_dword v1, v18, s[14:15]

    // x = a + dt_bias, sp = softplus(x) (exact match with gdnparams)
    v_add_f32 v8, v11, v8
    v_and_b32 v20, 0x7fffffff, v8
    v_xor_b32 v20, 0x80000000, v20
    v_mul_f32 v20, 0x3fb8aa3b, v20
    v_exp_f32 v20, v20
    s_nop 0
    v_mov_b32 v19, v20
    v_add_f32 v18, 1.0, v20
    v_mov_b32 v22, 1.0
    v_cmp_gt_u32 vcc, v18, v22
    s_and_saveexec_b64 s[24:25], vcc
    v_sub_f32 v21, v18, v22
    v_rcp_f32 v21, v21
    v_log_f32 v18, v18
    s_nop 0
    v_mul_f32 v18, 0x3f317218, v18
    v_mul_f32 v19, v20, v21
    v_mul_f32 v19, v18, v19
    s_mov_b64 exec, s[24:25]
    v_max_f32 v21, 0, v8
    v_add_f32 v19, v21, v19
    v_mov_b32 v22, 0x41a00000               // 20.0
    v_cmp_gt_u32 vcc, v21, v22
    s_and_saveexec_b64 s[24:25], vcc
    v_mov_b32 v19, v8
    s_mov_b64 exec, s[24:25]

    // decay = exp(-exp(A_log) * sp)
    v_mul_f32 v10, 0x3fb8aa3b, v10
    v_exp_f32 v10, v10
    s_nop 0
    v_mul_f32 v19, v10, v19
    v_xor_b32 v19, 0x80000000, v19
    v_mul_f32 v19, 0x3fb8aa3b, v19
    v_exp_f32 v19, v19
    s_nop 0
    global_store_dword v1, v19, s[12:13]
.Ldone:
    s_endpgm
