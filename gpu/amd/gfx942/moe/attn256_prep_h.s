	.text
	.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
	.amdhsa_code_object_version 5
	.protected	attn256_prep_h          ; -- Begin function attn256_prep_h
	.globl	attn256_prep_h
	.p2align	8
	.type	attn256_prep_h,@function
attn256_prep_h:                         ; @attn256_prep_h
; %bb.0:
	s_load_dwordx16 s[16:31], s[0:1], 0x0
	s_load_dwordx4 s[36:39], s[0:1], 0x40
	v_mov_b32_e32 v7, 0
	v_lshl_or_b32 v6, s2, 9, v0
	v_lshlrev_b32_e32 v1, 2, v0
	s_waitcnt lgkmcnt(0)
	v_mov_b32_e32 v4, s16
	v_mov_b32_e32 v5, s17
	v_lshl_add_u64 v[10:11], v[6:7], 2, v[4:5]
	global_load_dword v2, v7, s[38:39] sc0 sc1
	s_waitcnt vmcnt(0)
	global_load_dword v9, v[10:11], off offset:256
	global_load_dword v4, v[10:11], off
	global_load_dword v8, v[10:11], off offset:512
	global_load_dword v7, v[10:11], off offset:768
	v_cmp_lt_u32_e32 vcc, 31, v0
	v_cmp_gt_u32_e64 s[4:5], 32, v0
	s_waitcnt vmcnt(3)
	v_mul_f32_e32 v3, v9, v9
	s_waitcnt vmcnt(2)
	v_fmac_f32_e32 v3, v4, v4
	s_waitcnt vmcnt(1)
	v_fmac_f32_e32 v3, v8, v8
	s_waitcnt vmcnt(0)
	v_fmac_f32_e32 v3, v7, v7
	ds_write_b32 v1, v3
	s_barrier
	s_and_saveexec_b64 s[6:7], s[4:5]
	s_cbranch_execz .LBB0_2
; %bb.1:
	ds_read2_b32 v[10:11], v1 offset1:32
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v3, v11, v10
	ds_write_b32 v1, v3
.LBB0_2:
	s_or_b64 exec, exec, s[6:7]
	v_cmp_gt_u32_e64 s[14:15], 16, v0
	s_barrier
	s_and_saveexec_b64 s[6:7], s[14:15]
	s_cbranch_execz .LBB0_4
; %bb.3:
	ds_read_b32 v3, v1 offset:64
	ds_read_b32 v5, v1
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v3, v3, v5
	ds_write_b32 v1, v3
.LBB0_4:
	s_or_b64 exec, exec, s[6:7]
	v_cmp_gt_u32_e64 s[6:7], 8, v0
	s_barrier
	s_and_saveexec_b64 s[8:9], s[6:7]
	s_cbranch_execz .LBB0_6
; %bb.5:
	ds_read_b32 v3, v1 offset:32
	ds_read_b32 v5, v1
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v3, v3, v5
	ds_write_b32 v1, v3
.LBB0_6:
	s_or_b64 exec, exec, s[8:9]
	v_cmp_gt_u32_e64 s[8:9], 4, v0
	s_barrier
	s_and_saveexec_b64 s[10:11], s[8:9]
	s_cbranch_execz .LBB0_8
; %bb.7:
	ds_read_b32 v3, v1 offset:16
	ds_read_b32 v5, v1
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v3, v3, v5
	ds_write_b32 v1, v3
.LBB0_8:
	s_or_b64 exec, exec, s[10:11]
	v_cmp_gt_u32_e64 s[10:11], 2, v0
	s_barrier
	s_and_saveexec_b64 s[12:13], s[10:11]
	s_cbranch_execz .LBB0_10
; %bb.9:
	ds_read_b32 v3, v1 offset:8
	ds_read_b32 v5, v1
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v3, v3, v5
	ds_write_b32 v1, v3
.LBB0_10:
	s_or_b64 exec, exec, s[12:13]
	v_cmp_eq_u32_e64 s[12:13], 0, v0
	s_barrier
	s_and_saveexec_b64 s[16:17], s[12:13]
	s_cbranch_execz .LBB0_12
