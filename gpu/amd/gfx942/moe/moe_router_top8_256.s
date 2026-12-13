	.text
	.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
	.amdhsa_code_object_version 5
	.protected	moe_router_top8_256     ; -- Begin function moe_router_top8_256
	.globl	moe_router_top8_256
	.p2align	8
	.type	moe_router_top8_256,@function
moe_router_top8_256:                    ; @moe_router_top8_256
; %bb.0:
	s_load_dword s4, s[0:1], 0x28
	s_load_dwordx2 s[16:17], s[0:1], 0x20
	s_load_dwordx8 s[8:15], s[0:1], 0x0
	v_mov_b32_e32 v4, 0
	s_waitcnt lgkmcnt(0)
	v_cmp_gt_u32_e32 vcc, s4, v0
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_4
; %bb.1:
	s_mov_b64 s[2:3], 0
	v_mov_b32_e32 v3, 0
	v_mov_b32_e32 v4, 0
	v_mov_b32_e32 v2, v0
.LBB0_2:                                ; =>This Inner Loop Header: Depth=1
	v_lshl_add_u64 v[6:7], v[2:3], 1, s[10:11]
	v_lshl_add_u64 v[8:9], v[2:3], 2, s[12:13]
	global_load_ushort v1, v[6:7], off
	global_load_dword v5, v[8:9], off
	v_add_u32_e32 v2, 64, v2
	v_cmp_le_u32_e32 vcc, s4, v2
	s_or_b64 s[2:3], vcc, s[2:3]
	s_waitcnt vmcnt(1)
	v_lshlrev_b32_e32 v1, 16, v1
	s_waitcnt vmcnt(0)
	v_fmac_f32_e32 v4, v1, v5
	s_andn2_b64 exec, exec, s[2:3]
	s_cbranch_execnz .LBB0_2
; %bb.3:
	s_or_b64 exec, exec, s[2:3]
.LBB0_4:
	s_or_b64 exec, exec, s[0:1]
	v_lshlrev_b32_e32 v2, 2, v0
	global_load_dword v3, v2, s[8:9]
	global_load_dword v5, v2, s[8:9] offset:256
	global_load_dword v6, v2, s[8:9] offset:512
	global_load_dword v7, v2, s[8:9] offset:768
	v_or_b32_e32 v1, 0x400, v2
	v_cmp_gt_u32_e32 vcc, 32, v0
	ds_write_b32 v2, v4 offset:1024
	s_waitcnt vmcnt(2)
	ds_write2st64_b32 v2, v3, v5 offset1:1
	s_waitcnt vmcnt(0)
	ds_write2st64_b32 v2, v6, v7 offset0:2 offset1:3
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_6
; %bb.5:
	ds_read_b32 v3, v2 offset:1152
	ds_read_b32 v4, v1
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v3, v3, v4
	ds_write_b32 v1, v3
.LBB0_6:
	s_or_b64 exec, exec, s[0:1]
	v_cmp_gt_u32_e32 vcc, 16, v0
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_8
; %bb.7:
	ds_read_b32 v3, v2 offset:1088
	ds_read_b32 v4, v1
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v3, v3, v4
	ds_write_b32 v1, v3
.LBB0_8:
	s_or_b64 exec, exec, s[0:1]
	v_cmp_gt_u32_e32 vcc, 8, v0
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_10
; %bb.9:
	ds_read_b32 v3, v2 offset:1056
	ds_read_b32 v4, v1
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v3, v3, v4
	ds_write_b32 v1, v3
.LBB0_10:
	s_or_b64 exec, exec, s[0:1]
	v_cmp_gt_u32_e32 vcc, 4, v0
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_12
; %bb.11:
	ds_read_b32 v3, v2 offset:1040
	ds_read_b32 v4, v1
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v3, v3, v4
	ds_write_b32 v1, v3
.LBB0_12:
	s_or_b64 exec, exec, s[0:1]
	v_cmp_gt_u32_e32 vcc, 2, v0
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_14
; %bb.13:
	ds_read_b32 v2, v2 offset:1032
	ds_read_b32 v3, v1
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v2, v2, v3
	ds_write_b32 v1, v2
.LBB0_14:
	s_or_b64 exec, exec, s[0:1]
	v_cmp_eq_u32_e32 vcc, 0, v0
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_16
; %bb.15:
	v_mov_b32_e32 v0, 0
	ds_read_b32 v0, v0 offset:1028
	ds_read_b32 v2, v1
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v0, v0, v2
	ds_write_b32 v1, v0
.LBB0_16:
	s_or_b64 exec, exec, s[0:1]
	s_barrier
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_38
; %bb.17:
	s_mov_b32 s0, 0
	v_mov_b32_e32 v0, 0xff7fc99e
.LBB0_18:                               ; =>This Inner Loop Header: Depth=1
	v_mov_b32_e32 v1, s0
	ds_read2_b64 v[2:5], v1 offset1:1
	ds_read2_b64 v[6:9], v1 offset0:2 offset1:3
	ds_read2_b64 v[10:13], v1 offset0:4 offset1:5
	ds_read2_b64 v[14:17], v1 offset0:6 offset1:7
	s_add_i32 s0, s0, 64
	s_waitcnt lgkmcnt(3)
	v_cmp_gt_f32_e32 vcc, v2, v0
	s_cmpk_lg_i32 s0, 0x400
	s_nop 0
	v_cndmask_b32_e32 v0, v0, v2, vcc
	v_cmp_gt_f32_e32 vcc, v3, v0
	s_nop 1
	v_cndmask_b32_e32 v0, v0, v3, vcc
	v_cmp_gt_f32_e32 vcc, v4, v0
	s_nop 1
	v_cndmask_b32_e32 v0, v0, v4, vcc
	v_cmp_gt_f32_e32 vcc, v5, v0
	s_nop 1
	v_cndmask_b32_e32 v0, v0, v5, vcc
	s_waitcnt lgkmcnt(2)
	v_cmp_gt_f32_e32 vcc, v6, v0
	s_nop 1
	v_cndmask_b32_e32 v0, v0, v6, vcc
	v_cmp_gt_f32_e32 vcc, v7, v0
	s_nop 1
	v_cndmask_b32_e32 v0, v0, v7, vcc
	v_cmp_gt_f32_e32 vcc, v8, v0
	s_nop 1
	v_cndmask_b32_e32 v0, v0, v8, vcc
	v_cmp_gt_f32_e32 vcc, v9, v0
	s_nop 1
	v_cndmask_b32_e32 v0, v0, v9, vcc
	s_waitcnt lgkmcnt(1)
	v_cmp_gt_f32_e32 vcc, v10, v0
	s_nop 1
	v_cndmask_b32_e32 v0, v0, v10, vcc
	v_cmp_gt_f32_e32 vcc, v11, v0
	s_nop 1
	v_cndmask_b32_e32 v0, v0, v11, vcc
	v_cmp_gt_f32_e32 vcc, v12, v0
	s_nop 1
	v_cndmask_b32_e32 v0, v0, v12, vcc
	v_cmp_gt_f32_e32 vcc, v13, v0
	s_nop 1
	v_cndmask_b32_e32 v0, v0, v13, vcc
	s_waitcnt lgkmcnt(0)
	v_cmp_gt_f32_e32 vcc, v14, v0
	s_nop 1
	v_cndmask_b32_e32 v0, v0, v14, vcc
	v_cmp_gt_f32_e32 vcc, v15, v0
	s_nop 1
	v_cndmask_b32_e32 v0, v0, v15, vcc
	v_cmp_gt_f32_e32 vcc, v16, v0
	s_nop 1
	v_cndmask_b32_e32 v0, v0, v16, vcc
	v_cmp_gt_f32_e32 vcc, v17, v0
	s_nop 1
	v_cndmask_b32_e32 v0, v0, v17, vcc
	s_cbranch_scc1 .LBB0_18
; %bb.19:
	s_mov_b32 s0, 0
	v_mov_b32_e32 v1, 0
