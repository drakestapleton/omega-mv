	.text
	.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
	.amdhsa_code_object_version 5
	.protected	moe_gate_up_silu_9      ; -- Begin function moe_gate_up_silu_9
	.globl	moe_gate_up_silu_9
	.p2align	8
	.type	moe_gate_up_silu_9,@function
moe_gate_up_silu_9:                     ; @moe_gate_up_silu_9
; %bb.0:
	s_load_dwordx8 s[4:11], s[0:1], 0x20
	s_mov_b32 s20, s3
	s_mov_b32 s21, 0
	s_lshl_b32 s2, s2, 2
	s_waitcnt lgkmcnt(0)
	s_lshl_b64 s[10:11], s[20:21], 2
	s_add_u32 s6, s6, s10
	s_addc_u32 s7, s7, s11
	v_mov_b32_e32 v1, 0
	global_load_dword v2, v1, s[6:7] sc0 sc1
	s_waitcnt vmcnt(0)
	s_load_dwordx2 s[6:7], s[0:1], 0x38
	s_load_dwordx8 s[12:19], s[0:1], 0x0
	s_mov_b32 s3, s21
	s_waitcnt lgkmcnt(0)
	s_cmpk_lt_u32 s7, 0x80
	v_readfirstlane_b32 s10, v2
	s_cbranch_scc1 .LBB0_67
; %bb.1:
	s_lshr_b32 s22, s7, 7
	s_lshr_b32 s11, s6, 7
	s_lshr_b32 s23, s2, 7
	s_mul_i32 s25, s10, s6
	s_mul_hi_u32 s24, s10, s6
	s_mov_b32 s1, s21
	s_add_u32 s21, s25, s2
	s_addc_u32 s24, s24, 0
	s_mul_i32 s24, s24, s7
	s_mul_hi_u32 s25, s21, s7
	s_mov_b32 s0, s7
	s_add_i32 s26, s25, s24
	s_mul_i32 s21, s21, s7
	s_mul_hi_u32 s7, s10, s11
	s_mul_i32 s10, s10, s11
	s_add_u32 s10, s10, s23
	s_addc_u32 s7, s7, 0
	s_mul_i32 s7, s7, s22
	s_mul_hi_u32 s11, s10, s22
	s_add_i32 s25, s11, s7
	s_mul_i32 s24, s10, s22
	s_add_u32 s10, s12, s21
	s_addc_u32 s11, s13, s26
	s_add_u32 s12, s16, s21
	s_addc_u32 s13, s17, s26
	s_lshl_b64 s[16:17], s[24:25], 1
	s_add_u32 s14, s14, s16
	s_addc_u32 s15, s15, s17
	s_add_u32 s16, s18, s16
	v_mov_b32_e32 v3, 0
	s_addc_u32 s17, s19, s17
	s_brev_b32 s7, 60
	v_mov_b32_e32 v2, v0
	v_mov_b32_e32 v8, v3
	v_mov_b32_e32 v9, v3
	v_mov_b32_e32 v10, v3
	v_mov_b32_e32 v11, v3
	v_mov_b32_e32 v12, v3
	v_mov_b32_e32 v13, v3
	v_mov_b32_e32 v14, v3
	v_mov_b32_e32 v15, v3
	s_branch .LBB0_3
.LBB0_2:                                ;   in Loop: Header=BB0_3 Depth=1
	s_or_b64 exec, exec, s[18:19]
	v_lshlrev_b32_e32 v5, 16, v20
	v_mul_f32_e32 v20, v18, v5
	v_mul_f32_e32 v5, v19, v5
	v_mul_f32_e32 v7, v5, v7
	v_fmac_f32_e32 v7, v6, v20
	v_mul_f32_e32 v6, v5, v29
	v_fmac_f32_e32 v6, v28, v20
	v_add_f32_e32 v12, v12, v6
	v_lshlrev_b32_e32 v6, 16, v16
	v_add_f32_e32 v13, v13, v7
	v_mul_f32_e32 v7, v18, v6
	v_mul_f32_e32 v6, v19, v6
	v_mul_f32_e32 v16, v6, v27
	v_fmac_f32_e32 v16, v26, v7
	s_add_i32 s22, s22, -1
	v_add_f32_e32 v11, v11, v16
	v_mul_f32_e32 v16, v6, v25
	s_add_u32 s16, s16, 2
	v_fmac_f32_e32 v16, v24, v7
	s_addc_u32 s17, s17, 0
	v_mul_f32_e32 v31, v5, v31
	v_add_f32_e32 v10, v10, v16
	v_mul_f32_e32 v16, v6, v23
	v_mul_f32_e32 v6, v6, v21
	v_mul_f32_e32 v4, v5, v4
	s_add_u32 s14, s14, 2
	v_fmac_f32_e32 v31, v30, v20
	v_fmac_f32_e32 v16, v22, v7
	v_fmac_f32_e32 v6, v17, v7
	v_fmac_f32_e32 v4, v32, v20
	s_addc_u32 s15, s15, 0
	v_add_f32_e32 v14, v14, v31
	v_add_f32_e32 v9, v9, v16
	v_add_f32_e32 v8, v8, v6
	v_add_f32_e32 v15, v15, v4
	s_cmp_eq_u32 s22, 0
	v_add_u32_e32 v2, 0x80, v2
	s_cbranch_scc1 .LBB0_68
.LBB0_3:                                ; =>This Inner Loop Header: Depth=1
	global_load_ushort v16, v1, s[14:15]
	global_load_ushort v20, v1, s[16:17]
	global_load_sbyte v17, v2, s[10:11]
	v_lshl_add_u64 v[6:7], v[2:3], 2, s[4:5]
	v_add_u32_e32 v4, 64, v2
	v_mov_b32_e32 v5, v3
	v_lshl_add_u64 v[22:23], v[4:5], 2, s[4:5]
	global_load_dword v18, v[6:7], off
	global_load_dword v19, v[22:23], off
	s_waitcnt vmcnt(2)
	v_bfe_u32 v21, v17, 3, 4
	v_and_b32_e32 v6, 0x80000000, v17
	v_and_b32_e32 v7, 7, v17
	v_cmp_ne_u32_e32 vcc, 0, v21
                                        ; implicit-def: $vgpr17
	s_and_saveexec_b64 s[18:19], vcc
	s_xor_b64 s[18:19], exec, s[18:19]