; %bb.11:
	v_mov_b32_e32 v3, 0
	ds_read_b32 v3, v3 offset:4
	ds_read_b32 v5, v1
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v3, v3, v5
	ds_write_b32 v1, v3
.LBB0_12:
	s_or_b64 exec, exec, s[16:17]
	s_barrier
	global_load_dword v5, v1, s[22:23]
	global_load_dword v12, v1, s[22:23] offset:256
	global_load_dword v11, v1, s[22:23] offset:512
	global_load_dword v10, v1, s[22:23] offset:768
	v_mov_b32_e32 v3, 0
	ds_read_b32 v13, v3
	v_mov_b32_e32 v14, 0x358637bd
	v_lshlrev_b64 v[16:17], 8, v[2:3]
                                        ; implicit-def: $vgpr15
	s_waitcnt lgkmcnt(0)
	v_fmac_f32_e32 v14, 0x3b800000, v13
	v_rsq_f32_e32 v13, v14
	s_waitcnt vmcnt(3)
	v_add_f32_e32 v5, 1.0, v5
	v_mul_f32_e32 v4, v4, v13
	v_mul_f32_e32 v14, v5, v4
	v_lshl_add_u64 v[4:5], s[26:27], 0, v[16:17]
	ds_write_b32 v1, v14
	s_barrier
	s_and_saveexec_b64 s[16:17], vcc
	s_xor_b64 s[16:17], exec, s[16:17]
	s_cbranch_execz .LBB0_14
; %bb.13:
	v_subrev_u32_e32 v16, 32, v0
	v_mov_b32_e32 v17, v3
	v_readfirstlane_b32 s22, v4
	v_readfirstlane_b32 s23, v5
	v_lshl_add_u64 v[16:17], v[16:17], 2, v[4:5]
	s_nop 3
	global_load_dword v15, v1, s[22:23]
	global_load_dword v18, v[16:17], off
	v_add_u32_e32 v16, 0xffffff80, v1
	ds_read_b32 v16, v16
	s_waitcnt vmcnt(1) lgkmcnt(0)
	v_mul_f32_e32 v15, v16, v15
	s_waitcnt vmcnt(0)
	v_fmac_f32_e32 v15, v14, v18
                                        ; implicit-def: $vgpr14
.LBB0_14:
	s_andn2_saveexec_b64 s[16:17], s[16:17]
	s_cbranch_execz .LBB0_16
; %bb.15:
	v_mov_b32_e32 v15, 0x80
	v_readfirstlane_b32 s22, v4
	v_readfirstlane_b32 s23, v5
	v_lshl_or_b32 v15, v0, 2, v15
	s_nop 3
	global_load_dword v16, v15, s[22:23]
	global_load_dword v17, v1, s[22:23]
	ds_read_b32 v15, v15
	s_waitcnt vmcnt(1) lgkmcnt(0)
	v_mul_f32_e64 v15, v16, -v15
	s_waitcnt vmcnt(0)
	v_fmac_f32_e32 v15, v14, v17
.LBB0_16:
	s_or_b64 exec, exec, s[16:17]
	s_load_dword s3, s[0:1], 0x58
	v_mul_f32_e32 v9, v9, v13
	s_waitcnt vmcnt(2)
	v_add_f32_e32 v12, 1.0, v12
	v_mul_f32_e32 v12, v9, v12
	v_mul_f32_e32 v8, v8, v13
	s_waitcnt vmcnt(1)
	v_add_f32_e32 v9, 1.0, v11
	v_mul_f32_e32 v11, v8, v9
	v_mul_f32_e32 v7, v7, v13
	s_waitcnt vmcnt(0)
	v_add_f32_e32 v8, 1.0, v10
	s_lshl_b32 s16, s2, 8
	v_mul_f32_e32 v10, v7, v8
	v_mov_b32_e32 v8, s28
	v_mov_b32_e32 v9, s29
	v_subrev_u32_e32 v6, s16, v6
	v_mov_b32_e32 v7, 0
	v_lshl_add_u64 v[8:9], v[6:7], 2, v[8:9]
	s_waitcnt lgkmcnt(0)
	s_cmp_ge_u32 s2, s3
	global_store_dword v[8:9], v15, off
	global_store_dword v[8:9], v12, off offset:256
	global_store_dword v[8:9], v11, off offset:512
	global_store_dword v[8:9], v10, off offset:768
	s_cbranch_scc1 .LBB0_34
