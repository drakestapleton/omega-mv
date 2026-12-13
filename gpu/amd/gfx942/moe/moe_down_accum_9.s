	.text
	.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
	.amdhsa_code_object_version 5
	.protected	moe_down_accum_9        ; -- Begin function moe_down_accum_9
	.globl	moe_down_accum_9
	.p2align	8
	.type	moe_down_accum_9,@function
moe_down_accum_9:                       ; @moe_down_accum_9
; %bb.0:
	s_load_dwordx2 s[18:19], s[0:1], 0x30
	s_load_dwordx4 s[12:15], s[0:1], 0x20
	s_load_dwordx8 s[4:11], s[0:1], 0x0
	s_lshl_b32 s16, s2, 2
	s_mov_b32 s3, 0
	s_waitcnt lgkmcnt(0)
	s_lshr_b32 s30, s19, 7
	s_mul_i32 s1, s19, s16
	s_mul_hi_u32 s0, s19, s16
	s_add_u32 s35, s4, s1
	s_addc_u32 s36, s5, s0
	s_cmpk_gt_u32 s19, 0x7f
	s_cselect_b64 s[0:1], -1, 0
	s_lshr_b32 s2, s2, 4
	s_and_b32 s37, s2, 0x3fffffe
	s_lshr_b32 s2, s18, 6
	v_cndmask_b32_e64 v2, 0, 1, s[0:1]
	s_mov_b32 s31, s19
	s_mul_hi_u32 s33, s19, s18
	s_mul_i32 s34, s19, s18
	s_mov_b32 s17, s3
	s_and_b32 s38, s2, 0x3fffffe
	v_mov_b32_e32 v3, 0
	v_mov_b32_e32 v1, 0
	s_brev_b32 s39, 60
	v_cmp_ne_u32_e64 s[0:1], 1, v2
	v_mov_b32_e32 v6, 0
	v_mov_b32_e32 v7, 0
	v_mov_b32_e32 v8, 0
	v_mov_b32_e32 v9, 0
	s_mov_b32 s2, s3
	s_branch .LBB0_2
.LBB0_1:                                ;   in Loop: Header=BB0_2 Depth=1
	s_add_i32 s2, s2, 1
	s_cmp_eq_u32 s2, 9
	s_cbranch_scc1 .LBB0_37
.LBB0_2:                                ; =>This Loop Header: Depth=1
                                        ;     Child Loop BB0_5 Depth 2
	s_lshl_b64 s[4:5], s[2:3], 2
	s_add_u32 s18, s10, s4
	s_addc_u32 s19, s11, s5
	s_add_u32 s4, s12, s4
	global_load_dword v2, v1, s[18:19] sc0 sc1
	s_waitcnt vmcnt(0)
	s_addc_u32 s5, s13, s5
	global_load_dword v10, v1, s[4:5] sc0 sc1
	s_waitcnt vmcnt(0)
	s_and_b64 vcc, exec, s[0:1]
	v_readfirstlane_b32 s26, v2
	s_cbranch_vccnz .LBB0_1
; %bb.3:                                ;   in Loop: Header=BB0_2 Depth=1
	s_mul_i32 s4, s33, s26
	s_mul_hi_u32 s5, s34, s26
	s_add_i32 s5, s5, s4
	s_mul_i32 s4, s34, s26
	s_add_u32 s4, s35, s4
	s_mul_hi_u32 s19, s2, s31
	s_mul_i32 s18, s2, s31
	s_addc_u32 s5, s36, s5
	s_lshl_b64 s[18:19], s[18:19], 2
	s_add_u32 s18, s8, s18
	s_addc_u32 s19, s9, s19
	s_add_u32 s20, s4, s31
	s_addc_u32 s21, s5, 0
	s_add_u32 s22, s20, s31
	s_addc_u32 s23, s21, 0
	s_add_u32 s24, s22, s31
	s_addc_u32 s25, s23, 0
	s_mul_hi_u32 s27, s38, s26
	s_mul_i32 s26, s38, s26
	s_add_u32 s26, s37, s26
	s_addc_u32 s27, 0, s27
	s_mul_i32 s27, s30, s27
	s_mul_hi_u32 s28, s30, s26
	s_add_i32 s28, s28, s27
	s_mul_i32 s26, s30, s26
	s_add_u32 s26, s6, s26
	s_addc_u32 s27, s7, s28
	v_mov_b32_e32 v2, v0
	s_mov_b32 s40, s30
	s_branch .LBB0_5