.LBB0_20:                               ; =>This Inner Loop Header: Depth=1
	v_mov_b32_e32 v18, s0
	ds_read2_b64 v[2:5], v18 offset1:1
	ds_read2_b64 v[6:9], v18 offset0:2 offset1:3
	ds_read2_b64 v[10:13], v18 offset0:4 offset1:5
	ds_read2_b64 v[14:17], v18 offset0:6 offset1:7
	s_add_i32 s0, s0, 64
	s_waitcnt lgkmcnt(3)
	v_sub_f32_e32 v2, v2, v0
	v_sub_f32_e32 v3, v3, v0
	v_mul_f32_e32 v2, 0x3fb8aa3b, v2
	v_sub_f32_e32 v4, v4, v0
	v_mul_f32_e32 v3, 0x3fb8aa3b, v3
	v_exp_f32_e32 v2, v2
	v_sub_f32_e32 v5, v5, v0
	v_mul_f32_e32 v4, 0x3fb8aa3b, v4
	v_exp_f32_e32 v3, v3
	s_waitcnt lgkmcnt(2)
	v_sub_f32_e32 v6, v6, v0
	v_mul_f32_e32 v5, 0x3fb8aa3b, v5
	v_exp_f32_e32 v4, v4
	v_sub_f32_e32 v7, v7, v0
	v_mul_f32_e32 v6, 0x3fb8aa3b, v6
	v_exp_f32_e32 v5, v5
	v_sub_f32_e32 v8, v8, v0
	v_mul_f32_e32 v7, 0x3fb8aa3b, v7
	v_exp_f32_e32 v6, v6
	v_add_f32_e32 v1, v1, v2
	v_sub_f32_e32 v9, v9, v0
	v_mul_f32_e32 v8, 0x3fb8aa3b, v8
	v_exp_f32_e32 v7, v7
	v_add_f32_e32 v1, v1, v3
	s_waitcnt lgkmcnt(1)
	v_sub_f32_e32 v10, v10, v0
	v_mul_f32_e32 v9, 0x3fb8aa3b, v9
	v_exp_f32_e32 v8, v8
	v_add_f32_e32 v1, v1, v4
	v_sub_f32_e32 v11, v11, v0
	v_mul_f32_e32 v10, 0x3fb8aa3b, v10
	v_exp_f32_e32 v9, v9
	v_add_f32_e32 v1, v1, v5
	v_sub_f32_e32 v12, v12, v0
	v_mul_f32_e32 v11, 0x3fb8aa3b, v11
	v_exp_f32_e32 v10, v10
	v_add_f32_e32 v1, v1, v6
	v_sub_f32_e32 v13, v13, v0
	v_mul_f32_e32 v12, 0x3fb8aa3b, v12
	v_exp_f32_e32 v11, v11
	v_add_f32_e32 v1, v1, v7
	s_waitcnt lgkmcnt(0)
	v_sub_f32_e32 v14, v14, v0
	v_mul_f32_e32 v13, 0x3fb8aa3b, v13
	v_exp_f32_e32 v12, v12
	v_add_f32_e32 v1, v1, v8
	v_sub_f32_e32 v15, v15, v0
	v_mul_f32_e32 v14, 0x3fb8aa3b, v14
	v_exp_f32_e32 v13, v13
	v_add_f32_e32 v1, v1, v9
	v_sub_f32_e32 v16, v16, v0
	v_mul_f32_e32 v15, 0x3fb8aa3b, v15
	v_exp_f32_e32 v14, v14
	v_add_f32_e32 v1, v1, v10
	v_sub_f32_e32 v17, v17, v0
	v_mul_f32_e32 v16, 0x3fb8aa3b, v16
	v_exp_f32_e32 v15, v15
	v_add_f32_e32 v1, v1, v11
	v_mul_f32_e32 v17, 0x3fb8aa3b, v17
	v_exp_f32_e32 v16, v16
	v_add_f32_e32 v1, v1, v12
	v_exp_f32_e32 v17, v17
	v_add_f32_e32 v1, v1, v13
	v_add_f32_e32 v1, v1, v14
	v_add_f32_e32 v1, v1, v15
	v_add_f32_e32 v1, v1, v16
	s_cmpk_eq_i32 s0, 0x400
	v_add_f32_e32 v1, v1, v17
	ds_write2_b64 v18, v[2:3], v[4:5] offset1:1
	ds_write2_b64 v18, v[6:7], v[8:9] offset0:2 offset1:3
	ds_write2_b64 v18, v[10:11], v[12:13] offset0:4 offset1:5
	ds_write2_b64 v18, v[14:15], v[16:17] offset0:6 offset1:7
	s_cbranch_scc0 .LBB0_20
; %bb.21:
	v_frexp_mant_f32_e32 v0, v1
	v_frexp_exp_i32_f32_e32 v1, v1
	v_rcp_f32_e32 v0, v0
	v_sub_u32_e32 v6, 0, v1
	v_mov_b32_e32 v1, 0
	ds_read_b128 v[2:5], v1
	v_ldexp_f32 v0, v0, v6
	ds_read_b128 v[6:9], v1 offset:16
	ds_read_b128 v[10:13], v1 offset:32
	ds_read_b128 v[14:17], v1 offset:48
	s_mov_b32 s18, 0
	s_mov_b32 s19, 0
	s_waitcnt lgkmcnt(3)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5]
	s_waitcnt lgkmcnt(3)
	v_pk_mul_f32 v[2:3], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:16
	s_waitcnt lgkmcnt(3)
	v_pk_mul_f32 v[2:3], v[0:1], v[10:11] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[12:13] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:32
	ds_read_b128 v[2:5], v1 offset:64
	s_waitcnt lgkmcnt(4)
	v_pk_mul_f32 v[6:7], v[0:1], v[14:15] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[16:17] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:48
	ds_read_b128 v[6:9], v1 offset:80
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:64
	ds_read_b128 v[2:5], v1 offset:96
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:80
	ds_read_b128 v[6:9], v1 offset:112
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:96
	ds_read_b128 v[2:5], v1 offset:128
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:112
	ds_read_b128 v[6:9], v1 offset:144
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:128
	ds_read_b128 v[2:5], v1 offset:160
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:144
	ds_read_b128 v[6:9], v1 offset:176
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:160
	ds_read_b128 v[2:5], v1 offset:192
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:176
	ds_read_b128 v[6:9], v1 offset:208
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:192
	ds_read_b128 v[2:5], v1 offset:224
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:208
	ds_read_b128 v[6:9], v1 offset:240
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:224
	ds_read_b128 v[2:5], v1 offset:256
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:240
	ds_read_b128 v[6:9], v1 offset:272
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:256
	ds_read_b128 v[2:5], v1 offset:288
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:272
	ds_read_b128 v[6:9], v1 offset:304
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:288
	ds_read_b128 v[2:5], v1 offset:320
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:304
	ds_read_b128 v[6:9], v1 offset:336
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:320
	ds_read_b128 v[2:5], v1 offset:352
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:336
	ds_read_b128 v[6:9], v1 offset:368
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:352
	ds_read_b128 v[2:5], v1 offset:384
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:368
	ds_read_b128 v[6:9], v1 offset:400
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:384
	ds_read_b128 v[2:5], v1 offset:416
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:400
	ds_read_b128 v[6:9], v1 offset:432
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:416
	ds_read_b128 v[2:5], v1 offset:448
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:432
	ds_read_b128 v[6:9], v1 offset:464
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:448
	ds_read_b128 v[2:5], v1 offset:480
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:464
	ds_read_b128 v[6:9], v1 offset:496
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:480
	ds_read_b128 v[2:5], v1 offset:512
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:496
	ds_read_b128 v[6:9], v1 offset:528
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:512
	ds_read_b128 v[2:5], v1 offset:544
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:528
	ds_read_b128 v[6:9], v1 offset:560
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:544
	ds_read_b128 v[2:5], v1 offset:576
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:560
	ds_read_b128 v[6:9], v1 offset:592
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:576
	ds_read_b128 v[2:5], v1 offset:608
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:592
	ds_read_b128 v[6:9], v1 offset:624
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:608
	ds_read_b128 v[2:5], v1 offset:640
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:624
	ds_read_b128 v[6:9], v1 offset:656
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:640
	ds_read_b128 v[2:5], v1 offset:672
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:656
	ds_read_b128 v[6:9], v1 offset:688
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:672
	ds_read_b128 v[2:5], v1 offset:704
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:688
	ds_read_b128 v[6:9], v1 offset:720
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:704
	ds_read_b128 v[2:5], v1 offset:736
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:720
	ds_read_b128 v[6:9], v1 offset:752
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:736
	ds_read_b128 v[2:5], v1 offset:768
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:752
	ds_read_b128 v[6:9], v1 offset:784
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:768
	ds_read_b128 v[2:5], v1 offset:800
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:784
	ds_read_b128 v[6:9], v1 offset:816
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:800
	ds_read_b128 v[2:5], v1 offset:832
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:816
	ds_read_b128 v[6:9], v1 offset:848
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:832
	ds_read_b128 v[2:5], v1 offset:864
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:848
	ds_read_b128 v[6:9], v1 offset:880
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:864
	ds_read_b128 v[2:5], v1 offset:896
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:880
	ds_read_b128 v[6:9], v1 offset:912
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:896
	ds_read_b128 v[2:5], v1 offset:928
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:912
	ds_read_b128 v[6:9], v1 offset:944
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:928
	ds_read_b128 v[2:5], v1 offset:960
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	ds_write_b128 v1, v[6:9] offset:944
	ds_read_b128 v[6:9], v1 offset:976
	s_waitcnt lgkmcnt(2)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:960
	ds_read_b128 v[2:5], v1 offset:992
	ds_read_b128 v[10:13], v1 offset:1008
	s_waitcnt lgkmcnt(3)
	v_pk_mul_f32 v[6:7], v[0:1], v[6:7] op_sel_hi:[0,1]
	v_pk_mul_f32 v[8:9], v[0:1], v[8:9] op_sel_hi:[0,1]
	s_mov_b32 s0, 0
	s_waitcnt lgkmcnt(1)
	v_pk_mul_f32 v[2:3], v[0:1], v[2:3] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[4:5] op_sel_hi:[0,1]
	ds_write_b128 v1, v[2:5] offset:992
	s_waitcnt lgkmcnt(1)
	v_pk_mul_f32 v[2:3], v[0:1], v[10:11] op_sel_hi:[0,1]
	v_pk_mul_f32 v[4:5], v[0:1], v[12:13] op_sel_hi:[0,1]
	v_mov_b32_e32 v0, -1.0
	ds_write_b128 v1, v[6:9] offset:976
	ds_write_b128 v1, v[2:5] offset:1008
