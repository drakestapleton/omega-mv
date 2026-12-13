	.text
	.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
	.amdhsa_code_object_version 5
	.protected	attn256_part_h          ; -- Begin function attn256_part_h
	.globl	attn256_part_h
	.p2align	8
	.type	attn256_part_h,@function
attn256_part_h:                         ; @attn256_part_h
; %bb.0:
	s_load_dwordx2 s[8:9], s[0:1], 0x20
	s_load_dwordx4 s[4:7], s[0:1], 0x28
	v_mov_b32_e32 v1, 0
	v_cmp_eq_u32_e32 vcc, 0, v0
	s_waitcnt lgkmcnt(0)
	global_load_dword v1, v1, s[8:9] sc0 sc1
	s_waitcnt vmcnt(0)
	s_load_dwordx8 s[8:15], s[0:1], 0x0
	s_add_i32 s0, s4, 63
	s_lshr_b32 s0, s0, 6
	s_mul_i32 s0, s0, s3
	s_add_i32 s0, s0, s2
	s_mul_hi_u32 s1, s0, 0x410
	s_mulk_i32 s0, 0x410
	s_waitcnt lgkmcnt(0)
	s_add_u32 s14, s14, s0
	s_addc_u32 s15, s15, s1
	s_lshl_b32 s16, s2, 6
	s_add_i32 s0, s16, 64
	v_readfirstlane_b32 s1, v1
	s_add_i32 s1, s1, 1
	s_min_u32 s17, s0, s1
	s_mov_b64 s[0:1], -1
	s_cmp_lt_u32 s16, s17
	s_cbranch_scc0 .LBB0_3
; %bb.1:
	s_andn2_b64 vcc, exec, s[0:1]
	s_cbranch_vccz .LBB0_6
.LBB0_2:
	s_endpgm
.LBB0_3:
	s_and_saveexec_b64 s[0:1], vcc
	s_cbranch_execz .LBB0_5
; %bb.4:
	v_mov_b32_e32 v2, 0xf149f2ca
	v_mov_b32_e32 v3, 0
	global_store_dwordx2 v3, v[2:3], s[14:15]
.LBB0_5:
	s_or_b64 exec, exec, s[0:1]
	s_cbranch_execnz .LBB0_2