; %bb.4:                                ;   in Loop: Header=BB0_3 Depth=1
	v_lshlrev_b32_e32 v7, 20, v7
	v_lshl_or_b32 v7, v21, 23, v7
	v_add3_u32 v17, v7, v6, s7
                                        ; implicit-def: $vgpr7
                                        ; implicit-def: $vgpr6
; %bb.5:                                ;   in Loop: Header=BB0_3 Depth=1
	s_andn2_saveexec_b64 s[18:19], s[18:19]
; %bb.6:                                ;   in Loop: Header=BB0_3 Depth=1
	v_cvt_f32_ubyte0_e32 v7, v7
	v_mul_f32_e32 v7, 0x3b000000, v7
	v_or_b32_e32 v17, v6, v7
; %bb.7:                                ;   in Loop: Header=BB0_3 Depth=1
	s_or_b64 exec, exec, s[18:19]
	v_lshl_add_u64 v[6:7], s[10:11], 0, v[4:5]
	global_load_sbyte v7, v[6:7], off
                                        ; implicit-def: $vgpr21
	s_waitcnt vmcnt(0)
	v_bfe_u32 v22, v7, 3, 4
	v_and_b32_e32 v6, 0x80000000, v7
	v_and_b32_e32 v7, 7, v7
	v_cmp_ne_u32_e32 vcc, 0, v22
	s_and_saveexec_b64 s[18:19], vcc
	s_xor_b64 s[18:19], exec, s[18:19]
; %bb.8:                                ;   in Loop: Header=BB0_3 Depth=1
	v_lshlrev_b32_e32 v7, 20, v7
	v_lshl_or_b32 v7, v22, 23, v7
	v_add3_u32 v21, v7, v6, s7
                                        ; implicit-def: $vgpr7
                                        ; implicit-def: $vgpr6
; %bb.9:                                ;   in Loop: Header=BB0_3 Depth=1
	s_andn2_saveexec_b64 s[18:19], s[18:19]
; %bb.10:                               ;   in Loop: Header=BB0_3 Depth=1
	v_cvt_f32_ubyte0_e32 v7, v7
	v_mul_f32_e32 v7, 0x3b000000, v7
	v_or_b32_e32 v21, v6, v7
; %bb.11:                               ;   in Loop: Header=BB0_3 Depth=1
	s_or_b64 exec, exec, s[18:19]
	v_lshl_add_u64 v[6:7], s[10:11], 0, v[2:3]
	v_lshl_add_u64 v[6:7], v[6:7], 0, s[0:1]
	global_load_sbyte v22, v[6:7], off
	s_waitcnt vmcnt(0)
	v_bfe_u32 v25, v22, 3, 4
	v_and_b32_e32 v23, 0x80000000, v22
	v_and_b32_e32 v24, 7, v22
	v_cmp_ne_u32_e32 vcc, 0, v25
                                        ; implicit-def: $vgpr22
	s_and_saveexec_b64 s[18:19], vcc
	s_xor_b64 s[18:19], exec, s[18:19]
; %bb.12:                               ;   in Loop: Header=BB0_3 Depth=1
	v_lshlrev_b32_e32 v22, 20, v24
	v_lshl_or_b32 v22, v25, 23, v22
	v_add3_u32 v22, v22, v23, s7
                                        ; implicit-def: $vgpr24
                                        ; implicit-def: $vgpr23
; %bb.13:                               ;   in Loop: Header=BB0_3 Depth=1
	s_andn2_saveexec_b64 s[18:19], s[18:19]
; %bb.14:                               ;   in Loop: Header=BB0_3 Depth=1
	v_cvt_f32_ubyte0_e32 v22, v24
	v_mul_f32_e32 v22, 0x3b000000, v22
	v_or_b32_e32 v22, v23, v22
; %bb.15:                               ;   in Loop: Header=BB0_3 Depth=1
	s_or_b64 exec, exec, s[18:19]
	global_load_sbyte v23, v[6:7], off offset:64
	s_waitcnt vmcnt(0)
	v_bfe_u32 v26, v23, 3, 4
	v_and_b32_e32 v24, 0x80000000, v23
	v_and_b32_e32 v25, 7, v23
	v_cmp_ne_u32_e32 vcc, 0, v26
                                        ; implicit-def: $vgpr23
	s_and_saveexec_b64 s[18:19], vcc
	s_xor_b64 s[18:19], exec, s[18:19]
; %bb.16:                               ;   in Loop: Header=BB0_3 Depth=1
	v_lshlrev_b32_e32 v23, 20, v25
	v_lshl_or_b32 v23, v26, 23, v23
	v_add3_u32 v23, v23, v24, s7
                                        ; implicit-def: $vgpr25
                                        ; implicit-def: $vgpr24
; %bb.17:                               ;   in Loop: Header=BB0_3 Depth=1
	s_andn2_saveexec_b64 s[18:19], s[18:19]
; %bb.18:                               ;   in Loop: Header=BB0_3 Depth=1
	v_cvt_f32_ubyte0_e32 v23, v25
	v_mul_f32_e32 v23, 0x3b000000, v23
	v_or_b32_e32 v23, v24, v23
; %bb.19:                               ;   in Loop: Header=BB0_3 Depth=1
	s_or_b64 exec, exec, s[18:19]
	v_lshl_add_u64 v[6:7], v[6:7], 0, s[0:1]
	global_load_sbyte v24, v[6:7], off
	s_waitcnt vmcnt(0)
	v_bfe_u32 v27, v24, 3, 4
	v_and_b32_e32 v25, 0x80000000, v24
	v_and_b32_e32 v26, 7, v24
	v_cmp_ne_u32_e32 vcc, 0, v27
                                        ; implicit-def: $vgpr24
	s_and_saveexec_b64 s[18:19], vcc
	s_xor_b64 s[18:19], exec, s[18:19]
; %bb.20:                               ;   in Loop: Header=BB0_3 Depth=1
	v_lshlrev_b32_e32 v24, 20, v26
	v_lshl_or_b32 v24, v27, 23, v24
	v_add3_u32 v24, v24, v25, s7
                                        ; implicit-def: $vgpr26
                                        ; implicit-def: $vgpr25
