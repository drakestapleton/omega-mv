// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3 MI300X (gfx942) Register-Stationary Chunked GDN State Prefill (pos 0..B-1).
// Grid: (48, 2) = 96 waves (48 V-heads x 2 halves of 64 cols = 128 cols).
// Each lane holds ALL 128 FP32 state rows S[0..127, j] in v[32:159] (160 VGPRs, 72 SGPRs).
// ZERO HBM state reads on prefill; loops t=0..B-1 entirely in registers; writes final S ONCE
// to exact ping-pong slot (s3 if ((B-1)&1)==0 else s2) so decode step pos=B matches bit-exact!
// ABI (60 bytes): qkn(0:8), V_base(8:8), s2(16:8), s3(24:8), core(32:8), decay(40:8), beta(48:8), B(56:4).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text

.macro p1_op vr, sr
    v_mul_f32 v[\vr], v20, v[\vr]
    v_mul_f32 v26, s[\sr], v[\vr]
    v_add_f32 v22, v26, v22
.endm

.macro p1_chunk base_v, off0, off1
    s_load_dwordx16 s[32:47], s[22:23], \off0
    s_load_dwordx16 s[48:63], s[22:23], \off1
    s_waitcnt lgkmcnt(0)
    .set k_i, 0
    .rept 32
        p1_op (\base_v + k_i), (32 + k_i)
        .set k_i, k_i + 1
    .endr
.endm

.macro p2_op vr, ks, qs
    v_mul_f32 v26, s[\ks], v24
    v_add_f32 v[\vr], v26, v[\vr]
    v_mul_f32 v26, s[\qs], v[\vr]
    v_add_f32 v23, v26, v23
.endm

.macro p2_chunk base_v, off_b
    s_load_dwordx16 s[32:47], s[22:23], \off_b      // k[i..i+15]
    s_load_dwordx16 s[48:63], s[20:21], \off_b      // q[i..i+15]
    s_waitcnt lgkmcnt(0)
    .set k_i, 0
    .rept 16
        p2_op (\base_v + k_i), (32 + k_i), (48 + k_i)
        .set k_i, k_i + 1
    .endr
.endm

.macro store_s8 base_v
    global_store_dword v1, v[\base_v + 0], s[16:17] offset:0
    global_store_dword v1, v[\base_v + 1], s[16:17] offset:512
    global_store_dword v1, v[\base_v + 2], s[16:17] offset:1024
    global_store_dword v1, v[\base_v + 3], s[16:17] offset:1536
    global_store_dword v1, v[\base_v + 4], s[16:17] offset:2048
    global_store_dword v1, v[\base_v + 5], s[16:17] offset:2560
    global_store_dword v1, v[\base_v + 6], s[16:17] offset:3072
    global_store_dword v1, v[\base_v + 7], s[16:17] offset:3584
.endm

.p2align 8
.globl gdnstate_prefill
.type gdnstate_prefill,@function
gdnstate_prefill:
    s_load_dwordx4 s[4:7], s[0:1], 0x0      // s[4:5]=qkn, s[6:7]=V_base (co+16384)
    s_load_dwordx4 s[8:11], s[0:1], 0x10    // s[8:9]=s2, s[10:11]=s3
    s_load_dwordx4 s[12:15], s[0:1], 0x20   // s[12:13]=core, s[14:15]=decay
    s_load_dwordx2 s[16:17], s[0:1], 0x30   // s[16:17]=beta
    s_load_dword s18, s[0:1], 0x38          // s18=B
    s_waitcnt lgkmcnt(0)

    s_cmp_ge_u32 s2, 48
    s_cbranch_scc1 .Ldone
    s_cmp_ge_u32 s3, 2
    s_cbranch_scc1 .Ldone
    s_cmp_eq_u32 s18, 0
    s_cbranch_scc1 .Ldone

    // qk_h = s2 / 3 (exact for 0..47 via magic 0xaaaaaaab >> 33)
    s_mov_b32 s19, 0xaaaaaaab
    s_mul_hi_u32 s19, s2, s19
    s_lshr_b32 s19, s19, 1                  // s19 = qk_h (0..15)

    // s[20:21] = q_ptr = qkn + qk_h * 512
    s_lshl_b32 s24, s19, 9
    s_add_u32 s20, s4, s24
    s_addc_u32 s21, s5, 0
    // s[22:23] = k_ptr = q_ptr + 0x2000
    s_add_u32 s22, s20, 0x2000
    s_addc_u32 s23, s21, 0

    // V_ptr: s[6:7] += h * 512 + s3 * 256
    s_lshl_b32 s24, s2, 9
    s_lshl_b32 s25, s3, 8
    s_add_u32 s24, s24, s25
    s_add_u32 s6, s6, s24
    s_addc_u32 s7, s7, 0

    // core_ptr: s[12:13] += h * 512 + s3 * 256
    s_add_u32 s12, s12, s24
    s_addc_u32 s13, s13, 0

    // decay_ptr: s[14:15] += h * 4; beta_ptr: s[16:17] += h * 4
    s_lshl_b32 s24, s2, 2
    s_add_u32 s14, s14, s24
    s_addc_u32 s15, s15, 0
    s_add_u32 s16, s16, s24
    s_addc_u32 s17, s17, 0

    // Select final state buffer into s[8:9] (s3 if ((B-1)&1)==0 else s2)
    s_sub_u32 s24, s18, 1
    s_and_b32 s24, s24, 1
    s_cmp_eq_u32 s24, 0
    s_cbranch_scc0 .Lkeep_s2
    s_mov_b32 s8, s10
    s_mov_b32 s9, s11