.LBB0_6:
	v_cvt_f32_u32_e32 v1, s6
	v_mov_b32_e32 v4, s8
	v_mov_b32_e32 v5, s9
	v_lshl_or_b32 v2, s3, 8, v0
	v_rcp_iflag_f32_e32 v1, v1
	v_mov_b32_e32 v3, 0
	v_lshl_add_u64 v[4:5], v[2:3], 2, v[4:5]
	s_sub_i32 s0, 0, s6
	v_mul_f32_e32 v2, 0x4f7ffffe, v1
	global_load_dword v1, v[4:5], off
	global_load_dword v12, v[4:5], off offset:256
	global_load_dword v13, v[4:5], off offset:512
	global_load_dword v14, v[4:5], off offset:768
	v_cvt_u32_f32_e32 v2, v2
	v_lshlrev_b32_e32 v15, 2, v0
	v_cmp_gt_u32_e32 vcc, 32, v0
	v_add_u32_e32 v16, 0x80, v15
	v_readfirstlane_b32 s1, v2
	s_mul_i32 s0, s0, s1
	s_mul_hi_u32 s0, s1, s0
	s_add_i32 s1, s1, s0
	s_mul_hi_u32 s0, s5, s1
	s_mul_i32 s1, s0, s6
	s_sub_i32 s1, s5, s1
	s_add_i32 s2, s0, 1
	s_sub_i32 s5, s1, s6
	s_cmp_ge_u32 s1, s6
	s_cselect_b32 s0, s2, s0
	s_cselect_b32 s1, s5, s1
	s_add_i32 s2, s0, 1
	s_cmp_ge_u32 s1, s6
	s_cselect_b32 s0, s2, s0
	v_cvt_f32_u32_e32 v2, s0
	s_sub_i32 s1, 0, s0
	v_add_u32_e32 v17, 64, v15
	v_add_u32_e32 v18, 32, v15
	v_rcp_iflag_f32_e32 v2, v2
	v_add_u32_e32 v19, 16, v15
	v_cmp_gt_u32_e64 s[8:9], 2, v0
	v_add_u32_e32 v20, 8, v15
	v_mul_f32_e32 v2, 0x4f7ffffe, v2
	v_cvt_u32_f32_e32 v2, v2
	v_cmp_eq_u32_e64 s[6:7], 0, v0
	v_mov_b32_e32 v22, 0xf149f2ca
	v_mov_b32_e32 v21, 0
	v_readfirstlane_b32 s2, v2
	s_mul_i32 s1, s1, s2
	s_mul_hi_u32 s1, s2, s1
	s_add_i32 s2, s2, s1
	s_mul_hi_u32 s1, s3, s2
	s_mul_i32 s2, s1, s0
	s_sub_i32 s2, s3, s2
	s_add_i32 s5, s1, 1
	s_sub_i32 s3, s2, s0
	s_cmp_ge_u32 s2, s0
	s_cselect_b32 s1, s5, s1
	s_cselect_b32 s2, s3, s2
	s_add_i32 s3, s1, 1
	s_cmp_ge_u32 s2, s0
	s_cselect_b32 s0, s3, s1
	s_mul_i32 s18, s0, s4
	s_mul_hi_u32 s19, s0, s4
	s_add_u32 s18, s18, s16
	s_addc_u32 s19, s19, 0
	s_lshl_b64 s[18:19], s[18:19], 9
	v_lshl_or_b32 v4, v0, 1, s18
	v_mov_b32_e32 v5, s19
	s_mov_b64 s[18:19], 0x100
	v_lshl_add_u64 v[4:5], v[4:5], 0, s[18:19]
	v_cmp_gt_u32_e64 s[0:1], 16, v0
	v_cmp_gt_u32_e64 s[2:3], 8, v0
	v_cmp_gt_u32_e64 s[4:5], 4, v0
	v_lshl_add_u64 v[8:9], s[12:13], 0, v[4:5]
	v_lshl_add_u64 v[10:11], s[10:11], 0, v[4:5]
	s_mov_b64 s[12:13], 0x200
	v_mov_b32_e32 v4, 0
	v_mov_b32_e32 v5, v3
	v_mov_b32_e32 v6, 0
	v_mov_b32_e32 v7, v3
.LBB0_7:                                ; =>This Inner Loop Header: Depth=1
	global_load_ushort v2, v[10:11], off offset:-256
	global_load_ushort v23, v[10:11], off offset:-128
	global_load_ushort v24, v[10:11], off
	global_load_ushort v25, v[10:11], off offset:128
	s_waitcnt vmcnt(3)
	v_lshlrev_b32_e32 v2, 16, v2
	s_waitcnt vmcnt(2)
	v_lshlrev_b32_e32 v23, 16, v23
	v_mul_f32_e32 v23, v12, v23
	s_waitcnt vmcnt(1)
	v_lshlrev_b32_e32 v24, 16, v24
	v_fmac_f32_e32 v23, v1, v2
	s_waitcnt vmcnt(0)
	v_lshlrev_b32_e32 v25, 16, v25
	v_fmac_f32_e32 v23, v13, v24
	v_fmac_f32_e32 v23, v14, v25
	ds_write_b32 v15, v23
	s_barrier
	s_and_saveexec_b64 s[10:11], vcc
	s_cbranch_execz .LBB0_9
; %bb.8:                                ;   in Loop: Header=BB0_7 Depth=1
	ds_read_b32 v2, v16
	ds_read_b32 v23, v15
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v2, v2, v23
	ds_write_b32 v15, v2
.LBB0_9:                                ;   in Loop: Header=BB0_7 Depth=1
	s_or_b64 exec, exec, s[10:11]
	s_barrier
	s_and_saveexec_b64 s[10:11], s[0:1]
	s_cbranch_execz .LBB0_11
; %bb.10:                               ;   in Loop: Header=BB0_7 Depth=1
	ds_read_b32 v2, v17
	ds_read_b32 v23, v15
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v2, v2, v23
	ds_write_b32 v15, v2
