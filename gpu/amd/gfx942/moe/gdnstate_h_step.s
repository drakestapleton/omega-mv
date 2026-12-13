	.text
	.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
	.amdhsa_code_object_version 5
	.protected	gdnstate_h_step         ; -- Begin function gdnstate_h_step
	.globl	gdnstate_h_step
	.p2align	8
	.type	gdnstate_h_step,@function
gdnstate_h_step:                        ; @gdnstate_h_step
; %bb.0:
	s_load_dwordx2 s[20:21], s[0:1], 0x40
	s_load_dwordx16 s[4:19], s[0:1], 0x0
	v_mov_b32_e32 v3, 0
	v_lshl_add_u32 v2, s3, 7, v0
	s_waitcnt lgkmcnt(0)
	v_cvt_f32_u32_e32 v1, s20
	s_sub_i32 s0, 0, s20
	v_lshl_add_u64 v[4:5], v[2:3], 2, s[4:5]
	v_add_u32_e32 v2, 64, v2
	v_rcp_iflag_f32_e32 v1, v1
	v_lshl_add_u64 v[6:7], v[2:3], 2, s[4:5]
	v_mul_f32_e32 v1, 0x4f7ffffe, v1
	v_cvt_u32_f32_e32 v1, v1
	s_nop 0
	v_readfirstlane_b32 s1, v1
	s_mul_i32 s0, s0, s1
	s_mul_hi_u32 s0, s1, s0
	s_add_i32 s1, s1, s0
	s_mul_hi_u32 s0, s21, s1
	s_mul_i32 s1, s0, s20
	s_sub_i32 s1, s21, s1
	s_add_i32 s22, s0, 1
	s_sub_i32 s21, s1, s20
	s_cmp_ge_u32 s1, s20
	s_cselect_b32 s0, s22, s0
	s_cselect_b32 s1, s21, s1
	s_add_i32 s21, s0, 1
	s_cmp_ge_u32 s1, s20
	s_cselect_b32 s0, s21, s0
	s_add_i32 s1, s3, s20
	v_lshl_add_u32 v2, s1, 7, v0
	v_lshl_add_u64 v[8:9], v[2:3], 2, s[4:5]
	v_add_u32_e32 v2, 64, v2
	v_lshl_add_u64 v[10:11], v[2:3], 2, s[4:5]
	global_load_dword v1, v[4:5], off
	global_load_dword v2, v[6:7], off
	global_load_dword v12, v[8:9], off
	global_load_dword v13, v[10:11], off
	v_lshlrev_b32_e32 v8, 2, v0
	s_mul_i32 s0, s0, s3
	s_add_i32 s0, s0, s2
	s_mov_b32 s1, 0
	v_mov_b32_e32 v5, v3
	v_mov_b32_e32 v9, v3
	s_waitcnt vmcnt(2)
	ds_write2st64_b32 v8, v1, v2 offset0:2 offset1:3
	s_waitcnt vmcnt(0)
	ds_write2st64_b32 v8, v12, v13 offset1:1
	s_barrier
	global_load_dword v1, v3, s[18:19] sc0 sc1
	s_waitcnt vmcnt(0)
	v_lshl_add_u32 v2, s0, 7, v0
	v_add_u32_e32 v4, 64, v2
	v_lshl_add_u64 v[14:15], v[2:3], 2, s[6:7]
	v_lshl_add_u64 v[16:17], v[4:5], 2, s[6:7]
	v_readfirstlane_b32 s2, v1
	s_bitcmp0_b32 s2, 0
	s_cselect_b64 s[2:3], -1, 0
	s_and_b64 s[4:5], s[2:3], exec
	s_cselect_b32 s19, s9, s11
	s_cselect_b32 s18, s8, s10
	s_lshl_b64 s[4:5], s[0:1], 14
	s_lshl_b64 s[6:7], s[0:1], 16
	s_add_u32 s18, s18, s6
	s_addc_u32 s19, s19, s7
	s_lshl_b64 s[6:7], s[0:1], 2
	s_add_u32 s14, s14, s6
	s_addc_u32 s15, s15, s7
	s_add_u32 s6, s16, s6
	s_addc_u32 s7, s17, s7
	global_load_dword v6, v3, s[14:15] sc0 sc1
	s_waitcnt vmcnt(0)
	global_load_dword v10, v3, s[6:7] sc0 sc1
	s_waitcnt vmcnt(0)
	global_load_dword v12, v[14:15], off
	global_load_dword v13, v[16:17], off
	s_mov_b64 s[6:7], 0
	v_lshl_add_u64 v[8:9], s[18:19], 0, v[8:9]
	v_mov_b32_e32 v14, v3
	v_mov_b32_e32 v15, v3
	v_mov_b32_e32 v7, v6