.LBB0_22:                               ; =>This Inner Loop Header: Depth=1
	v_mov_b32_e32 v1, s18
	ds_read2_b64 v[2:5], v1 offset1:1
	ds_read2_b64 v[6:9], v1 offset0:2 offset1:3
	ds_read2_b64 v[10:13], v1 offset0:4 offset1:5
	ds_read2_b64 v[14:17], v1 offset0:6 offset1:7
	s_waitcnt lgkmcnt(3)
	v_cmp_gt_f32_e32 vcc, v2, v0
	s_and_b64 s[2:3], vcc, exec
	s_nop 0
	v_cndmask_b32_e32 v0, v0, v2, vcc
	v_cmp_gt_f32_e32 vcc, v3, v0
	s_cselect_b32 s4, s19, s0
	s_add_i32 s5, s19, 1
	v_cndmask_b32_e32 v0, v0, v3, vcc
	s_and_b64 s[2:3], vcc, exec
	v_cmp_gt_f32_e64 s[0:1], v4, v0
	s_cselect_b32 s4, s5, s4
	s_add_i32 s5, s19, 2
	v_cndmask_b32_e64 v0, v0, v4, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	v_cmp_gt_f32_e32 vcc, v5, v0
	s_cselect_b32 s8, s5, s4
	s_add_i32 s9, s19, 3
	v_cndmask_b32_e32 v0, v0, v5, vcc
	s_and_b64 s[6:7], vcc, exec
	s_waitcnt lgkmcnt(2)
	v_cmp_gt_f32_e64 s[2:3], v6, v0
	s_cselect_b32 s8, s9, s8
	s_add_i32 s9, s19, 4
	v_cndmask_b32_e64 v0, v0, v6, s[2:3]
	s_and_b64 s[2:3], s[2:3], exec
	v_cmp_gt_f32_e64 s[0:1], v7, v0
	s_cselect_b32 s10, s9, s8
	s_add_i32 s11, s19, 5
	v_cndmask_b32_e64 v0, v0, v7, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	v_cmp_gt_f32_e64 s[4:5], v8, v0
	s_cselect_b32 s12, s11, s10
	s_add_i32 s13, s19, 6
	v_cndmask_b32_e64 v0, v0, v8, s[4:5]
	s_and_b64 s[4:5], s[4:5], exec
	v_cmp_gt_f32_e32 vcc, v9, v0
	s_cselect_b32 s22, s13, s12
	s_add_i32 s23, s19, 7
	v_cndmask_b32_e32 v0, v0, v9, vcc
	s_and_b64 s[20:21], vcc, exec
	s_waitcnt lgkmcnt(1)
	v_cmp_gt_f32_e64 s[6:7], v10, v0
	s_cselect_b32 s20, s23, s22
	s_add_i32 s21, s19, 8
	v_cndmask_b32_e64 v0, v0, v10, s[6:7]
	s_and_b64 s[6:7], s[6:7], exec
	v_cmp_gt_f32_e64 s[2:3], v11, v0
	s_cselect_b32 s6, s21, s20
	s_add_i32 s7, s19, 9
	v_cndmask_b32_e64 v0, v0, v11, s[2:3]
	s_and_b64 s[2:3], s[2:3], exec
	v_cmp_gt_f32_e64 s[8:9], v12, v0
	s_cselect_b32 s6, s7, s6
	s_add_i32 s7, s19, 10
	v_cndmask_b32_e64 v0, v0, v12, s[8:9]
	s_and_b64 s[2:3], s[8:9], exec
	v_cmp_gt_f32_e64 s[0:1], v13, v0
	s_cselect_b32 s2, s7, s6
	s_add_i32 s3, s19, 11
	v_cndmask_b32_e64 v0, v0, v13, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	s_waitcnt lgkmcnt(0)
	v_cmp_gt_f32_e64 s[10:11], v14, v0
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 12
	v_cndmask_b32_e64 v0, v0, v14, s[10:11]
	s_and_b64 s[0:1], s[10:11], exec
	v_cmp_gt_f32_e64 s[4:5], v15, v0
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 13
	v_cndmask_b32_e64 v0, v0, v15, s[4:5]
	s_and_b64 s[0:1], s[4:5], exec
	v_cmp_gt_f32_e64 s[12:13], v16, v0
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 14
	v_cndmask_b32_e64 v0, v0, v16, s[12:13]
	s_and_b64 s[0:1], s[12:13], exec
	v_cmp_gt_f32_e32 vcc, v17, v0
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 15
	s_and_b64 s[0:1], vcc, exec
	s_cselect_b32 s0, s3, s2
	s_add_i32 s18, s18, 64
	s_add_i32 s19, s19, 16
	v_cndmask_b32_e32 v0, v0, v17, vcc
	s_cmpk_eq_i32 s19, 0x100
	s_cbranch_scc0 .LBB0_22
; %bb.23:
	s_lshl_b32 s1, s0, 2
	v_mov_b32_e32 v2, -2.0
	v_mov_b32_e32 v3, s1
	v_mov_b32_e32 v1, 0
	ds_write_b32 v3, v2
	v_mov_b32_e32 v2, s0
	global_store_dword v1, v2, s[14:15]
	global_store_dword v1, v0, s[16:17]
	s_mov_b32 s18, 0
	s_mov_b32 s19, 0
	v_mov_b32_e32 v1, -1.0
	s_mov_b32 s0, 0