.LBB0_11:                               ;   in Loop: Header=BB0_7 Depth=1
	s_or_b64 exec, exec, s[10:11]
	s_barrier
	s_and_saveexec_b64 s[10:11], s[2:3]
	s_cbranch_execz .LBB0_13
; %bb.12:                               ;   in Loop: Header=BB0_7 Depth=1
	ds_read_b32 v2, v18
	ds_read_b32 v23, v15
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v2, v2, v23
	ds_write_b32 v15, v2
.LBB0_13:                               ;   in Loop: Header=BB0_7 Depth=1
	s_or_b64 exec, exec, s[10:11]
	s_barrier
	s_and_saveexec_b64 s[10:11], s[4:5]
	s_cbranch_execz .LBB0_15
; %bb.14:                               ;   in Loop: Header=BB0_7 Depth=1
	ds_read_b32 v2, v19
	ds_read_b32 v23, v15
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v2, v2, v23
	ds_write_b32 v15, v2
.LBB0_15:                               ;   in Loop: Header=BB0_7 Depth=1
	s_or_b64 exec, exec, s[10:11]
	s_barrier
	s_and_saveexec_b64 s[10:11], s[8:9]
	s_cbranch_execz .LBB0_17
; %bb.16:                               ;   in Loop: Header=BB0_7 Depth=1
	ds_read_b32 v2, v20
	ds_read_b32 v23, v15
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v2, v2, v23
	ds_write_b32 v15, v2
.LBB0_17:                               ;   in Loop: Header=BB0_7 Depth=1
	s_or_b64 exec, exec, s[10:11]
	s_barrier
	s_and_saveexec_b64 s[10:11], s[6:7]
	s_cbranch_execz .LBB0_19
; %bb.18:                               ;   in Loop: Header=BB0_7 Depth=1
	ds_read_b32 v2, v3 offset:4
	ds_read_b32 v23, v15
	s_waitcnt lgkmcnt(0)
	v_add_f32_e32 v2, v2, v23
	ds_write_b32 v15, v2
.LBB0_19:                               ;   in Loop: Header=BB0_7 Depth=1
	s_or_b64 exec, exec, s[10:11]
	s_barrier
	global_load_ushort v23, v[8:9], off offset:-256
	global_load_ushort v25, v[8:9], off
	global_load_ushort v26, v[8:9], off offset:-128
	global_load_ushort v28, v[8:9], off offset:128
	ds_read_b32 v2, v3
	s_add_i32 s16, s16, 1
	v_lshl_add_u64 v[8:9], v[8:9], 0, s[12:13]
	s_cmp_ge_u32 s16, s17
	v_lshl_add_u64 v[10:11], v[10:11], 0, s[12:13]
	s_waitcnt lgkmcnt(0)
	v_mul_f32_e32 v24, 0x3d800000, v2
	v_cmp_gt_f32_e64 s[10:11], v22, v24
	s_waitcnt vmcnt(3)
	v_lshlrev_b32_e32 v23, 16, v23
	v_cndmask_b32_e64 v2, v24, v22, s[10:11]
	v_sub_f32_e32 v24, v24, v2
	v_sub_f32_e32 v22, v22, v2
	v_mul_f32_e32 v24, 0x3fb8aa3b, v24
	v_mul_f32_e32 v22, 0x3fb8aa3b, v22
	v_exp_f32_e32 v24, v24
	v_exp_f32_e32 v22, v22
	s_waitcnt vmcnt(0)
	v_lshlrev_b32_e32 v28, 16, v28
	v_lshlrev_b32_e32 v27, 16, v25
	v_lshlrev_b32_e32 v26, 16, v26
	v_mul_f32_e32 v25, v24, v23
	v_mul_f32_e32 v23, v24, v28
	v_pk_fma_f32 v[4:5], v[4:5], v[22:23], v[24:25] op_sel_hi:[1,0,1]
	v_pk_mul_f32 v[24:25], v[24:25], v[26:27] op_sel_hi:[0,1]
	v_fmac_f32_e32 v23, v21, v22
	v_pk_fma_f32 v[6:7], v[6:7], v[22:23], v[24:25] op_sel_hi:[1,0,1]
	s_cbranch_scc1 .LBB0_21