.LBB0_1:                                ; =>This Inner Loop Header: Depth=1
	v_lshl_add_u64 v[16:17], v[8:9], 0, s[6:7]
	global_load_dword v18, v[16:17], off
	global_load_dword v19, v[16:17], off offset:256
	global_load_dword v20, v[16:17], off offset:512
	global_load_dword v21, v[16:17], off offset:768
	global_load_dword v22, v[16:17], off offset:1024
	global_load_dword v23, v[16:17], off offset:1280
	global_load_dword v24, v[16:17], off offset:1536
	global_load_dword v25, v[16:17], off offset:1792
	global_load_dword v26, v[16:17], off offset:2048
	global_load_dword v27, v[16:17], off offset:2304
	global_load_dword v28, v[16:17], off offset:2560
	global_load_dword v29, v[16:17], off offset:2816
	global_load_dword v30, v[16:17], off offset:3072
	global_load_dword v31, v[16:17], off offset:3328
	global_load_dword v32, v[16:17], off offset:3584
	global_load_dword v33, v[16:17], off offset:3840
	v_mov_b32_e32 v1, s1
	ds_read2_b32 v[16:17], v1 offset1:1
	ds_read2_b32 v[34:35], v1 offset0:2 offset1:3
	ds_read2_b32 v[36:37], v1 offset0:4 offset1:5
	ds_read2_b32 v[38:39], v1 offset0:6 offset1:7
	s_add_u32 s6, s6, 0x1000
	s_addc_u32 s7, s7, 0
	s_add_i32 s1, s1, 32
	s_cmp_eq_u32 s6, 0x10000
	s_waitcnt vmcnt(14)
	v_pk_mul_f32 v[18:19], v[6:7], v[18:19]
	s_waitcnt lgkmcnt(3)
	v_pk_fma_f32 v[14:15], v[18:19], v[16:17], v[14:15] op_sel_hi:[1,0,1]
	s_waitcnt vmcnt(12)
	v_pk_mul_f32 v[20:21], v[6:7], v[20:21]
	s_waitcnt vmcnt(10)
	v_pk_mul_f32 v[22:23], v[6:7], v[22:23]
	v_pk_fma_f32 v[14:15], v[20:21], v[16:17], v[14:15] op_sel:[0,1,0]
	s_waitcnt vmcnt(8)
	v_pk_mul_f32 v[24:25], v[6:7], v[24:25]
	s_waitcnt lgkmcnt(2)
	v_pk_fma_f32 v[14:15], v[22:23], v[34:35], v[14:15] op_sel_hi:[1,0,1]
	s_waitcnt vmcnt(6)
	v_pk_mul_f32 v[26:27], v[6:7], v[26:27]
	v_pk_fma_f32 v[14:15], v[24:25], v[34:35], v[14:15] op_sel:[0,1,0]
	s_waitcnt vmcnt(4)
	v_pk_mul_f32 v[28:29], v[6:7], v[28:29]
	s_waitcnt lgkmcnt(1)
	v_pk_fma_f32 v[14:15], v[26:27], v[36:37], v[14:15] op_sel_hi:[1,0,1]
	s_waitcnt vmcnt(2)
	v_pk_mul_f32 v[30:31], v[6:7], v[30:31]
	v_pk_fma_f32 v[14:15], v[28:29], v[36:37], v[14:15] op_sel:[0,1,0]
	s_waitcnt vmcnt(0)
	v_pk_mul_f32 v[32:33], v[6:7], v[32:33]
	s_waitcnt lgkmcnt(0)
	v_pk_fma_f32 v[14:15], v[30:31], v[38:39], v[14:15] op_sel_hi:[1,0,1]
	s_nop 0
	v_pk_fma_f32 v[14:15], v[32:33], v[38:39], v[14:15] op_sel:[0,1,0]
	s_cbranch_scc0 .LBB0_1