.LBB0_24:                               ; =>This Inner Loop Header: Depth=1
	v_mov_b32_e32 v14, s18
	ds_read2_b64 v[2:5], v14 offset1:1
	ds_read2_b64 v[6:9], v14 offset0:2 offset1:3
	ds_read2_b64 v[10:13], v14 offset0:4 offset1:5
	ds_read2_b64 v[14:17], v14 offset0:6 offset1:7
	s_waitcnt lgkmcnt(3)
	v_cmp_gt_f32_e32 vcc, v2, v1
	s_and_b64 s[2:3], vcc, exec
	s_nop 0
	v_cndmask_b32_e32 v1, v1, v2, vcc
	v_cmp_gt_f32_e32 vcc, v3, v1
	s_cselect_b32 s4, s19, s0
	s_add_i32 s5, s19, 1
	v_cndmask_b32_e32 v1, v1, v3, vcc
	s_and_b64 s[2:3], vcc, exec
	v_cmp_gt_f32_e64 s[0:1], v4, v1
	s_cselect_b32 s4, s5, s4
	s_add_i32 s5, s19, 2
	v_cndmask_b32_e64 v1, v1, v4, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	v_cmp_gt_f32_e32 vcc, v5, v1
	s_cselect_b32 s8, s5, s4
	s_add_i32 s9, s19, 3
	v_cndmask_b32_e32 v1, v1, v5, vcc
	s_and_b64 s[6:7], vcc, exec
	s_waitcnt lgkmcnt(2)
	v_cmp_gt_f32_e64 s[2:3], v6, v1
	s_cselect_b32 s8, s9, s8
	s_add_i32 s9, s19, 4
	v_cndmask_b32_e64 v1, v1, v6, s[2:3]
	s_and_b64 s[2:3], s[2:3], exec
	v_cmp_gt_f32_e64 s[0:1], v7, v1
	s_cselect_b32 s10, s9, s8
	s_add_i32 s11, s19, 5
	v_cndmask_b32_e64 v1, v1, v7, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	v_cmp_gt_f32_e64 s[4:5], v8, v1
	s_cselect_b32 s12, s11, s10
	s_add_i32 s13, s19, 6
	v_cndmask_b32_e64 v1, v1, v8, s[4:5]
	s_and_b64 s[4:5], s[4:5], exec
	v_cmp_gt_f32_e32 vcc, v9, v1
	s_cselect_b32 s22, s13, s12
	s_add_i32 s23, s19, 7
	v_cndmask_b32_e32 v1, v1, v9, vcc
	s_and_b64 s[20:21], vcc, exec
	s_waitcnt lgkmcnt(1)
	v_cmp_gt_f32_e64 s[6:7], v10, v1
	s_cselect_b32 s20, s23, s22
	s_add_i32 s21, s19, 8
	v_cndmask_b32_e64 v1, v1, v10, s[6:7]
	s_and_b64 s[6:7], s[6:7], exec
	v_cmp_gt_f32_e64 s[2:3], v11, v1
	s_cselect_b32 s6, s21, s20
	s_add_i32 s7, s19, 9
	v_cndmask_b32_e64 v1, v1, v11, s[2:3]
	s_and_b64 s[2:3], s[2:3], exec
	v_cmp_gt_f32_e64 s[8:9], v12, v1
	s_cselect_b32 s6, s7, s6
	s_add_i32 s7, s19, 10
	v_cndmask_b32_e64 v1, v1, v12, s[8:9]
	s_and_b64 s[2:3], s[8:9], exec
	v_cmp_gt_f32_e64 s[0:1], v13, v1
	s_cselect_b32 s2, s7, s6
	s_add_i32 s3, s19, 11
	v_cndmask_b32_e64 v1, v1, v13, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	s_waitcnt lgkmcnt(0)
	v_cmp_gt_f32_e64 s[10:11], v14, v1
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 12
	v_cndmask_b32_e64 v1, v1, v14, s[10:11]
	s_and_b64 s[0:1], s[10:11], exec
	v_cmp_gt_f32_e64 s[4:5], v15, v1
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 13
	v_cndmask_b32_e64 v1, v1, v15, s[4:5]
	s_and_b64 s[0:1], s[4:5], exec
	v_cmp_gt_f32_e64 s[12:13], v16, v1
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 14
	v_cndmask_b32_e64 v1, v1, v16, s[12:13]
	s_and_b64 s[0:1], s[12:13], exec
	v_cmp_gt_f32_e32 vcc, v17, v1
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 15
	s_and_b64 s[0:1], vcc, exec
	s_cselect_b32 s0, s3, s2
	s_add_i32 s18, s18, 64
	s_add_i32 s19, s19, 16
	v_cndmask_b32_e32 v1, v1, v17, vcc
	s_cmpk_lg_i32 s19, 0x100
	s_cbranch_scc1 .LBB0_24
; %bb.25:
	s_lshl_b32 s1, s0, 2
	v_mov_b32_e32 v2, -2.0
	v_mov_b32_e32 v3, s1
	ds_write_b32 v3, v2
	v_mov_b32_e32 v2, 0
	v_mov_b32_e32 v3, s0
	global_store_dword v2, v3, s[14:15] offset:4
	s_mov_b32 s18, 0
	s_mov_b32 s19, 0
	v_mov_b32_e32 v2, -1.0
	s_mov_b32 s0, 0
.LBB0_26:                               ; =>This Inner Loop Header: Depth=1
	v_mov_b32_e32 v3, s18
	ds_read2_b64 v[4:7], v3 offset1:1
	ds_read2_b64 v[8:11], v3 offset0:2 offset1:3
	ds_read2_b64 v[12:15], v3 offset0:4 offset1:5
	ds_read2_b64 v[16:19], v3 offset0:6 offset1:7
	s_waitcnt lgkmcnt(3)
	v_cmp_gt_f32_e32 vcc, v4, v2
	s_and_b64 s[2:3], vcc, exec
	s_nop 0
	v_cndmask_b32_e32 v2, v2, v4, vcc
	v_cmp_gt_f32_e32 vcc, v5, v2
	s_cselect_b32 s4, s19, s0
	s_add_i32 s5, s19, 1
	v_cndmask_b32_e32 v2, v2, v5, vcc
	s_and_b64 s[2:3], vcc, exec
	v_cmp_gt_f32_e64 s[0:1], v6, v2
	s_cselect_b32 s4, s5, s4
	s_add_i32 s5, s19, 2
	v_cndmask_b32_e64 v2, v2, v6, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	v_cmp_gt_f32_e32 vcc, v7, v2
	s_cselect_b32 s8, s5, s4
	s_add_i32 s9, s19, 3
	v_cndmask_b32_e32 v2, v2, v7, vcc
	s_and_b64 s[6:7], vcc, exec
	s_waitcnt lgkmcnt(2)
	v_cmp_gt_f32_e64 s[2:3], v8, v2
	s_cselect_b32 s8, s9, s8
	s_add_i32 s9, s19, 4
	v_cndmask_b32_e64 v2, v2, v8, s[2:3]
	s_and_b64 s[2:3], s[2:3], exec
	v_cmp_gt_f32_e64 s[0:1], v9, v2
	s_cselect_b32 s10, s9, s8
	s_add_i32 s11, s19, 5
	v_cndmask_b32_e64 v2, v2, v9, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	v_cmp_gt_f32_e64 s[4:5], v10, v2
	s_cselect_b32 s12, s11, s10
	s_add_i32 s13, s19, 6
	v_cndmask_b32_e64 v2, v2, v10, s[4:5]
	s_and_b64 s[4:5], s[4:5], exec
	v_cmp_gt_f32_e32 vcc, v11, v2
	s_cselect_b32 s22, s13, s12
	s_add_i32 s23, s19, 7
	v_cndmask_b32_e32 v2, v2, v11, vcc
	s_and_b64 s[20:21], vcc, exec
	s_waitcnt lgkmcnt(1)
	v_cmp_gt_f32_e64 s[6:7], v12, v2
	s_cselect_b32 s20, s23, s22
	s_add_i32 s21, s19, 8
	v_cndmask_b32_e64 v2, v2, v12, s[6:7]
	s_and_b64 s[6:7], s[6:7], exec
	v_cmp_gt_f32_e64 s[2:3], v13, v2
	s_cselect_b32 s6, s21, s20
	s_add_i32 s7, s19, 9
	v_cndmask_b32_e64 v2, v2, v13, s[2:3]
	s_and_b64 s[2:3], s[2:3], exec
	v_cmp_gt_f32_e64 s[8:9], v14, v2
	s_cselect_b32 s6, s7, s6
	s_add_i32 s7, s19, 10
	v_cndmask_b32_e64 v2, v2, v14, s[8:9]
	s_and_b64 s[2:3], s[8:9], exec
	v_cmp_gt_f32_e64 s[0:1], v15, v2
	s_cselect_b32 s2, s7, s6
	s_add_i32 s3, s19, 11
	v_cndmask_b32_e64 v2, v2, v15, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	s_waitcnt lgkmcnt(0)
	v_cmp_gt_f32_e64 s[10:11], v16, v2
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 12
	v_cndmask_b32_e64 v2, v2, v16, s[10:11]
	s_and_b64 s[0:1], s[10:11], exec
	v_cmp_gt_f32_e64 s[4:5], v17, v2
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 13
	v_cndmask_b32_e64 v2, v2, v17, s[4:5]
	s_and_b64 s[0:1], s[4:5], exec
	v_cmp_gt_f32_e64 s[12:13], v18, v2
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 14
	v_cndmask_b32_e64 v2, v2, v18, s[12:13]
	s_and_b64 s[0:1], s[12:13], exec
	v_cmp_gt_f32_e32 vcc, v19, v2
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 15
	s_and_b64 s[0:1], vcc, exec
	s_cselect_b32 s0, s3, s2
	s_add_i32 s18, s18, 64
	s_add_i32 s19, s19, 16
	v_cndmask_b32_e32 v2, v2, v19, vcc
	s_cmpk_lg_i32 s19, 0x100
	s_cbranch_scc1 .LBB0_26