; %bb.17:
	v_mov_b32_e32 v8, s18
	v_mov_b32_e32 v9, s19
	v_lshl_add_u64 v[14:15], v[6:7], 2, v[8:9]
	s_barrier
	global_load_dword v11, v[14:15], off offset:256
	global_load_dword v8, v[14:15], off
	global_load_dword v12, v[14:15], off offset:512
	global_load_dword v10, v[14:15], off offset:768
	s_waitcnt vmcnt(3)
	v_mul_f32_e32 v9, v11, v11
	s_waitcnt vmcnt(2)
	v_fmac_f32_e32 v9, v8, v8
	s_waitcnt vmcnt(1)
	v_fmac_f32_e32 v9, v12, v12
	s_waitcnt vmcnt(0)
	v_fmac_f32_e32 v9, v10, v10
	ds_write_b32 v1, v9
	s_barrier
	s_and_saveexec_b64 s[16:17], s[4:5]
	s_cbranch_execz .LBB0_19
; %bb.18:
	ds_read_b32 v9, v1 offset:128
	ds_read_b32 v13, v1
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v9, v9, v13
	ds_write_b32 v1, v9
.LBB0_19:
	s_or_b64 exec, exec, s[16:17]
	s_barrier
	s_and_saveexec_b64 s[4:5], s[14:15]
	s_cbranch_execz .LBB0_21
; %bb.20:
	ds_read_b32 v9, v1 offset:64
	ds_read_b32 v13, v1
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v9, v9, v13
	ds_write_b32 v1, v9
.LBB0_21:
	s_or_b64 exec, exec, s[4:5]
	s_barrier
	s_and_saveexec_b64 s[4:5], s[6:7]
	s_cbranch_execz .LBB0_23
; %bb.22:
	ds_read_b32 v9, v1 offset:32
	ds_read_b32 v13, v1
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v9, v9, v13
	ds_write_b32 v1, v9
.LBB0_23:
	s_or_b64 exec, exec, s[4:5]
	s_barrier
	s_and_saveexec_b64 s[4:5], s[8:9]
	s_cbranch_execz .LBB0_25
; %bb.24:
	ds_read_b32 v9, v1 offset:16
	ds_read_b32 v13, v1
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v9, v9, v13
	ds_write_b32 v1, v9
.LBB0_25:
	s_or_b64 exec, exec, s[4:5]
	s_barrier
	s_and_saveexec_b64 s[4:5], s[10:11]
	s_cbranch_execz .LBB0_27
; %bb.26:
	ds_read_b32 v9, v1 offset:8
	ds_read_b32 v13, v1
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v9, v9, v13
	ds_write_b32 v1, v9
.LBB0_27:
	s_or_b64 exec, exec, s[4:5]
	s_barrier
	s_and_saveexec_b64 s[4:5], s[12:13]
	s_cbranch_execz .LBB0_29
; %bb.28:
	v_mov_b32_e32 v9, 0
	ds_read_b32 v9, v9 offset:4
	ds_read_b32 v13, v1
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v9, v9, v13
	ds_write_b32 v1, v9
.LBB0_29:
	s_or_b64 exec, exec, s[4:5]
	s_barrier
	global_load_dword v17, v1, s[24:25]
	global_load_dword v15, v1, s[24:25] offset:256
	global_load_dword v14, v1, s[24:25] offset:512
	global_load_dword v13, v1, s[24:25] offset:768
	v_mov_b32_e32 v9, 0
	ds_read_b32 v16, v9
	v_mov_b32_e32 v18, 0x358637bd
	s_waitcnt lgkmcnt(0)
	v_fmac_f32_e32 v18, 0x3b800000, v16
	v_rsq_f32_e32 v16, v18
	s_waitcnt vmcnt(3)
	v_add_f32_e32 v17, 1.0, v17
	v_mul_f32_e32 v8, v8, v16
	v_mul_f32_e32 v17, v17, v8
	ds_write_b32 v1, v17
	s_barrier
                                        ; implicit-def: $vgpr8
	s_and_saveexec_b64 s[4:5], vcc
	s_xor_b64 s[4:5], exec, s[4:5]
	s_cbranch_execz .LBB0_31