; %bb.21:                               ;   in Loop: Header=BB0_3 Depth=1
	s_andn2_saveexec_b64 s[18:19], s[18:19]
; %bb.22:                               ;   in Loop: Header=BB0_3 Depth=1
	v_cvt_f32_ubyte0_e32 v24, v26
	v_mul_f32_e32 v24, 0x3b000000, v24
	v_or_b32_e32 v24, v25, v24
; %bb.23:                               ;   in Loop: Header=BB0_3 Depth=1
	s_or_b64 exec, exec, s[18:19]
	global_load_sbyte v25, v[6:7], off offset:64
	s_waitcnt vmcnt(0)
	v_bfe_u32 v28, v25, 3, 4
	v_and_b32_e32 v26, 0x80000000, v25
	v_and_b32_e32 v27, 7, v25
	v_cmp_ne_u32_e32 vcc, 0, v28
                                        ; implicit-def: $vgpr25
	s_and_saveexec_b64 s[18:19], vcc
	s_xor_b64 s[18:19], exec, s[18:19]
; %bb.24:                               ;   in Loop: Header=BB0_3 Depth=1
	v_lshlrev_b32_e32 v25, 20, v27
	v_lshl_or_b32 v25, v28, 23, v25
	v_add3_u32 v25, v25, v26, s7
                                        ; implicit-def: $vgpr27
                                        ; implicit-def: $vgpr26
; %bb.25:                               ;   in Loop: Header=BB0_3 Depth=1
	s_andn2_saveexec_b64 s[18:19], s[18:19]
; %bb.26:                               ;   in Loop: Header=BB0_3 Depth=1
	v_cvt_f32_ubyte0_e32 v25, v27
	v_mul_f32_e32 v25, 0x3b000000, v25
	v_or_b32_e32 v25, v26, v25
; %bb.27:                               ;   in Loop: Header=BB0_3 Depth=1
	s_or_b64 exec, exec, s[18:19]
	v_lshl_add_u64 v[6:7], v[6:7], 0, s[0:1]
	global_load_sbyte v26, v[6:7], off
	s_waitcnt vmcnt(0)
	v_bfe_u32 v29, v26, 3, 4
	v_and_b32_e32 v27, 0x80000000, v26
	v_and_b32_e32 v28, 7, v26
	v_cmp_ne_u32_e32 vcc, 0, v29
                                        ; implicit-def: $vgpr26
	s_and_saveexec_b64 s[18:19], vcc
	s_xor_b64 s[18:19], exec, s[18:19]
; %bb.28:                               ;   in Loop: Header=BB0_3 Depth=1
	v_lshlrev_b32_e32 v26, 20, v28
	v_lshl_or_b32 v26, v29, 23, v26
	v_add3_u32 v26, v26, v27, s7
                                        ; implicit-def: $vgpr28
                                        ; implicit-def: $vgpr27
; %bb.29:                               ;   in Loop: Header=BB0_3 Depth=1
	s_andn2_saveexec_b64 s[18:19], s[18:19]
; %bb.30:                               ;   in Loop: Header=BB0_3 Depth=1
	v_cvt_f32_ubyte0_e32 v26, v28
	v_mul_f32_e32 v26, 0x3b000000, v26
	v_or_b32_e32 v26, v27, v26
; %bb.31:                               ;   in Loop: Header=BB0_3 Depth=1
	s_or_b64 exec, exec, s[18:19]
	global_load_sbyte v7, v[6:7], off offset:64
                                        ; implicit-def: $vgpr27
	s_waitcnt vmcnt(0)
	v_bfe_u32 v28, v7, 3, 4
	v_and_b32_e32 v6, 0x80000000, v7
	v_and_b32_e32 v7, 7, v7
	v_cmp_ne_u32_e32 vcc, 0, v28
	s_and_saveexec_b64 s[18:19], vcc
	s_xor_b64 s[18:19], exec, s[18:19]
; %bb.32:                               ;   in Loop: Header=BB0_3 Depth=1
	v_lshlrev_b32_e32 v7, 20, v7
	v_lshl_or_b32 v7, v28, 23, v7
	v_add3_u32 v27, v7, v6, s7
                                        ; implicit-def: $vgpr7
                                        ; implicit-def: $vgpr6
; %bb.33:                               ;   in Loop: Header=BB0_3 Depth=1
	s_andn2_saveexec_b64 s[18:19], s[18:19]
; %bb.34:                               ;   in Loop: Header=BB0_3 Depth=1
	v_cvt_f32_ubyte0_e32 v7, v7
	v_mul_f32_e32 v7, 0x3b000000, v7
	v_or_b32_e32 v27, v6, v7
; %bb.35:                               ;   in Loop: Header=BB0_3 Depth=1
	s_or_b64 exec, exec, s[18:19]
	v_lshl_add_u64 v[6:7], s[12:13], 0, v[2:3]
	global_load_sbyte v28, v[6:7], off
	s_waitcnt vmcnt(0)
	v_bfe_u32 v31, v28, 3, 4
	v_and_b32_e32 v29, 0x80000000, v28
	v_and_b32_e32 v30, 7, v28
	v_cmp_ne_u32_e32 vcc, 0, v31
                                        ; implicit-def: $vgpr28
	s_and_saveexec_b64 s[18:19], vcc
	s_xor_b64 s[18:19], exec, s[18:19]
; %bb.36:                               ;   in Loop: Header=BB0_3 Depth=1
	v_lshlrev_b32_e32 v28, 20, v30
	v_lshl_or_b32 v28, v31, 23, v28
	v_add3_u32 v28, v28, v29, s7
                                        ; implicit-def: $vgpr30
                                        ; implicit-def: $vgpr29
; %bb.37:                               ;   in Loop: Header=BB0_3 Depth=1
	s_andn2_saveexec_b64 s[18:19], s[18:19]
; %bb.38:                               ;   in Loop: Header=BB0_3 Depth=1
	v_cvt_f32_ubyte0_e32 v28, v30
	v_mul_f32_e32 v28, 0x3b000000, v28
	v_or_b32_e32 v28, v29, v28
