// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3v2 MI300X (gfx942) 384-wave Single-Pass GDN State Step + Fused gdnparams.
// Grid: (48, 8) = 384 waves (>304 CUs = 100% chip utilization vs 48 waves in E2!).
// Workgroup: 64 lanes = 4 k-quarters (32 k-rows/lane) x 16 v-cols (64-B coalesced sector).
// Single pass over S (32 VGPRs/lane -> 64 VGPRs total = 100% occupancy): reads S ONCE, writes ONCE.
// Fuses exact gdnparams (decay & beta) in prologue -> eliminates 48 dispatches + 48 barriers!
// ABI (80 bytes): qkn(0:8), v(8:8), s0(16:8), s1(24:8), out(32:8), a(40:8), b(48:8), A_log(56:8), dt_bias(64:8), pos(72:8).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text

.macro bf16_rne_gs reg
    v_lshrrev_b32 v28, 16, \reg
    v_and_b32 v28, 1, v28
    v_add_u32 v28, 0x7fff, v28
    v_add_u32 v28, \reg, v28
    v_and_b32 \reg, 0xffff0000, v28
.endm

.p2align 8
.globl gdnstate_step_e3
.type gdnstate_step_e3,@function
gdnstate_step_e3:
    s_load_dwordx4 s[4:7], s[0:1], 0x0      // s[4:5]=qkn, s[6:7]=v
    s_load_dwordx4 s[8:11], s[0:1], 0x10    // s[8:9]=s0, s[10:11]=s1
    s_load_dwordx4 s[12:15], s[0:1], 0x20   // s[12:13]=out, s[14:15]=a
    s_load_dwordx4 s[16:19], s[0:1], 0x30   // s[16:17]=b, s[18:19]=A_log
    s_load_dwordx4 s[20:23], s[0:1], 0x40   // s[20:21]=dt_bias, s[22:23]=pos
    s_waitcnt lgkmcnt(0)

    s_cmp_ge_u32 s2, 48
    s_cbranch_scc1 .Ldone
    s_cmp_ge_u32 s3, 8
    s_cbranch_scc1 .Ldone

    // Load pos (glc bypasses K$ for live step_advance visibility)
    s_load_dword s24, s[22:23], 0 glc
    // Load scalar a[head], b[head], A_log[head], dt_bias[head]
    s_lshl_b32 s25, s2, 2                   // head * 4
    s_add_u32 s14, s14, s25
    s_addc_u32 s15, s15, 0
    s_add_u32 s16, s16, s25
    s_addc_u32 s17, s17, 0
    s_add_u32 s18, s18, s25
    s_addc_u32 s19, s19, 0
    s_add_u32 s20, s20, s25
    s_addc_u32 s21, s21, 0
    s_load_dword s26, s[14:15], 0 glc       // a
    s_load_dword s27, s[16:17], 0 glc       // b
    s_load_dword s28, s[18:19], 0           // A_log
    s_load_dword s29, s[20:21], 0           // dt_bias
    s_waitcnt lgkmcnt(0)

    // Ping-pong swap if (pos & 1) == 1
    s_and_b32 s24, s24, 1
    s_cmp_eq_u32 s24, 0
    s_cbranch_scc1 .Lno_swap
    s_mov_b32 s24, s8
    s_mov_b32 s25, s9
    s_mov_b32 s8, s10
    s_mov_b32 s9, s11
    s_mov_b32 s10, s24
    s_mov_b32 s11, s25