; %bb.30:
	v_subrev_u32_e32 v8, 32, v0
	v_readfirstlane_b32 s6, v4
	v_readfirstlane_b32 s7, v5
	v_lshl_add_u64 v[8:9], v[8:9], 2, v[4:5]
	s_nop 3
	global_load_dword v4, v1, s[6:7]
	global_load_dword v5, v[8:9], off
	v_add_u32_e32 v1, 0xffffff80, v1
	ds_read_b32 v1, v1
	s_waitcnt vmcnt(1) lgkmcnt(0)
	v_mul_f32_e32 v8, v1, v4
	s_waitcnt vmcnt(0)
	v_fmac_f32_e32 v8, v17, v5
                                        ; implicit-def: $vgpr4_vgpr5
                                        ; implicit-def: $vgpr1
                                        ; implicit-def: $vgpr17
.LBB0_31:
	s_andn2_saveexec_b64 s[4:5], s[4:5]
	s_cbranch_execz .LBB0_33
; %bb.32:
	v_readfirstlane_b32 s6, v4
	v_mov_b32_e32 v4, 0x80
	v_readfirstlane_b32 s7, v5
	v_lshl_or_b32 v4, v0, 2, v4
	s_nop 3
	global_load_dword v5, v4, s[6:7]
	global_load_dword v9, v1, s[6:7]
	ds_read_b32 v1, v4
	s_waitcnt vmcnt(1) lgkmcnt(0)
	v_mul_f32_e64 v8, v5, -v1
	s_waitcnt vmcnt(0)
	v_fmac_f32_e32 v8, v17, v9
.LBB0_33:
	s_or_b64 exec, exec, s[4:5]
	v_mov_b32_e32 v4, s20
	v_mov_b32_e32 v5, s21
	v_lshl_add_u64 v[4:5], v[6:7], 2, v[4:5]
	global_load_dword v6, v[4:5], off
	global_load_dword v7, v[4:5], off offset:256
	global_load_dword v9, v[4:5], off offset:512
	global_load_dword v17, v[4:5], off offset:768
	s_load_dword s0, s[0:1], 0x50
	v_mul_f32_e32 v1, v11, v16
	s_waitcnt vmcnt(6)
	v_add_f32_e32 v4, 1.0, v15
	v_mul_f32_e32 v5, v12, v16
	s_waitcnt vmcnt(5)
	v_add_f32_e32 v11, 1.0, v14
	s_waitcnt lgkmcnt(0)
	s_mul_hi_u32 s1, s0, s2
	s_mul_i32 s0, s0, s2
	v_lshl_add_u64 v[2:3], s[0:1], 0, v[2:3]
	v_lshlrev_b64 v[2:3], 9, v[2:3]
	v_lshl_or_b32 v2, v0, 1, v2
	v_mul_f32_e32 v10, v10, v16
	s_waitcnt vmcnt(4)
	v_add_f32_e32 v12, 1.0, v13
	v_mul_f32_e32 v4, v1, v4
	v_lshl_add_u64 v[0:1], s[30:31], 0, v[2:3]
	v_mul_f32_e32 v5, v5, v11
	v_mul_f32_e32 v10, v10, v12
	v_lshl_add_u64 v[2:3], s[36:37], 0, v[2:3]
	global_store_short_d16_hi v[0:1], v8, off
	global_store_short_d16_hi v[0:1], v4, off offset:128
	global_store_short_d16_hi v[0:1], v5, off offset:256
	global_store_short_d16_hi v[0:1], v10, off offset:384
	s_waitcnt vmcnt(7)
	global_store_short_d16_hi v[2:3], v6, off
	s_waitcnt vmcnt(7)
	global_store_short_d16_hi v[2:3], v7, off offset:128
	s_waitcnt vmcnt(7)
	global_store_short_d16_hi v[2:3], v9, off offset:256
	s_waitcnt vmcnt(7)
	global_store_short_d16_hi v[2:3], v17, off offset:384