; %bb.27:
	s_lshl_b32 s1, s0, 2
	v_mov_b32_e32 v3, -2.0
	v_mov_b32_e32 v4, s1
	ds_write_b32 v4, v3
	v_mov_b32_e32 v3, 0
	v_mov_b32_e32 v4, s0
	global_store_dword v3, v4, s[14:15] offset:8
	s_mov_b32 s18, 0
	s_mov_b32 s19, 0
	v_mov_b32_e32 v3, -1.0
	s_mov_b32 s0, 0
.LBB0_28:                               ; =>This Inner Loop Header: Depth=1
	v_mov_b32_e32 v16, s18
	ds_read2_b64 v[4:7], v16 offset1:1
	ds_read2_b64 v[8:11], v16 offset0:2 offset1:3
	ds_read2_b64 v[12:15], v16 offset0:4 offset1:5
	ds_read2_b64 v[16:19], v16 offset0:6 offset1:7
	s_waitcnt lgkmcnt(3)
	v_cmp_gt_f32_e32 vcc, v4, v3
	s_and_b64 s[2:3], vcc, exec
	s_nop 0
	v_cndmask_b32_e32 v3, v3, v4, vcc
	v_cmp_gt_f32_e32 vcc, v5, v3
	s_cselect_b32 s4, s19, s0
	s_add_i32 s5, s19, 1
	v_cndmask_b32_e32 v3, v3, v5, vcc
	s_and_b64 s[2:3], vcc, exec
	v_cmp_gt_f32_e64 s[0:1], v6, v3
	s_cselect_b32 s4, s5, s4
	s_add_i32 s5, s19, 2
	v_cndmask_b32_e64 v3, v3, v6, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	v_cmp_gt_f32_e32 vcc, v7, v3
	s_cselect_b32 s8, s5, s4
	s_add_i32 s9, s19, 3
	v_cndmask_b32_e32 v3, v3, v7, vcc
	s_and_b64 s[6:7], vcc, exec
	s_waitcnt lgkmcnt(2)
	v_cmp_gt_f32_e64 s[2:3], v8, v3
	s_cselect_b32 s8, s9, s8
	s_add_i32 s9, s19, 4
	v_cndmask_b32_e64 v3, v3, v8, s[2:3]
	s_and_b64 s[2:3], s[2:3], exec
	v_cmp_gt_f32_e64 s[0:1], v9, v3
	s_cselect_b32 s10, s9, s8
	s_add_i32 s11, s19, 5
	v_cndmask_b32_e64 v3, v3, v9, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	v_cmp_gt_f32_e64 s[4:5], v10, v3
	s_cselect_b32 s12, s11, s10
	s_add_i32 s13, s19, 6
	v_cndmask_b32_e64 v3, v3, v10, s[4:5]
	s_and_b64 s[4:5], s[4:5], exec
	v_cmp_gt_f32_e32 vcc, v11, v3
	s_cselect_b32 s22, s13, s12
	s_add_i32 s23, s19, 7
	v_cndmask_b32_e32 v3, v3, v11, vcc
	s_and_b64 s[20:21], vcc, exec
	s_waitcnt lgkmcnt(1)
	v_cmp_gt_f32_e64 s[6:7], v12, v3
	s_cselect_b32 s20, s23, s22
	s_add_i32 s21, s19, 8
	v_cndmask_b32_e64 v3, v3, v12, s[6:7]
	s_and_b64 s[6:7], s[6:7], exec
	v_cmp_gt_f32_e64 s[2:3], v13, v3
	s_cselect_b32 s6, s21, s20
	s_add_i32 s7, s19, 9
	v_cndmask_b32_e64 v3, v3, v13, s[2:3]
	s_and_b64 s[2:3], s[2:3], exec
	v_cmp_gt_f32_e64 s[8:9], v14, v3
	s_cselect_b32 s6, s7, s6
	s_add_i32 s7, s19, 10
	v_cndmask_b32_e64 v3, v3, v14, s[8:9]
	s_and_b64 s[2:3], s[8:9], exec
	v_cmp_gt_f32_e64 s[0:1], v15, v3
	s_cselect_b32 s2, s7, s6
	s_add_i32 s3, s19, 11
	v_cndmask_b32_e64 v3, v3, v15, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	s_waitcnt lgkmcnt(0)
	v_cmp_gt_f32_e64 s[10:11], v16, v3
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 12
	v_cndmask_b32_e64 v3, v3, v16, s[10:11]
	s_and_b64 s[0:1], s[10:11], exec
	v_cmp_gt_f32_e64 s[4:5], v17, v3
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 13
	v_cndmask_b32_e64 v3, v3, v17, s[4:5]
	s_and_b64 s[0:1], s[4:5], exec
	v_cmp_gt_f32_e64 s[12:13], v18, v3
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 14
	v_cndmask_b32_e64 v3, v3, v18, s[12:13]
	s_and_b64 s[0:1], s[12:13], exec
	v_cmp_gt_f32_e32 vcc, v19, v3
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 15
	s_and_b64 s[0:1], vcc, exec
	s_cselect_b32 s0, s3, s2
	s_add_i32 s18, s18, 64
	s_add_i32 s19, s19, 16
	v_cndmask_b32_e32 v3, v3, v19, vcc
	s_cmpk_lg_i32 s19, 0x100
	s_cbranch_scc1 .LBB0_28
; %bb.29:
	s_lshl_b32 s1, s0, 2
	v_mov_b32_e32 v4, -2.0
	v_mov_b32_e32 v5, s1
	ds_write_b32 v5, v4
	v_mov_b32_e32 v4, 0
	v_mov_b32_e32 v5, s0
	global_store_dword v4, v5, s[14:15] offset:12
	s_mov_b32 s18, 0
	s_mov_b32 s19, 0
	v_mov_b32_e32 v4, -1.0
	s_mov_b32 s0, 0