.LBB0_4:                                ;   in Loop: Header=BB0_5 Depth=2
	s_or_b64 exec, exec, s[28:29]
	v_lshlrev_b32_e32 v5, 16, v11
	v_mul_f32_e32 v5, v10, v5
	v_mul_f32_e32 v11, v12, v5
	v_mul_f32_e32 v5, v13, v5
	v_mul_f32_e32 v12, v5, v19
	v_fmac_f32_e32 v12, v18, v11
	v_add_f32_e32 v8, v8, v12
	v_mul_f32_e32 v12, v5, v17
	v_fmac_f32_e32 v12, v16, v11
	s_add_i32 s40, s40, -1
	v_add_f32_e32 v7, v7, v12
	v_mul_f32_e32 v12, v5, v15
	v_mul_f32_e32 v4, v5, v4
	s_add_u32 s26, s26, 2
	v_fmac_f32_e32 v12, v14, v11
	v_fmac_f32_e32 v4, v20, v11
	s_addc_u32 s27, s27, 0
	v_add_f32_e32 v6, v6, v12
	v_add_f32_e32 v9, v9, v4
	s_cmp_eq_u32 s40, 0
	v_add_u32_e32 v2, 0x80, v2
	s_cbranch_scc1 .LBB0_1
.LBB0_5:                                ;   Parent Loop BB0_2 Depth=1
                                        ; =>  This Inner Loop Header: Depth=2
	global_load_sbyte v18, v2, s[4:5]
	v_lshl_add_u64 v[14:15], v[2:3], 2, s[18:19]
	v_add_u32_e32 v4, 64, v2
	v_mov_b32_e32 v5, v3
	global_load_ushort v11, v1, s[26:27]
	v_lshl_add_u64 v[16:17], v[4:5], 2, s[18:19]
	global_load_dword v12, v[14:15], off
	global_load_dword v13, v[16:17], off
                                        ; implicit-def: $vgpr14
	s_waitcnt vmcnt(3)
	v_bfe_u32 v17, v18, 3, 4
	v_and_b32_e32 v15, 0x80000000, v18
	v_and_b32_e32 v16, 7, v18
	v_cmp_ne_u32_e32 vcc, 0, v17
	s_and_saveexec_b64 s[28:29], vcc
	s_xor_b64 s[28:29], exec, s[28:29]
; %bb.6:                                ;   in Loop: Header=BB0_5 Depth=2
	v_lshlrev_b32_e32 v14, 20, v16
	v_lshl_or_b32 v14, v17, 23, v14
	v_add3_u32 v14, v14, v15, s39
                                        ; implicit-def: $vgpr16
                                        ; implicit-def: $vgpr15
; %bb.7:                                ;   in Loop: Header=BB0_5 Depth=2
	s_andn2_saveexec_b64 s[28:29], s[28:29]
; %bb.8:                                ;   in Loop: Header=BB0_5 Depth=2
	v_cvt_f32_ubyte0_e32 v14, v16
	v_mul_f32_e32 v14, 0x3b000000, v14
	v_or_b32_e32 v14, v15, v14