; %bb.39:                               ;   in Loop: Header=BB0_3 Depth=1
	s_or_b64 exec, exec, s[18:19]
	v_lshl_add_u64 v[4:5], s[12:13], 0, v[4:5]
	global_load_sbyte v5, v[4:5], off
                                        ; implicit-def: $vgpr29
	s_waitcnt vmcnt(0)
	v_bfe_u32 v30, v5, 3, 4
	v_and_b32_e32 v4, 0x80000000, v5
	v_and_b32_e32 v5, 7, v5
	v_cmp_ne_u32_e32 vcc, 0, v30
	s_and_saveexec_b64 s[18:19], vcc
	s_xor_b64 s[18:19], exec, s[18:19]
; %bb.40:                               ;   in Loop: Header=BB0_3 Depth=1
	v_lshlrev_b32_e32 v5, 20, v5
	v_lshl_or_b32 v5, v30, 23, v5
	v_add3_u32 v29, v5, v4, s7
                                        ; implicit-def: $vgpr5
                                        ; implicit-def: $vgpr4
; %bb.41:                               ;   in Loop: Header=BB0_3 Depth=1
	s_andn2_saveexec_b64 s[18:19], s[18:19]
; %bb.42:                               ;   in Loop: Header=BB0_3 Depth=1
	v_cvt_f32_ubyte0_e32 v5, v5
	v_mul_f32_e32 v5, 0x3b000000, v5
	v_or_b32_e32 v29, v4, v5
; %bb.43:                               ;   in Loop: Header=BB0_3 Depth=1
	s_or_b64 exec, exec, s[18:19]
	v_lshl_add_u64 v[4:5], v[6:7], 0, s[0:1]
	global_load_sbyte v6, v[4:5], off
	s_waitcnt vmcnt(0)
	v_bfe_u32 v31, v6, 3, 4
	v_and_b32_e32 v7, 0x80000000, v6
	v_and_b32_e32 v30, 7, v6
	v_cmp_ne_u32_e32 vcc, 0, v31
                                        ; implicit-def: $vgpr6
	s_and_saveexec_b64 s[18:19], vcc
	s_xor_b64 s[18:19], exec, s[18:19]
; %bb.44:                               ;   in Loop: Header=BB0_3 Depth=1
	v_lshlrev_b32_e32 v6, 20, v30
	v_lshl_or_b32 v6, v31, 23, v6
	v_add3_u32 v6, v6, v7, s7
                                        ; implicit-def: $vgpr30
                                        ; implicit-def: $vgpr7
; %bb.45:                               ;   in Loop: Header=BB0_3 Depth=1
	s_andn2_saveexec_b64 s[18:19], s[18:19]
; %bb.46:                               ;   in Loop: Header=BB0_3 Depth=1
	v_cvt_f32_ubyte0_e32 v6, v30
	v_mul_f32_e32 v6, 0x3b000000, v6
	v_or_b32_e32 v6, v7, v6
; %bb.47:                               ;   in Loop: Header=BB0_3 Depth=1
	s_or_b64 exec, exec, s[18:19]
	global_load_sbyte v7, v[4:5], off offset:64
	s_waitcnt vmcnt(0)
	v_bfe_u32 v32, v7, 3, 4
	v_and_b32_e32 v30, 0x80000000, v7
	v_and_b32_e32 v31, 7, v7
	v_cmp_ne_u32_e32 vcc, 0, v32
                                        ; implicit-def: $vgpr7
	s_and_saveexec_b64 s[18:19], vcc
	s_xor_b64 s[18:19], exec, s[18:19]
; %bb.48:                               ;   in Loop: Header=BB0_3 Depth=1
	v_lshlrev_b32_e32 v7, 20, v31
	v_lshl_or_b32 v7, v32, 23, v7
	v_add3_u32 v7, v7, v30, s7
                                        ; implicit-def: $vgpr31
                                        ; implicit-def: $vgpr30
; %bb.49:                               ;   in Loop: Header=BB0_3 Depth=1
	s_andn2_saveexec_b64 s[18:19], s[18:19]
; %bb.50:                               ;   in Loop: Header=BB0_3 Depth=1
	v_cvt_f32_ubyte0_e32 v7, v31
	v_mul_f32_e32 v7, 0x3b000000, v7
	v_or_b32_e32 v7, v30, v7
; %bb.51:                               ;   in Loop: Header=BB0_3 Depth=1
	s_or_b64 exec, exec, s[18:19]
	v_lshl_add_u64 v[4:5], v[4:5], 0, s[0:1]
	global_load_sbyte v30, v[4:5], off
	s_waitcnt vmcnt(0)
	v_bfe_u32 v33, v30, 3, 4
	v_and_b32_e32 v31, 0x80000000, v30
	v_and_b32_e32 v32, 7, v30
	v_cmp_ne_u32_e32 vcc, 0, v33
                                        ; implicit-def: $vgpr30
	s_and_saveexec_b64 s[18:19], vcc
	s_xor_b64 s[18:19], exec, s[18:19]
; %bb.52:                               ;   in Loop: Header=BB0_3 Depth=1
	v_lshlrev_b32_e32 v30, 20, v32
	v_lshl_or_b32 v30, v33, 23, v30
	v_add3_u32 v30, v30, v31, s7
                                        ; implicit-def: $vgpr32
                                        ; implicit-def: $vgpr31
; %bb.53:                               ;   in Loop: Header=BB0_3 Depth=1
	s_andn2_saveexec_b64 s[18:19], s[18:19]
; %bb.54:                               ;   in Loop: Header=BB0_3 Depth=1
	v_cvt_f32_ubyte0_e32 v30, v32
	v_mul_f32_e32 v30, 0x3b000000, v30
	v_or_b32_e32 v30, v31, v30
; %bb.55:                               ;   in Loop: Header=BB0_3 Depth=1
	s_or_b64 exec, exec, s[18:19]
	global_load_sbyte v31, v[4:5], off offset:64
	s_waitcnt vmcnt(0)
	v_bfe_u32 v34, v31, 3, 4
	v_and_b32_e32 v32, 0x80000000, v31
	v_and_b32_e32 v33, 7, v31
	v_cmp_ne_u32_e32 vcc, 0, v34
                                        ; implicit-def: $vgpr31
	s_and_saveexec_b64 s[18:19], vcc
	s_xor_b64 s[18:19], exec, s[18:19]