.LBB0_30:                               ; =>This Inner Loop Header: Depth=1
	v_mov_b32_e32 v5, s18
	ds_read2_b64 v[6:9], v5 offset1:1
	ds_read2_b64 v[10:13], v5 offset0:2 offset1:3
	ds_read2_b64 v[14:17], v5 offset0:4 offset1:5
	ds_read2_b64 v[18:21], v5 offset0:6 offset1:7
	s_waitcnt lgkmcnt(3)
	v_cmp_gt_f32_e32 vcc, v6, v4
	s_and_b64 s[2:3], vcc, exec
	s_nop 0
	v_cndmask_b32_e32 v4, v4, v6, vcc
	v_cmp_gt_f32_e32 vcc, v7, v4
	s_cselect_b32 s4, s19, s0
	s_add_i32 s5, s19, 1
	v_cndmask_b32_e32 v4, v4, v7, vcc
	s_and_b64 s[2:3], vcc, exec
	v_cmp_gt_f32_e64 s[0:1], v8, v4
	s_cselect_b32 s4, s5, s4
	s_add_i32 s5, s19, 2
	v_cndmask_b32_e64 v4, v4, v8, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	v_cmp_gt_f32_e32 vcc, v9, v4
	s_cselect_b32 s8, s5, s4
	s_add_i32 s9, s19, 3
	v_cndmask_b32_e32 v4, v4, v9, vcc
	s_and_b64 s[6:7], vcc, exec
	s_waitcnt lgkmcnt(2)
	v_cmp_gt_f32_e64 s[2:3], v10, v4
	s_cselect_b32 s8, s9, s8
	s_add_i32 s9, s19, 4
	v_cndmask_b32_e64 v4, v4, v10, s[2:3]
	s_and_b64 s[2:3], s[2:3], exec
	v_cmp_gt_f32_e64 s[0:1], v11, v4
	s_cselect_b32 s10, s9, s8
	s_add_i32 s11, s19, 5
	v_cndmask_b32_e64 v4, v4, v11, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	v_cmp_gt_f32_e64 s[4:5], v12, v4
	s_cselect_b32 s12, s11, s10
	s_add_i32 s13, s19, 6
	v_cndmask_b32_e64 v4, v4, v12, s[4:5]
	s_and_b64 s[4:5], s[4:5], exec
	v_cmp_gt_f32_e32 vcc, v13, v4
	s_cselect_b32 s22, s13, s12
	s_add_i32 s23, s19, 7
	v_cndmask_b32_e32 v4, v4, v13, vcc
	s_and_b64 s[20:21], vcc, exec
	s_waitcnt lgkmcnt(1)
	v_cmp_gt_f32_e64 s[6:7], v14, v4
	s_cselect_b32 s20, s23, s22
	s_add_i32 s21, s19, 8
	v_cndmask_b32_e64 v4, v4, v14, s[6:7]
	s_and_b64 s[6:7], s[6:7], exec
	v_cmp_gt_f32_e64 s[2:3], v15, v4
	s_cselect_b32 s6, s21, s20
	s_add_i32 s7, s19, 9
	v_cndmask_b32_e64 v4, v4, v15, s[2:3]
	s_and_b64 s[2:3], s[2:3], exec
	v_cmp_gt_f32_e64 s[8:9], v16, v4
	s_cselect_b32 s6, s7, s6
	s_add_i32 s7, s19, 10
	v_cndmask_b32_e64 v4, v4, v16, s[8:9]
	s_and_b64 s[2:3], s[8:9], exec
	v_cmp_gt_f32_e64 s[0:1], v17, v4
	s_cselect_b32 s2, s7, s6
	s_add_i32 s3, s19, 11
	v_cndmask_b32_e64 v4, v4, v17, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	s_waitcnt lgkmcnt(0)
	v_cmp_gt_f32_e64 s[10:11], v18, v4
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 12
	v_cndmask_b32_e64 v4, v4, v18, s[10:11]
	s_and_b64 s[0:1], s[10:11], exec
	v_cmp_gt_f32_e64 s[4:5], v19, v4
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 13
	v_cndmask_b32_e64 v4, v4, v19, s[4:5]
	s_and_b64 s[0:1], s[4:5], exec
	v_cmp_gt_f32_e64 s[12:13], v20, v4
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 14
	v_cndmask_b32_e64 v4, v4, v20, s[12:13]
	s_and_b64 s[0:1], s[12:13], exec
	v_cmp_gt_f32_e32 vcc, v21, v4
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 15
	s_and_b64 s[0:1], vcc, exec
	s_cselect_b32 s0, s3, s2
	s_add_i32 s18, s18, 64
	s_add_i32 s19, s19, 16
	v_cndmask_b32_e32 v4, v4, v21, vcc
	s_cmpk_lg_i32 s19, 0x100
	s_cbranch_scc1 .LBB0_30
; %bb.31:
	s_lshl_b32 s1, s0, 2
	v_mov_b32_e32 v5, -2.0
	v_mov_b32_e32 v6, s1
	ds_write_b32 v6, v5
	v_mov_b32_e32 v5, 0
	v_mov_b32_e32 v6, s0
	global_store_dword v5, v6, s[14:15] offset:16
	s_mov_b32 s18, 0
	s_mov_b32 s19, 0
	v_mov_b32_e32 v5, -1.0
	s_mov_b32 s0, 0
.LBB0_32:                               ; =>This Inner Loop Header: Depth=1
	v_mov_b32_e32 v18, s18
	ds_read2_b64 v[6:9], v18 offset1:1
	ds_read2_b64 v[10:13], v18 offset0:2 offset1:3
	ds_read2_b64 v[14:17], v18 offset0:4 offset1:5
	ds_read2_b64 v[18:21], v18 offset0:6 offset1:7
	s_waitcnt lgkmcnt(3)
	v_cmp_gt_f32_e32 vcc, v6, v5
	s_and_b64 s[2:3], vcc, exec
	s_nop 0
	v_cndmask_b32_e32 v5, v5, v6, vcc
	v_cmp_gt_f32_e32 vcc, v7, v5
	s_cselect_b32 s4, s19, s0
	s_add_i32 s5, s19, 1
	v_cndmask_b32_e32 v5, v5, v7, vcc
	s_and_b64 s[2:3], vcc, exec
	v_cmp_gt_f32_e64 s[0:1], v8, v5
	s_cselect_b32 s4, s5, s4
	s_add_i32 s5, s19, 2
	v_cndmask_b32_e64 v5, v5, v8, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	v_cmp_gt_f32_e32 vcc, v9, v5
	s_cselect_b32 s8, s5, s4
	s_add_i32 s9, s19, 3
	v_cndmask_b32_e32 v5, v5, v9, vcc
	s_and_b64 s[6:7], vcc, exec
	s_waitcnt lgkmcnt(2)
	v_cmp_gt_f32_e64 s[2:3], v10, v5
	s_cselect_b32 s8, s9, s8
	s_add_i32 s9, s19, 4
	v_cndmask_b32_e64 v5, v5, v10, s[2:3]
	s_and_b64 s[2:3], s[2:3], exec
	v_cmp_gt_f32_e64 s[0:1], v11, v5
	s_cselect_b32 s10, s9, s8
	s_add_i32 s11, s19, 5
	v_cndmask_b32_e64 v5, v5, v11, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	v_cmp_gt_f32_e64 s[4:5], v12, v5
	s_cselect_b32 s12, s11, s10
	s_add_i32 s13, s19, 6
	v_cndmask_b32_e64 v5, v5, v12, s[4:5]
	s_and_b64 s[4:5], s[4:5], exec
	v_cmp_gt_f32_e32 vcc, v13, v5
	s_cselect_b32 s22, s13, s12
	s_add_i32 s23, s19, 7
	v_cndmask_b32_e32 v5, v5, v13, vcc
	s_and_b64 s[20:21], vcc, exec
	s_waitcnt lgkmcnt(1)
	v_cmp_gt_f32_e64 s[6:7], v14, v5
	s_cselect_b32 s20, s23, s22
	s_add_i32 s21, s19, 8
	v_cndmask_b32_e64 v5, v5, v14, s[6:7]
	s_and_b64 s[6:7], s[6:7], exec
	v_cmp_gt_f32_e64 s[2:3], v15, v5
	s_cselect_b32 s6, s21, s20
	s_add_i32 s7, s19, 9
	v_cndmask_b32_e64 v5, v5, v15, s[2:3]
	s_and_b64 s[2:3], s[2:3], exec
	v_cmp_gt_f32_e64 s[8:9], v16, v5
	s_cselect_b32 s6, s7, s6
	s_add_i32 s7, s19, 10
	v_cndmask_b32_e64 v5, v5, v16, s[8:9]
	s_and_b64 s[2:3], s[8:9], exec
	v_cmp_gt_f32_e64 s[0:1], v17, v5
	s_cselect_b32 s2, s7, s6
	s_add_i32 s3, s19, 11
	v_cndmask_b32_e64 v5, v5, v17, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	s_waitcnt lgkmcnt(0)
	v_cmp_gt_f32_e64 s[10:11], v18, v5
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 12
	v_cndmask_b32_e64 v5, v5, v18, s[10:11]
	s_and_b64 s[0:1], s[10:11], exec
	v_cmp_gt_f32_e64 s[4:5], v19, v5
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 13
	v_cndmask_b32_e64 v5, v5, v19, s[4:5]
	s_and_b64 s[0:1], s[4:5], exec
	v_cmp_gt_f32_e64 s[12:13], v20, v5
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 14
	v_cndmask_b32_e64 v5, v5, v20, s[12:13]
	s_and_b64 s[0:1], s[12:13], exec
	v_cmp_gt_f32_e32 vcc, v21, v5
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 15
	s_and_b64 s[0:1], vcc, exec
	s_cselect_b32 s0, s3, s2
	s_add_i32 s18, s18, 64
	s_add_i32 s19, s19, 16
	v_cndmask_b32_e32 v5, v5, v21, vcc
	s_cmpk_lg_i32 s19, 0x100
	s_cbranch_scc1 .LBB0_32