; %bb.9:                                ;   in Loop: Header=BB0_5 Depth=2
	s_or_b64 exec, exec, s[28:29]
	v_lshl_add_u64 v[4:5], s[4:5], 0, v[4:5]
	global_load_sbyte v5, v[4:5], off
                                        ; implicit-def: $vgpr15
	s_waitcnt vmcnt(0)
	v_bfe_u32 v16, v5, 3, 4
	v_and_b32_e32 v4, 0x80000000, v5
	v_and_b32_e32 v5, 7, v5
	v_cmp_ne_u32_e32 vcc, 0, v16
	s_and_saveexec_b64 s[28:29], vcc
	s_xor_b64 s[28:29], exec, s[28:29]
; %bb.10:                               ;   in Loop: Header=BB0_5 Depth=2
	v_lshlrev_b32_e32 v5, 20, v5
	v_lshl_or_b32 v5, v16, 23, v5
	v_add3_u32 v15, v5, v4, s39
                                        ; implicit-def: $vgpr5
                                        ; implicit-def: $vgpr4
; %bb.11:                               ;   in Loop: Header=BB0_5 Depth=2
	s_andn2_saveexec_b64 s[28:29], s[28:29]
; %bb.12:                               ;   in Loop: Header=BB0_5 Depth=2
	v_cvt_f32_ubyte0_e32 v5, v5
	v_mul_f32_e32 v5, 0x3b000000, v5
	v_or_b32_e32 v15, v4, v5
; %bb.13:                               ;   in Loop: Header=BB0_5 Depth=2
	s_or_b64 exec, exec, s[28:29]
	v_lshl_add_u64 v[4:5], s[20:21], 0, v[2:3]
	global_load_sbyte v16, v[4:5], off
	s_waitcnt vmcnt(0)
	v_bfe_u32 v19, v16, 3, 4
	v_and_b32_e32 v17, 0x80000000, v16
	v_and_b32_e32 v18, 7, v16
	v_cmp_ne_u32_e32 vcc, 0, v19
                                        ; implicit-def: $vgpr16
	s_and_saveexec_b64 s[28:29], vcc
	s_xor_b64 s[28:29], exec, s[28:29]
; %bb.14:                               ;   in Loop: Header=BB0_5 Depth=2
	v_lshlrev_b32_e32 v16, 20, v18
	v_lshl_or_b32 v16, v19, 23, v16
	v_add3_u32 v16, v16, v17, s39
                                        ; implicit-def: $vgpr18
                                        ; implicit-def: $vgpr17
; %bb.15:                               ;   in Loop: Header=BB0_5 Depth=2
	s_andn2_saveexec_b64 s[28:29], s[28:29]
; %bb.16:                               ;   in Loop: Header=BB0_5 Depth=2
	v_cvt_f32_ubyte0_e32 v16, v18
	v_mul_f32_e32 v16, 0x3b000000, v16
	v_or_b32_e32 v16, v17, v16
; %bb.17:                               ;   in Loop: Header=BB0_5 Depth=2
	s_or_b64 exec, exec, s[28:29]
	global_load_sbyte v5, v[4:5], off offset:64
                                        ; implicit-def: $vgpr17
	s_waitcnt vmcnt(0)
	v_bfe_u32 v18, v5, 3, 4
	v_and_b32_e32 v4, 0x80000000, v5
	v_and_b32_e32 v5, 7, v5
	v_cmp_ne_u32_e32 vcc, 0, v18
	s_and_saveexec_b64 s[28:29], vcc
	s_xor_b64 s[28:29], exec, s[28:29]
; %bb.18:                               ;   in Loop: Header=BB0_5 Depth=2
	v_lshlrev_b32_e32 v5, 20, v5
	v_lshl_or_b32 v5, v18, 23, v5
	v_add3_u32 v17, v5, v4, s39
                                        ; implicit-def: $vgpr5
                                        ; implicit-def: $vgpr4
; %bb.19:                               ;   in Loop: Header=BB0_5 Depth=2
	s_andn2_saveexec_b64 s[28:29], s[28:29]