; %bb.2:
	s_and_b64 s[0:1], s[2:3], exec
	s_cselect_b32 s2, s11, s9
	s_cselect_b32 s3, s10, s8
	s_lshl_b64 s[0:1], s[4:5], 2
	s_add_u32 s0, s3, s0
	s_addc_u32 s1, s2, s1
	v_lshlrev_b32_e32 v0, 2, v0
	v_mov_b32_e32 v1, 0
	v_pk_add_f32 v[12:13], v[12:13], v[14:15] neg_lo:[0,1] neg_hi:[0,1]
	v_lshl_add_u64 v[16:17], s[0:1], 0, v[0:1]
	v_pk_mul_f32 v[10:11], v[10:11], v[12:13] op_sel_hi:[0,1]
	s_mov_b32 s2, 0
	s_mov_b64 s[0:1], 0
	v_mov_b32_e32 v0, v1
.LBB0_3:                                ; =>This Inner Loop Header: Depth=1
	v_lshl_add_u64 v[12:13], v[8:9], 0, s[0:1]
	global_load_dword v14, v[12:13], off
	global_load_dword v15, v[12:13], off offset:256
	v_mov_b32_e32 v26, s2
	ds_read2_b32 v[20:21], v26 offset1:1
	ds_read2_b32 v[22:23], v26 offset0:130 offset1:131
	ds_read2_b32 v[24:25], v26 offset0:128 offset1:129
	ds_read2_b32 v[26:27], v26 offset0:2 offset1:3
	v_lshl_add_u64 v[18:19], v[16:17], 0, s[0:1]
	s_waitcnt lgkmcnt(3)
	v_pk_mul_f32 v[28:29], v[10:11], v[20:21] op_sel_hi:[1,0]
	v_pk_mul_f32 v[20:21], v[10:11], v[20:21] op_sel:[0,1]
	s_add_u32 s0, s0, 0x800
	s_waitcnt lgkmcnt(0)
	v_pk_mul_f32 v[30:31], v[10:11], v[26:27] op_sel_hi:[1,0]
	s_addc_u32 s1, s1, 0
	s_add_i32 s2, s2, 16
	s_cmp_eq_u32 s0, 0x10000
	s_waitcnt vmcnt(0)
	v_pk_fma_f32 v[14:15], v[6:7], v[14:15], v[28:29]
	global_store_dword v[18:19], v14, off
	global_store_dword v[18:19], v15, off offset:256
	global_load_dword v28, v[12:13], off offset:512
	global_load_dword v29, v[12:13], off offset:768
	v_pk_fma_f32 v[0:1], v[14:15], v[24:25], v[0:1] op_sel_hi:[1,0,1]
	s_waitcnt vmcnt(0)
	v_pk_fma_f32 v[20:21], v[6:7], v[28:29], v[20:21]
	global_store_dword v[18:19], v20, off offset:512
	global_store_dword v[18:19], v21, off offset:768
	global_load_dword v28, v[12:13], off offset:1024
	global_load_dword v29, v[12:13], off offset:1280
	v_pk_fma_f32 v[0:1], v[20:21], v[24:25], v[0:1] op_sel:[0,1,0]
	s_waitcnt vmcnt(0)
	v_pk_fma_f32 v[28:29], v[6:7], v[28:29], v[30:31]
	global_store_dword v[18:19], v28, off offset:1024
	global_store_dword v[18:19], v29, off offset:1280
	global_load_dword v30, v[12:13], off offset:1536
	global_load_dword v31, v[12:13], off offset:1792
	v_pk_mul_f32 v[12:13], v[10:11], v[26:27] op_sel:[0,1]
	v_pk_fma_f32 v[0:1], v[28:29], v[22:23], v[0:1] op_sel_hi:[1,0,1]
	s_waitcnt vmcnt(0)
	v_pk_fma_f32 v[12:13], v[6:7], v[30:31], v[12:13]
	s_nop 0
	v_pk_fma_f32 v[0:1], v[12:13], v[22:23], v[0:1] op_sel:[0,1,0]
	global_store_dword v[18:19], v12, off offset:1536
	global_store_dword v[18:19], v13, off offset:1792
	s_cbranch_scc0 .LBB0_3