; %bb.56:                               ;   in Loop: Header=BB0_3 Depth=1
	v_lshlrev_b32_e32 v31, 20, v33
	v_lshl_or_b32 v31, v34, 23, v31
	v_add3_u32 v31, v31, v32, s7
                                        ; implicit-def: $vgpr33
                                        ; implicit-def: $vgpr32
; %bb.57:                               ;   in Loop: Header=BB0_3 Depth=1
	s_andn2_saveexec_b64 s[18:19], s[18:19]
; %bb.58:                               ;   in Loop: Header=BB0_3 Depth=1
	v_cvt_f32_ubyte0_e32 v31, v33
	v_mul_f32_e32 v31, 0x3b000000, v31
	v_or_b32_e32 v31, v32, v31
; %bb.59:                               ;   in Loop: Header=BB0_3 Depth=1
	s_or_b64 exec, exec, s[18:19]
	v_lshl_add_u64 v[4:5], v[4:5], 0, s[0:1]
	global_load_sbyte v32, v[4:5], off
	s_waitcnt vmcnt(0)
	v_bfe_u32 v35, v32, 3, 4
	v_and_b32_e32 v33, 0x80000000, v32
	v_and_b32_e32 v34, 7, v32
	v_cmp_ne_u32_e32 vcc, 0, v35
                                        ; implicit-def: $vgpr32
	s_and_saveexec_b64 s[18:19], vcc
	s_xor_b64 s[18:19], exec, s[18:19]
; %bb.60:                               ;   in Loop: Header=BB0_3 Depth=1
	v_lshlrev_b32_e32 v32, 20, v34
	v_lshl_or_b32 v32, v35, 23, v32
	v_add3_u32 v32, v32, v33, s7
                                        ; implicit-def: $vgpr34
                                        ; implicit-def: $vgpr33
; %bb.61:                               ;   in Loop: Header=BB0_3 Depth=1
	s_andn2_saveexec_b64 s[18:19], s[18:19]
; %bb.62:                               ;   in Loop: Header=BB0_3 Depth=1
	v_cvt_f32_ubyte0_e32 v32, v34
	v_mul_f32_e32 v32, 0x3b000000, v32
	v_or_b32_e32 v32, v33, v32
; %bb.63:                               ;   in Loop: Header=BB0_3 Depth=1
	s_or_b64 exec, exec, s[18:19]
	global_load_sbyte v4, v[4:5], off offset:64
	s_waitcnt vmcnt(0)
	v_bfe_u32 v34, v4, 3, 4
	v_and_b32_e32 v5, 0x80000000, v4
	v_and_b32_e32 v33, 7, v4
	v_cmp_ne_u32_e32 vcc, 0, v34
                                        ; implicit-def: $vgpr4
	s_and_saveexec_b64 s[18:19], vcc
	s_xor_b64 s[18:19], exec, s[18:19]
; %bb.64:                               ;   in Loop: Header=BB0_3 Depth=1
	v_lshlrev_b32_e32 v4, 20, v33
	v_lshl_or_b32 v4, v34, 23, v4
	v_add3_u32 v4, v4, v5, s7
                                        ; implicit-def: $vgpr33
                                        ; implicit-def: $vgpr5
; %bb.65:                               ;   in Loop: Header=BB0_3 Depth=1
	s_andn2_saveexec_b64 s[18:19], s[18:19]
	s_cbranch_execz .LBB0_2
; %bb.66:                               ;   in Loop: Header=BB0_3 Depth=1
	v_cvt_f32_ubyte0_e32 v4, v33
	v_mul_f32_e32 v4, 0x3b000000, v4
	v_or_b32_e32 v4, v5, v4
	s_branch .LBB0_2
.LBB0_67:
	v_mov_b32_e32 v8, 0
	v_mov_b32_e32 v9, 0
	v_mov_b32_e32 v10, 0
	v_mov_b32_e32 v11, 0
	v_mov_b32_e32 v12, 0
	v_mov_b32_e32 v13, 0
	v_mov_b32_e32 v14, 0
	v_mov_b32_e32 v15, 0
.LBB0_68:
	v_lshlrev_b32_e32 v1, 2, v0
	v_cmp_gt_u32_e32 vcc, 32, v0
	ds_write2st64_b32 v1, v8, v9 offset1:1
	ds_write2st64_b32 v1, v10, v11 offset0:2 offset1:3
	ds_write2st64_b32 v1, v12, v13 offset0:4 offset1:5
	ds_write2st64_b32 v1, v14, v15 offset0:6 offset1:7
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_70
; %bb.69:
	ds_read2_b32 v[2:3], v1 offset1:32
	ds_read2_b32 v[4:5], v1 offset0:64 offset1:96
	ds_read2_b32 v[6:7], v1 offset0:128 offset1:160
	ds_read2_b32 v[8:9], v1 offset0:192 offset1:224
	s_waitcnt lgkmcnt(3)
	v_add_f32_e32 v2, v3, v2
	s_waitcnt lgkmcnt(2)
	v_add_f32_e32 v3, v5, v4
	ds_write2st64_b32 v1, v2, v3 offset1:1
	s_waitcnt lgkmcnt(2)
	v_add_f32_e32 v6, v7, v6
	s_waitcnt lgkmcnt(1)
	v_add_f32_e32 v7, v9, v8
	v_add_u32_e32 v8, 0x400, v1
	ds_read2_b32 v[2:3], v8 offset1:32
	ds_read2_b32 v[4:5], v8 offset0:64 offset1:96
	ds_write2st64_b32 v1, v6, v7 offset0:2 offset1:3
	ds_read2_b32 v[6:7], v8 offset0:128 offset1:160
	ds_read2_b32 v[8:9], v8 offset0:192 offset1:224
	s_waitcnt lgkmcnt(4)
	v_add_f32_e32 v2, v3, v2
	s_waitcnt lgkmcnt(3)
	v_add_f32_e32 v3, v5, v4
	ds_write2st64_b32 v1, v2, v3 offset0:4 offset1:5
	s_waitcnt lgkmcnt(2)
	v_add_f32_e32 v2, v7, v6
	s_waitcnt lgkmcnt(1)
	v_add_f32_e32 v3, v9, v8
	ds_write2st64_b32 v1, v2, v3 offset0:6 offset1:7