; %bb.20:                               ;   in Loop: Header=BB0_5 Depth=2
	v_cvt_f32_ubyte0_e32 v5, v5
	v_mul_f32_e32 v5, 0x3b000000, v5
	v_or_b32_e32 v17, v4, v5
; %bb.21:                               ;   in Loop: Header=BB0_5 Depth=2
	s_or_b64 exec, exec, s[28:29]
	v_lshl_add_u64 v[4:5], s[22:23], 0, v[2:3]
	global_load_sbyte v18, v[4:5], off
	s_waitcnt vmcnt(0)
	v_bfe_u32 v21, v18, 3, 4
	v_and_b32_e32 v19, 0x80000000, v18
	v_and_b32_e32 v20, 7, v18
	v_cmp_ne_u32_e32 vcc, 0, v21
                                        ; implicit-def: $vgpr18
	s_and_saveexec_b64 s[28:29], vcc
	s_xor_b64 s[28:29], exec, s[28:29]
; %bb.22:                               ;   in Loop: Header=BB0_5 Depth=2
	v_lshlrev_b32_e32 v18, 20, v20
	v_lshl_or_b32 v18, v21, 23, v18
	v_add3_u32 v18, v18, v19, s39
                                        ; implicit-def: $vgpr20
                                        ; implicit-def: $vgpr19
; %bb.23:                               ;   in Loop: Header=BB0_5 Depth=2
	s_andn2_saveexec_b64 s[28:29], s[28:29]
; %bb.24:                               ;   in Loop: Header=BB0_5 Depth=2
	v_cvt_f32_ubyte0_e32 v18, v20
	v_mul_f32_e32 v18, 0x3b000000, v18
	v_or_b32_e32 v18, v19, v18
; %bb.25:                               ;   in Loop: Header=BB0_5 Depth=2
	s_or_b64 exec, exec, s[28:29]
	global_load_sbyte v5, v[4:5], off offset:64
                                        ; implicit-def: $vgpr19
	s_waitcnt vmcnt(0)
	v_bfe_u32 v20, v5, 3, 4
	v_and_b32_e32 v4, 0x80000000, v5
	v_and_b32_e32 v5, 7, v5
	v_cmp_ne_u32_e32 vcc, 0, v20
	s_and_saveexec_b64 s[28:29], vcc
	s_xor_b64 s[28:29], exec, s[28:29]
; %bb.26:                               ;   in Loop: Header=BB0_5 Depth=2
	v_lshlrev_b32_e32 v5, 20, v5
	v_lshl_or_b32 v5, v20, 23, v5
	v_add3_u32 v19, v5, v4, s39
                                        ; implicit-def: $vgpr5
                                        ; implicit-def: $vgpr4
; %bb.27:                               ;   in Loop: Header=BB0_5 Depth=2
	s_andn2_saveexec_b64 s[28:29], s[28:29]
; %bb.28:                               ;   in Loop: Header=BB0_5 Depth=2
	v_cvt_f32_ubyte0_e32 v5, v5
	v_mul_f32_e32 v5, 0x3b000000, v5
	v_or_b32_e32 v19, v4, v5
; %bb.29:                               ;   in Loop: Header=BB0_5 Depth=2
	s_or_b64 exec, exec, s[28:29]
	v_lshl_add_u64 v[4:5], s[24:25], 0, v[2:3]
	global_load_sbyte v20, v[4:5], off
	s_waitcnt vmcnt(0)
	v_bfe_u32 v23, v20, 3, 4
	v_and_b32_e32 v21, 0x80000000, v20
	v_and_b32_e32 v22, 7, v20
	v_cmp_ne_u32_e32 vcc, 0, v23
                                        ; implicit-def: $vgpr20
	s_and_saveexec_b64 s[28:29], vcc
	s_xor_b64 s[28:29], exec, s[28:29]
