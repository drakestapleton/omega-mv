// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3 MI300X (gfx942) Batched embed5120_batch: embeds B prompt tokens in parallel.
// Grid: (80, B), workgroup: 64 lanes (80*64 = 5120).
// ABI (32 bytes): table(0:8), output(8:8), tokens(16:8), vocab(24:4), B(28:4).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text
.p2align 8
.globl embed5120_batch
.type embed5120_batch,@function
embed5120_batch:
    s_load_dwordx4 s[4:7], s[0:1], 0x0      // s[4:5]=table, s[6:7]=output
    s_load_dwordx4 s[8:11], s[0:1], 0x10    // s[8:9]=tokens, s10=vocab, s11=B
    s_waitcnt lgkmcnt(0)

    s_cmp_ge_u32 s2, 80
    s_cbranch_scc1 .Ldone
    s_cmp_ge_u32 s3, s11
    s_cbranch_scc1 .Ldone

    // Load token_id = tokens[s3]
    s_lshl_b32 s12, s3, 2
    s_add_u32 s12, s8, s12
    s_addc_u32 s13, s9, 0
    s_load_dword s14, s[12:13], 0x0
    s_waitcnt lgkmcnt(0)
    s_cmp_ge_u32 s14, s10
    s_cbranch_scc1 .Ldone

    // row_in = table + tok * 10240 (0x2800)
    s_mov_b32 s15, 0x2800
    s_mul_i32 s16, s14, s15
    s_mul_hi_u32 s17, s14, s15
    s_add_u32 s4, s4, s16
    s_addc_u32 s5, s5, s17

    // row_out = output + s3 * 20480 (0x5000)
    s_mov_b32 s15, 0x5000
    s_mul_i32 s16, s3, s15
    s_mul_hi_u32 s17, s3, s15
    s_add_u32 s6, s6, s16
    s_addc_u32 s7, s7, s17

    v_and_b32 v0, 0x3ff, v0
    v_mov_b32 v1, s2
    v_lshlrev_b32 v1, 6, v1
    v_add_u32 v1, v0, v1                    // idx = s2*64 + lane
    v_lshlrev_b32 v2, 1, v1                 // in_off = idx * 2
    v_lshlrev_b32 v3, 2, v1                 // out_off = idx * 4

    v_mov_b32 v4, 0
    global_load_short_d16_hi v4, v2, s[4:5]
    s_waitcnt vmcnt(0)
    global_store_dword v3, v4, s[6:7]
.Ldone:
    s_endpgm
