// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3 MI300X (gfx942) Batched gdnrmsgate_batch: exact match with gdnrmsgate across B tokens.
// Grid: (48, B), workgroup: 64 lanes.
// core/z/output stride = 24576 B/tok (6144 f32 = 48*128).
// ABI (36 bytes): core(0:8), weight(8:8), z(16:8), output(24:8), B(32:4).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text

.macro bf16_rne_g reg
    v_lshrrev_b32 v28, 16, \reg
    v_and_b32 v28, 1, v28
    v_add_u32 v28, 0x7fff, v28
    v_add_u32 v28, \reg, v28
    v_and_b32 \reg, 0xffff0000, v28
.endm

.p2align 8
.globl gdnrmsgate_batch
.type gdnrmsgate_batch,@function
gdnrmsgate_batch:
    s_load_dwordx4 s[4:7], s[0:1], 0x0      // s[4:5]=core, s[6:7]=weight
    s_load_dwordx4 s[8:11], s[0:1], 0x10    // s[8:9]=z, s[10:11]=output
    s_load_dword s12, s[0:1], 0x20          // s12=B
    s_waitcnt lgkmcnt(0)

    s_cmp_ge_u32 s2, 48
    s_cbranch_scc1 .Ldone
    s_cmp_ge_u32 s3, s12
    s_cbranch_scc1 .Ldone

    // offset = s3 * 24576 (0x6000) + s2 * 512
    s_mov_b32 s13, 0x6000
    s_mul_i32 s14, s3, s13
    s_mul_hi_u32 s15, s3, s13
    s_lshl_b32 s16, s2, 9
    s_add_u32 s14, s14, s16
    s_addc_u32 s15, s15, 0

    s_add_u32 s4, s4, s14
    s_addc_u32 s5, s5, s15
    s_add_u32 s8, s8, s14
    s_addc_u32 s9, s9, s15
    s_add_u32 s10, s10, s14
    s_addc_u32 s11, s11, s15

    v_and_b32 v0, 0x3ff, v0
    v_lshlrev_b32 v1, 2, v0

    global_load_dword v8, v1, s[4:5]
    global_load_dword v9, v1, s[4:5] offset:256
    global_load_dword v10, v1, s[6:7]
    global_load_dword v11, v1, s[6:7] offset:256
    global_load_dword v14, v1, s[8:9]
    global_load_dword v15, v1, s[8:9] offset:256
    s_waitcnt vmcnt(0)

    bf16_rne_g v14
    bf16_rne_g v15

    v_mul_f32 v16, v8, v8
    v_mul_f32 v17, v9, v9
    v_add_f32 v16, v17, v16

    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:8 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:4 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:2 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_add_f32_dpp v16, v16, v16 row_shr:1 row_mask:0xf bank_mask:0xf
    s_nop 1
    v_readlane_b32 s16, v16, 15
    v_readlane_b32 s17, v16, 31
    v_readlane_b32 s18, v16, 47
    v_readlane_b32 s19, v16, 63
    v_mov_b32 v17, s16
    v_mov_b32 v18, s17
    v_add_f32 v17, v17, v18
    v_mov_b32 v18, s18
    v_mov_b32 v19, s19
    v_add_f32 v18, v18, v19
    v_add_f32 v16, v17, v18

    v_mul_f32 v16, 0x3c000000, v16          // /128
    v_add_f32 v16, 0x358637bd, v16          // +1e-6
    v_rsq_f32 v16, v16
    s_nop 0

    // elem 0 (v8, w=v10, z=v14)
    v_mul_f32 v8, v16, v8
    bf16_rne_g v8
    v_mul_f32 v8, v10, v8
    bf16_rne_g v8
    v_and_b32 v20, 0x7fffffff, v14
    v_xor_b32 v20, 0x80000000, v20
    v_mul_f32 v20, 0x3fb8aa3b, v20
    v_exp_f32 v20, v20
    s_nop 0
    v_add_f32 v18, 1.0, v20
    v_rcp_f32 v18, v18
    v_lshrrev_b32 v21, 31, v14
    v_mov_b32 v22, 0
    v_cmp_gt_u32 vcc, v21, v22
    s_and_saveexec_b64 s[24:25], vcc
    v_mul_f32 v18, v20, v18
    s_mov_b64 exec, s[24:25]
    v_mul_f32 v18, v14, v18
    v_mul_f32 v8, v18, v8
    bf16_rne_g v8

    // elem 1 (v9, w=v11, z=v15)
    v_mul_f32 v9, v16, v9
    bf16_rne_g v9
    v_mul_f32 v9, v11, v9
    bf16_rne_g v9
    v_and_b32 v20, 0x7fffffff, v15
    v_xor_b32 v20, 0x80000000, v20
    v_mul_f32 v20, 0x3fb8aa3b, v20
    v_exp_f32 v20, v20
    s_nop 0
    v_add_f32 v18, 1.0, v20
    v_rcp_f32 v18, v18
    v_lshrrev_b32 v21, 31, v15
    v_mov_b32 v22, 0
    v_cmp_gt_u32 vcc, v21, v22
    s_and_saveexec_b64 s[24:25], vcc
    v_mul_f32 v18, v20, v18
    s_mov_b64 exec, s[24:25]
    v_mul_f32 v18, v15, v18
    v_mul_f32 v9, v18, v9
    bf16_rne_g v9

    global_store_dword v1, v8, s[10:11]
    global_store_dword v1, v9, s[10:11] offset:256
.Ldone:
    s_endpgm
