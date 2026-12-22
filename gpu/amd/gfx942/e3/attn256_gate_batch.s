// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3 MI300X (gfx942) Batched attn256_gate_batch: exact match with attn256_gate across B tokens.
// Grid: (96, B), workgroup: 64 lanes (96*64 = 6144 = 24 heads * 256 dims).
// Q_gate stride = 49152 B/tok; attention/out stride = 24576 B/tok.
// ABI (28 bytes): Q_gate(0:8), attention(8:8), out(16:8), B(24:4).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text
.p2align 8
.globl attn256_gate_batch
.type attn256_gate_batch,@function
attn256_gate_batch:
    s_load_dwordx4 s[4:7], s[0:1], 0x0      // s[4:5]=Q_gate, s[6:7]=attention
    s_load_dwordx2 s[8:9], s[0:1], 0x10     // s[8:9]=out
    s_load_dword s10, s[0:1], 0x18          // s10=B
    s_waitcnt lgkmcnt(0)

    s_cmp_ge_u32 s2, 96
    s_cbranch_scc1 .Ldone
    s_cmp_ge_u32 s3, s10
    s_cbranch_scc1 .Ldone

    // Q_gate += s3 * 49152 (0xc000)
    s_mov_b32 s11, 0xc000
    s_mul_i32 s12, s3, s11
    s_mul_hi_u32 s13, s3, s11
    s_add_u32 s4, s4, s12
    s_addc_u32 s5, s5, s13

    // attention, out += s3 * 24576 (0x6000)
    s_mov_b32 s11, 0x6000
    s_mul_i32 s12, s3, s11
    s_mul_hi_u32 s13, s3, s11
    s_add_u32 s6, s6, s12
    s_addc_u32 s7, s7, s13
    s_add_u32 s8, s8, s12
    s_addc_u32 s9, s9, s13

    v_and_b32 v0, 0x3ff, v0
    v_mov_b32 v1, s2
    v_lshlrev_b32 v1, 6, v1
    v_add_u32 v1, v0, v1                    // idx = s2*64 + lane (0..6143)

    // gate_off = (idx >> 8) * 2048 + (idx & 255) * 4 + 1024
    v_lshrrev_b32 v2, 8, v1
    v_lshlrev_b32 v2, 11, v2
    v_and_b32 v3, 0xff, v1
    v_lshlrev_b32 v3, 2, v3
    v_add_u32 v2, v3, v2
    v_add_u32 v2, 0x400, v2

    v_lshlrev_b32 v4, 2, v1                 // ao/out off = idx * 4

    global_load_dword v8, v2, s[4:5]
    global_load_dword v9, v4, s[6:7]
    s_waitcnt vmcnt(0)

    v_and_b32 v10, 0x7fffffff, v8
    v_xor_b32 v10, 0x80000000, v10
    v_mul_f32 v10, 0x3fb8aa3b, v10
    v_exp_f32 v10, v10
    s_nop 0
    v_add_f32 v11, 1.0, v10
    v_rcp_f32 v11, v11
    v_lshrrev_b32 v12, 31, v8
    v_mov_b32 v13, 0
    v_cmp_gt_u32 vcc, v12, v13
    s_and_saveexec_b64 s[24:25], vcc
    v_mul_f32 v11, v10, v11
    s_mov_b64 exec, s[24:25]
    v_mul_f32 v9, v11, v9
    global_store_dword v4, v9, s[8:9]
.Ldone:
    s_endpgm
