// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3 MI300X (gfx942) Register-stationary GDN conv1d prefill across B tokens (pos 0..B-1).
// Grid: (160, 1), workgroup: 64 lanes (160*64 = 10240 channels).
// Keeps 3-tap BF16 shift register in VGPRs across all B tokens; writes final state ONCE
// into the exact ping-pong slot (s1 if ((B-1)&1)==0 else s0) so decode step pos=B matches!
// ABI (44 bytes): input(0:8), weight(8:8), s0(16:8), s1(24:8), output(32:8), B(40:4).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text

.macro bf16_rne_c reg
    v_lshrrev_b32 v28, 16, \reg
    v_and_b32 v28, 1, v28
    v_add_u32 v28, 0x7fff, v28
    v_add_u32 v28, \reg, v28
    v_and_b32 \reg, 0xffff0000, v28
.endm

.p2align 8
.globl gdnconv4_prefill
.type gdnconv4_prefill,@function
gdnconv4_prefill:
    s_load_dwordx4 s[4:7], s[0:1], 0x0      // s[4:5]=input, s[6:7]=weight
    s_load_dwordx4 s[8:11], s[0:1], 0x10    // s[8:9]=s0, s[10:11]=s1
    s_load_dwordx2 s[12:13], s[0:1], 0x20   // s[12:13]=output
    s_load_dword s14, s[0:1], 0x28          // s14=B
    s_waitcnt lgkmcnt(0)

    s_cmp_ge_u32 s2, 160
    s_cbranch_scc1 .Ldone
    s_cmp_eq_u32 s14, 0
    s_cbranch_scc1 .Ldone

    v_and_b32 v0, 0x3ff, v0
    v_mov_b32 v1, s2
    v_lshlrev_b32 v1, 6, v1
    v_add_u32 v1, v0, v1                    // ch = s2*64 + lane
    v_lshlrev_b32 v2, 2, v1                 // ch * 4 (input/output byte off)
    v_lshlrev_b32 v3, 3, v1                 // ch * 8 (weight/state byte off)

    // Load 4 BF16 conv weights ONCE
    global_load_dwordx2 v[14:15], v3, s[6:7]
    s_waitcnt vmcnt(0)
    v_lshlrev_b32 v23, 16, v14              // w0
    v_and_b32 v24, 0xffff0000, v14          // w1
    v_lshlrev_b32 v25, 16, v15              // w2
    v_and_b32 v26, 0xffff0000, v15          // w3

    // Zero-initialized 3-tap history (pos=0 start)
    v_mov_b32 v20, 0                        // h0 (BF16 in hi16)
    v_mov_b32 v21, 0                        // h1 (BF16 in hi16)
    v_mov_b32 v22, 0                        // h2 (BF16 in hi16)

    s_mov_b32 s15, 0                        // t = 0
    s_mov_b32 s16, 0xa000                   // stride = 10240 * 4 = 40960 B

.Lloop:
    global_load_dword v12, v2, s[4:5]
    s_waitcnt vmcnt(0)
    bf16_rne_c v12

    // conv = w0*h0 + w1*h1 + w2*h2 + w3*x
    v_mov_b32 v18, 0
    v_fmac_f32 v18, v23, v20
    v_fmac_f32 v18, v24, v21
    v_fmac_f32 v18, v25, v22
    v_fmac_f32 v18, v26, v12
    bf16_rne_c v18

    // SiLU(conv) -> bf16 (exact match with gdnconv4_step)
    v_and_b32 v10, 0x7fffffff, v18
    v_xor_b32 v10, 0x80000000, v10
    v_mul_f32 v10, 0x3fb8aa3b, v10
    v_exp_f32 v10, v10
    s_nop 0
    v_add_f32 v11, 1.0, v10
    v_rcp_f32 v11, v11
    v_lshrrev_b32 v16, 31, v18
    v_mov_b32 v17, 0
    v_cmp_gt_u32 vcc, v16, v17
    s_and_saveexec_b64 s[24:25], vcc
    v_mul_f32 v11, v10, v11
    s_mov_b64 exec, s[24:25]
    v_mul_f32 v18, v11, v18
    bf16_rne_c v18

    global_store_dword v2, v18, s[12:13]

    // Shift register in VGPRs: (h0, h1, h2) = (h1, h2, x)
    v_mov_b32 v20, v21
    v_mov_b32 v21, v22
    v_mov_b32 v22, v12

    s_add_u32 s4, s4, s16
    s_addc_u32 s5, s5, 0
    s_add_u32 s12, s12, s16
    s_addc_u32 s13, s13, 0
    s_add_u32 s15, s15, 1
    s_cmp_lt_u32 s15, s14
    s_cbranch_scc1 .Lloop

    // Write final state ONCE into ping-pong slot for pos = B:
    // If ((B-1)&1)==0 (B odd, e.g. B=29): step B-1 wrote s1 -> decode pos=B reads s1.
    // If ((B-1)&1)==1 (B even): step B-1 wrote s0 -> decode pos=B reads s0.
    s_sub_u32 s17, s14, 1
    s_and_b32 s17, s17, 1
    s_cmp_eq_u32 s17, 0
    s_cbranch_scc0 .Luse_s0
    s_mov_b32 s8, s10
    s_mov_b32 s9, s11
.Luse_s0:
    // Pack: dw0 = h0 (in hi16, lo16=0), dw1 = (h1 >> 16) | h2
    v_lshrrev_b32 v16, 16, v21
    v_or_b32 v17, v22, v16
    global_store_dword v3, v20, s[8:9]
    global_store_dword v3, v17, s[8:9] offset:4
.Ldone:
    s_endpgm