.LBB0_34:
	s_endpgm
	.section	.rodata,"a",@progbits
	.p2align	6, 0x0
	.amdhsa_kernel attn256_prep_h
		.amdhsa_group_segment_fixed_size 256
		.amdhsa_private_segment_fixed_size 0
		.amdhsa_kernarg_size 92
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
		.amdhsa_next_free_vgpr 19
		.amdhsa_next_free_sgpr 40
		.amdhsa_accum_offset 20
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
	.size	attn256_prep_h, .Lfunc_end0-attn256_prep_h
                                        ; -- End function
	.section	.AMDGPU.csdata,"",@progbits
; Kernel info:
; codeLenInByte = 1780
; NumSgprs: 46
; NumVgprs: 19
; NumAgprs: 0
; TotalNumVgprs: 19
; ScratchSize: 0
; MemoryBound: 0
; FloatMode: 240
; IeeeMode: 1
; LDSByteSize: 256 bytes/workgroup (compile time only)
; SGPRBlocks: 5
; VGPRBlocks: 2
; NumSGPRsForWavesPerEU: 46
; NumVGPRsForWavesPerEU: 19
; AccumOffset: 20
; Occupancy: 8
; WaveLimiterHint : 1
; COMPUTE_PGM_RSRC2:SCRATCH_EN: 0
; COMPUTE_PGM_RSRC2:USER_SGPR: 2
; COMPUTE_PGM_RSRC2:TRAP_HANDLER: 0
; COMPUTE_PGM_RSRC2:TGID_X_EN: 1
; COMPUTE_PGM_RSRC2:TGID_Y_EN: 0
; COMPUTE_PGM_RSRC2:TGID_Z_EN: 0
; COMPUTE_PGM_RSRC2:TIDIG_COMP_CNT: 0
; COMPUTE_PGM_RSRC3_GFX90A:ACCUM_OFFSET: 4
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
        .type_name:      'float*'
        .value_kind:     global_buffer
      - .address_space:  global
        .is_const:       true
        .offset:         16
        .size:           8
        .type_name:      'float*'
        .value_kind:     global_buffer
      - .address_space:  global
        .is_const:       true
        .offset:         24
        .size:           8
        .type_name:      'float*'
        .value_kind:     global_buffer
      - .address_space:  global
        .is_const:       true
        .offset:         32
        .size:           8
        .type_name:      'float*'
        .value_kind:     global_buffer
      - .address_space:  global
        .is_const:       true
        .offset:         40
        .size:           8
        .type_name:      'float*'
        .value_kind:     global_buffer
      - .address_space:  global
        .offset:         48
        .size:           8
        .type_name:      'float*'
        .value_kind:     global_buffer
      - .address_space:  global
        .offset:         56
        .size:           8
        .type_name:      'ushort*'
        .value_kind:     global_buffer
      - .address_space:  global
        .offset:         64
        .size:           8
        .type_name:      'ushort*'
        .value_kind:     global_buffer
      - .address_space:  global
        .is_const:       true
        .is_volatile:    true
        .offset:         72
        .size:           8
        .type_name:      'uint*'
        .value_kind:     global_buffer
      - .offset:         80
        .size:           4
        .type_name:      uint
        .value_kind:     by_value
      - .offset:         84
        .size:           4
        .type_name:      uint
        .value_kind:     by_value
      - .offset:         88
        .size:           4
        .type_name:      uint
        .value_kind:     by_value
    .group_segment_fixed_size: 256
    .kernarg_segment_align: 8
    .kernarg_segment_size: 92
    .language:       OpenCL C
    .language_version:
      - 1
      - 2
    .max_flat_workgroup_size: 256
    .name:           attn256_prep_h
    .private_segment_fixed_size: 0
    .sgpr_count:     46
    .sgpr_spill_count: 0
    .symbol:         attn256_prep_h.kd
    .uniform_work_group_size: 1
    .uses_dynamic_stack: false
    .vgpr_count:     19
    .vgpr_spill_count: 0
    .wavefront_size: 64
amdhsa.target:   amdgcn-amd-amdhsa--gfx942
amdhsa.version:
  - 1
  - 2
...

	.end_amdgpu_metadata