; %bb.30:                               ;   in Loop: Header=BB0_5 Depth=2
	v_lshlrev_b32_e32 v20, 20, v22
	v_lshl_or_b32 v20, v23, 23, v20
	v_add3_u32 v20, v20, v21, s39
                                        ; implicit-def: $vgpr22
                                        ; implicit-def: $vgpr21
; %bb.31:                               ;   in Loop: Header=BB0_5 Depth=2
	s_andn2_saveexec_b64 s[28:29], s[28:29]
; %bb.32:                               ;   in Loop: Header=BB0_5 Depth=2
	v_cvt_f32_ubyte0_e32 v20, v22
	v_mul_f32_e32 v20, 0x3b000000, v20
	v_or_b32_e32 v20, v21, v20
; %bb.33:                               ;   in Loop: Header=BB0_5 Depth=2
	s_or_b64 exec, exec, s[28:29]
	global_load_sbyte v4, v[4:5], off offset:64
	s_waitcnt vmcnt(0)
	v_bfe_u32 v22, v4, 3, 4
	v_and_b32_e32 v5, 0x80000000, v4
	v_and_b32_e32 v21, 7, v4
	v_cmp_ne_u32_e32 vcc, 0, v22
                                        ; implicit-def: $vgpr4
	s_and_saveexec_b64 s[28:29], vcc
	s_xor_b64 s[28:29], exec, s[28:29]
; %bb.34:                               ;   in Loop: Header=BB0_5 Depth=2
	v_lshlrev_b32_e32 v4, 20, v21
	v_lshl_or_b32 v4, v22, 23, v4
	v_add3_u32 v4, v4, v5, s39
                                        ; implicit-def: $vgpr21
                                        ; implicit-def: $vgpr5
; %bb.35:                               ;   in Loop: Header=BB0_5 Depth=2
	s_andn2_saveexec_b64 s[28:29], s[28:29]
	s_cbranch_execz .LBB0_4
; %bb.36:                               ;   in Loop: Header=BB0_5 Depth=2
	v_cvt_f32_ubyte0_e32 v4, v21
	v_mul_f32_e32 v4, 0x3b000000, v4
	v_or_b32_e32 v4, v5, v4
	s_branch .LBB0_4
.LBB0_37:
	v_lshlrev_b32_e32 v1, 2, v0
	v_cmp_gt_u32_e32 vcc, 32, v0
	ds_write2st64_b32 v1, v6, v7 offset1:1
	ds_write2st64_b32 v1, v8, v9 offset0:2 offset1:3
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_39
; %bb.38:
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
	v_add_f32_e32 v2, v7, v6
	s_waitcnt lgkmcnt(1)
	v_add_f32_e32 v3, v9, v8
	ds_write2st64_b32 v1, v2, v3 offset0:2 offset1:3
.LBB0_39:
	s_or_b64 exec, exec, s[0:1]
	v_cmp_gt_u32_e32 vcc, 16, v0
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_41
; %bb.40:
	ds_read2_b32 v[2:3], v1 offset0:16 offset1:80
	ds_read2st64_b32 v[4:5], v1 offset1:1
	ds_read2_b32 v[6:7], v1 offset0:144 offset1:208
	ds_read2st64_b32 v[8:9], v1 offset0:2 offset1:3
	s_waitcnt lgkmcnt(2)
	v_add_f32_e32 v2, v2, v4
	v_add_f32_e32 v3, v3, v5
	ds_write2st64_b32 v1, v2, v3 offset1:1
	s_waitcnt lgkmcnt(1)
	v_add_f32_e32 v2, v6, v8
	v_add_f32_e32 v3, v7, v9
	ds_write2st64_b32 v1, v2, v3 offset0:2 offset1:3