.LBB0_70:
	s_or_b64 exec, exec, s[0:1]
	v_cmp_gt_u32_e32 vcc, 16, v0
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_72
; %bb.71:
	ds_read2_b32 v[2:3], v1 offset0:16 offset1:80
	ds_read2st64_b32 v[4:5], v1 offset1:1
	ds_read2st64_b32 v[6:7], v1 offset0:2 offset1:3
	ds_read2st64_b32 v[8:9], v1 offset0:4 offset1:5
	ds_read2st64_b32 v[10:11], v1 offset0:6 offset1:7
	ds_read2_b32 v[12:13], v1 offset0:144 offset1:208
	s_waitcnt lgkmcnt(4)
	v_add_f32_e32 v2, v2, v4
	v_add_f32_e32 v3, v3, v5
	v_add_u32_e32 v4, 64, v1
	ds_write2st64_b32 v1, v2, v3 offset1:1
	ds_read2st64_b32 v[2:3], v4 offset0:4 offset1:5
	ds_read2st64_b32 v[4:5], v4 offset0:6 offset1:7
	s_waitcnt lgkmcnt(3)
	v_add_f32_e32 v6, v12, v6
	v_add_f32_e32 v7, v13, v7
	ds_write2st64_b32 v1, v6, v7 offset0:2 offset1:3
	s_waitcnt lgkmcnt(2)
	v_add_f32_e32 v2, v2, v8
	v_add_f32_e32 v3, v3, v9
	ds_write2st64_b32 v1, v2, v3 offset0:4 offset1:5
	s_waitcnt lgkmcnt(2)
	v_add_f32_e32 v2, v4, v10
	v_add_f32_e32 v3, v5, v11
	ds_write2st64_b32 v1, v2, v3 offset0:6 offset1:7
.LBB0_72:
	s_or_b64 exec, exec, s[0:1]
	v_cmp_gt_u32_e32 vcc, 8, v0
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_74
; %bb.73:
	ds_read2_b32 v[2:3], v1 offset0:8 offset1:72
	ds_read2st64_b32 v[4:5], v1 offset1:1
	ds_read2st64_b32 v[6:7], v1 offset0:2 offset1:3
	ds_read2st64_b32 v[8:9], v1 offset0:4 offset1:5
	ds_read2st64_b32 v[10:11], v1 offset0:6 offset1:7
	ds_read2_b32 v[12:13], v1 offset0:136 offset1:200
	s_waitcnt lgkmcnt(4)
	v_add_f32_e32 v2, v2, v4
	v_add_f32_e32 v3, v3, v5
	v_add_u32_e32 v4, 32, v1
	ds_write2st64_b32 v1, v2, v3 offset1:1
	ds_read2st64_b32 v[2:3], v4 offset0:4 offset1:5
	ds_read2st64_b32 v[4:5], v4 offset0:6 offset1:7
	s_waitcnt lgkmcnt(3)
	v_add_f32_e32 v6, v12, v6
	v_add_f32_e32 v7, v13, v7
	ds_write2st64_b32 v1, v6, v7 offset0:2 offset1:3
	s_waitcnt lgkmcnt(2)
	v_add_f32_e32 v2, v2, v8
	v_add_f32_e32 v3, v3, v9
	ds_write2st64_b32 v1, v2, v3 offset0:4 offset1:5
	s_waitcnt lgkmcnt(2)
	v_add_f32_e32 v2, v4, v10
	v_add_f32_e32 v3, v5, v11
	ds_write2st64_b32 v1, v2, v3 offset0:6 offset1:7
.LBB0_74:
	s_or_b64 exec, exec, s[0:1]
	v_cmp_gt_u32_e32 vcc, 4, v0
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_76
; %bb.75:
	ds_read2_b32 v[2:3], v1 offset0:4 offset1:68
	ds_read2st64_b32 v[4:5], v1 offset1:1
	ds_read2st64_b32 v[6:7], v1 offset0:2 offset1:3
	ds_read2st64_b32 v[8:9], v1 offset0:4 offset1:5
	ds_read2st64_b32 v[10:11], v1 offset0:6 offset1:7
	ds_read2_b32 v[12:13], v1 offset0:132 offset1:196
	s_waitcnt lgkmcnt(4)
	v_add_f32_e32 v2, v2, v4
	v_add_f32_e32 v3, v3, v5
	v_add_u32_e32 v4, 16, v1
	ds_write2st64_b32 v1, v2, v3 offset1:1
	ds_read2st64_b32 v[2:3], v4 offset0:4 offset1:5
	ds_read2st64_b32 v[4:5], v4 offset0:6 offset1:7
	s_waitcnt lgkmcnt(3)
	v_add_f32_e32 v6, v12, v6
	v_add_f32_e32 v7, v13, v7
	ds_write2st64_b32 v1, v6, v7 offset0:2 offset1:3
	s_waitcnt lgkmcnt(2)
	v_add_f32_e32 v2, v2, v8
	v_add_f32_e32 v3, v3, v9
	ds_write2st64_b32 v1, v2, v3 offset0:4 offset1:5
	s_waitcnt lgkmcnt(2)
	v_add_f32_e32 v2, v4, v10
	v_add_f32_e32 v3, v5, v11
	ds_write2st64_b32 v1, v2, v3 offset0:6 offset1:7
.LBB0_76:
	s_or_b64 exec, exec, s[0:1]
	v_cmp_gt_u32_e32 vcc, 2, v0
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_78
; %bb.77:
	ds_read2_b32 v[2:3], v1 offset0:2 offset1:66
	ds_read2st64_b32 v[4:5], v1 offset1:1
	ds_read2st64_b32 v[6:7], v1 offset0:2 offset1:3
	ds_read2st64_b32 v[8:9], v1 offset0:4 offset1:5
	ds_read2st64_b32 v[10:11], v1 offset0:6 offset1:7
	ds_read2_b32 v[12:13], v1 offset0:130 offset1:194
	s_waitcnt lgkmcnt(4)
	v_add_f32_e32 v2, v2, v4
	v_add_f32_e32 v3, v3, v5
	v_add_u32_e32 v4, 8, v1
	ds_write2st64_b32 v1, v2, v3 offset1:1
	ds_read2st64_b32 v[2:3], v4 offset0:4 offset1:5
	ds_read2st64_b32 v[4:5], v4 offset0:6 offset1:7
	s_waitcnt lgkmcnt(3)
	v_add_f32_e32 v6, v12, v6
	v_add_f32_e32 v7, v13, v7
	ds_write2st64_b32 v1, v6, v7 offset0:2 offset1:3
	s_waitcnt lgkmcnt(2)
	v_add_f32_e32 v2, v2, v8
	v_add_f32_e32 v3, v3, v9
	ds_write2st64_b32 v1, v2, v3 offset0:4 offset1:5
	s_waitcnt lgkmcnt(2)
	v_add_f32_e32 v2, v4, v10
	v_add_f32_e32 v3, v5, v11
	ds_write2st64_b32 v1, v2, v3 offset0:6 offset1:7