.Lno_swap:
    // Fused exact gdnparams: compute decay (v8) & beta (v9) identically to gdnparams
    v_mov_b32 v8, s26                       // a
    v_mov_b32 v9, s27                       // b
    v_mov_b32 v10, s28                      // A_log
    v_mov_b32 v11, s29                      // dt_bias
    bf16_rne_gs v8
    bf16_rne_gs v9

    // beta = bf16(sigmoid(b)) -> v9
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
    s_and_saveexec_b64 s[30:31], vcc
    v_mul_f32 v18, v20, v18
    s_mov_b64 exec, s[30:31]
    bf16_rne_gs v18
    v_mov_b32 v9, v18                       // v9 = beta

    // sp = softplus(a + dt_bias)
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
    s_and_saveexec_b64 s[30:31], vcc
    v_sub_f32 v21, v18, v22
    v_rcp_f32 v21, v21
    v_log_f32 v18, v18
    s_nop 0
    v_mul_f32 v18, 0x3f317218, v18
    v_mul_f32 v19, v20, v21
    v_mul_f32 v19, v18, v19
    s_mov_b64 exec, s[30:31]
    v_max_f32 v21, 0, v8
    v_add_f32 v19, v21, v19
    v_mov_b32 v22, 0x41a00000               // 20.0
    v_cmp_gt_u32 vcc, v21, v22
    s_and_saveexec_b64 s[30:31], vcc
    v_mov_b32 v19, v8
    s_mov_b64 exec, s[30:31]

    // decay = exp(-exp(A_log) * sp) -> v8
    v_mul_f32 v10, 0x3fb8aa3b, v10
    v_exp_f32 v10, v10
    s_nop 0
    v_mul_f32 v19, v10, v19
    v_xor_b32 v19, 0x80000000, v19
    v_mul_f32 v19, 0x3fb8aa3b, v19
    v_exp_f32 v8, v19
    s_nop 0

    // Exact qk_head = head / 3 = (head * 43691) >> 17 (exact for head in 0..47)
    s_mul_i32 s24, s2, 43691
    s_lshr_b32 s24, s24, 17                 // qk_head (0..15)

    // Base pointers:
    // q_base = qkn + qk_head*512 -> s[14:15]
    // k_base = qkn + 8192 + qk_head*512 -> s[16:17]
    s_lshl_b32 s25, s24, 9
    s_add_u32 s14, s4, s25
    s_addc_u32 s15, s5, 0
    s_add_u32 s16, s14, 0x2000
    s_addc_u32 s17, s15, 0

    // v_base = v + head*512 + gy*64 -> s[6:7]; out_base = out + head*512 + gy*64 -> s[12:13]
    s_lshl_b32 s25, s2, 9
    s_lshl_b32 s26, s3, 6                   // gy * 16 * 4 = gy * 64
    s_add_u32 s25, s25, s26
    s_add_u32 s6, s6, s25
    s_addc_u32 s7, s7, 0
    s_add_u32 s12, s12, s25
    s_addc_u32 s13, s13, 0

    // S_in += head*65536 + gy*64 -> s[8:9]; S_out += head*65536 + gy*64 -> s[10:11]
    s_lshl_b32 s25, s2, 16                  // head * 65536
    s_add_u32 s25, s25, s26
    s_add_u32 s8, s8, s25
    s_addc_u32 s9, s9, 0
    s_add_u32 s10, s10, s25
    s_addc_u32 s11, s11, 0

    // Lane decomposition: k_q = lane >> 4 (0..3), vc = lane & 15 (0..15)
    v_and_b32 v0, 0x3ff, v0                 // lane
    v_lshlrev_b32 v1, 2, v0                 // lane * 4 (for ds_bpermute)
    v_lshrrev_b32 v2, 4, v0                 // k_q (0..3)
    v_and_b32 v3, 15, v0                    // vc (0..15)
    v_lshlrev_b32 v4, 2, v3                 // v4 = vc * 4 (0..60)
    v_lshlrev_b32 v5, 14, v2                // k_q * 16384 (32 k-rows * 512 B)
    v_add_u32 v5, v5, v4                    // v5 = S byte off for k_q*32 + vc
    v_lshlrev_b32 v6, 7, v2                 // v6 = k_q * 128 (32 k-floats * 4 B)

    // Load v_val[head, gy*16 + vc] -> v7
    global_load_dword v7, v4, s[6:7]

    // Pass 1: load ALL 32 S rows into v[32:63] (4 chunks of 8 rows, 64-B coalesced sectors!)
    // and load first 16 k values into v[16:31]
    global_load_dwordx4 v[16:19], v6, s[16:17]
    global_load_dwordx4 v[20:23], v6, s[16:17] offset:16
    global_load_dwordx4 v[24:27], v6, s[16:17] offset:32
    global_load_dwordx4 v[28:31], v6, s[16:17] offset:48

    .irp blk, 0, 1, 2, 3
        .set r0, 32 + \blk * 8
        global_load_dword v[r0+0], v5, s[8:9] nt
        global_load_dword v[r0+1], v5, s[8:9] offset:512 nt
        global_load_dword v[r0+2], v5, s[8:9] offset:1024 nt
        global_load_dword v[r0+3], v5, s[8:9] offset:1536 nt
        global_load_dword v[r0+4], v5, s[8:9] offset:2048 nt
        global_load_dword v[r0+5], v5, s[8:9] offset:2560 nt
        global_load_dword v[r0+6], v5, s[8:9] offset:3072 nt
        global_load_dword v[r0+7], v5, s[8:9] offset:3584 nt
        .if \blk < 3
            s_add_u32 s8, s8, 0x1000
            s_addc_u32 s9, s9, 0
        .endif
    .endr
    s_waitcnt vmcnt(0)

    // Decay + kv dot for rows 0..15 (v[32:47] * k[0..15] in v[16:31])
    v_mov_b32 v10, 0                        // kv_acc
    .irp i, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15
        v_mul_f32 v[32+\i], v8, v[32+\i]
        v_fma_f32 v10, v[16+\i], v[32+\i], v10
    .endr

    // Load second 16 k values (k[16..31]) into v[16:31]
    global_load_dwordx4 v[16:19], v6, s[16:17] offset:64
    global_load_dwordx4 v[20:23], v6, s[16:17] offset:80
    global_load_dwordx4 v[24:27], v6, s[16:17] offset:96
    global_load_dwordx4 v[28:31], v6, s[16:17] offset:112
    s_waitcnt vmcnt(0)

    // Decay + kv dot for rows 16..31 (v[48:63] * k[16..31])
    .irp i, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15
        v_mul_f32 v[48+\i], v8, v[48+\i]
        v_fma_f32 v10, v[16+\i], v[48+\i], v10
    .endr

    // Cross-k_q reduction of kv (4 groups of 16 lanes: xor 16, xor 32)
    v_xor_b32 v12, 64, v1
    ds_bpermute_b32 v13, v12, v10
    s_waitcnt lgkmcnt(0)
    v_add_f32 v10, v10, v13
    v_xor_b32 v12, 128, v1
    ds_bpermute_b32 v13, v12, v10
    s_waitcnt lgkmcnt(0)
    v_add_f32 v10, v10, v13

    // delta = beta * (v_val - kv) -> v10
    v_sub_f32 v10, v7, v10
    v_mul_f32 v10, v9, v10

    // Update rows 16..31 while k[16..31] is STILL HOT in v[16:31]!
    .irp i, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15
        v_fma_f32 v[48+\i], v[16+\i], v10, v[48+\i]
    .endr

    // Reload k[0..15] (L1 hit) and update rows 0..15
    global_load_dwordx4 v[16:19], v6, s[16:17]
    global_load_dwordx4 v[20:23], v6, s[16:17] offset:16
    global_load_dwordx4 v[24:27], v6, s[16:17] offset:32
    global_load_dwordx4 v[28:31], v6, s[16:17] offset:48
    s_waitcnt vmcnt(0)

    .irp i, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15
        v_fma_f32 v[32+\i], v[16+\i], v10, v[32+\i]
    .endr

    // Write updated S ONCE to S_out (while loading q[0..15] in parallel!)
    global_load_dwordx4 v[16:19], v6, s[14:15]
    global_load_dwordx4 v[20:23], v6, s[14:15] offset:16
    global_load_dwordx4 v[24:27], v6, s[14:15] offset:32
    global_load_dwordx4 v[28:31], v6, s[14:15] offset:48

    .irp blk, 0, 1, 2, 3
        .set r0, 32 + \blk * 8
        global_store_dword v5, v[r0+0], s[10:11] nt
        global_store_dword v5, v[r0+1], s[10:11] offset:512 nt
        global_store_dword v5, v[r0+2], s[10:11] offset:1024 nt
        global_store_dword v5, v[r0+3], s[10:11] offset:1536 nt
        global_store_dword v5, v[r0+4], s[10:11] offset:2048 nt
        global_store_dword v5, v[r0+5], s[10:11] offset:2560 nt
        global_store_dword v5, v[r0+6], s[10:11] offset:3072 nt
        global_store_dword v5, v[r0+7], s[10:11] offset:3584 nt
        .if \blk < 3
            s_add_u32 s10, s10, 0x1000
            s_addc_u32 s11, s11, 0
        .endif
    .endr
    s_waitcnt vmcnt(0)

    // out_acc = sum(q * S_new) for rows 0..15
    v_mov_b32 v11, 0
    .irp i, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15
        v_fma_f32 v11, v[16+\i], v[32+\i], v11
    .endr

    // Load q[16..31] and accumulate rows 16..31
    global_load_dwordx4 v[16:19], v6, s[14:15] offset:64
    global_load_dwordx4 v[20:23], v6, s[14:15] offset:80
    global_load_dwordx4 v[24:27], v6, s[14:15] offset:96
    global_load_dwordx4 v[28:31], v6, s[14:15] offset:112
    s_waitcnt vmcnt(0)

    .irp i, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15
        v_fma_f32 v11, v[16+\i], v[48+\i], v11
    .endr

    // Cross-k_q reduction of out_acc
    v_xor_b32 v12, 64, v1
    ds_bpermute_b32 v13, v12, v11
    s_waitcnt lgkmcnt(0)
    v_add_f32 v11, v11, v13
    v_xor_b32 v12, 128, v1
    ds_bpermute_b32 v13, v12, v11
    s_waitcnt lgkmcnt(0)
    v_add_f32 v11, v11, v13

    // Lanes 0..15 (k_q == 0) write coalesced 64-byte out[head, gy*16 + vc]
    v_cmp_lt_u32 vcc, v0, 16
    s_and_saveexec_b64 s[30:31], vcc
    global_store_dword v4, v11, s[12:13]
.Ldone:
    s_endpgm