.LBB0_41:
	s_or_b64 exec, exec, s[0:1]
	v_cmp_gt_u32_e32 vcc, 8, v0
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_43
; %bb.42:
	ds_read2_b32 v[2:3], v1 offset0:8 offset1:72
	ds_read2st64_b32 v[4:5], v1 offset1:1
	ds_read2_b32 v[6:7], v1 offset0:136 offset1:200
	ds_read2st64_b32 v[8:9], v1 offset0:2 offset1:3
	s_waitcnt lgkmcnt(2)
	v_add_f32_e32 v2, v2, v4
	v_add_f32_e32 v3, v3, v5
	ds_write2st64_b32 v1, v2, v3 offset1:1
	s_waitcnt lgkmcnt(1)
	v_add_f32_e32 v2, v6, v8
	v_add_f32_e32 v3, v7, v9
	ds_write2st64_b32 v1, v2, v3 offset0:2 offset1:3
.LBB0_43:
	s_or_b64 exec, exec, s[0:1]
	v_cmp_gt_u32_e32 vcc, 4, v0
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_45
; %bb.44:
	ds_read2_b32 v[2:3], v1 offset0:4 offset1:68
	ds_read2st64_b32 v[4:5], v1 offset1:1
	ds_read2_b32 v[6:7], v1 offset0:132 offset1:196
	ds_read2st64_b32 v[8:9], v1 offset0:2 offset1:3
	s_waitcnt lgkmcnt(2)
	v_add_f32_e32 v2, v2, v4
	v_add_f32_e32 v3, v3, v5
	ds_write2st64_b32 v1, v2, v3 offset1:1
	s_waitcnt lgkmcnt(1)
	v_add_f32_e32 v2, v6, v8
	v_add_f32_e32 v3, v7, v9
	ds_write2st64_b32 v1, v2, v3 offset0:2 offset1:3
.LBB0_45:
	s_or_b64 exec, exec, s[0:1]
	v_cmp_gt_u32_e32 vcc, 2, v0
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_47
; %bb.46:
	ds_read2_b32 v[2:3], v1 offset0:2 offset1:66
	ds_read2st64_b32 v[4:5], v1 offset1:1
	ds_read2_b32 v[6:7], v1 offset0:130 offset1:194
	ds_read2st64_b32 v[8:9], v1 offset0:2 offset1:3
	s_waitcnt lgkmcnt(2)
	v_add_f32_e32 v2, v2, v4
	v_add_f32_e32 v3, v3, v5
	ds_write2st64_b32 v1, v2, v3 offset1:1
	s_waitcnt lgkmcnt(1)
	v_add_f32_e32 v2, v6, v8
	v_add_f32_e32 v3, v7, v9
	ds_write2st64_b32 v1, v2, v3 offset0:2 offset1:3
.LBB0_47:
	s_or_b64 exec, exec, s[0:1]
	v_cmp_eq_u32_e32 vcc, 0, v0
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_49
; %bb.48:
	v_mov_b32_e32 v0, 0
	ds_read_b32 v6, v0 offset:4
	ds_read2st64_b32 v[2:3], v1 offset1:1
	ds_read2st64_b32 v[4:5], v1 offset0:2 offset1:3
	s_waitcnt lgkmcnt(1)
	v_add_f32_e32 v2, v6, v2
	ds_write_b32 v1, v2
	ds_read_b32 v2, v0 offset:260
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v2, v2, v3
	ds_write_b32 v1, v2 offset:256
	ds_read_b32 v2, v0 offset:516
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v2, v2, v4
	ds_write_b32 v1, v2 offset:512
	ds_read_b32 v0, v0 offset:772
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v0, v0, v5
	ds_write_b32 v1, v0 offset:768
.LBB0_49:
	s_or_b64 exec, exec, s[0:1]
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_51
; %bb.50:
	v_mov_b32_e32 v4, 0
	ds_read_b64 v[0:1], v4
	ds_read_b64 v[2:3], v4 offset:512
	s_waitcnt lgkmcnt(1)
	ds_read_b32 v1, v4 offset:256
	s_waitcnt lgkmcnt(1)
	ds_read_b32 v3, v4 offset:768
	s_lshl_b64 s[0:1], s[16:17], 2
	s_add_u32 s0, s14, s0
	s_addc_u32 s1, s15, s1
	s_waitcnt lgkmcnt(0)
	global_store_dwordx4 v4, v[0:3], s[0:1]