.LBB0_78:
	s_or_b64 exec, exec, s[0:1]
	v_cmp_eq_u32_e32 vcc, 0, v0
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_80
; %bb.79:
	v_mov_b32_e32 v0, 0
	ds_read_b32 v10, v0 offset:4
	ds_read2st64_b32 v[2:3], v1 offset1:1
	ds_read2st64_b32 v[4:5], v1 offset0:2 offset1:3
	ds_read2st64_b32 v[6:7], v1 offset0:4 offset1:5
	ds_read2st64_b32 v[8:9], v1 offset0:6 offset1:7
	s_waitcnt lgkmcnt(3)
	v_add_f32_e32 v2, v10, v2
	ds_write_b32 v1, v2
	ds_read_b32 v2, v0 offset:260
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v2, v2, v3
	ds_write_b32 v1, v2 offset:256
	ds_read_b32 v2, v0 offset:516
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v2, v2, v4
	ds_write_b32 v1, v2 offset:512
	ds_read_b32 v2, v0 offset:772
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v2, v2, v5
	ds_write_b32 v1, v2 offset:768
	ds_read_b32 v2, v0 offset:1028
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v2, v2, v6
	ds_write_b32 v1, v2 offset:1024
	ds_read_b32 v2, v0 offset:1284
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v2, v2, v7
	ds_write_b32 v1, v2 offset:1280
	ds_read_b32 v2, v0 offset:1540
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v2, v2, v8
	ds_write_b32 v1, v2 offset:1536
	ds_read_b32 v0, v0 offset:1796
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v0, v0, v9
	ds_write_b32 v1, v0 offset:1792
.LBB0_80:
	s_or_b64 exec, exec, s[0:1]
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_82
; %bb.81:
	v_mov_b32_e32 v10, 0
	ds_read2st64_b32 v[0:1], v10 offset1:1
	ds_read_b64 v[2:3], v10 offset:1536
	ds_read_b64 v[4:5], v10 offset:1024
	ds_read2st64_b32 v[6:7], v10 offset0:2 offset1:3
	s_mul_hi_u32 s1, s6, s20
	s_mul_i32 s0, s6, s20
	s_lshl_b64 s[0:1], s[0:1], 2
	s_waitcnt lgkmcnt(2)
	v_mul_f32_e32 v3, 0xbfb8aa3b, v0
	v_exp_f32_e32 v8, v3
	v_mul_f32_e32 v3, 0xbfb8aa3b, v1
	v_exp_f32_e32 v9, v3
	s_add_u32 s4, s8, s0
	s_addc_u32 s5, s9, s1
	s_lshl_b64 s[0:1], s[2:3], 2
	v_pk_add_f32 v[8:9], v[8:9], 1.0 op_sel_hi:[1,0]
	s_add_u32 s0, s4, s0
	v_frexp_mant_f32_e32 v3, v8
	v_rcp_f32_e32 v3, v3
	s_waitcnt lgkmcnt(1)
	v_frexp_exp_i32_f32_e32 v5, v8
	v_frexp_exp_i32_f32_e32 v8, v0
	v_frexp_mant_f32_e32 v0, v0
	v_mul_f32_e32 v0, v0, v3
	v_sub_u32_e32 v3, v8, v5
	v_ldexp_f32 v0, v0, v3
	v_frexp_mant_f32_e32 v3, v9
	v_rcp_f32_e32 v3, v3
	v_frexp_exp_i32_f32_e32 v5, v9
	v_frexp_exp_i32_f32_e32 v8, v1
	v_frexp_mant_f32_e32 v1, v1
	v_mul_f32_e32 v1, v1, v3
	v_sub_u32_e32 v3, v8, v5
	s_waitcnt lgkmcnt(0)
	v_mul_f32_e32 v5, 0xbfb8aa3b, v6
	v_exp_f32_e32 v8, v5
	ds_read_b32 v5, v10 offset:1280
	v_mul_f32_e32 v9, 0xbfb8aa3b, v7
	v_exp_f32_e32 v9, v9
	v_ldexp_f32 v1, v1, v3
	ds_read_b32 v3, v10 offset:1792
	s_waitcnt lgkmcnt(1)
	v_pk_mul_f32 v[0:1], v[4:5], v[0:1]
	v_pk_add_f32 v[4:5], v[8:9], 1.0 op_sel_hi:[1,0]
	v_frexp_exp_i32_f32_e32 v9, v6
	v_frexp_mant_f32_e32 v8, v4
	v_rcp_f32_e32 v8, v8
	v_frexp_exp_i32_f32_e32 v4, v4
	v_frexp_mant_f32_e32 v6, v6
	v_sub_u32_e32 v4, v9, v4
	v_mul_f32_e32 v6, v6, v8
	v_ldexp_f32 v4, v6, v4
	v_frexp_mant_f32_e32 v6, v5
	v_rcp_f32_e32 v6, v6
	v_frexp_exp_i32_f32_e32 v5, v5
	v_frexp_exp_i32_f32_e32 v8, v7
	v_frexp_mant_f32_e32 v7, v7
	v_mul_f32_e32 v6, v7, v6
	v_sub_u32_e32 v5, v8, v5
	v_ldexp_f32 v5, v6, v5
	s_addc_u32 s1, s5, s1
	s_waitcnt lgkmcnt(0)
	v_pk_mul_f32 v[2:3], v[2:3], v[4:5]
	global_store_dwordx4 v10, v[0:3], s[0:1]