; %bb.33:
	s_lshl_b32 s1, s0, 2
	v_mov_b32_e32 v6, -2.0
	v_mov_b32_e32 v7, s1
	ds_write_b32 v7, v6
	v_mov_b32_e32 v6, 0
	v_mov_b32_e32 v7, s0
	global_store_dword v6, v7, s[14:15] offset:20
	s_mov_b32 s18, 0
	s_mov_b32 s19, 0
	v_mov_b32_e32 v6, -1.0
	s_mov_b32 s0, 0
.LBB0_34:                               ; =>This Inner Loop Header: Depth=1
	v_mov_b32_e32 v7, s18
	ds_read2_b64 v[8:11], v7 offset1:1
	ds_read2_b64 v[12:15], v7 offset0:2 offset1:3
	ds_read2_b64 v[16:19], v7 offset0:4 offset1:5
	ds_read2_b64 v[20:23], v7 offset0:6 offset1:7
	s_waitcnt lgkmcnt(3)
	v_cmp_gt_f32_e32 vcc, v8, v6
	s_and_b64 s[2:3], vcc, exec
	s_nop 0
	v_cndmask_b32_e32 v6, v6, v8, vcc
	v_cmp_gt_f32_e32 vcc, v9, v6
	s_cselect_b32 s4, s19, s0
	s_add_i32 s5, s19, 1
	v_cndmask_b32_e32 v6, v6, v9, vcc
	s_and_b64 s[2:3], vcc, exec
	v_cmp_gt_f32_e64 s[0:1], v10, v6
	s_cselect_b32 s4, s5, s4
	s_add_i32 s5, s19, 2
	v_cndmask_b32_e64 v6, v6, v10, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	v_cmp_gt_f32_e32 vcc, v11, v6
	s_cselect_b32 s8, s5, s4
	s_add_i32 s9, s19, 3
	v_cndmask_b32_e32 v6, v6, v11, vcc
	s_and_b64 s[6:7], vcc, exec
	s_waitcnt lgkmcnt(2)
	v_cmp_gt_f32_e64 s[2:3], v12, v6
	s_cselect_b32 s8, s9, s8
	s_add_i32 s9, s19, 4
	v_cndmask_b32_e64 v6, v6, v12, s[2:3]
	s_and_b64 s[2:3], s[2:3], exec
	v_cmp_gt_f32_e64 s[0:1], v13, v6
	s_cselect_b32 s10, s9, s8
	s_add_i32 s11, s19, 5
	v_cndmask_b32_e64 v6, v6, v13, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	v_cmp_gt_f32_e64 s[4:5], v14, v6
	s_cselect_b32 s12, s11, s10
	s_add_i32 s13, s19, 6
	v_cndmask_b32_e64 v6, v6, v14, s[4:5]
	s_and_b64 s[4:5], s[4:5], exec
	v_cmp_gt_f32_e32 vcc, v15, v6
	s_cselect_b32 s22, s13, s12
	s_add_i32 s23, s19, 7
	v_cndmask_b32_e32 v6, v6, v15, vcc
	s_and_b64 s[20:21], vcc, exec
	s_waitcnt lgkmcnt(1)
	v_cmp_gt_f32_e64 s[6:7], v16, v6
	s_cselect_b32 s20, s23, s22
	s_add_i32 s21, s19, 8
	v_cndmask_b32_e64 v6, v6, v16, s[6:7]
	s_and_b64 s[6:7], s[6:7], exec
	v_cmp_gt_f32_e64 s[2:3], v17, v6
	s_cselect_b32 s6, s21, s20
	s_add_i32 s7, s19, 9
	v_cndmask_b32_e64 v6, v6, v17, s[2:3]
	s_and_b64 s[2:3], s[2:3], exec
	v_cmp_gt_f32_e64 s[8:9], v18, v6
	s_cselect_b32 s6, s7, s6
	s_add_i32 s7, s19, 10
	v_cndmask_b32_e64 v6, v6, v18, s[8:9]
	s_and_b64 s[2:3], s[8:9], exec
	v_cmp_gt_f32_e64 s[0:1], v19, v6
	s_cselect_b32 s2, s7, s6
	s_add_i32 s3, s19, 11
	v_cndmask_b32_e64 v6, v6, v19, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	s_waitcnt lgkmcnt(0)
	v_cmp_gt_f32_e64 s[10:11], v20, v6
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 12
	v_cndmask_b32_e64 v6, v6, v20, s[10:11]
	s_and_b64 s[0:1], s[10:11], exec
	v_cmp_gt_f32_e64 s[4:5], v21, v6
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 13
	v_cndmask_b32_e64 v6, v6, v21, s[4:5]
	s_and_b64 s[0:1], s[4:5], exec
	v_cmp_gt_f32_e64 s[12:13], v22, v6
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 14
	v_cndmask_b32_e64 v6, v6, v22, s[12:13]
	s_and_b64 s[0:1], s[12:13], exec
	v_cmp_gt_f32_e32 vcc, v23, v6
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 15
	s_and_b64 s[0:1], vcc, exec
	s_cselect_b32 s0, s3, s2
	s_add_i32 s18, s18, 64
	s_add_i32 s19, s19, 16
	v_cndmask_b32_e32 v6, v6, v23, vcc
	s_cmpk_lg_i32 s19, 0x100
	s_cbranch_scc1 .LBB0_34
; %bb.35:
	s_lshl_b32 s1, s0, 2
	v_mov_b32_e32 v7, -2.0
	v_mov_b32_e32 v8, s1
	ds_write_b32 v8, v7
	v_mov_b32_e32 v7, 0
	v_mov_b32_e32 v8, s0
	global_store_dword v7, v8, s[14:15] offset:24
	s_mov_b32 s18, 0
	s_mov_b32 s19, 0
	v_mov_b32_e32 v7, -1.0
	s_mov_b32 s0, 0