.LBB0_51:
	s_endpgm
	.section	.rodata,"a",@progbits
	.p2align	6, 0x0
	.amdhsa_kernel moe_down_accum_9
		.amdhsa_group_segment_fixed_size 1024
		.amdhsa_private_segment_fixed_size 0
		.amdhsa_kernarg_size 56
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
		.amdhsa_system_sgpr_workgroup_id_y 0
		.amdhsa_system_sgpr_workgroup_id_z 0
		.amdhsa_system_sgpr_workgroup_info 0
		.amdhsa_system_vgpr_workitem_id 0
		.amdhsa_next_free_vgpr 24
		.amdhsa_next_free_sgpr 41
		.amdhsa_accum_offset 24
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
	.size	moe_down_accum_9, .Lfunc_end0-moe_down_accum_9
                                        ; -- End function
	.section	.AMDGPU.csdata,"",@progbits
; Kernel info:
; codeLenInByte = 1936
; NumSgprs: 47
; NumVgprs: 24
; NumAgprs: 0
; TotalNumVgprs: 24
; ScratchSize: 0
; MemoryBound: 0
; FloatMode: 240
; IeeeMode: 1
; LDSByteSize: 1024 bytes/workgroup (compile time only)
; SGPRBlocks: 5
; VGPRBlocks: 2
; NumSGPRsForWavesPerEU: 47
; NumVGPRsForWavesPerEU: 24
; AccumOffset: 24
; Occupancy: 8
; WaveLimiterHint : 1
; COMPUTE_PGM_RSRC2:SCRATCH_EN: 0
; COMPUTE_PGM_RSRC2:USER_SGPR: 2
; COMPUTE_PGM_RSRC2:TRAP_HANDLER: 0
; COMPUTE_PGM_RSRC2:TGID_X_EN: 1
; COMPUTE_PGM_RSRC2:TGID_Y_EN: 0
; COMPUTE_PGM_RSRC2:TGID_Z_EN: 0
; COMPUTE_PGM_RSRC2:TIDIG_COMP_CNT: 0
; COMPUTE_PGM_RSRC3_GFX90A:ACCUM_OFFSET: 5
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
        .type_name:      'float*'
        .value_kind:     global_buffer
      - .address_space:  global
        .is_const:       true
        .is_volatile:    true
        .offset:         24
        .size:           8
        .type_name:      'uint*'
        .value_kind:     global_buffer
      - .address_space:  global
        .is_const:       true
        .is_volatile:    true
        .offset:         32
        .size:           8
        .type_name:      'float*'
        .value_kind:     global_buffer
      - .address_space:  global
        .offset:         40
        .size:           8
        .type_name:      'float*'
        .value_kind:     global_buffer
      - .offset:         48
        .size:           4
        .type_name:      uint
        .value_kind:     by_value
      - .offset:         52
        .size:           4
        .type_name:      uint
        .value_kind:     by_value
    .group_segment_fixed_size: 1024
    .kernarg_segment_align: 8
    .kernarg_segment_size: 56
    .language:       OpenCL C
    .language_version:
      - 1
      - 2
    .max_flat_workgroup_size: 256
    .name:           moe_down_accum_9
    .private_segment_fixed_size: 0
    .sgpr_count:     47
    .sgpr_spill_count: 0
    .symbol:         moe_down_accum_9.kd
    .uniform_work_group_size: 1
    .uses_dynamic_stack: false
    .vgpr_count:     24
    .vgpr_spill_count: 0
    .wavefront_size: 64
amdhsa.target:   amdgcn-amd-amdhsa--gfx942
amdhsa.version:
  - 1
  - 2
...

	.end_amdgpu_metadata