; %bb.4:
	v_lshl_add_u64 v[2:3], v[2:3], 2, s[12:13]
	global_store_dword v[2:3], v0, off
	v_lshl_add_u64 v[2:3], v[4:5], 2, s[12:13]
	global_store_dword v[2:3], v1, off
	s_endpgm
	.section	.rodata,"a",@progbits
	.p2align	6, 0x0
	.amdhsa_kernel gdnstate_h_step
		.amdhsa_group_segment_fixed_size 1024
		.amdhsa_private_segment_fixed_size 0
		.amdhsa_kernarg_size 72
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
		.amdhsa_next_free_vgpr 40
		.amdhsa_next_free_sgpr 23
		.amdhsa_accum_offset 40
		.amdhsa_reserve_vcc 0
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
	.size	gdnstate_h_step, .Lfunc_end0-gdnstate_h_step
                                        ; -- End function
	.section	.AMDGPU.csdata,"",@progbits
; Kernel info:
; codeLenInByte = 1236
; NumSgprs: 29
; NumVgprs: 40
; NumAgprs: 0
; TotalNumVgprs: 40
; ScratchSize: 0
; MemoryBound: 0
; FloatMode: 240
; IeeeMode: 1
; LDSByteSize: 1024 bytes/workgroup (compile time only)
; SGPRBlocks: 3
; VGPRBlocks: 4
; NumSGPRsForWavesPerEU: 29
; NumVGPRsForWavesPerEU: 40
; AccumOffset: 40
; Occupancy: 8
; WaveLimiterHint : 1
; COMPUTE_PGM_RSRC2:SCRATCH_EN: 0
; COMPUTE_PGM_RSRC2:USER_SGPR: 2
; COMPUTE_PGM_RSRC2:TRAP_HANDLER: 0
; COMPUTE_PGM_RSRC2:TGID_X_EN: 1
; COMPUTE_PGM_RSRC2:TGID_Y_EN: 1
; COMPUTE_PGM_RSRC2:TGID_Z_EN: 0
; COMPUTE_PGM_RSRC2:TIDIG_COMP_CNT: 0
; COMPUTE_PGM_RSRC3_GFX90A:ACCUM_OFFSET: 9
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
        .offset:         16
        .size:           8
        .type_name:      'float*'
        .value_kind:     global_buffer
      - .address_space:  global
        .offset:         24
        .size:           8
        .type_name:      'float*'
        .value_kind:     global_buffer
      - .address_space:  global
        .offset:         32
        .size:           8
        .type_name:      'float*'
        .value_kind:     global_buffer
      - .address_space:  global
        .is_const:       true
        .is_volatile:    true
        .offset:         40
        .size:           8
        .type_name:      'float*'
        .value_kind:     global_buffer
      - .address_space:  global
        .is_const:       true
        .is_volatile:    true
        .offset:         48
        .size:           8
        .type_name:      'float*'
        .value_kind:     global_buffer
      - .address_space:  global
        .is_const:       true
        .is_volatile:    true
        .offset:         56
        .size:           8
        .type_name:      'uint*'
        .value_kind:     global_buffer
      - .offset:         64
        .size:           4
        .type_name:      uint
        .value_kind:     by_value
      - .offset:         68
        .size:           4
        .type_name:      uint
        .value_kind:     by_value
    .group_segment_fixed_size: 1024
    .kernarg_segment_align: 8
    .kernarg_segment_size: 72
    .language:       OpenCL C
    .language_version:
      - 1
      - 2
    .max_flat_workgroup_size: 256
    .name:           gdnstate_h_step
    .private_segment_fixed_size: 0
    .sgpr_count:     29
    .sgpr_spill_count: 0
    .symbol:         gdnstate_h_step.kd
    .uniform_work_group_size: 1
    .uses_dynamic_stack: false
    .vgpr_count:     40
    .vgpr_spill_count: 0
    .wavefront_size: 64
amdhsa.target:   amdgcn-amd-amdhsa--gfx942
amdhsa.version:
  - 1
  - 2
...

	.end_amdgpu_metadata