.Lkeep_s2:
    // Save final state base for head h, half s3 into s[10:11]: s[8:9] + h*65536 + s3*256
    s_lshl_b32 s24, s2, 16
    s_add_u32 s24, s24, s25
    s_add_u32 s10, s8, s24
    s_addc_u32 s11, s9, 0

    v_and_b32 v0, 0x3ff, v0
    v_lshlrev_b32 v1, 2, v0                 // lane * 4 (0..252)

    // Zero all 128 state registers v[32:159] (pos=0 start)
    .set reg_i, 32
    .rept 128
        v_mov_b32 v[reg_i], 0
        .set reg_i, reg_i + 1
    .endr

    s_mov_b32 s26, 0                        // t = 0

.Ltloop:
    // Load scalar decay[t, h], beta[t, h], and vector v[t, h, j]
    s_load_dword s27, s[14:15], 0x0
    s_load_dword s28, s[16:17], 0x0
    global_load_dword v18, v1, s[6:7]
    s_waitcnt lgkmcnt(0) & vmcnt(0)
    v_mov_b32 v20, s27                      // decay
    v_mov_b32 v21, s28                      // beta
    v_mov_b32 v22, 0                        // kv_mem

    // Pass 1: S[i,j] *= decay; kv_mem += k[i] * S[i,j]
    p1_chunk 32, 0, 64
    p1_chunk 64, 128, 192
    p1_chunk 96, 256, 320
    p1_chunk 128, 384, 448

    // delta = beta * (v - kv_mem)
    v_sub_f32 v24, v18, v22
    v_mul_f32 v24, v21, v24
    v_mov_b32 v23, 0                        // out

    // Pass 2: S[i,j] += k[i] * delta; out += q[i] * S[i,j]
    p2_chunk 32, 0
    p2_chunk 48, 64
    p2_chunk 64, 128
    p2_chunk 80, 192
    p2_chunk 96, 256
    p2_chunk 112, 320
    p2_chunk 128, 384
    p2_chunk 144, 448

    // BF16 round out -> store core[t, h, j]
    v_lshrrev_b32 v28, 16, v23
    v_and_b32 v28, 1, v28
    v_add_u32 v28, 0x7fff, v28
    v_add_u32 v28, v23, v28
    v_and_b32 v23, 0xffff0000, v28
    global_store_dword v1, v23, s[12:13]

    // Advance per-token pointers
    s_add_u32 s20, s20, 0x4000              // qkn += 16384
    s_addc_u32 s21, s21, 0
    s_add_u32 s22, s22, 0x4000              // k += 16384
    s_addc_u32 s23, s23, 0
    s_add_u32 s6, s6, 0xa000                // V (co) += 40960
    s_addc_u32 s7, s7, 0
    s_add_u32 s12, s12, 0x6000              // core += 24576
    s_addc_u32 s13, s13, 0
    s_add_u32 s14, s14, 192                 // decay += 192
    s_addc_u32 s15, s15, 0
    s_add_u32 s16, s16, 192                 // beta += 192
    s_addc_u32 s17, s17, 0

    s_add_u32 s26, s26, 1
    s_cmp_lt_u32 s26, s18
    s_cbranch_scc1 .Ltloop

    // Write final state S[0..127, j] ONCE to s[10:11] (16 chunks of 8 rows = 4096 B each)
    s_mov_b32 s16, s10
    s_mov_b32 s17, s11
    .set sr_i, 32
    .rept 16
        store_s8 sr_i
        s_add_u32 s16, s16, 0x1000
        s_addc_u32 s17, s17, 0
        .set sr_i, sr_i + 8
    .endr

.Ldone:
    s_endpgm