.LBB0_36:                               ; =>This Inner Loop Header: Depth=1
	v_mov_b32_e32 v20, s18
	ds_read2_b64 v[8:11], v20 offset1:1
	ds_read2_b64 v[12:15], v20 offset0:2 offset1:3
	ds_read2_b64 v[16:19], v20 offset0:4 offset1:5
	ds_read2_b64 v[20:23], v20 offset0:6 offset1:7
	s_waitcnt lgkmcnt(3)
	v_cmp_gt_f32_e32 vcc, v8, v7
	s_and_b64 s[2:3], vcc, exec
	s_nop 0
	v_cndmask_b32_e32 v7, v7, v8, vcc
	v_cmp_gt_f32_e32 vcc, v9, v7
	s_cselect_b32 s4, s19, s0
	s_add_i32 s5, s19, 1
	v_cndmask_b32_e32 v7, v7, v9, vcc
	s_and_b64 s[2:3], vcc, exec
	v_cmp_gt_f32_e64 s[0:1], v10, v7
	s_cselect_b32 s4, s5, s4
	s_add_i32 s5, s19, 2
	v_cndmask_b32_e64 v7, v7, v10, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	v_cmp_gt_f32_e32 vcc, v11, v7
	s_cselect_b32 s8, s5, s4
	s_add_i32 s9, s19, 3
	v_cndmask_b32_e32 v7, v7, v11, vcc
	s_and_b64 s[6:7], vcc, exec
	s_waitcnt lgkmcnt(2)
	v_cmp_gt_f32_e64 s[2:3], v12, v7
	s_cselect_b32 s8, s9, s8
	s_add_i32 s9, s19, 4
	v_cndmask_b32_e64 v7, v7, v12, s[2:3]
	s_and_b64 s[2:3], s[2:3], exec
	v_cmp_gt_f32_e64 s[0:1], v13, v7
	s_cselect_b32 s10, s9, s8
	s_add_i32 s11, s19, 5
	v_cndmask_b32_e64 v7, v7, v13, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	v_cmp_gt_f32_e64 s[4:5], v14, v7
	s_cselect_b32 s12, s11, s10
	s_add_i32 s13, s19, 6
	v_cndmask_b32_e64 v7, v7, v14, s[4:5]
	s_and_b64 s[4:5], s[4:5], exec
	v_cmp_gt_f32_e32 vcc, v15, v7
	s_cselect_b32 s22, s13, s12
	s_add_i32 s23, s19, 7
	v_cndmask_b32_e32 v7, v7, v15, vcc
	s_and_b64 s[20:21], vcc, exec
	s_waitcnt lgkmcnt(1)
	v_cmp_gt_f32_e64 s[6:7], v16, v7
	s_cselect_b32 s20, s23, s22
	s_add_i32 s21, s19, 8
	v_cndmask_b32_e64 v7, v7, v16, s[6:7]
	s_and_b64 s[6:7], s[6:7], exec
	v_cmp_gt_f32_e64 s[2:3], v17, v7
	s_cselect_b32 s6, s21, s20
	s_add_i32 s7, s19, 9
	v_cndmask_b32_e64 v7, v7, v17, s[2:3]
	s_and_b64 s[2:3], s[2:3], exec
	v_cmp_gt_f32_e64 s[8:9], v18, v7
	s_cselect_b32 s6, s7, s6
	s_add_i32 s7, s19, 10
	v_cndmask_b32_e64 v7, v7, v18, s[8:9]
	s_and_b64 s[2:3], s[8:9], exec
	v_cmp_gt_f32_e64 s[0:1], v19, v7
	s_cselect_b32 s2, s7, s6
	s_add_i32 s3, s19, 11
	v_cndmask_b32_e64 v7, v7, v19, s[0:1]
	s_and_b64 s[0:1], s[0:1], exec
	s_waitcnt lgkmcnt(0)
	v_cmp_gt_f32_e64 s[10:11], v20, v7
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 12
	v_cndmask_b32_e64 v7, v7, v20, s[10:11]
	s_and_b64 s[0:1], s[10:11], exec
	v_cmp_gt_f32_e64 s[4:5], v21, v7
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 13
	v_cndmask_b32_e64 v7, v7, v21, s[4:5]
	s_and_b64 s[0:1], s[4:5], exec
	v_cmp_gt_f32_e64 s[12:13], v22, v7
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 14
	v_cndmask_b32_e64 v7, v7, v22, s[12:13]
	s_and_b64 s[0:1], s[12:13], exec
	v_cmp_gt_f32_e32 vcc, v23, v7
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s19, 15
	s_and_b64 s[0:1], vcc, exec
	s_cselect_b32 s0, s3, s2
	s_add_i32 s18, s18, 64
	s_add_i32 s19, s19, 16
	v_cndmask_b32_e32 v7, v7, v23, vcc
	s_cmpk_lg_i32 s19, 0x100
	s_cbranch_scc1 .LBB0_36
; %bb.37:
	v_add_f32_e32 v8, 0, v0
	v_add_f32_e32 v8, v8, v1
	v_add_f32_e32 v8, v8, v2
	v_add_f32_e32 v8, v8, v3
	v_add_f32_e32 v8, v8, v4
	v_add_f32_e32 v8, v8, v5
	v_add_f32_e32 v8, v8, v6
	v_add_f32_e32 v8, v8, v7
	v_frexp_mant_f32_e32 v11, v8
	v_rcp_f32_e32 v11, v11
	v_frexp_exp_i32_f32_e32 v8, v8
	s_lshl_b32 s1, s0, 2
	v_sub_u32_e32 v8, 0, v8
	v_mov_b32_e32 v9, -2.0
	v_mov_b32_e32 v10, s1
	v_ldexp_f32 v8, v11, v8
	ds_write_b32 v10, v9
	v_pk_mul_f32 v[0:1], v[8:9], v[0:1] op_sel_hi:[0,1]
	v_mov_b32_e32 v9, 0
	ds_read_b32 v10, v9 offset:1024
	v_pk_mul_f32 v[2:3], v[8:9], v[2:3] op_sel_hi:[0,1]
	global_store_dwordx4 v9, v[0:3], s[16:17]
	s_nop 1
	v_pk_mul_f32 v[0:1], v[8:9], v[4:5] op_sel_hi:[0,1]
	s_waitcnt lgkmcnt(0)
	v_mul_f32_e32 v4, 0xbfb8aa3b, v10
	v_exp_f32_e32 v4, v4
	v_pk_mul_f32 v[2:3], v[8:9], v[6:7] op_sel_hi:[0,1]
	global_store_dwordx4 v9, v[0:3], s[16:17] offset:16
	s_nop 1
	v_add_f32_e32 v2, 1.0, v4
	v_frexp_mant_f32_e32 v3, v2
	v_rcp_f32_e32 v3, v3
	v_mov_b32_e32 v0, s0
	v_mov_b32_e32 v1, 0x100
	global_store_dwordx2 v9, v[0:1], s[14:15] offset:28
	v_frexp_exp_i32_f32_e32 v0, v2
	v_sub_u32_e32 v0, 0, v0
	v_ldexp_f32 v0, v3, v0
	global_store_dword v9, v0, s[16:17] offset:32
.LBB0_38:
	s_endpgm
	.section	.rodata,"a",@progbits
	.p2align	6, 0x0
	.amdhsa_kernel moe_router_top8_256
		.amdhsa_group_segment_fixed_size 1280
		.amdhsa_private_segment_fixed_size 0
		.amdhsa_kernarg_size 44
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
		.amdhsa_next_free_sgpr 24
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
	.size	moe_router_top8_256, .Lfunc_end0-moe_router_top8_256
                                        ; -- End function
	.section	.AMDGPU.csdata,"",@progbits
; Kernel info:
; codeLenInByte = 7980
; NumSgprs: 30
; NumVgprs: 24
; NumAgprs: 0
; TotalNumVgprs: 24
; ScratchSize: 0
; MemoryBound: 0
; FloatMode: 240
; IeeeMode: 1
; LDSByteSize: 1280 bytes/workgroup (compile time only)
; SGPRBlocks: 3
; VGPRBlocks: 2
; NumSGPRsForWavesPerEU: 30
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
        .type_name:      'float*'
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
        .offset:         24
        .size:           8
        .type_name:      'uint*'
        .value_kind:     global_buffer
      - .address_space:  global
        .offset:         32
        .size:           8
        .type_name:      'float*'
        .value_kind:     global_buffer
      - .offset:         40
        .size:           4
        .type_name:      uint
        .value_kind:     by_value
    .group_segment_fixed_size: 1280
    .kernarg_segment_align: 8
    .kernarg_segment_size: 44
    .language:       OpenCL C
    .language_version:
      - 1
      - 2
    .max_flat_workgroup_size: 256
    .name:           moe_router_top8_256
    .private_segment_fixed_size: 0
    .sgpr_count:     30
    .sgpr_spill_count: 0
    .symbol:         moe_router_top8_256.kd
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