.LBB0_82:
	s_endpgm
	.section	.rodata,"a",@progbits
	.p2align	6, 0x0
	.amdhsa_kernel moe_gate_up_silu_9
		.amdhsa_group_segment_fixed_size 2048
		.amdhsa_private_segment_fixed_size 0
		.amdhsa_kernarg_size 64
		.amdhsa_user_sgpr_count 2
		.amdhsa_user_sgpr_dispatch_ptr 0
		.amdhsa_user_sgpr_queue_ptr 0
		.amdhsa_user_sgpr_kernarg_segment_ptr 1
		.amdhsa_user_sgpr_dispatch_id 0
		.amdhsa_user_sgpr_kernarg_preload_length  0
		.amdhsa_user_sgpr_kernarg_preload_offset  0
		.amdhsa_user_sgpr_private_segment_size 0
		.amdhsa_uses_dynamic_stack 0
		.amdhsa_enable_private_segment 0
		.amdhsa_system_sgpr_workgroup_id_x 1
		.amdhsa_system_sgpr_workgroup_id_y 1
		.amdhsa_system_sgpr_workgroup_id_z 0
		.amdhsa_system_sgpr_workgroup_info 0
		.amdhsa_system_vgpr_workitem_id 0
		.amdhsa_next_free_vgpr 36
		.amdhsa_next_free_sgpr 27
		.amdhsa_accum_offset 36
		.amdhsa_reserve_xnack_mask 1
		.amdhsa_float_round_mode_32 0
		.amdhsa_float_round_mode_16_64 0
		.amdhsa_float_denorm_mode_32 3
		.amdhsa_float_denorm_mode_16_64 3
		.amdhsa_dx10_clamp 1
		.amdhsa_ieee_mode 1
		.amdhsa_fp16_overflow 0
		.amdhsa_tg_split 0
		.amdhsa_exception_fp_ieee_invalid_op 0
		.amdhsa_exception_fp_denorm_src 0
		.amdhsa_exception_fp_ieee_div_zero 0
		.amdhsa_exception_fp_ieee_overflow 0
		.amdhsa_exception_fp_ieee_underflow 0
		.amdhsa_exception_fp_ieee_inexact 0
		.amdhsa_exception_int_div_zero 0
	.end_amdhsa_kernel
	.text
.Lfunc_end0:
	.size	moe_gate_up_silu_9, .Lfunc_end0-moe_gate_up_silu_9
                                        ; -- End function
	.section	.AMDGPU.csdata,"",@progbits
; Kernel info:
; codeLenInByte = 3492
; NumSgprs: 33
; NumVgprs: 36
; NumAgprs: 0
; TotalNumVgprs: 36
; ScratchSize: 0
; MemoryBound: 0
; FloatMode: 240
; IeeeMode: 1
; LDSByteSize: 2048 bytes/workgroup (compile time only)
; SGPRBlocks: 4
; VGPRBlocks: 4
; NumSGPRsForWavesPerEU: 33
; NumVGPRsForWavesPerEU: 36
; AccumOffset: 36
; Occupancy: 8
; WaveLimiterHint : 1
; COMPUTE_PGM_RSRC2:SCRATCH_EN: 0
; COMPUTE_PGM_RSRC2:USER_SGPR: 2
; COMPUTE_PGM_RSRC2:TRAP_HANDLER: 0
; COMPUTE_PGM_RSRC2:TGID_X_EN: 1
; COMPUTE_PGM_RSRC2:TGID_Y_EN: 1
; COMPUTE_PGM_RSRC2:TGID_Z_EN: 0
; COMPUTE_PGM_RSRC2:TIDIG_COMP_CNT: 0
; COMPUTE_PGM_RSRC3_GFX90A:ACCUM_OFFSET: 8
; COMPUTE_PGM_RSRC3_GFX90A:TG_SPLIT: 0
	.text
	.p2alignl 6, 3212836864
	.fill 256, 4, 3212836864
	.hidden	__oclc_ABI_version              ; @__oclc_ABI_version
	.type	__oclc_ABI_version,@object
	.section	.rodata,"a",@progbits
	.weak	__oclc_ABI_version
	.p2align	2, 0x0
__oclc_ABI_version:
	.long	500                             ; 0x1f4
	.size	__oclc_ABI_version, 4

	.ident	"Ubuntu clang version 18.1.3 (1ubuntu1)"
	.section	".note.GNU-stack","",@progbits
	.addrsig
	.amdgpu_metadata
---
amdhsa.kernels:
  - .agpr_count:     0
    .args:
      - .address_space:  global
        .is_const:       true
        .offset:         0
        .size:           8
        .type_name:      'uchar*'
        .value_kind:     global_buffer
      - .address_space:  global
        .is_const:       true
        .offset:         8
        .size:           8
        .type_name:      'ushort*'
        .value_kind:     global_buffer
      - .address_space:  global
        .is_const:       true
        .offset:         16
        .size:           8
        .type_name:      'uchar*'
        .value_kind:     global_buffer
      - .address_space:  global
        .is_const:       true
        .offset:         24
        .size:           8
        .type_name:      'ushort*'
        .value_kind:     global_buffer
      - .address_space:  global
        .is_const:       true
        .offset:         32
        .size:           8
        .type_name:      'float*'
        .value_kind:     global_buffer
      - .address_space:  global
        .is_const:       true
        .is_volatile:    true
        .offset:         40
        .size:           8
        .type_name:      'uint*'
        .value_kind:     global_buffer
      - .address_space:  global
        .offset:         48
        .size:           8
        .type_name:      'float*'
        .value_kind:     global_buffer
      - .offset:         56
        .size:           4
        .type_name:      uint
        .value_kind:     by_value
      - .offset:         60
        .size:           4
        .type_name:      uint
        .value_kind:     by_value
    .group_segment_fixed_size: 2048
    .kernarg_segment_align: 8
    .kernarg_segment_size: 64
    .language:       OpenCL C
    .language_version:
      - 1
      - 2
    .max_flat_workgroup_size: 256
    .name:           moe_gate_up_silu_9
    .private_segment_fixed_size: 0
    .sgpr_count:     33
    .sgpr_spill_count: 0
    .symbol:         moe_gate_up_silu_9.kd
    .uniform_work_group_size: 1
    .uses_dynamic_stack: false
    .vgpr_count:     36
    .vgpr_spill_count: 0
    .wavefront_size: 64
amdhsa.target:   amdgcn-amd-amdhsa--gfx942
amdhsa.version:
  - 1
  - 2
...

	.end_amdgpu_metadata