; %bb.20:                               ;   in Loop: Header=BB0_7 Depth=1
	v_mov_b32_e32 v22, v2
	v_mov_b32_e32 v21, v23
	s_branch .LBB0_7
.LBB0_21:
	s_and_saveexec_b64 s[0:1], s[6:7]
	s_cbranch_execz .LBB0_23
; %bb.22:
	v_mov_b32_e32 v3, v4
	v_mov_b32_e32 v1, 0
	global_store_dwordx2 v1, v[2:3], s[14:15]
.LBB0_23:
	s_or_b64 exec, exec, s[0:1]
	v_lshlrev_b32_e32 v0, 2, v0
	global_store_dword v0, v5, s[14:15] offset:8
	global_store_dword v0, v6, s[14:15] offset:264
	global_store_dword v0, v7, s[14:15] offset:520
	global_store_dword v0, v23, s[14:15] offset:776
	s_endpgm
	.section	.rodata,"a",@progbits
	.p2align	6, 0x0
	.amdhsa_kernel attn256_part_h
		.amdhsa_group_segment_fixed_size 256
		.amdhsa_private_segment_fixed_size 0
		.amdhsa_kernarg_size 52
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
		.amdhsa_next_free_vgpr 29
		.amdhsa_next_free_sgpr 20
		.amdhsa_accum_offset 32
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
	.size	attn256_part_h, .Lfunc_end0-attn256_part_h
                                        ; -- End function
	.section	.AMDGPU.csdata,"",@progbits
; Kernel info:
; codeLenInByte = 1216
; NumSgprs: 26
; NumVgprs: 29
; NumAgprs: 0
; TotalNumVgprs: 29
; ScratchSize: 0
; MemoryBound: 0
; FloatMode: 240
; IeeeMode: 1
; LDSByteSize: 256 bytes/workgroup (compile time only)
; SGPRBlocks: 3
; VGPRBlocks: 3
; NumSGPRsForWavesPerEU: 26
; NumVGPRsForWavesPerEU: 29
; AccumOffset: 32
; Occupancy: 8
; WaveLimiterHint : 1
; COMPUTE_PGM_RSRC2:SCRATCH_EN: 0
; COMPUTE_PGM_RSRC2:USER_SGPR: 2
; COMPUTE_PGM_RSRC2:TRAP_HANDLER: 0
; COMPUTE_PGM_RSRC2:TGID_X_EN: 1
; COMPUTE_PGM_RSRC2:TGID_Y_EN: 1
; COMPUTE_PGM_RSRC2:TGID_Z_EN: 0
; COMPUTE_PGM_RSRC2:TIDIG_COMP_CNT: 0
; COMPUTE_PGM_RSRC3_GFX90A:ACCUM_OFFSET: 7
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
        .type_name:      'ushort*'
        .value_kind:     global_buffer
      - .address_space:  global
        .offset:         24
        .size:           8
        .type_name:      'float*'
        .value_kind:     global_buffer
      - .address_space:  global
        .is_const:       true
        .is_volatile:    true
        .offset:         32
        .size:           8
        .type_name:      'uint*'
        .value_kind:     global_buffer
      - .offset:         40
        .size:           4
        .type_name:      uint
        .value_kind:     by_value
      - .offset:         44
        .size:           4
        .type_name:      uint
        .value_kind:     by_value
      - .offset:         48
        .size:           4
        .type_name:      uint
        .value_kind:     by_value
    .group_segment_fixed_size: 256
    .kernarg_segment_align: 8
    .kernarg_segment_size: 52
    .language:       OpenCL C
    .language_version:
      - 1
      - 2
    .max_flat_workgroup_size: 256
    .name:           attn256_part_h
    .private_segment_fixed_size: 0
    .sgpr_count:     26
    .sgpr_spill_count: 0
    .symbol:         attn256_part_h.kd
    .uniform_work_group_size: 1
    .uses_dynamic_stack: false
    .vgpr_count:     29
    .vgpr_spill_count: 0
    .wavefront_size: 64
amdhsa.target:   amdgcn-amd-amdhsa--gfx942
amdhsa.version:
  - 1
  - 2
...

	.end_amdgpu_metadata
