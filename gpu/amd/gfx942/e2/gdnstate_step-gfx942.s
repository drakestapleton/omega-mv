// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// LLVM18 independent encoding oracle only.
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text
.globl gdnstate_step
.p2align 8
.type gdnstate_step,@function
gdnstate_step:
  s_load_dwordx4 s[4:7], s[0:1], 0
  s_load_dwordx4 s[8:11], s[0:1], 16
  s_load_dwordx4 s[12:15], s[0:1], 32
  s_load_dwordx2 s[16:17], s[0:1], 48
  s_waitcnt lgkmcnt(0)
  s_load_dwordx2 s[18:19], s[0:1], 56
  s_waitcnt lgkmcnt(0)
  v_mov_b32 v30, s18
  v_mov_b32 v31, s19
  global_load_dword v29, v[30:31], off
  s_waitcnt vmcnt(0)
  v_readfirstlane_b32 s18, v29
  s_nop 1
  s_lshl_b32 s28, s18, 31
  s_lshr_b32 s28, s28, 31
  s_sub_u32 s28, s28, 1
  s_cbranch_scc1 .L901
  s_mov_b32 s18, s8
  s_mov_b32 s19, s9
  s_mov_b32 s8, s10
  s_mov_b32 s9, s11
  s_mov_b32 s10, s18
  s_mov_b32 s11, s19
.L901:
  s_sub_u32 s28, s2, 3
  s_cbranch_scc0 .L99
  s_sub_u32 s28, s3, 16
  s_cbranch_scc0 .L99
  s_mul_i32 s28, s3, 3
  s_add_u32 s28, s28, s2
  v_and_b32 v0, 0x3ff, v0
  v_lshlrev_b32 v1, 2, v0
  s_lshl_b32 s29, s28, 16
  v_add_u32 v2, s29, v1
  v_mov_b32 v3, 0
  v_mov_b32 v4, v2
  v_mov_b32 v5, 0
  v_mov_b32 v27, s9
  v_add_co_u32 v2, vcc, s8, v2
  v_addc_co_u32 v3, vcc, v27, v3, vcc
  v_mov_b32 v27, s11
  v_add_co_u32 v4, vcc, s10, v4
  v_addc_co_u32 v5, vcc, v27, v5, vcc
  v_mov_b32 v30, v4
  v_mov_b32 v31, v5
  s_lshl_b32 s29, s3, 9
  v_mov_b32 v6, s29
  v_mov_b32 v7, 0
  v_mov_b32 v8, v6
  v_mov_b32 v9, 0
  v_mov_b32 v27, s5
  v_add_co_u32 v6, vcc, s4, v6
  v_addc_co_u32 v7, vcc, v27, v7, vcc
  v_add_co_u32 v6, vcc, 0x2000, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mov_b32 v27, s5
  v_add_co_u32 v8, vcc, s4, v8
  v_addc_co_u32 v9, vcc, v27, v9, vcc
  s_lshl_b32 s29, s28, 9
  v_add_u32 v10, s29, v1
  v_mov_b32 v11, 0
  v_mov_b32 v12, v10
  v_mov_b32 v13, 0
  v_mov_b32 v27, s7
  v_add_co_u32 v10, vcc, s6, v10
  v_addc_co_u32 v11, vcc, v27, v11, vcc
  v_mov_b32 v27, s13
  v_add_co_u32 v12, vcc, s12, v12
  v_addc_co_u32 v13, vcc, v27, v13, vcc
  s_lshl_b32 s29, s28, 2
  v_mov_b32 v14, s29
  v_mov_b32 v15, 0
  v_mov_b32 v27, s15
  v_add_co_u32 v14, vcc, s14, v14
  v_addc_co_u32 v15, vcc, v27, v15, vcc
  global_load_dword v20, v[14:15], off
  v_mov_b32 v14, s29
  v_mov_b32 v15, 0
  v_mov_b32 v27, s17
  v_add_co_u32 v14, vcc, s16, v14
  v_addc_co_u32 v15, vcc, v27, v15, vcc
  global_load_dword v21, v[14:15], off
  global_load_dword v18, v[10:11], off
  global_load_dword v19, v[10:11], off offset:256
  s_waitcnt vmcnt(0)
  v_mov_b32 v22, 0
  v_mov_b32 v23, 0
  global_load_dword v32, v[2:3], off
  global_load_dword v33, v[2:3], off offset:256
  global_load_dword v34, v[6:7], off
  global_load_dword v35, v[2:3], off offset:512
  global_load_dword v36, v[2:3], off offset:768
  global_load_dword v37, v[6:7], off offset:4
  global_load_dword v38, v[2:3], off offset:1024
  global_load_dword v39, v[2:3], off offset:1280
  global_load_dword v40, v[6:7], off offset:8
  global_load_dword v41, v[2:3], off offset:1536
  global_load_dword v42, v[2:3], off offset:1792
  global_load_dword v43, v[6:7], off offset:12
  global_load_dword v44, v[2:3], off offset:2048
  global_load_dword v45, v[2:3], off offset:2304
  global_load_dword v46, v[6:7], off offset:16
  global_load_dword v47, v[2:3], off offset:2560
  global_load_dword v48, v[2:3], off offset:2816
  global_load_dword v49, v[6:7], off offset:20
  global_load_dword v50, v[2:3], off offset:3072
  global_load_dword v51, v[2:3], off offset:3328
  global_load_dword v52, v[6:7], off offset:24
  global_load_dword v53, v[2:3], off offset:3584
  global_load_dword v54, v[2:3], off offset:3840
  global_load_dword v55, v[6:7], off offset:28
  v_add_co_u32 v2, vcc, 0x1000, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  s_waitcnt vmcnt(0)
  global_load_dword v56, v[2:3], off
  global_load_dword v57, v[2:3], off offset:256
  global_load_dword v58, v[6:7], off
  global_load_dword v59, v[2:3], off offset:512
  global_load_dword v60, v[2:3], off offset:768
  global_load_dword v61, v[6:7], off offset:4
  global_load_dword v62, v[2:3], off offset:1024
  global_load_dword v63, v[2:3], off offset:1280
  global_load_dword v64, v[6:7], off offset:8
  global_load_dword v65, v[2:3], off offset:1536
  global_load_dword v66, v[2:3], off offset:1792
  global_load_dword v67, v[6:7], off offset:12
  global_load_dword v68, v[2:3], off offset:2048
  global_load_dword v69, v[2:3], off offset:2304
  global_load_dword v70, v[6:7], off offset:16
  global_load_dword v71, v[2:3], off offset:2560
  global_load_dword v72, v[2:3], off offset:2816
  global_load_dword v73, v[6:7], off offset:20
  global_load_dword v74, v[2:3], off offset:3072
  global_load_dword v75, v[2:3], off offset:3328
  global_load_dword v76, v[6:7], off offset:24
  global_load_dword v77, v[2:3], off offset:3584
  global_load_dword v78, v[2:3], off offset:3840
  global_load_dword v79, v[6:7], off offset:28
  v_add_co_u32 v2, vcc, 0x1000, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mul_f32 v32, v20, v32
  v_mul_f32 v33, v20, v33
  v_mul_f32 v26, v34, v32
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v34, v33
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v32, off
  global_store_dword v[4:5], v33, off offset:256
  v_mul_f32 v35, v20, v35
  v_mul_f32 v36, v20, v36
  v_mul_f32 v26, v37, v35
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v37, v36
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v35, off offset:512
  global_store_dword v[4:5], v36, off offset:768
  v_mul_f32 v38, v20, v38
  v_mul_f32 v39, v20, v39
  v_mul_f32 v26, v40, v38
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v40, v39
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v38, off offset:1024
  global_store_dword v[4:5], v39, off offset:1280
  v_mul_f32 v41, v20, v41
  v_mul_f32 v42, v20, v42
  v_mul_f32 v26, v43, v41
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v43, v42
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v41, off offset:1536
  global_store_dword v[4:5], v42, off offset:1792
  v_mul_f32 v44, v20, v44
  v_mul_f32 v45, v20, v45
  v_mul_f32 v26, v46, v44
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v46, v45
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v44, off offset:2048
  global_store_dword v[4:5], v45, off offset:2304
  v_mul_f32 v47, v20, v47
  v_mul_f32 v48, v20, v48
  v_mul_f32 v26, v49, v47
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v49, v48
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v47, off offset:2560
  global_store_dword v[4:5], v48, off offset:2816
  v_mul_f32 v50, v20, v50
  v_mul_f32 v51, v20, v51
  v_mul_f32 v26, v52, v50
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v52, v51
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v50, off offset:3072
  global_store_dword v[4:5], v51, off offset:3328
  v_mul_f32 v53, v20, v53
  v_mul_f32 v54, v20, v54
  v_mul_f32 v26, v55, v53
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v55, v54
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v53, off offset:3584
  global_store_dword v[4:5], v54, off offset:3840
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v32, v[2:3], off
  global_load_dword v33, v[2:3], off offset:256
  global_load_dword v34, v[6:7], off
  global_load_dword v35, v[2:3], off offset:512
  global_load_dword v36, v[2:3], off offset:768
  global_load_dword v37, v[6:7], off offset:4
  global_load_dword v38, v[2:3], off offset:1024
  global_load_dword v39, v[2:3], off offset:1280
  global_load_dword v40, v[6:7], off offset:8
  global_load_dword v41, v[2:3], off offset:1536
  global_load_dword v42, v[2:3], off offset:1792
  global_load_dword v43, v[6:7], off offset:12
  global_load_dword v44, v[2:3], off offset:2048
  global_load_dword v45, v[2:3], off offset:2304
  global_load_dword v46, v[6:7], off offset:16
  global_load_dword v47, v[2:3], off offset:2560
  global_load_dword v48, v[2:3], off offset:2816
  global_load_dword v49, v[6:7], off offset:20
  global_load_dword v50, v[2:3], off offset:3072
  global_load_dword v51, v[2:3], off offset:3328
  global_load_dword v52, v[6:7], off offset:24
  global_load_dword v53, v[2:3], off offset:3584
  global_load_dword v54, v[2:3], off offset:3840
  global_load_dword v55, v[6:7], off offset:28
  v_add_co_u32 v2, vcc, 0x1000, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  s_waitcnt vmcnt(24)
  v_mul_f32 v56, v20, v56
  v_mul_f32 v57, v20, v57
  v_mul_f32 v26, v58, v56
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v58, v57
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v56, off
  global_store_dword v[4:5], v57, off offset:256
  v_mul_f32 v59, v20, v59
  v_mul_f32 v60, v20, v60
  v_mul_f32 v26, v61, v59
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v61, v60
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v59, off offset:512
  global_store_dword v[4:5], v60, off offset:768
  v_mul_f32 v62, v20, v62
  v_mul_f32 v63, v20, v63
  v_mul_f32 v26, v64, v62
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v64, v63
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v62, off offset:1024
  global_store_dword v[4:5], v63, off offset:1280
  v_mul_f32 v65, v20, v65
  v_mul_f32 v66, v20, v66
  v_mul_f32 v26, v67, v65
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v67, v66
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v65, off offset:1536
  global_store_dword v[4:5], v66, off offset:1792
  v_mul_f32 v68, v20, v68
  v_mul_f32 v69, v20, v69
  v_mul_f32 v26, v70, v68
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v70, v69
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v68, off offset:2048
  global_store_dword v[4:5], v69, off offset:2304
  v_mul_f32 v71, v20, v71
  v_mul_f32 v72, v20, v72
  v_mul_f32 v26, v73, v71
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v73, v72
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v71, off offset:2560
  global_store_dword v[4:5], v72, off offset:2816
  v_mul_f32 v74, v20, v74
  v_mul_f32 v75, v20, v75
  v_mul_f32 v26, v76, v74
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v76, v75
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v74, off offset:3072
  global_store_dword v[4:5], v75, off offset:3328
  v_mul_f32 v77, v20, v77
  v_mul_f32 v78, v20, v78
  v_mul_f32 v26, v79, v77
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v79, v78
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v77, off offset:3584
  global_store_dword v[4:5], v78, off offset:3840
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v56, v[2:3], off
  global_load_dword v57, v[2:3], off offset:256
  global_load_dword v58, v[6:7], off
  global_load_dword v59, v[2:3], off offset:512
  global_load_dword v60, v[2:3], off offset:768
  global_load_dword v61, v[6:7], off offset:4
  global_load_dword v62, v[2:3], off offset:1024
  global_load_dword v63, v[2:3], off offset:1280
  global_load_dword v64, v[6:7], off offset:8
  global_load_dword v65, v[2:3], off offset:1536
  global_load_dword v66, v[2:3], off offset:1792
  global_load_dword v67, v[6:7], off offset:12
  global_load_dword v68, v[2:3], off offset:2048
  global_load_dword v69, v[2:3], off offset:2304
  global_load_dword v70, v[6:7], off offset:16
  global_load_dword v71, v[2:3], off offset:2560
  global_load_dword v72, v[2:3], off offset:2816
  global_load_dword v73, v[6:7], off offset:20
  global_load_dword v74, v[2:3], off offset:3072
  global_load_dword v75, v[2:3], off offset:3328
  global_load_dword v76, v[6:7], off offset:24
  global_load_dword v77, v[2:3], off offset:3584
  global_load_dword v78, v[2:3], off offset:3840
  global_load_dword v79, v[6:7], off offset:28
  v_add_co_u32 v2, vcc, 0x1000, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  s_waitcnt vmcnt(24)
  v_mul_f32 v32, v20, v32
  v_mul_f32 v33, v20, v33
  v_mul_f32 v26, v34, v32
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v34, v33
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v32, off
  global_store_dword v[4:5], v33, off offset:256
  v_mul_f32 v35, v20, v35
  v_mul_f32 v36, v20, v36
  v_mul_f32 v26, v37, v35
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v37, v36
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v35, off offset:512
  global_store_dword v[4:5], v36, off offset:768
  v_mul_f32 v38, v20, v38
  v_mul_f32 v39, v20, v39
  v_mul_f32 v26, v40, v38
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v40, v39
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v38, off offset:1024
  global_store_dword v[4:5], v39, off offset:1280
  v_mul_f32 v41, v20, v41
  v_mul_f32 v42, v20, v42
  v_mul_f32 v26, v43, v41
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v43, v42
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v41, off offset:1536
  global_store_dword v[4:5], v42, off offset:1792
  v_mul_f32 v44, v20, v44
  v_mul_f32 v45, v20, v45
  v_mul_f32 v26, v46, v44
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v46, v45
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v44, off offset:2048
  global_store_dword v[4:5], v45, off offset:2304
  v_mul_f32 v47, v20, v47
  v_mul_f32 v48, v20, v48
  v_mul_f32 v26, v49, v47
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v49, v48
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v47, off offset:2560
  global_store_dword v[4:5], v48, off offset:2816
  v_mul_f32 v50, v20, v50
  v_mul_f32 v51, v20, v51
  v_mul_f32 v26, v52, v50
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v52, v51
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v50, off offset:3072
  global_store_dword v[4:5], v51, off offset:3328
  v_mul_f32 v53, v20, v53
  v_mul_f32 v54, v20, v54
  v_mul_f32 v26, v55, v53
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v55, v54
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v53, off offset:3584
  global_store_dword v[4:5], v54, off offset:3840
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v32, v[2:3], off
  global_load_dword v33, v[2:3], off offset:256
  global_load_dword v34, v[6:7], off
  global_load_dword v35, v[2:3], off offset:512
  global_load_dword v36, v[2:3], off offset:768
  global_load_dword v37, v[6:7], off offset:4
  global_load_dword v38, v[2:3], off offset:1024
  global_load_dword v39, v[2:3], off offset:1280
  global_load_dword v40, v[6:7], off offset:8
  global_load_dword v41, v[2:3], off offset:1536
  global_load_dword v42, v[2:3], off offset:1792
  global_load_dword v43, v[6:7], off offset:12
  global_load_dword v44, v[2:3], off offset:2048
  global_load_dword v45, v[2:3], off offset:2304
  global_load_dword v46, v[6:7], off offset:16
  global_load_dword v47, v[2:3], off offset:2560
  global_load_dword v48, v[2:3], off offset:2816
  global_load_dword v49, v[6:7], off offset:20
  global_load_dword v50, v[2:3], off offset:3072
  global_load_dword v51, v[2:3], off offset:3328
  global_load_dword v52, v[6:7], off offset:24
  global_load_dword v53, v[2:3], off offset:3584
  global_load_dword v54, v[2:3], off offset:3840
  global_load_dword v55, v[6:7], off offset:28
  v_add_co_u32 v2, vcc, 0x1000, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  s_waitcnt vmcnt(24)
  v_mul_f32 v56, v20, v56
  v_mul_f32 v57, v20, v57
  v_mul_f32 v26, v58, v56
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v58, v57
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v56, off
  global_store_dword v[4:5], v57, off offset:256
  v_mul_f32 v59, v20, v59
  v_mul_f32 v60, v20, v60
  v_mul_f32 v26, v61, v59
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v61, v60
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v59, off offset:512
  global_store_dword v[4:5], v60, off offset:768
  v_mul_f32 v62, v20, v62
  v_mul_f32 v63, v20, v63
  v_mul_f32 v26, v64, v62
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v64, v63
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v62, off offset:1024
  global_store_dword v[4:5], v63, off offset:1280
  v_mul_f32 v65, v20, v65
  v_mul_f32 v66, v20, v66
  v_mul_f32 v26, v67, v65
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v67, v66
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v65, off offset:1536
  global_store_dword v[4:5], v66, off offset:1792
  v_mul_f32 v68, v20, v68
  v_mul_f32 v69, v20, v69
  v_mul_f32 v26, v70, v68
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v70, v69
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v68, off offset:2048
  global_store_dword v[4:5], v69, off offset:2304
  v_mul_f32 v71, v20, v71
  v_mul_f32 v72, v20, v72
  v_mul_f32 v26, v73, v71
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v73, v72
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v71, off offset:2560
  global_store_dword v[4:5], v72, off offset:2816
  v_mul_f32 v74, v20, v74
  v_mul_f32 v75, v20, v75
  v_mul_f32 v26, v76, v74
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v76, v75
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v74, off offset:3072
  global_store_dword v[4:5], v75, off offset:3328
  v_mul_f32 v77, v20, v77
  v_mul_f32 v78, v20, v78
  v_mul_f32 v26, v79, v77
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v79, v78
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v77, off offset:3584
  global_store_dword v[4:5], v78, off offset:3840
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v56, v[2:3], off
  global_load_dword v57, v[2:3], off offset:256
  global_load_dword v58, v[6:7], off
  global_load_dword v59, v[2:3], off offset:512
  global_load_dword v60, v[2:3], off offset:768
  global_load_dword v61, v[6:7], off offset:4
  global_load_dword v62, v[2:3], off offset:1024
  global_load_dword v63, v[2:3], off offset:1280
  global_load_dword v64, v[6:7], off offset:8
  global_load_dword v65, v[2:3], off offset:1536
  global_load_dword v66, v[2:3], off offset:1792
  global_load_dword v67, v[6:7], off offset:12
  global_load_dword v68, v[2:3], off offset:2048
  global_load_dword v69, v[2:3], off offset:2304
  global_load_dword v70, v[6:7], off offset:16
  global_load_dword v71, v[2:3], off offset:2560
  global_load_dword v72, v[2:3], off offset:2816
  global_load_dword v73, v[6:7], off offset:20
  global_load_dword v74, v[2:3], off offset:3072
  global_load_dword v75, v[2:3], off offset:3328
  global_load_dword v76, v[6:7], off offset:24
  global_load_dword v77, v[2:3], off offset:3584
  global_load_dword v78, v[2:3], off offset:3840
  global_load_dword v79, v[6:7], off offset:28
  v_add_co_u32 v2, vcc, 0x1000, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  s_waitcnt vmcnt(24)
  v_mul_f32 v32, v20, v32
  v_mul_f32 v33, v20, v33
  v_mul_f32 v26, v34, v32
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v34, v33
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v32, off
  global_store_dword v[4:5], v33, off offset:256
  v_mul_f32 v35, v20, v35
  v_mul_f32 v36, v20, v36
  v_mul_f32 v26, v37, v35
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v37, v36
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v35, off offset:512
  global_store_dword v[4:5], v36, off offset:768
  v_mul_f32 v38, v20, v38
  v_mul_f32 v39, v20, v39
  v_mul_f32 v26, v40, v38
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v40, v39
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v38, off offset:1024
  global_store_dword v[4:5], v39, off offset:1280
  v_mul_f32 v41, v20, v41
  v_mul_f32 v42, v20, v42
  v_mul_f32 v26, v43, v41
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v43, v42
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v41, off offset:1536
  global_store_dword v[4:5], v42, off offset:1792
  v_mul_f32 v44, v20, v44
  v_mul_f32 v45, v20, v45
  v_mul_f32 v26, v46, v44
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v46, v45
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v44, off offset:2048
  global_store_dword v[4:5], v45, off offset:2304
  v_mul_f32 v47, v20, v47
  v_mul_f32 v48, v20, v48
  v_mul_f32 v26, v49, v47
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v49, v48
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v47, off offset:2560
  global_store_dword v[4:5], v48, off offset:2816
  v_mul_f32 v50, v20, v50
  v_mul_f32 v51, v20, v51
  v_mul_f32 v26, v52, v50
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v52, v51
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v50, off offset:3072
  global_store_dword v[4:5], v51, off offset:3328
  v_mul_f32 v53, v20, v53
  v_mul_f32 v54, v20, v54
  v_mul_f32 v26, v55, v53
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v55, v54
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v53, off offset:3584
  global_store_dword v[4:5], v54, off offset:3840
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v32, v[2:3], off
  global_load_dword v33, v[2:3], off offset:256
  global_load_dword v34, v[6:7], off
  global_load_dword v35, v[2:3], off offset:512
  global_load_dword v36, v[2:3], off offset:768
  global_load_dword v37, v[6:7], off offset:4
  global_load_dword v38, v[2:3], off offset:1024
  global_load_dword v39, v[2:3], off offset:1280
  global_load_dword v40, v[6:7], off offset:8
  global_load_dword v41, v[2:3], off offset:1536
  global_load_dword v42, v[2:3], off offset:1792
  global_load_dword v43, v[6:7], off offset:12
  global_load_dword v44, v[2:3], off offset:2048
  global_load_dword v45, v[2:3], off offset:2304
  global_load_dword v46, v[6:7], off offset:16
  global_load_dword v47, v[2:3], off offset:2560
  global_load_dword v48, v[2:3], off offset:2816
  global_load_dword v49, v[6:7], off offset:20
  global_load_dword v50, v[2:3], off offset:3072
  global_load_dword v51, v[2:3], off offset:3328
  global_load_dword v52, v[6:7], off offset:24
  global_load_dword v53, v[2:3], off offset:3584
  global_load_dword v54, v[2:3], off offset:3840
  global_load_dword v55, v[6:7], off offset:28
  v_add_co_u32 v2, vcc, 0x1000, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  s_waitcnt vmcnt(24)
  v_mul_f32 v56, v20, v56
  v_mul_f32 v57, v20, v57
  v_mul_f32 v26, v58, v56
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v58, v57
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v56, off
  global_store_dword v[4:5], v57, off offset:256
  v_mul_f32 v59, v20, v59
  v_mul_f32 v60, v20, v60
  v_mul_f32 v26, v61, v59
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v61, v60
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v59, off offset:512
  global_store_dword v[4:5], v60, off offset:768
  v_mul_f32 v62, v20, v62
  v_mul_f32 v63, v20, v63
  v_mul_f32 v26, v64, v62
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v64, v63
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v62, off offset:1024
  global_store_dword v[4:5], v63, off offset:1280
  v_mul_f32 v65, v20, v65
  v_mul_f32 v66, v20, v66
  v_mul_f32 v26, v67, v65
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v67, v66
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v65, off offset:1536
  global_store_dword v[4:5], v66, off offset:1792
  v_mul_f32 v68, v20, v68
  v_mul_f32 v69, v20, v69
  v_mul_f32 v26, v70, v68
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v70, v69
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v68, off offset:2048
  global_store_dword v[4:5], v69, off offset:2304
  v_mul_f32 v71, v20, v71
  v_mul_f32 v72, v20, v72
  v_mul_f32 v26, v73, v71
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v73, v72
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v71, off offset:2560
  global_store_dword v[4:5], v72, off offset:2816
  v_mul_f32 v74, v20, v74
  v_mul_f32 v75, v20, v75
  v_mul_f32 v26, v76, v74
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v76, v75
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v74, off offset:3072
  global_store_dword v[4:5], v75, off offset:3328
  v_mul_f32 v77, v20, v77
  v_mul_f32 v78, v20, v78
  v_mul_f32 v26, v79, v77
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v79, v78
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v77, off offset:3584
  global_store_dword v[4:5], v78, off offset:3840
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v56, v[2:3], off
  global_load_dword v57, v[2:3], off offset:256
  global_load_dword v58, v[6:7], off
  global_load_dword v59, v[2:3], off offset:512
  global_load_dword v60, v[2:3], off offset:768
  global_load_dword v61, v[6:7], off offset:4
  global_load_dword v62, v[2:3], off offset:1024
  global_load_dword v63, v[2:3], off offset:1280
  global_load_dword v64, v[6:7], off offset:8
  global_load_dword v65, v[2:3], off offset:1536
  global_load_dword v66, v[2:3], off offset:1792
  global_load_dword v67, v[6:7], off offset:12
  global_load_dword v68, v[2:3], off offset:2048
  global_load_dword v69, v[2:3], off offset:2304
  global_load_dword v70, v[6:7], off offset:16
  global_load_dword v71, v[2:3], off offset:2560
  global_load_dword v72, v[2:3], off offset:2816
  global_load_dword v73, v[6:7], off offset:20
  global_load_dword v74, v[2:3], off offset:3072
  global_load_dword v75, v[2:3], off offset:3328
  global_load_dword v76, v[6:7], off offset:24
  global_load_dword v77, v[2:3], off offset:3584
  global_load_dword v78, v[2:3], off offset:3840
  global_load_dword v79, v[6:7], off offset:28
  v_add_co_u32 v2, vcc, 0x1000, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  s_waitcnt vmcnt(24)
  v_mul_f32 v32, v20, v32
  v_mul_f32 v33, v20, v33
  v_mul_f32 v26, v34, v32
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v34, v33
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v32, off
  global_store_dword v[4:5], v33, off offset:256
  v_mul_f32 v35, v20, v35
  v_mul_f32 v36, v20, v36
  v_mul_f32 v26, v37, v35
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v37, v36
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v35, off offset:512
  global_store_dword v[4:5], v36, off offset:768
  v_mul_f32 v38, v20, v38
  v_mul_f32 v39, v20, v39
  v_mul_f32 v26, v40, v38
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v40, v39
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v38, off offset:1024
  global_store_dword v[4:5], v39, off offset:1280
  v_mul_f32 v41, v20, v41
  v_mul_f32 v42, v20, v42
  v_mul_f32 v26, v43, v41
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v43, v42
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v41, off offset:1536
  global_store_dword v[4:5], v42, off offset:1792
  v_mul_f32 v44, v20, v44
  v_mul_f32 v45, v20, v45
  v_mul_f32 v26, v46, v44
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v46, v45
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v44, off offset:2048
  global_store_dword v[4:5], v45, off offset:2304
  v_mul_f32 v47, v20, v47
  v_mul_f32 v48, v20, v48
  v_mul_f32 v26, v49, v47
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v49, v48
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v47, off offset:2560
  global_store_dword v[4:5], v48, off offset:2816
  v_mul_f32 v50, v20, v50
  v_mul_f32 v51, v20, v51
  v_mul_f32 v26, v52, v50
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v52, v51
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v50, off offset:3072
  global_store_dword v[4:5], v51, off offset:3328
  v_mul_f32 v53, v20, v53
  v_mul_f32 v54, v20, v54
  v_mul_f32 v26, v55, v53
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v55, v54
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v53, off offset:3584
  global_store_dword v[4:5], v54, off offset:3840
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v32, v[2:3], off
  global_load_dword v33, v[2:3], off offset:256
  global_load_dword v34, v[6:7], off
  global_load_dword v35, v[2:3], off offset:512
  global_load_dword v36, v[2:3], off offset:768
  global_load_dword v37, v[6:7], off offset:4
  global_load_dword v38, v[2:3], off offset:1024
  global_load_dword v39, v[2:3], off offset:1280
  global_load_dword v40, v[6:7], off offset:8
  global_load_dword v41, v[2:3], off offset:1536
  global_load_dword v42, v[2:3], off offset:1792
  global_load_dword v43, v[6:7], off offset:12
  global_load_dword v44, v[2:3], off offset:2048
  global_load_dword v45, v[2:3], off offset:2304
  global_load_dword v46, v[6:7], off offset:16
  global_load_dword v47, v[2:3], off offset:2560
  global_load_dword v48, v[2:3], off offset:2816
  global_load_dword v49, v[6:7], off offset:20
  global_load_dword v50, v[2:3], off offset:3072
  global_load_dword v51, v[2:3], off offset:3328
  global_load_dword v52, v[6:7], off offset:24
  global_load_dword v53, v[2:3], off offset:3584
  global_load_dword v54, v[2:3], off offset:3840
  global_load_dword v55, v[6:7], off offset:28
  v_add_co_u32 v2, vcc, 0x1000, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  s_waitcnt vmcnt(24)
  v_mul_f32 v56, v20, v56
  v_mul_f32 v57, v20, v57
  v_mul_f32 v26, v58, v56
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v58, v57
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v56, off
  global_store_dword v[4:5], v57, off offset:256
  v_mul_f32 v59, v20, v59
  v_mul_f32 v60, v20, v60
  v_mul_f32 v26, v61, v59
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v61, v60
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v59, off offset:512
  global_store_dword v[4:5], v60, off offset:768
  v_mul_f32 v62, v20, v62
  v_mul_f32 v63, v20, v63
  v_mul_f32 v26, v64, v62
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v64, v63
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v62, off offset:1024
  global_store_dword v[4:5], v63, off offset:1280
  v_mul_f32 v65, v20, v65
  v_mul_f32 v66, v20, v66
  v_mul_f32 v26, v67, v65
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v67, v66
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v65, off offset:1536
  global_store_dword v[4:5], v66, off offset:1792
  v_mul_f32 v68, v20, v68
  v_mul_f32 v69, v20, v69
  v_mul_f32 v26, v70, v68
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v70, v69
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v68, off offset:2048
  global_store_dword v[4:5], v69, off offset:2304
  v_mul_f32 v71, v20, v71
  v_mul_f32 v72, v20, v72
  v_mul_f32 v26, v73, v71
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v73, v72
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v71, off offset:2560
  global_store_dword v[4:5], v72, off offset:2816
  v_mul_f32 v74, v20, v74
  v_mul_f32 v75, v20, v75
  v_mul_f32 v26, v76, v74
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v76, v75
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v74, off offset:3072
  global_store_dword v[4:5], v75, off offset:3328
  v_mul_f32 v77, v20, v77
  v_mul_f32 v78, v20, v78
  v_mul_f32 v26, v79, v77
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v79, v78
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v77, off offset:3584
  global_store_dword v[4:5], v78, off offset:3840
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v56, v[2:3], off
  global_load_dword v57, v[2:3], off offset:256
  global_load_dword v58, v[6:7], off
  global_load_dword v59, v[2:3], off offset:512
  global_load_dword v60, v[2:3], off offset:768
  global_load_dword v61, v[6:7], off offset:4
  global_load_dword v62, v[2:3], off offset:1024
  global_load_dword v63, v[2:3], off offset:1280
  global_load_dword v64, v[6:7], off offset:8
  global_load_dword v65, v[2:3], off offset:1536
  global_load_dword v66, v[2:3], off offset:1792
  global_load_dword v67, v[6:7], off offset:12
  global_load_dword v68, v[2:3], off offset:2048
  global_load_dword v69, v[2:3], off offset:2304
  global_load_dword v70, v[6:7], off offset:16
  global_load_dword v71, v[2:3], off offset:2560
  global_load_dword v72, v[2:3], off offset:2816
  global_load_dword v73, v[6:7], off offset:20
  global_load_dword v74, v[2:3], off offset:3072
  global_load_dword v75, v[2:3], off offset:3328
  global_load_dword v76, v[6:7], off offset:24
  global_load_dword v77, v[2:3], off offset:3584
  global_load_dword v78, v[2:3], off offset:3840
  global_load_dword v79, v[6:7], off offset:28
  v_add_co_u32 v2, vcc, 0x1000, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  s_waitcnt vmcnt(24)
  v_mul_f32 v32, v20, v32
  v_mul_f32 v33, v20, v33
  v_mul_f32 v26, v34, v32
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v34, v33
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v32, off
  global_store_dword v[4:5], v33, off offset:256
  v_mul_f32 v35, v20, v35
  v_mul_f32 v36, v20, v36
  v_mul_f32 v26, v37, v35
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v37, v36
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v35, off offset:512
  global_store_dword v[4:5], v36, off offset:768
  v_mul_f32 v38, v20, v38
  v_mul_f32 v39, v20, v39
  v_mul_f32 v26, v40, v38
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v40, v39
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v38, off offset:1024
  global_store_dword v[4:5], v39, off offset:1280
  v_mul_f32 v41, v20, v41
  v_mul_f32 v42, v20, v42
  v_mul_f32 v26, v43, v41
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v43, v42
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v41, off offset:1536
  global_store_dword v[4:5], v42, off offset:1792
  v_mul_f32 v44, v20, v44
  v_mul_f32 v45, v20, v45
  v_mul_f32 v26, v46, v44
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v46, v45
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v44, off offset:2048
  global_store_dword v[4:5], v45, off offset:2304
  v_mul_f32 v47, v20, v47
  v_mul_f32 v48, v20, v48
  v_mul_f32 v26, v49, v47
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v49, v48
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v47, off offset:2560
  global_store_dword v[4:5], v48, off offset:2816
  v_mul_f32 v50, v20, v50
  v_mul_f32 v51, v20, v51
  v_mul_f32 v26, v52, v50
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v52, v51
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v50, off offset:3072
  global_store_dword v[4:5], v51, off offset:3328
  v_mul_f32 v53, v20, v53
  v_mul_f32 v54, v20, v54
  v_mul_f32 v26, v55, v53
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v55, v54
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v53, off offset:3584
  global_store_dword v[4:5], v54, off offset:3840
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v32, v[2:3], off
  global_load_dword v33, v[2:3], off offset:256
  global_load_dword v34, v[6:7], off
  global_load_dword v35, v[2:3], off offset:512
  global_load_dword v36, v[2:3], off offset:768
  global_load_dword v37, v[6:7], off offset:4
  global_load_dword v38, v[2:3], off offset:1024
  global_load_dword v39, v[2:3], off offset:1280
  global_load_dword v40, v[6:7], off offset:8
  global_load_dword v41, v[2:3], off offset:1536
  global_load_dword v42, v[2:3], off offset:1792
  global_load_dword v43, v[6:7], off offset:12
  global_load_dword v44, v[2:3], off offset:2048
  global_load_dword v45, v[2:3], off offset:2304
  global_load_dword v46, v[6:7], off offset:16
  global_load_dword v47, v[2:3], off offset:2560
  global_load_dword v48, v[2:3], off offset:2816
  global_load_dword v49, v[6:7], off offset:20
  global_load_dword v50, v[2:3], off offset:3072
  global_load_dword v51, v[2:3], off offset:3328
  global_load_dword v52, v[6:7], off offset:24
  global_load_dword v53, v[2:3], off offset:3584
  global_load_dword v54, v[2:3], off offset:3840
  global_load_dword v55, v[6:7], off offset:28
  v_add_co_u32 v2, vcc, 0x1000, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  s_waitcnt vmcnt(24)
  v_mul_f32 v56, v20, v56
  v_mul_f32 v57, v20, v57
  v_mul_f32 v26, v58, v56
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v58, v57
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v56, off
  global_store_dword v[4:5], v57, off offset:256
  v_mul_f32 v59, v20, v59
  v_mul_f32 v60, v20, v60
  v_mul_f32 v26, v61, v59
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v61, v60
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v59, off offset:512
  global_store_dword v[4:5], v60, off offset:768
  v_mul_f32 v62, v20, v62
  v_mul_f32 v63, v20, v63
  v_mul_f32 v26, v64, v62
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v64, v63
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v62, off offset:1024
  global_store_dword v[4:5], v63, off offset:1280
  v_mul_f32 v65, v20, v65
  v_mul_f32 v66, v20, v66
  v_mul_f32 v26, v67, v65
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v67, v66
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v65, off offset:1536
  global_store_dword v[4:5], v66, off offset:1792
  v_mul_f32 v68, v20, v68
  v_mul_f32 v69, v20, v69
  v_mul_f32 v26, v70, v68
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v70, v69
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v68, off offset:2048
  global_store_dword v[4:5], v69, off offset:2304
  v_mul_f32 v71, v20, v71
  v_mul_f32 v72, v20, v72
  v_mul_f32 v26, v73, v71
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v73, v72
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v71, off offset:2560
  global_store_dword v[4:5], v72, off offset:2816
  v_mul_f32 v74, v20, v74
  v_mul_f32 v75, v20, v75
  v_mul_f32 v26, v76, v74
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v76, v75
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v74, off offset:3072
  global_store_dword v[4:5], v75, off offset:3328
  v_mul_f32 v77, v20, v77
  v_mul_f32 v78, v20, v78
  v_mul_f32 v26, v79, v77
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v79, v78
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v77, off offset:3584
  global_store_dword v[4:5], v78, off offset:3840
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v56, v[2:3], off
  global_load_dword v57, v[2:3], off offset:256
  global_load_dword v58, v[6:7], off
  global_load_dword v59, v[2:3], off offset:512
  global_load_dword v60, v[2:3], off offset:768
  global_load_dword v61, v[6:7], off offset:4
  global_load_dword v62, v[2:3], off offset:1024
  global_load_dword v63, v[2:3], off offset:1280
  global_load_dword v64, v[6:7], off offset:8
  global_load_dword v65, v[2:3], off offset:1536
  global_load_dword v66, v[2:3], off offset:1792
  global_load_dword v67, v[6:7], off offset:12
  global_load_dword v68, v[2:3], off offset:2048
  global_load_dword v69, v[2:3], off offset:2304
  global_load_dword v70, v[6:7], off offset:16
  global_load_dword v71, v[2:3], off offset:2560
  global_load_dword v72, v[2:3], off offset:2816
  global_load_dword v73, v[6:7], off offset:20
  global_load_dword v74, v[2:3], off offset:3072
  global_load_dword v75, v[2:3], off offset:3328
  global_load_dword v76, v[6:7], off offset:24
  global_load_dword v77, v[2:3], off offset:3584
  global_load_dword v78, v[2:3], off offset:3840
  global_load_dword v79, v[6:7], off offset:28
  v_add_co_u32 v2, vcc, 0x1000, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  s_waitcnt vmcnt(24)
  v_mul_f32 v32, v20, v32
  v_mul_f32 v33, v20, v33
  v_mul_f32 v26, v34, v32
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v34, v33
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v32, off
  global_store_dword v[4:5], v33, off offset:256
  v_mul_f32 v35, v20, v35
  v_mul_f32 v36, v20, v36
  v_mul_f32 v26, v37, v35
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v37, v36
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v35, off offset:512
  global_store_dword v[4:5], v36, off offset:768
  v_mul_f32 v38, v20, v38
  v_mul_f32 v39, v20, v39
  v_mul_f32 v26, v40, v38
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v40, v39
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v38, off offset:1024
  global_store_dword v[4:5], v39, off offset:1280
  v_mul_f32 v41, v20, v41
  v_mul_f32 v42, v20, v42
  v_mul_f32 v26, v43, v41
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v43, v42
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v41, off offset:1536
  global_store_dword v[4:5], v42, off offset:1792
  v_mul_f32 v44, v20, v44
  v_mul_f32 v45, v20, v45
  v_mul_f32 v26, v46, v44
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v46, v45
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v44, off offset:2048
  global_store_dword v[4:5], v45, off offset:2304
  v_mul_f32 v47, v20, v47
  v_mul_f32 v48, v20, v48
  v_mul_f32 v26, v49, v47
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v49, v48
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v47, off offset:2560
  global_store_dword v[4:5], v48, off offset:2816
  v_mul_f32 v50, v20, v50
  v_mul_f32 v51, v20, v51
  v_mul_f32 v26, v52, v50
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v52, v51
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v50, off offset:3072
  global_store_dword v[4:5], v51, off offset:3328
  v_mul_f32 v53, v20, v53
  v_mul_f32 v54, v20, v54
  v_mul_f32 v26, v55, v53
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v55, v54
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v53, off offset:3584
  global_store_dword v[4:5], v54, off offset:3840
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v32, v[2:3], off
  global_load_dword v33, v[2:3], off offset:256
  global_load_dword v34, v[6:7], off
  global_load_dword v35, v[2:3], off offset:512
  global_load_dword v36, v[2:3], off offset:768
  global_load_dword v37, v[6:7], off offset:4
  global_load_dword v38, v[2:3], off offset:1024
  global_load_dword v39, v[2:3], off offset:1280
  global_load_dword v40, v[6:7], off offset:8
  global_load_dword v41, v[2:3], off offset:1536
  global_load_dword v42, v[2:3], off offset:1792
  global_load_dword v43, v[6:7], off offset:12
  global_load_dword v44, v[2:3], off offset:2048
  global_load_dword v45, v[2:3], off offset:2304
  global_load_dword v46, v[6:7], off offset:16
  global_load_dword v47, v[2:3], off offset:2560
  global_load_dword v48, v[2:3], off offset:2816
  global_load_dword v49, v[6:7], off offset:20
  global_load_dword v50, v[2:3], off offset:3072
  global_load_dword v51, v[2:3], off offset:3328
  global_load_dword v52, v[6:7], off offset:24
  global_load_dword v53, v[2:3], off offset:3584
  global_load_dword v54, v[2:3], off offset:3840
  global_load_dword v55, v[6:7], off offset:28
  v_add_co_u32 v2, vcc, 0x1000, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  s_waitcnt vmcnt(24)
  v_mul_f32 v56, v20, v56
  v_mul_f32 v57, v20, v57
  v_mul_f32 v26, v58, v56
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v58, v57
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v56, off
  global_store_dword v[4:5], v57, off offset:256
  v_mul_f32 v59, v20, v59
  v_mul_f32 v60, v20, v60
  v_mul_f32 v26, v61, v59
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v61, v60
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v59, off offset:512
  global_store_dword v[4:5], v60, off offset:768
  v_mul_f32 v62, v20, v62
  v_mul_f32 v63, v20, v63
  v_mul_f32 v26, v64, v62
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v64, v63
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v62, off offset:1024
  global_store_dword v[4:5], v63, off offset:1280
  v_mul_f32 v65, v20, v65
  v_mul_f32 v66, v20, v66
  v_mul_f32 v26, v67, v65
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v67, v66
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v65, off offset:1536
  global_store_dword v[4:5], v66, off offset:1792
  v_mul_f32 v68, v20, v68
  v_mul_f32 v69, v20, v69
  v_mul_f32 v26, v70, v68
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v70, v69
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v68, off offset:2048
  global_store_dword v[4:5], v69, off offset:2304
  v_mul_f32 v71, v20, v71
  v_mul_f32 v72, v20, v72
  v_mul_f32 v26, v73, v71
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v73, v72
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v71, off offset:2560
  global_store_dword v[4:5], v72, off offset:2816
  v_mul_f32 v74, v20, v74
  v_mul_f32 v75, v20, v75
  v_mul_f32 v26, v76, v74
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v76, v75
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v74, off offset:3072
  global_store_dword v[4:5], v75, off offset:3328
  v_mul_f32 v77, v20, v77
  v_mul_f32 v78, v20, v78
  v_mul_f32 v26, v79, v77
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v79, v78
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v77, off offset:3584
  global_store_dword v[4:5], v78, off offset:3840
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v56, v[2:3], off
  global_load_dword v57, v[2:3], off offset:256
  global_load_dword v58, v[6:7], off
  global_load_dword v59, v[2:3], off offset:512
  global_load_dword v60, v[2:3], off offset:768
  global_load_dword v61, v[6:7], off offset:4
  global_load_dword v62, v[2:3], off offset:1024
  global_load_dword v63, v[2:3], off offset:1280
  global_load_dword v64, v[6:7], off offset:8
  global_load_dword v65, v[2:3], off offset:1536
  global_load_dword v66, v[2:3], off offset:1792
  global_load_dword v67, v[6:7], off offset:12
  global_load_dword v68, v[2:3], off offset:2048
  global_load_dword v69, v[2:3], off offset:2304
  global_load_dword v70, v[6:7], off offset:16
  global_load_dword v71, v[2:3], off offset:2560
  global_load_dword v72, v[2:3], off offset:2816
  global_load_dword v73, v[6:7], off offset:20
  global_load_dword v74, v[2:3], off offset:3072
  global_load_dword v75, v[2:3], off offset:3328
  global_load_dword v76, v[6:7], off offset:24
  global_load_dword v77, v[2:3], off offset:3584
  global_load_dword v78, v[2:3], off offset:3840
  global_load_dword v79, v[6:7], off offset:28
  v_add_co_u32 v2, vcc, 0x1000, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  s_waitcnt vmcnt(24)
  v_mul_f32 v32, v20, v32
  v_mul_f32 v33, v20, v33
  v_mul_f32 v26, v34, v32
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v34, v33
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v32, off
  global_store_dword v[4:5], v33, off offset:256
  v_mul_f32 v35, v20, v35
  v_mul_f32 v36, v20, v36
  v_mul_f32 v26, v37, v35
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v37, v36
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v35, off offset:512
  global_store_dword v[4:5], v36, off offset:768
  v_mul_f32 v38, v20, v38
  v_mul_f32 v39, v20, v39
  v_mul_f32 v26, v40, v38
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v40, v39
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v38, off offset:1024
  global_store_dword v[4:5], v39, off offset:1280
  v_mul_f32 v41, v20, v41
  v_mul_f32 v42, v20, v42
  v_mul_f32 v26, v43, v41
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v43, v42
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v41, off offset:1536
  global_store_dword v[4:5], v42, off offset:1792
  v_mul_f32 v44, v20, v44
  v_mul_f32 v45, v20, v45
  v_mul_f32 v26, v46, v44
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v46, v45
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v44, off offset:2048
  global_store_dword v[4:5], v45, off offset:2304
  v_mul_f32 v47, v20, v47
  v_mul_f32 v48, v20, v48
  v_mul_f32 v26, v49, v47
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v49, v48
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v47, off offset:2560
  global_store_dword v[4:5], v48, off offset:2816
  v_mul_f32 v50, v20, v50
  v_mul_f32 v51, v20, v51
  v_mul_f32 v26, v52, v50
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v52, v51
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v50, off offset:3072
  global_store_dword v[4:5], v51, off offset:3328
  v_mul_f32 v53, v20, v53
  v_mul_f32 v54, v20, v54
  v_mul_f32 v26, v55, v53
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v55, v54
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v53, off offset:3584
  global_store_dword v[4:5], v54, off offset:3840
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v32, v[2:3], off
  global_load_dword v33, v[2:3], off offset:256
  global_load_dword v34, v[6:7], off
  global_load_dword v35, v[2:3], off offset:512
  global_load_dword v36, v[2:3], off offset:768
  global_load_dword v37, v[6:7], off offset:4
  global_load_dword v38, v[2:3], off offset:1024
  global_load_dword v39, v[2:3], off offset:1280
  global_load_dword v40, v[6:7], off offset:8
  global_load_dword v41, v[2:3], off offset:1536
  global_load_dword v42, v[2:3], off offset:1792
  global_load_dword v43, v[6:7], off offset:12
  global_load_dword v44, v[2:3], off offset:2048
  global_load_dword v45, v[2:3], off offset:2304
  global_load_dword v46, v[6:7], off offset:16
  global_load_dword v47, v[2:3], off offset:2560
  global_load_dword v48, v[2:3], off offset:2816
  global_load_dword v49, v[6:7], off offset:20
  global_load_dword v50, v[2:3], off offset:3072
  global_load_dword v51, v[2:3], off offset:3328
  global_load_dword v52, v[6:7], off offset:24
  global_load_dword v53, v[2:3], off offset:3584
  global_load_dword v54, v[2:3], off offset:3840
  global_load_dword v55, v[6:7], off offset:28
  v_add_co_u32 v2, vcc, 0x1000, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  s_waitcnt vmcnt(24)
  v_mul_f32 v56, v20, v56
  v_mul_f32 v57, v20, v57
  v_mul_f32 v26, v58, v56
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v58, v57
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v56, off
  global_store_dword v[4:5], v57, off offset:256
  v_mul_f32 v59, v20, v59
  v_mul_f32 v60, v20, v60
  v_mul_f32 v26, v61, v59
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v61, v60
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v59, off offset:512
  global_store_dword v[4:5], v60, off offset:768
  v_mul_f32 v62, v20, v62
  v_mul_f32 v63, v20, v63
  v_mul_f32 v26, v64, v62
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v64, v63
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v62, off offset:1024
  global_store_dword v[4:5], v63, off offset:1280
  v_mul_f32 v65, v20, v65
  v_mul_f32 v66, v20, v66
  v_mul_f32 v26, v67, v65
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v67, v66
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v65, off offset:1536
  global_store_dword v[4:5], v66, off offset:1792
  v_mul_f32 v68, v20, v68
  v_mul_f32 v69, v20, v69
  v_mul_f32 v26, v70, v68
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v70, v69
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v68, off offset:2048
  global_store_dword v[4:5], v69, off offset:2304
  v_mul_f32 v71, v20, v71
  v_mul_f32 v72, v20, v72
  v_mul_f32 v26, v73, v71
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v73, v72
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v71, off offset:2560
  global_store_dword v[4:5], v72, off offset:2816
  v_mul_f32 v74, v20, v74
  v_mul_f32 v75, v20, v75
  v_mul_f32 v26, v76, v74
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v76, v75
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v74, off offset:3072
  global_store_dword v[4:5], v75, off offset:3328
  v_mul_f32 v77, v20, v77
  v_mul_f32 v78, v20, v78
  v_mul_f32 v26, v79, v77
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v79, v78
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v77, off offset:3584
  global_store_dword v[4:5], v78, off offset:3840
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v56, v[2:3], off
  global_load_dword v57, v[2:3], off offset:256
  global_load_dword v58, v[6:7], off
  global_load_dword v59, v[2:3], off offset:512
  global_load_dword v60, v[2:3], off offset:768
  global_load_dword v61, v[6:7], off offset:4
  global_load_dword v62, v[2:3], off offset:1024
  global_load_dword v63, v[2:3], off offset:1280
  global_load_dword v64, v[6:7], off offset:8
  global_load_dword v65, v[2:3], off offset:1536
  global_load_dword v66, v[2:3], off offset:1792
  global_load_dword v67, v[6:7], off offset:12
  global_load_dword v68, v[2:3], off offset:2048
  global_load_dword v69, v[2:3], off offset:2304
  global_load_dword v70, v[6:7], off offset:16
  global_load_dword v71, v[2:3], off offset:2560
  global_load_dword v72, v[2:3], off offset:2816
  global_load_dword v73, v[6:7], off offset:20
  global_load_dword v74, v[2:3], off offset:3072
  global_load_dword v75, v[2:3], off offset:3328
  global_load_dword v76, v[6:7], off offset:24
  global_load_dword v77, v[2:3], off offset:3584
  global_load_dword v78, v[2:3], off offset:3840
  global_load_dword v79, v[6:7], off offset:28
  v_add_co_u32 v2, vcc, 0x1000, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  s_waitcnt vmcnt(24)
  v_mul_f32 v32, v20, v32
  v_mul_f32 v33, v20, v33
  v_mul_f32 v26, v34, v32
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v34, v33
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v32, off
  global_store_dword v[4:5], v33, off offset:256
  v_mul_f32 v35, v20, v35
  v_mul_f32 v36, v20, v36
  v_mul_f32 v26, v37, v35
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v37, v36
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v35, off offset:512
  global_store_dword v[4:5], v36, off offset:768
  v_mul_f32 v38, v20, v38
  v_mul_f32 v39, v20, v39
  v_mul_f32 v26, v40, v38
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v40, v39
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v38, off offset:1024
  global_store_dword v[4:5], v39, off offset:1280
  v_mul_f32 v41, v20, v41
  v_mul_f32 v42, v20, v42
  v_mul_f32 v26, v43, v41
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v43, v42
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v41, off offset:1536
  global_store_dword v[4:5], v42, off offset:1792
  v_mul_f32 v44, v20, v44
  v_mul_f32 v45, v20, v45
  v_mul_f32 v26, v46, v44
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v46, v45
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v44, off offset:2048
  global_store_dword v[4:5], v45, off offset:2304
  v_mul_f32 v47, v20, v47
  v_mul_f32 v48, v20, v48
  v_mul_f32 v26, v49, v47
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v49, v48
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v47, off offset:2560
  global_store_dword v[4:5], v48, off offset:2816
  v_mul_f32 v50, v20, v50
  v_mul_f32 v51, v20, v51
  v_mul_f32 v26, v52, v50
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v52, v51
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v50, off offset:3072
  global_store_dword v[4:5], v51, off offset:3328
  v_mul_f32 v53, v20, v53
  v_mul_f32 v54, v20, v54
  v_mul_f32 v26, v55, v53
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v55, v54
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v53, off offset:3584
  global_store_dword v[4:5], v54, off offset:3840
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  s_waitcnt vmcnt(16)
  v_mul_f32 v56, v20, v56
  v_mul_f32 v57, v20, v57
  v_mul_f32 v26, v58, v56
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v58, v57
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v56, off
  global_store_dword v[4:5], v57, off offset:256
  v_mul_f32 v59, v20, v59
  v_mul_f32 v60, v20, v60
  v_mul_f32 v26, v61, v59
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v61, v60
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v59, off offset:512
  global_store_dword v[4:5], v60, off offset:768
  v_mul_f32 v62, v20, v62
  v_mul_f32 v63, v20, v63
  v_mul_f32 v26, v64, v62
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v64, v63
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v62, off offset:1024
  global_store_dword v[4:5], v63, off offset:1280
  v_mul_f32 v65, v20, v65
  v_mul_f32 v66, v20, v66
  v_mul_f32 v26, v67, v65
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v67, v66
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v65, off offset:1536
  global_store_dword v[4:5], v66, off offset:1792
  v_mul_f32 v68, v20, v68
  v_mul_f32 v69, v20, v69
  v_mul_f32 v26, v70, v68
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v70, v69
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v68, off offset:2048
  global_store_dword v[4:5], v69, off offset:2304
  v_mul_f32 v71, v20, v71
  v_mul_f32 v72, v20, v72
  v_mul_f32 v26, v73, v71
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v73, v72
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v71, off offset:2560
  global_store_dword v[4:5], v72, off offset:2816
  v_mul_f32 v74, v20, v74
  v_mul_f32 v75, v20, v75
  v_mul_f32 v26, v76, v74
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v76, v75
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v74, off offset:3072
  global_store_dword v[4:5], v75, off offset:3328
  v_mul_f32 v77, v20, v77
  v_mul_f32 v78, v20, v78
  v_mul_f32 v26, v79, v77
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v79, v78
  v_add_f32 v23, v26, v23
  global_store_dword v[4:5], v77, off offset:3584
  global_store_dword v[4:5], v78, off offset:3840
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  s_waitcnt vmcnt(0)
  v_sub_f32 v18, v18, v22
  v_mul_f32 v18, v21, v18
  v_sub_f32 v19, v19, v23
  v_mul_f32 v19, v21, v19
  v_mov_b32 v4, v30
  v_mov_b32 v5, v31
  v_mov_b32 v6, v8
  v_mov_b32 v7, v9
  v_add_co_u32 v6, vcc, 0x2000, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mov_b32 v22, 0
  v_mov_b32 v23, 0
  v_mov_b32 v96, v4
  v_mov_b32 v97, v5
  global_load_dword v32, v[4:5], off
  global_load_dword v33, v[4:5], off offset:256
  global_load_dword v34, v[6:7], off
  global_load_dword v35, v[8:9], off
  global_load_dword v36, v[4:5], off offset:512
  global_load_dword v37, v[4:5], off offset:768
  global_load_dword v38, v[6:7], off offset:4
  global_load_dword v39, v[8:9], off offset:4
  global_load_dword v40, v[4:5], off offset:1024
  global_load_dword v41, v[4:5], off offset:1280
  global_load_dword v42, v[6:7], off offset:8
  global_load_dword v43, v[8:9], off offset:8
  global_load_dword v44, v[4:5], off offset:1536
  global_load_dword v45, v[4:5], off offset:1792
  global_load_dword v46, v[6:7], off offset:12
  global_load_dword v47, v[8:9], off offset:12
  global_load_dword v48, v[4:5], off offset:2048
  global_load_dword v49, v[4:5], off offset:2304
  global_load_dword v50, v[6:7], off offset:16
  global_load_dword v51, v[8:9], off offset:16
  global_load_dword v52, v[4:5], off offset:2560
  global_load_dword v53, v[4:5], off offset:2816
  global_load_dword v54, v[6:7], off offset:20
  global_load_dword v55, v[8:9], off offset:20
  global_load_dword v56, v[4:5], off offset:3072
  global_load_dword v57, v[4:5], off offset:3328
  global_load_dword v58, v[6:7], off offset:24
  global_load_dword v59, v[8:9], off offset:24
  global_load_dword v60, v[4:5], off offset:3584
  global_load_dword v61, v[4:5], off offset:3840
  global_load_dword v62, v[6:7], off offset:28
  global_load_dword v63, v[8:9], off offset:28
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_add_co_u32 v8, vcc, 32, v8
  v_addc_co_u32 v9, vcc, 0, v9, vcc
  s_waitcnt vmcnt(0)
  global_load_dword v64, v[4:5], off
  global_load_dword v65, v[4:5], off offset:256
  global_load_dword v66, v[6:7], off
  global_load_dword v67, v[8:9], off
  global_load_dword v68, v[4:5], off offset:512
  global_load_dword v69, v[4:5], off offset:768
  global_load_dword v70, v[6:7], off offset:4
  global_load_dword v71, v[8:9], off offset:4
  global_load_dword v72, v[4:5], off offset:1024
  global_load_dword v73, v[4:5], off offset:1280
  global_load_dword v74, v[6:7], off offset:8
  global_load_dword v75, v[8:9], off offset:8
  global_load_dword v76, v[4:5], off offset:1536
  global_load_dword v77, v[4:5], off offset:1792
  global_load_dword v78, v[6:7], off offset:12
  global_load_dword v79, v[8:9], off offset:12
  global_load_dword v80, v[4:5], off offset:2048
  global_load_dword v81, v[4:5], off offset:2304
  global_load_dword v82, v[6:7], off offset:16
  global_load_dword v83, v[8:9], off offset:16
  global_load_dword v84, v[4:5], off offset:2560
  global_load_dword v85, v[4:5], off offset:2816
  global_load_dword v86, v[6:7], off offset:20
  global_load_dword v87, v[8:9], off offset:20
  global_load_dword v88, v[4:5], off offset:3072
  global_load_dword v89, v[4:5], off offset:3328
  global_load_dword v90, v[6:7], off offset:24
  global_load_dword v91, v[8:9], off offset:24
  global_load_dword v92, v[4:5], off offset:3584
  global_load_dword v93, v[4:5], off offset:3840
  global_load_dword v94, v[6:7], off offset:28
  global_load_dword v95, v[8:9], off offset:28
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_add_co_u32 v8, vcc, 32, v8
  v_addc_co_u32 v9, vcc, 0, v9, vcc
  v_mul_f32 v26, v34, v18
  v_add_f32 v32, v26, v32
  v_mul_f32 v26, v34, v19
  v_add_f32 v33, v26, v33
  v_mul_f32 v26, v35, v32
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v35, v33
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v32, off
  global_store_dword v[96:97], v33, off offset:256
  v_mul_f32 v26, v38, v18
  v_add_f32 v36, v26, v36
  v_mul_f32 v26, v38, v19
  v_add_f32 v37, v26, v37
  v_mul_f32 v26, v39, v36
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v39, v37
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v36, off offset:512
  global_store_dword v[96:97], v37, off offset:768
  v_mul_f32 v26, v42, v18
  v_add_f32 v40, v26, v40
  v_mul_f32 v26, v42, v19
  v_add_f32 v41, v26, v41
  v_mul_f32 v26, v43, v40
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v43, v41
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v40, off offset:1024
  global_store_dword v[96:97], v41, off offset:1280
  v_mul_f32 v26, v46, v18
  v_add_f32 v44, v26, v44
  v_mul_f32 v26, v46, v19
  v_add_f32 v45, v26, v45
  v_mul_f32 v26, v47, v44
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v47, v45
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v44, off offset:1536
  global_store_dword v[96:97], v45, off offset:1792
  v_mul_f32 v26, v50, v18
  v_add_f32 v48, v26, v48
  v_mul_f32 v26, v50, v19
  v_add_f32 v49, v26, v49
  v_mul_f32 v26, v51, v48
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v51, v49
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v48, off offset:2048
  global_store_dword v[96:97], v49, off offset:2304
  v_mul_f32 v26, v54, v18
  v_add_f32 v52, v26, v52
  v_mul_f32 v26, v54, v19
  v_add_f32 v53, v26, v53
  v_mul_f32 v26, v55, v52
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v55, v53
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v52, off offset:2560
  global_store_dword v[96:97], v53, off offset:2816
  v_mul_f32 v26, v58, v18
  v_add_f32 v56, v26, v56
  v_mul_f32 v26, v58, v19
  v_add_f32 v57, v26, v57
  v_mul_f32 v26, v59, v56
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v59, v57
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v56, off offset:3072
  global_store_dword v[96:97], v57, off offset:3328
  v_mul_f32 v26, v62, v18
  v_add_f32 v60, v26, v60
  v_mul_f32 v26, v62, v19
  v_add_f32 v61, v26, v61
  v_mul_f32 v26, v63, v60
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v63, v61
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v60, off offset:3584
  global_store_dword v[96:97], v61, off offset:3840
  v_add_co_u32 v96, vcc, 0x1000, v96
  v_addc_co_u32 v97, vcc, 0, v97, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v32, v[4:5], off
  global_load_dword v33, v[4:5], off offset:256
  global_load_dword v34, v[6:7], off
  global_load_dword v35, v[8:9], off
  global_load_dword v36, v[4:5], off offset:512
  global_load_dword v37, v[4:5], off offset:768
  global_load_dword v38, v[6:7], off offset:4
  global_load_dword v39, v[8:9], off offset:4
  global_load_dword v40, v[4:5], off offset:1024
  global_load_dword v41, v[4:5], off offset:1280
  global_load_dword v42, v[6:7], off offset:8
  global_load_dword v43, v[8:9], off offset:8
  global_load_dword v44, v[4:5], off offset:1536
  global_load_dword v45, v[4:5], off offset:1792
  global_load_dword v46, v[6:7], off offset:12
  global_load_dword v47, v[8:9], off offset:12
  global_load_dword v48, v[4:5], off offset:2048
  global_load_dword v49, v[4:5], off offset:2304
  global_load_dword v50, v[6:7], off offset:16
  global_load_dword v51, v[8:9], off offset:16
  global_load_dword v52, v[4:5], off offset:2560
  global_load_dword v53, v[4:5], off offset:2816
  global_load_dword v54, v[6:7], off offset:20
  global_load_dword v55, v[8:9], off offset:20
  global_load_dword v56, v[4:5], off offset:3072
  global_load_dword v57, v[4:5], off offset:3328
  global_load_dword v58, v[6:7], off offset:24
  global_load_dword v59, v[8:9], off offset:24
  global_load_dword v60, v[4:5], off offset:3584
  global_load_dword v61, v[4:5], off offset:3840
  global_load_dword v62, v[6:7], off offset:28
  global_load_dword v63, v[8:9], off offset:28
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_add_co_u32 v8, vcc, 32, v8
  v_addc_co_u32 v9, vcc, 0, v9, vcc
  s_waitcnt vmcnt(32)
  v_mul_f32 v26, v66, v18
  v_add_f32 v64, v26, v64
  v_mul_f32 v26, v66, v19
  v_add_f32 v65, v26, v65
  v_mul_f32 v26, v67, v64
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v67, v65
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v64, off
  global_store_dword v[96:97], v65, off offset:256
  v_mul_f32 v26, v70, v18
  v_add_f32 v68, v26, v68
  v_mul_f32 v26, v70, v19
  v_add_f32 v69, v26, v69
  v_mul_f32 v26, v71, v68
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v71, v69
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v68, off offset:512
  global_store_dword v[96:97], v69, off offset:768
  v_mul_f32 v26, v74, v18
  v_add_f32 v72, v26, v72
  v_mul_f32 v26, v74, v19
  v_add_f32 v73, v26, v73
  v_mul_f32 v26, v75, v72
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v75, v73
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v72, off offset:1024
  global_store_dword v[96:97], v73, off offset:1280
  v_mul_f32 v26, v78, v18
  v_add_f32 v76, v26, v76
  v_mul_f32 v26, v78, v19
  v_add_f32 v77, v26, v77
  v_mul_f32 v26, v79, v76
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v79, v77
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v76, off offset:1536
  global_store_dword v[96:97], v77, off offset:1792
  v_mul_f32 v26, v82, v18
  v_add_f32 v80, v26, v80
  v_mul_f32 v26, v82, v19
  v_add_f32 v81, v26, v81
  v_mul_f32 v26, v83, v80
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v83, v81
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v80, off offset:2048
  global_store_dword v[96:97], v81, off offset:2304
  v_mul_f32 v26, v86, v18
  v_add_f32 v84, v26, v84
  v_mul_f32 v26, v86, v19
  v_add_f32 v85, v26, v85
  v_mul_f32 v26, v87, v84
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v87, v85
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v84, off offset:2560
  global_store_dword v[96:97], v85, off offset:2816
  v_mul_f32 v26, v90, v18
  v_add_f32 v88, v26, v88
  v_mul_f32 v26, v90, v19
  v_add_f32 v89, v26, v89
  v_mul_f32 v26, v91, v88
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v91, v89
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v88, off offset:3072
  global_store_dword v[96:97], v89, off offset:3328
  v_mul_f32 v26, v94, v18
  v_add_f32 v92, v26, v92
  v_mul_f32 v26, v94, v19
  v_add_f32 v93, v26, v93
  v_mul_f32 v26, v95, v92
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v95, v93
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v92, off offset:3584
  global_store_dword v[96:97], v93, off offset:3840
  v_add_co_u32 v96, vcc, 0x1000, v96
  v_addc_co_u32 v97, vcc, 0, v97, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v64, v[4:5], off
  global_load_dword v65, v[4:5], off offset:256
  global_load_dword v66, v[6:7], off
  global_load_dword v67, v[8:9], off
  global_load_dword v68, v[4:5], off offset:512
  global_load_dword v69, v[4:5], off offset:768
  global_load_dword v70, v[6:7], off offset:4
  global_load_dword v71, v[8:9], off offset:4
  global_load_dword v72, v[4:5], off offset:1024
  global_load_dword v73, v[4:5], off offset:1280
  global_load_dword v74, v[6:7], off offset:8
  global_load_dword v75, v[8:9], off offset:8
  global_load_dword v76, v[4:5], off offset:1536
  global_load_dword v77, v[4:5], off offset:1792
  global_load_dword v78, v[6:7], off offset:12
  global_load_dword v79, v[8:9], off offset:12
  global_load_dword v80, v[4:5], off offset:2048
  global_load_dword v81, v[4:5], off offset:2304
  global_load_dword v82, v[6:7], off offset:16
  global_load_dword v83, v[8:9], off offset:16
  global_load_dword v84, v[4:5], off offset:2560
  global_load_dword v85, v[4:5], off offset:2816
  global_load_dword v86, v[6:7], off offset:20
  global_load_dword v87, v[8:9], off offset:20
  global_load_dword v88, v[4:5], off offset:3072
  global_load_dword v89, v[4:5], off offset:3328
  global_load_dword v90, v[6:7], off offset:24
  global_load_dword v91, v[8:9], off offset:24
  global_load_dword v92, v[4:5], off offset:3584
  global_load_dword v93, v[4:5], off offset:3840
  global_load_dword v94, v[6:7], off offset:28
  global_load_dword v95, v[8:9], off offset:28
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_add_co_u32 v8, vcc, 32, v8
  v_addc_co_u32 v9, vcc, 0, v9, vcc
  s_waitcnt vmcnt(32)
  v_mul_f32 v26, v34, v18
  v_add_f32 v32, v26, v32
  v_mul_f32 v26, v34, v19
  v_add_f32 v33, v26, v33
  v_mul_f32 v26, v35, v32
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v35, v33
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v32, off
  global_store_dword v[96:97], v33, off offset:256
  v_mul_f32 v26, v38, v18
  v_add_f32 v36, v26, v36
  v_mul_f32 v26, v38, v19
  v_add_f32 v37, v26, v37
  v_mul_f32 v26, v39, v36
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v39, v37
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v36, off offset:512
  global_store_dword v[96:97], v37, off offset:768
  v_mul_f32 v26, v42, v18
  v_add_f32 v40, v26, v40
  v_mul_f32 v26, v42, v19
  v_add_f32 v41, v26, v41
  v_mul_f32 v26, v43, v40
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v43, v41
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v40, off offset:1024
  global_store_dword v[96:97], v41, off offset:1280
  v_mul_f32 v26, v46, v18
  v_add_f32 v44, v26, v44
  v_mul_f32 v26, v46, v19
  v_add_f32 v45, v26, v45
  v_mul_f32 v26, v47, v44
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v47, v45
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v44, off offset:1536
  global_store_dword v[96:97], v45, off offset:1792
  v_mul_f32 v26, v50, v18
  v_add_f32 v48, v26, v48
  v_mul_f32 v26, v50, v19
  v_add_f32 v49, v26, v49
  v_mul_f32 v26, v51, v48
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v51, v49
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v48, off offset:2048
  global_store_dword v[96:97], v49, off offset:2304
  v_mul_f32 v26, v54, v18
  v_add_f32 v52, v26, v52
  v_mul_f32 v26, v54, v19
  v_add_f32 v53, v26, v53
  v_mul_f32 v26, v55, v52
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v55, v53
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v52, off offset:2560
  global_store_dword v[96:97], v53, off offset:2816
  v_mul_f32 v26, v58, v18
  v_add_f32 v56, v26, v56
  v_mul_f32 v26, v58, v19
  v_add_f32 v57, v26, v57
  v_mul_f32 v26, v59, v56
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v59, v57
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v56, off offset:3072
  global_store_dword v[96:97], v57, off offset:3328
  v_mul_f32 v26, v62, v18
  v_add_f32 v60, v26, v60
  v_mul_f32 v26, v62, v19
  v_add_f32 v61, v26, v61
  v_mul_f32 v26, v63, v60
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v63, v61
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v60, off offset:3584
  global_store_dword v[96:97], v61, off offset:3840
  v_add_co_u32 v96, vcc, 0x1000, v96
  v_addc_co_u32 v97, vcc, 0, v97, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v32, v[4:5], off
  global_load_dword v33, v[4:5], off offset:256
  global_load_dword v34, v[6:7], off
  global_load_dword v35, v[8:9], off
  global_load_dword v36, v[4:5], off offset:512
  global_load_dword v37, v[4:5], off offset:768
  global_load_dword v38, v[6:7], off offset:4
  global_load_dword v39, v[8:9], off offset:4
  global_load_dword v40, v[4:5], off offset:1024
  global_load_dword v41, v[4:5], off offset:1280
  global_load_dword v42, v[6:7], off offset:8
  global_load_dword v43, v[8:9], off offset:8
  global_load_dword v44, v[4:5], off offset:1536
  global_load_dword v45, v[4:5], off offset:1792
  global_load_dword v46, v[6:7], off offset:12
  global_load_dword v47, v[8:9], off offset:12
  global_load_dword v48, v[4:5], off offset:2048
  global_load_dword v49, v[4:5], off offset:2304
  global_load_dword v50, v[6:7], off offset:16
  global_load_dword v51, v[8:9], off offset:16
  global_load_dword v52, v[4:5], off offset:2560
  global_load_dword v53, v[4:5], off offset:2816
  global_load_dword v54, v[6:7], off offset:20
  global_load_dword v55, v[8:9], off offset:20
  global_load_dword v56, v[4:5], off offset:3072
  global_load_dword v57, v[4:5], off offset:3328
  global_load_dword v58, v[6:7], off offset:24
  global_load_dword v59, v[8:9], off offset:24
  global_load_dword v60, v[4:5], off offset:3584
  global_load_dword v61, v[4:5], off offset:3840
  global_load_dword v62, v[6:7], off offset:28
  global_load_dword v63, v[8:9], off offset:28
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_add_co_u32 v8, vcc, 32, v8
  v_addc_co_u32 v9, vcc, 0, v9, vcc
  s_waitcnt vmcnt(32)
  v_mul_f32 v26, v66, v18
  v_add_f32 v64, v26, v64
  v_mul_f32 v26, v66, v19
  v_add_f32 v65, v26, v65
  v_mul_f32 v26, v67, v64
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v67, v65
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v64, off
  global_store_dword v[96:97], v65, off offset:256
  v_mul_f32 v26, v70, v18
  v_add_f32 v68, v26, v68
  v_mul_f32 v26, v70, v19
  v_add_f32 v69, v26, v69
  v_mul_f32 v26, v71, v68
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v71, v69
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v68, off offset:512
  global_store_dword v[96:97], v69, off offset:768
  v_mul_f32 v26, v74, v18
  v_add_f32 v72, v26, v72
  v_mul_f32 v26, v74, v19
  v_add_f32 v73, v26, v73
  v_mul_f32 v26, v75, v72
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v75, v73
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v72, off offset:1024
  global_store_dword v[96:97], v73, off offset:1280
  v_mul_f32 v26, v78, v18
  v_add_f32 v76, v26, v76
  v_mul_f32 v26, v78, v19
  v_add_f32 v77, v26, v77
  v_mul_f32 v26, v79, v76
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v79, v77
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v76, off offset:1536
  global_store_dword v[96:97], v77, off offset:1792
  v_mul_f32 v26, v82, v18
  v_add_f32 v80, v26, v80
  v_mul_f32 v26, v82, v19
  v_add_f32 v81, v26, v81
  v_mul_f32 v26, v83, v80
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v83, v81
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v80, off offset:2048
  global_store_dword v[96:97], v81, off offset:2304
  v_mul_f32 v26, v86, v18
  v_add_f32 v84, v26, v84
  v_mul_f32 v26, v86, v19
  v_add_f32 v85, v26, v85
  v_mul_f32 v26, v87, v84
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v87, v85
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v84, off offset:2560
  global_store_dword v[96:97], v85, off offset:2816
  v_mul_f32 v26, v90, v18
  v_add_f32 v88, v26, v88
  v_mul_f32 v26, v90, v19
  v_add_f32 v89, v26, v89
  v_mul_f32 v26, v91, v88
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v91, v89
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v88, off offset:3072
  global_store_dword v[96:97], v89, off offset:3328
  v_mul_f32 v26, v94, v18
  v_add_f32 v92, v26, v92
  v_mul_f32 v26, v94, v19
  v_add_f32 v93, v26, v93
  v_mul_f32 v26, v95, v92
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v95, v93
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v92, off offset:3584
  global_store_dword v[96:97], v93, off offset:3840
  v_add_co_u32 v96, vcc, 0x1000, v96
  v_addc_co_u32 v97, vcc, 0, v97, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v64, v[4:5], off
  global_load_dword v65, v[4:5], off offset:256
  global_load_dword v66, v[6:7], off
  global_load_dword v67, v[8:9], off
  global_load_dword v68, v[4:5], off offset:512
  global_load_dword v69, v[4:5], off offset:768
  global_load_dword v70, v[6:7], off offset:4
  global_load_dword v71, v[8:9], off offset:4
  global_load_dword v72, v[4:5], off offset:1024
  global_load_dword v73, v[4:5], off offset:1280
  global_load_dword v74, v[6:7], off offset:8
  global_load_dword v75, v[8:9], off offset:8
  global_load_dword v76, v[4:5], off offset:1536
  global_load_dword v77, v[4:5], off offset:1792
  global_load_dword v78, v[6:7], off offset:12
  global_load_dword v79, v[8:9], off offset:12
  global_load_dword v80, v[4:5], off offset:2048
  global_load_dword v81, v[4:5], off offset:2304
  global_load_dword v82, v[6:7], off offset:16
  global_load_dword v83, v[8:9], off offset:16
  global_load_dword v84, v[4:5], off offset:2560
  global_load_dword v85, v[4:5], off offset:2816
  global_load_dword v86, v[6:7], off offset:20
  global_load_dword v87, v[8:9], off offset:20
  global_load_dword v88, v[4:5], off offset:3072
  global_load_dword v89, v[4:5], off offset:3328
  global_load_dword v90, v[6:7], off offset:24
  global_load_dword v91, v[8:9], off offset:24
  global_load_dword v92, v[4:5], off offset:3584
  global_load_dword v93, v[4:5], off offset:3840
  global_load_dword v94, v[6:7], off offset:28
  global_load_dword v95, v[8:9], off offset:28
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_add_co_u32 v8, vcc, 32, v8
  v_addc_co_u32 v9, vcc, 0, v9, vcc
  s_waitcnt vmcnt(32)
  v_mul_f32 v26, v34, v18
  v_add_f32 v32, v26, v32
  v_mul_f32 v26, v34, v19
  v_add_f32 v33, v26, v33
  v_mul_f32 v26, v35, v32
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v35, v33
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v32, off
  global_store_dword v[96:97], v33, off offset:256
  v_mul_f32 v26, v38, v18
  v_add_f32 v36, v26, v36
  v_mul_f32 v26, v38, v19
  v_add_f32 v37, v26, v37
  v_mul_f32 v26, v39, v36
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v39, v37
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v36, off offset:512
  global_store_dword v[96:97], v37, off offset:768
  v_mul_f32 v26, v42, v18
  v_add_f32 v40, v26, v40
  v_mul_f32 v26, v42, v19
  v_add_f32 v41, v26, v41
  v_mul_f32 v26, v43, v40
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v43, v41
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v40, off offset:1024
  global_store_dword v[96:97], v41, off offset:1280
  v_mul_f32 v26, v46, v18
  v_add_f32 v44, v26, v44
  v_mul_f32 v26, v46, v19
  v_add_f32 v45, v26, v45
  v_mul_f32 v26, v47, v44
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v47, v45
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v44, off offset:1536
  global_store_dword v[96:97], v45, off offset:1792
  v_mul_f32 v26, v50, v18
  v_add_f32 v48, v26, v48
  v_mul_f32 v26, v50, v19
  v_add_f32 v49, v26, v49
  v_mul_f32 v26, v51, v48
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v51, v49
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v48, off offset:2048
  global_store_dword v[96:97], v49, off offset:2304
  v_mul_f32 v26, v54, v18
  v_add_f32 v52, v26, v52
  v_mul_f32 v26, v54, v19
  v_add_f32 v53, v26, v53
  v_mul_f32 v26, v55, v52
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v55, v53
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v52, off offset:2560
  global_store_dword v[96:97], v53, off offset:2816
  v_mul_f32 v26, v58, v18
  v_add_f32 v56, v26, v56
  v_mul_f32 v26, v58, v19
  v_add_f32 v57, v26, v57
  v_mul_f32 v26, v59, v56
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v59, v57
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v56, off offset:3072
  global_store_dword v[96:97], v57, off offset:3328
  v_mul_f32 v26, v62, v18
  v_add_f32 v60, v26, v60
  v_mul_f32 v26, v62, v19
  v_add_f32 v61, v26, v61
  v_mul_f32 v26, v63, v60
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v63, v61
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v60, off offset:3584
  global_store_dword v[96:97], v61, off offset:3840
  v_add_co_u32 v96, vcc, 0x1000, v96
  v_addc_co_u32 v97, vcc, 0, v97, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v32, v[4:5], off
  global_load_dword v33, v[4:5], off offset:256
  global_load_dword v34, v[6:7], off
  global_load_dword v35, v[8:9], off
  global_load_dword v36, v[4:5], off offset:512
  global_load_dword v37, v[4:5], off offset:768
  global_load_dword v38, v[6:7], off offset:4
  global_load_dword v39, v[8:9], off offset:4
  global_load_dword v40, v[4:5], off offset:1024
  global_load_dword v41, v[4:5], off offset:1280
  global_load_dword v42, v[6:7], off offset:8
  global_load_dword v43, v[8:9], off offset:8
  global_load_dword v44, v[4:5], off offset:1536
  global_load_dword v45, v[4:5], off offset:1792
  global_load_dword v46, v[6:7], off offset:12
  global_load_dword v47, v[8:9], off offset:12
  global_load_dword v48, v[4:5], off offset:2048
  global_load_dword v49, v[4:5], off offset:2304
  global_load_dword v50, v[6:7], off offset:16
  global_load_dword v51, v[8:9], off offset:16
  global_load_dword v52, v[4:5], off offset:2560
  global_load_dword v53, v[4:5], off offset:2816
  global_load_dword v54, v[6:7], off offset:20
  global_load_dword v55, v[8:9], off offset:20
  global_load_dword v56, v[4:5], off offset:3072
  global_load_dword v57, v[4:5], off offset:3328
  global_load_dword v58, v[6:7], off offset:24
  global_load_dword v59, v[8:9], off offset:24
  global_load_dword v60, v[4:5], off offset:3584
  global_load_dword v61, v[4:5], off offset:3840
  global_load_dword v62, v[6:7], off offset:28
  global_load_dword v63, v[8:9], off offset:28
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_add_co_u32 v8, vcc, 32, v8
  v_addc_co_u32 v9, vcc, 0, v9, vcc
  s_waitcnt vmcnt(32)
  v_mul_f32 v26, v66, v18
  v_add_f32 v64, v26, v64
  v_mul_f32 v26, v66, v19
  v_add_f32 v65, v26, v65
  v_mul_f32 v26, v67, v64
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v67, v65
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v64, off
  global_store_dword v[96:97], v65, off offset:256
  v_mul_f32 v26, v70, v18
  v_add_f32 v68, v26, v68
  v_mul_f32 v26, v70, v19
  v_add_f32 v69, v26, v69
  v_mul_f32 v26, v71, v68
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v71, v69
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v68, off offset:512
  global_store_dword v[96:97], v69, off offset:768
  v_mul_f32 v26, v74, v18
  v_add_f32 v72, v26, v72
  v_mul_f32 v26, v74, v19
  v_add_f32 v73, v26, v73
  v_mul_f32 v26, v75, v72
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v75, v73
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v72, off offset:1024
  global_store_dword v[96:97], v73, off offset:1280
  v_mul_f32 v26, v78, v18
  v_add_f32 v76, v26, v76
  v_mul_f32 v26, v78, v19
  v_add_f32 v77, v26, v77
  v_mul_f32 v26, v79, v76
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v79, v77
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v76, off offset:1536
  global_store_dword v[96:97], v77, off offset:1792
  v_mul_f32 v26, v82, v18
  v_add_f32 v80, v26, v80
  v_mul_f32 v26, v82, v19
  v_add_f32 v81, v26, v81
  v_mul_f32 v26, v83, v80
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v83, v81
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v80, off offset:2048
  global_store_dword v[96:97], v81, off offset:2304
  v_mul_f32 v26, v86, v18
  v_add_f32 v84, v26, v84
  v_mul_f32 v26, v86, v19
  v_add_f32 v85, v26, v85
  v_mul_f32 v26, v87, v84
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v87, v85
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v84, off offset:2560
  global_store_dword v[96:97], v85, off offset:2816
  v_mul_f32 v26, v90, v18
  v_add_f32 v88, v26, v88
  v_mul_f32 v26, v90, v19
  v_add_f32 v89, v26, v89
  v_mul_f32 v26, v91, v88
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v91, v89
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v88, off offset:3072
  global_store_dword v[96:97], v89, off offset:3328
  v_mul_f32 v26, v94, v18
  v_add_f32 v92, v26, v92
  v_mul_f32 v26, v94, v19
  v_add_f32 v93, v26, v93
  v_mul_f32 v26, v95, v92
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v95, v93
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v92, off offset:3584
  global_store_dword v[96:97], v93, off offset:3840
  v_add_co_u32 v96, vcc, 0x1000, v96
  v_addc_co_u32 v97, vcc, 0, v97, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v64, v[4:5], off
  global_load_dword v65, v[4:5], off offset:256
  global_load_dword v66, v[6:7], off
  global_load_dword v67, v[8:9], off
  global_load_dword v68, v[4:5], off offset:512
  global_load_dword v69, v[4:5], off offset:768
  global_load_dword v70, v[6:7], off offset:4
  global_load_dword v71, v[8:9], off offset:4
  global_load_dword v72, v[4:5], off offset:1024
  global_load_dword v73, v[4:5], off offset:1280
  global_load_dword v74, v[6:7], off offset:8
  global_load_dword v75, v[8:9], off offset:8
  global_load_dword v76, v[4:5], off offset:1536
  global_load_dword v77, v[4:5], off offset:1792
  global_load_dword v78, v[6:7], off offset:12
  global_load_dword v79, v[8:9], off offset:12
  global_load_dword v80, v[4:5], off offset:2048
  global_load_dword v81, v[4:5], off offset:2304
  global_load_dword v82, v[6:7], off offset:16
  global_load_dword v83, v[8:9], off offset:16
  global_load_dword v84, v[4:5], off offset:2560
  global_load_dword v85, v[4:5], off offset:2816
  global_load_dword v86, v[6:7], off offset:20
  global_load_dword v87, v[8:9], off offset:20
  global_load_dword v88, v[4:5], off offset:3072
  global_load_dword v89, v[4:5], off offset:3328
  global_load_dword v90, v[6:7], off offset:24
  global_load_dword v91, v[8:9], off offset:24
  global_load_dword v92, v[4:5], off offset:3584
  global_load_dword v93, v[4:5], off offset:3840
  global_load_dword v94, v[6:7], off offset:28
  global_load_dword v95, v[8:9], off offset:28
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_add_co_u32 v8, vcc, 32, v8
  v_addc_co_u32 v9, vcc, 0, v9, vcc
  s_waitcnt vmcnt(32)
  v_mul_f32 v26, v34, v18
  v_add_f32 v32, v26, v32
  v_mul_f32 v26, v34, v19
  v_add_f32 v33, v26, v33
  v_mul_f32 v26, v35, v32
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v35, v33
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v32, off
  global_store_dword v[96:97], v33, off offset:256
  v_mul_f32 v26, v38, v18
  v_add_f32 v36, v26, v36
  v_mul_f32 v26, v38, v19
  v_add_f32 v37, v26, v37
  v_mul_f32 v26, v39, v36
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v39, v37
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v36, off offset:512
  global_store_dword v[96:97], v37, off offset:768
  v_mul_f32 v26, v42, v18
  v_add_f32 v40, v26, v40
  v_mul_f32 v26, v42, v19
  v_add_f32 v41, v26, v41
  v_mul_f32 v26, v43, v40
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v43, v41
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v40, off offset:1024
  global_store_dword v[96:97], v41, off offset:1280
  v_mul_f32 v26, v46, v18
  v_add_f32 v44, v26, v44
  v_mul_f32 v26, v46, v19
  v_add_f32 v45, v26, v45
  v_mul_f32 v26, v47, v44
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v47, v45
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v44, off offset:1536
  global_store_dword v[96:97], v45, off offset:1792
  v_mul_f32 v26, v50, v18
  v_add_f32 v48, v26, v48
  v_mul_f32 v26, v50, v19
  v_add_f32 v49, v26, v49
  v_mul_f32 v26, v51, v48
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v51, v49
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v48, off offset:2048
  global_store_dword v[96:97], v49, off offset:2304
  v_mul_f32 v26, v54, v18
  v_add_f32 v52, v26, v52
  v_mul_f32 v26, v54, v19
  v_add_f32 v53, v26, v53
  v_mul_f32 v26, v55, v52
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v55, v53
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v52, off offset:2560
  global_store_dword v[96:97], v53, off offset:2816
  v_mul_f32 v26, v58, v18
  v_add_f32 v56, v26, v56
  v_mul_f32 v26, v58, v19
  v_add_f32 v57, v26, v57
  v_mul_f32 v26, v59, v56
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v59, v57
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v56, off offset:3072
  global_store_dword v[96:97], v57, off offset:3328
  v_mul_f32 v26, v62, v18
  v_add_f32 v60, v26, v60
  v_mul_f32 v26, v62, v19
  v_add_f32 v61, v26, v61
  v_mul_f32 v26, v63, v60
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v63, v61
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v60, off offset:3584
  global_store_dword v[96:97], v61, off offset:3840
  v_add_co_u32 v96, vcc, 0x1000, v96
  v_addc_co_u32 v97, vcc, 0, v97, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v32, v[4:5], off
  global_load_dword v33, v[4:5], off offset:256
  global_load_dword v34, v[6:7], off
  global_load_dword v35, v[8:9], off
  global_load_dword v36, v[4:5], off offset:512
  global_load_dword v37, v[4:5], off offset:768
  global_load_dword v38, v[6:7], off offset:4
  global_load_dword v39, v[8:9], off offset:4
  global_load_dword v40, v[4:5], off offset:1024
  global_load_dword v41, v[4:5], off offset:1280
  global_load_dword v42, v[6:7], off offset:8
  global_load_dword v43, v[8:9], off offset:8
  global_load_dword v44, v[4:5], off offset:1536
  global_load_dword v45, v[4:5], off offset:1792
  global_load_dword v46, v[6:7], off offset:12
  global_load_dword v47, v[8:9], off offset:12
  global_load_dword v48, v[4:5], off offset:2048
  global_load_dword v49, v[4:5], off offset:2304
  global_load_dword v50, v[6:7], off offset:16
  global_load_dword v51, v[8:9], off offset:16
  global_load_dword v52, v[4:5], off offset:2560
  global_load_dword v53, v[4:5], off offset:2816
  global_load_dword v54, v[6:7], off offset:20
  global_load_dword v55, v[8:9], off offset:20
  global_load_dword v56, v[4:5], off offset:3072
  global_load_dword v57, v[4:5], off offset:3328
  global_load_dword v58, v[6:7], off offset:24
  global_load_dword v59, v[8:9], off offset:24
  global_load_dword v60, v[4:5], off offset:3584
  global_load_dword v61, v[4:5], off offset:3840
  global_load_dword v62, v[6:7], off offset:28
  global_load_dword v63, v[8:9], off offset:28
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_add_co_u32 v8, vcc, 32, v8
  v_addc_co_u32 v9, vcc, 0, v9, vcc
  s_waitcnt vmcnt(32)
  v_mul_f32 v26, v66, v18
  v_add_f32 v64, v26, v64
  v_mul_f32 v26, v66, v19
  v_add_f32 v65, v26, v65
  v_mul_f32 v26, v67, v64
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v67, v65
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v64, off
  global_store_dword v[96:97], v65, off offset:256
  v_mul_f32 v26, v70, v18
  v_add_f32 v68, v26, v68
  v_mul_f32 v26, v70, v19
  v_add_f32 v69, v26, v69
  v_mul_f32 v26, v71, v68
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v71, v69
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v68, off offset:512
  global_store_dword v[96:97], v69, off offset:768
  v_mul_f32 v26, v74, v18
  v_add_f32 v72, v26, v72
  v_mul_f32 v26, v74, v19
  v_add_f32 v73, v26, v73
  v_mul_f32 v26, v75, v72
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v75, v73
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v72, off offset:1024
  global_store_dword v[96:97], v73, off offset:1280
  v_mul_f32 v26, v78, v18
  v_add_f32 v76, v26, v76
  v_mul_f32 v26, v78, v19
  v_add_f32 v77, v26, v77
  v_mul_f32 v26, v79, v76
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v79, v77
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v76, off offset:1536
  global_store_dword v[96:97], v77, off offset:1792
  v_mul_f32 v26, v82, v18
  v_add_f32 v80, v26, v80
  v_mul_f32 v26, v82, v19
  v_add_f32 v81, v26, v81
  v_mul_f32 v26, v83, v80
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v83, v81
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v80, off offset:2048
  global_store_dword v[96:97], v81, off offset:2304
  v_mul_f32 v26, v86, v18
  v_add_f32 v84, v26, v84
  v_mul_f32 v26, v86, v19
  v_add_f32 v85, v26, v85
  v_mul_f32 v26, v87, v84
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v87, v85
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v84, off offset:2560
  global_store_dword v[96:97], v85, off offset:2816
  v_mul_f32 v26, v90, v18
  v_add_f32 v88, v26, v88
  v_mul_f32 v26, v90, v19
  v_add_f32 v89, v26, v89
  v_mul_f32 v26, v91, v88
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v91, v89
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v88, off offset:3072
  global_store_dword v[96:97], v89, off offset:3328
  v_mul_f32 v26, v94, v18
  v_add_f32 v92, v26, v92
  v_mul_f32 v26, v94, v19
  v_add_f32 v93, v26, v93
  v_mul_f32 v26, v95, v92
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v95, v93
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v92, off offset:3584
  global_store_dword v[96:97], v93, off offset:3840
  v_add_co_u32 v96, vcc, 0x1000, v96
  v_addc_co_u32 v97, vcc, 0, v97, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v64, v[4:5], off
  global_load_dword v65, v[4:5], off offset:256
  global_load_dword v66, v[6:7], off
  global_load_dword v67, v[8:9], off
  global_load_dword v68, v[4:5], off offset:512
  global_load_dword v69, v[4:5], off offset:768
  global_load_dword v70, v[6:7], off offset:4
  global_load_dword v71, v[8:9], off offset:4
  global_load_dword v72, v[4:5], off offset:1024
  global_load_dword v73, v[4:5], off offset:1280
  global_load_dword v74, v[6:7], off offset:8
  global_load_dword v75, v[8:9], off offset:8
  global_load_dword v76, v[4:5], off offset:1536
  global_load_dword v77, v[4:5], off offset:1792
  global_load_dword v78, v[6:7], off offset:12
  global_load_dword v79, v[8:9], off offset:12
  global_load_dword v80, v[4:5], off offset:2048
  global_load_dword v81, v[4:5], off offset:2304
  global_load_dword v82, v[6:7], off offset:16
  global_load_dword v83, v[8:9], off offset:16
  global_load_dword v84, v[4:5], off offset:2560
  global_load_dword v85, v[4:5], off offset:2816
  global_load_dword v86, v[6:7], off offset:20
  global_load_dword v87, v[8:9], off offset:20
  global_load_dword v88, v[4:5], off offset:3072
  global_load_dword v89, v[4:5], off offset:3328
  global_load_dword v90, v[6:7], off offset:24
  global_load_dword v91, v[8:9], off offset:24
  global_load_dword v92, v[4:5], off offset:3584
  global_load_dword v93, v[4:5], off offset:3840
  global_load_dword v94, v[6:7], off offset:28
  global_load_dword v95, v[8:9], off offset:28
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_add_co_u32 v8, vcc, 32, v8
  v_addc_co_u32 v9, vcc, 0, v9, vcc
  s_waitcnt vmcnt(32)
  v_mul_f32 v26, v34, v18
  v_add_f32 v32, v26, v32
  v_mul_f32 v26, v34, v19
  v_add_f32 v33, v26, v33
  v_mul_f32 v26, v35, v32
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v35, v33
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v32, off
  global_store_dword v[96:97], v33, off offset:256
  v_mul_f32 v26, v38, v18
  v_add_f32 v36, v26, v36
  v_mul_f32 v26, v38, v19
  v_add_f32 v37, v26, v37
  v_mul_f32 v26, v39, v36
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v39, v37
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v36, off offset:512
  global_store_dword v[96:97], v37, off offset:768
  v_mul_f32 v26, v42, v18
  v_add_f32 v40, v26, v40
  v_mul_f32 v26, v42, v19
  v_add_f32 v41, v26, v41
  v_mul_f32 v26, v43, v40
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v43, v41
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v40, off offset:1024
  global_store_dword v[96:97], v41, off offset:1280
  v_mul_f32 v26, v46, v18
  v_add_f32 v44, v26, v44
  v_mul_f32 v26, v46, v19
  v_add_f32 v45, v26, v45
  v_mul_f32 v26, v47, v44
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v47, v45
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v44, off offset:1536
  global_store_dword v[96:97], v45, off offset:1792
  v_mul_f32 v26, v50, v18
  v_add_f32 v48, v26, v48
  v_mul_f32 v26, v50, v19
  v_add_f32 v49, v26, v49
  v_mul_f32 v26, v51, v48
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v51, v49
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v48, off offset:2048
  global_store_dword v[96:97], v49, off offset:2304
  v_mul_f32 v26, v54, v18
  v_add_f32 v52, v26, v52
  v_mul_f32 v26, v54, v19
  v_add_f32 v53, v26, v53
  v_mul_f32 v26, v55, v52
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v55, v53
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v52, off offset:2560
  global_store_dword v[96:97], v53, off offset:2816
  v_mul_f32 v26, v58, v18
  v_add_f32 v56, v26, v56
  v_mul_f32 v26, v58, v19
  v_add_f32 v57, v26, v57
  v_mul_f32 v26, v59, v56
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v59, v57
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v56, off offset:3072
  global_store_dword v[96:97], v57, off offset:3328
  v_mul_f32 v26, v62, v18
  v_add_f32 v60, v26, v60
  v_mul_f32 v26, v62, v19
  v_add_f32 v61, v26, v61
  v_mul_f32 v26, v63, v60
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v63, v61
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v60, off offset:3584
  global_store_dword v[96:97], v61, off offset:3840
  v_add_co_u32 v96, vcc, 0x1000, v96
  v_addc_co_u32 v97, vcc, 0, v97, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v32, v[4:5], off
  global_load_dword v33, v[4:5], off offset:256
  global_load_dword v34, v[6:7], off
  global_load_dword v35, v[8:9], off
  global_load_dword v36, v[4:5], off offset:512
  global_load_dword v37, v[4:5], off offset:768
  global_load_dword v38, v[6:7], off offset:4
  global_load_dword v39, v[8:9], off offset:4
  global_load_dword v40, v[4:5], off offset:1024
  global_load_dword v41, v[4:5], off offset:1280
  global_load_dword v42, v[6:7], off offset:8
  global_load_dword v43, v[8:9], off offset:8
  global_load_dword v44, v[4:5], off offset:1536
  global_load_dword v45, v[4:5], off offset:1792
  global_load_dword v46, v[6:7], off offset:12
  global_load_dword v47, v[8:9], off offset:12
  global_load_dword v48, v[4:5], off offset:2048
  global_load_dword v49, v[4:5], off offset:2304
  global_load_dword v50, v[6:7], off offset:16
  global_load_dword v51, v[8:9], off offset:16
  global_load_dword v52, v[4:5], off offset:2560
  global_load_dword v53, v[4:5], off offset:2816
  global_load_dword v54, v[6:7], off offset:20
  global_load_dword v55, v[8:9], off offset:20
  global_load_dword v56, v[4:5], off offset:3072
  global_load_dword v57, v[4:5], off offset:3328
  global_load_dword v58, v[6:7], off offset:24
  global_load_dword v59, v[8:9], off offset:24
  global_load_dword v60, v[4:5], off offset:3584
  global_load_dword v61, v[4:5], off offset:3840
  global_load_dword v62, v[6:7], off offset:28
  global_load_dword v63, v[8:9], off offset:28
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_add_co_u32 v8, vcc, 32, v8
  v_addc_co_u32 v9, vcc, 0, v9, vcc
  s_waitcnt vmcnt(32)
  v_mul_f32 v26, v66, v18
  v_add_f32 v64, v26, v64
  v_mul_f32 v26, v66, v19
  v_add_f32 v65, v26, v65
  v_mul_f32 v26, v67, v64
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v67, v65
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v64, off
  global_store_dword v[96:97], v65, off offset:256
  v_mul_f32 v26, v70, v18
  v_add_f32 v68, v26, v68
  v_mul_f32 v26, v70, v19
  v_add_f32 v69, v26, v69
  v_mul_f32 v26, v71, v68
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v71, v69
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v68, off offset:512
  global_store_dword v[96:97], v69, off offset:768
  v_mul_f32 v26, v74, v18
  v_add_f32 v72, v26, v72
  v_mul_f32 v26, v74, v19
  v_add_f32 v73, v26, v73
  v_mul_f32 v26, v75, v72
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v75, v73
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v72, off offset:1024
  global_store_dword v[96:97], v73, off offset:1280
  v_mul_f32 v26, v78, v18
  v_add_f32 v76, v26, v76
  v_mul_f32 v26, v78, v19
  v_add_f32 v77, v26, v77
  v_mul_f32 v26, v79, v76
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v79, v77
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v76, off offset:1536
  global_store_dword v[96:97], v77, off offset:1792
  v_mul_f32 v26, v82, v18
  v_add_f32 v80, v26, v80
  v_mul_f32 v26, v82, v19
  v_add_f32 v81, v26, v81
  v_mul_f32 v26, v83, v80
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v83, v81
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v80, off offset:2048
  global_store_dword v[96:97], v81, off offset:2304
  v_mul_f32 v26, v86, v18
  v_add_f32 v84, v26, v84
  v_mul_f32 v26, v86, v19
  v_add_f32 v85, v26, v85
  v_mul_f32 v26, v87, v84
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v87, v85
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v84, off offset:2560
  global_store_dword v[96:97], v85, off offset:2816
  v_mul_f32 v26, v90, v18
  v_add_f32 v88, v26, v88
  v_mul_f32 v26, v90, v19
  v_add_f32 v89, v26, v89
  v_mul_f32 v26, v91, v88
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v91, v89
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v88, off offset:3072
  global_store_dword v[96:97], v89, off offset:3328
  v_mul_f32 v26, v94, v18
  v_add_f32 v92, v26, v92
  v_mul_f32 v26, v94, v19
  v_add_f32 v93, v26, v93
  v_mul_f32 v26, v95, v92
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v95, v93
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v92, off offset:3584
  global_store_dword v[96:97], v93, off offset:3840
  v_add_co_u32 v96, vcc, 0x1000, v96
  v_addc_co_u32 v97, vcc, 0, v97, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v64, v[4:5], off
  global_load_dword v65, v[4:5], off offset:256
  global_load_dword v66, v[6:7], off
  global_load_dword v67, v[8:9], off
  global_load_dword v68, v[4:5], off offset:512
  global_load_dword v69, v[4:5], off offset:768
  global_load_dword v70, v[6:7], off offset:4
  global_load_dword v71, v[8:9], off offset:4
  global_load_dword v72, v[4:5], off offset:1024
  global_load_dword v73, v[4:5], off offset:1280
  global_load_dword v74, v[6:7], off offset:8
  global_load_dword v75, v[8:9], off offset:8
  global_load_dword v76, v[4:5], off offset:1536
  global_load_dword v77, v[4:5], off offset:1792
  global_load_dword v78, v[6:7], off offset:12
  global_load_dword v79, v[8:9], off offset:12
  global_load_dword v80, v[4:5], off offset:2048
  global_load_dword v81, v[4:5], off offset:2304
  global_load_dword v82, v[6:7], off offset:16
  global_load_dword v83, v[8:9], off offset:16
  global_load_dword v84, v[4:5], off offset:2560
  global_load_dword v85, v[4:5], off offset:2816
  global_load_dword v86, v[6:7], off offset:20
  global_load_dword v87, v[8:9], off offset:20
  global_load_dword v88, v[4:5], off offset:3072
  global_load_dword v89, v[4:5], off offset:3328
  global_load_dword v90, v[6:7], off offset:24
  global_load_dword v91, v[8:9], off offset:24
  global_load_dword v92, v[4:5], off offset:3584
  global_load_dword v93, v[4:5], off offset:3840
  global_load_dword v94, v[6:7], off offset:28
  global_load_dword v95, v[8:9], off offset:28
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_add_co_u32 v8, vcc, 32, v8
  v_addc_co_u32 v9, vcc, 0, v9, vcc
  s_waitcnt vmcnt(32)
  v_mul_f32 v26, v34, v18
  v_add_f32 v32, v26, v32
  v_mul_f32 v26, v34, v19
  v_add_f32 v33, v26, v33
  v_mul_f32 v26, v35, v32
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v35, v33
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v32, off
  global_store_dword v[96:97], v33, off offset:256
  v_mul_f32 v26, v38, v18
  v_add_f32 v36, v26, v36
  v_mul_f32 v26, v38, v19
  v_add_f32 v37, v26, v37
  v_mul_f32 v26, v39, v36
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v39, v37
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v36, off offset:512
  global_store_dword v[96:97], v37, off offset:768
  v_mul_f32 v26, v42, v18
  v_add_f32 v40, v26, v40
  v_mul_f32 v26, v42, v19
  v_add_f32 v41, v26, v41
  v_mul_f32 v26, v43, v40
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v43, v41
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v40, off offset:1024
  global_store_dword v[96:97], v41, off offset:1280
  v_mul_f32 v26, v46, v18
  v_add_f32 v44, v26, v44
  v_mul_f32 v26, v46, v19
  v_add_f32 v45, v26, v45
  v_mul_f32 v26, v47, v44
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v47, v45
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v44, off offset:1536
  global_store_dword v[96:97], v45, off offset:1792
  v_mul_f32 v26, v50, v18
  v_add_f32 v48, v26, v48
  v_mul_f32 v26, v50, v19
  v_add_f32 v49, v26, v49
  v_mul_f32 v26, v51, v48
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v51, v49
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v48, off offset:2048
  global_store_dword v[96:97], v49, off offset:2304
  v_mul_f32 v26, v54, v18
  v_add_f32 v52, v26, v52
  v_mul_f32 v26, v54, v19
  v_add_f32 v53, v26, v53
  v_mul_f32 v26, v55, v52
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v55, v53
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v52, off offset:2560
  global_store_dword v[96:97], v53, off offset:2816
  v_mul_f32 v26, v58, v18
  v_add_f32 v56, v26, v56
  v_mul_f32 v26, v58, v19
  v_add_f32 v57, v26, v57
  v_mul_f32 v26, v59, v56
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v59, v57
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v56, off offset:3072
  global_store_dword v[96:97], v57, off offset:3328
  v_mul_f32 v26, v62, v18
  v_add_f32 v60, v26, v60
  v_mul_f32 v26, v62, v19
  v_add_f32 v61, v26, v61
  v_mul_f32 v26, v63, v60
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v63, v61
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v60, off offset:3584
  global_store_dword v[96:97], v61, off offset:3840
  v_add_co_u32 v96, vcc, 0x1000, v96
  v_addc_co_u32 v97, vcc, 0, v97, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v32, v[4:5], off
  global_load_dword v33, v[4:5], off offset:256
  global_load_dword v34, v[6:7], off
  global_load_dword v35, v[8:9], off
  global_load_dword v36, v[4:5], off offset:512
  global_load_dword v37, v[4:5], off offset:768
  global_load_dword v38, v[6:7], off offset:4
  global_load_dword v39, v[8:9], off offset:4
  global_load_dword v40, v[4:5], off offset:1024
  global_load_dword v41, v[4:5], off offset:1280
  global_load_dword v42, v[6:7], off offset:8
  global_load_dword v43, v[8:9], off offset:8
  global_load_dword v44, v[4:5], off offset:1536
  global_load_dword v45, v[4:5], off offset:1792
  global_load_dword v46, v[6:7], off offset:12
  global_load_dword v47, v[8:9], off offset:12
  global_load_dword v48, v[4:5], off offset:2048
  global_load_dword v49, v[4:5], off offset:2304
  global_load_dword v50, v[6:7], off offset:16
  global_load_dword v51, v[8:9], off offset:16
  global_load_dword v52, v[4:5], off offset:2560
  global_load_dword v53, v[4:5], off offset:2816
  global_load_dword v54, v[6:7], off offset:20
  global_load_dword v55, v[8:9], off offset:20
  global_load_dword v56, v[4:5], off offset:3072
  global_load_dword v57, v[4:5], off offset:3328
  global_load_dword v58, v[6:7], off offset:24
  global_load_dword v59, v[8:9], off offset:24
  global_load_dword v60, v[4:5], off offset:3584
  global_load_dword v61, v[4:5], off offset:3840
  global_load_dword v62, v[6:7], off offset:28
  global_load_dword v63, v[8:9], off offset:28
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_add_co_u32 v8, vcc, 32, v8
  v_addc_co_u32 v9, vcc, 0, v9, vcc
  s_waitcnt vmcnt(32)
  v_mul_f32 v26, v66, v18
  v_add_f32 v64, v26, v64
  v_mul_f32 v26, v66, v19
  v_add_f32 v65, v26, v65
  v_mul_f32 v26, v67, v64
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v67, v65
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v64, off
  global_store_dword v[96:97], v65, off offset:256
  v_mul_f32 v26, v70, v18
  v_add_f32 v68, v26, v68
  v_mul_f32 v26, v70, v19
  v_add_f32 v69, v26, v69
  v_mul_f32 v26, v71, v68
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v71, v69
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v68, off offset:512
  global_store_dword v[96:97], v69, off offset:768
  v_mul_f32 v26, v74, v18
  v_add_f32 v72, v26, v72
  v_mul_f32 v26, v74, v19
  v_add_f32 v73, v26, v73
  v_mul_f32 v26, v75, v72
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v75, v73
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v72, off offset:1024
  global_store_dword v[96:97], v73, off offset:1280
  v_mul_f32 v26, v78, v18
  v_add_f32 v76, v26, v76
  v_mul_f32 v26, v78, v19
  v_add_f32 v77, v26, v77
  v_mul_f32 v26, v79, v76
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v79, v77
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v76, off offset:1536
  global_store_dword v[96:97], v77, off offset:1792
  v_mul_f32 v26, v82, v18
  v_add_f32 v80, v26, v80
  v_mul_f32 v26, v82, v19
  v_add_f32 v81, v26, v81
  v_mul_f32 v26, v83, v80
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v83, v81
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v80, off offset:2048
  global_store_dword v[96:97], v81, off offset:2304
  v_mul_f32 v26, v86, v18
  v_add_f32 v84, v26, v84
  v_mul_f32 v26, v86, v19
  v_add_f32 v85, v26, v85
  v_mul_f32 v26, v87, v84
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v87, v85
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v84, off offset:2560
  global_store_dword v[96:97], v85, off offset:2816
  v_mul_f32 v26, v90, v18
  v_add_f32 v88, v26, v88
  v_mul_f32 v26, v90, v19
  v_add_f32 v89, v26, v89
  v_mul_f32 v26, v91, v88
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v91, v89
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v88, off offset:3072
  global_store_dword v[96:97], v89, off offset:3328
  v_mul_f32 v26, v94, v18
  v_add_f32 v92, v26, v92
  v_mul_f32 v26, v94, v19
  v_add_f32 v93, v26, v93
  v_mul_f32 v26, v95, v92
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v95, v93
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v92, off offset:3584
  global_store_dword v[96:97], v93, off offset:3840
  v_add_co_u32 v96, vcc, 0x1000, v96
  v_addc_co_u32 v97, vcc, 0, v97, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v64, v[4:5], off
  global_load_dword v65, v[4:5], off offset:256
  global_load_dword v66, v[6:7], off
  global_load_dword v67, v[8:9], off
  global_load_dword v68, v[4:5], off offset:512
  global_load_dword v69, v[4:5], off offset:768
  global_load_dword v70, v[6:7], off offset:4
  global_load_dword v71, v[8:9], off offset:4
  global_load_dword v72, v[4:5], off offset:1024
  global_load_dword v73, v[4:5], off offset:1280
  global_load_dword v74, v[6:7], off offset:8
  global_load_dword v75, v[8:9], off offset:8
  global_load_dword v76, v[4:5], off offset:1536
  global_load_dword v77, v[4:5], off offset:1792
  global_load_dword v78, v[6:7], off offset:12
  global_load_dword v79, v[8:9], off offset:12
  global_load_dword v80, v[4:5], off offset:2048
  global_load_dword v81, v[4:5], off offset:2304
  global_load_dword v82, v[6:7], off offset:16
  global_load_dword v83, v[8:9], off offset:16
  global_load_dword v84, v[4:5], off offset:2560
  global_load_dword v85, v[4:5], off offset:2816
  global_load_dword v86, v[6:7], off offset:20
  global_load_dword v87, v[8:9], off offset:20
  global_load_dword v88, v[4:5], off offset:3072
  global_load_dword v89, v[4:5], off offset:3328
  global_load_dword v90, v[6:7], off offset:24
  global_load_dword v91, v[8:9], off offset:24
  global_load_dword v92, v[4:5], off offset:3584
  global_load_dword v93, v[4:5], off offset:3840
  global_load_dword v94, v[6:7], off offset:28
  global_load_dword v95, v[8:9], off offset:28
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_add_co_u32 v8, vcc, 32, v8
  v_addc_co_u32 v9, vcc, 0, v9, vcc
  s_waitcnt vmcnt(32)
  v_mul_f32 v26, v34, v18
  v_add_f32 v32, v26, v32
  v_mul_f32 v26, v34, v19
  v_add_f32 v33, v26, v33
  v_mul_f32 v26, v35, v32
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v35, v33
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v32, off
  global_store_dword v[96:97], v33, off offset:256
  v_mul_f32 v26, v38, v18
  v_add_f32 v36, v26, v36
  v_mul_f32 v26, v38, v19
  v_add_f32 v37, v26, v37
  v_mul_f32 v26, v39, v36
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v39, v37
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v36, off offset:512
  global_store_dword v[96:97], v37, off offset:768
  v_mul_f32 v26, v42, v18
  v_add_f32 v40, v26, v40
  v_mul_f32 v26, v42, v19
  v_add_f32 v41, v26, v41
  v_mul_f32 v26, v43, v40
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v43, v41
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v40, off offset:1024
  global_store_dword v[96:97], v41, off offset:1280
  v_mul_f32 v26, v46, v18
  v_add_f32 v44, v26, v44
  v_mul_f32 v26, v46, v19
  v_add_f32 v45, v26, v45
  v_mul_f32 v26, v47, v44
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v47, v45
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v44, off offset:1536
  global_store_dword v[96:97], v45, off offset:1792
  v_mul_f32 v26, v50, v18
  v_add_f32 v48, v26, v48
  v_mul_f32 v26, v50, v19
  v_add_f32 v49, v26, v49
  v_mul_f32 v26, v51, v48
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v51, v49
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v48, off offset:2048
  global_store_dword v[96:97], v49, off offset:2304
  v_mul_f32 v26, v54, v18
  v_add_f32 v52, v26, v52
  v_mul_f32 v26, v54, v19
  v_add_f32 v53, v26, v53
  v_mul_f32 v26, v55, v52
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v55, v53
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v52, off offset:2560
  global_store_dword v[96:97], v53, off offset:2816
  v_mul_f32 v26, v58, v18
  v_add_f32 v56, v26, v56
  v_mul_f32 v26, v58, v19
  v_add_f32 v57, v26, v57
  v_mul_f32 v26, v59, v56
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v59, v57
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v56, off offset:3072
  global_store_dword v[96:97], v57, off offset:3328
  v_mul_f32 v26, v62, v18
  v_add_f32 v60, v26, v60
  v_mul_f32 v26, v62, v19
  v_add_f32 v61, v26, v61
  v_mul_f32 v26, v63, v60
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v63, v61
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v60, off offset:3584
  global_store_dword v[96:97], v61, off offset:3840
  v_add_co_u32 v96, vcc, 0x1000, v96
  v_addc_co_u32 v97, vcc, 0, v97, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v32, v[4:5], off
  global_load_dword v33, v[4:5], off offset:256
  global_load_dword v34, v[6:7], off
  global_load_dword v35, v[8:9], off
  global_load_dword v36, v[4:5], off offset:512
  global_load_dword v37, v[4:5], off offset:768
  global_load_dword v38, v[6:7], off offset:4
  global_load_dword v39, v[8:9], off offset:4
  global_load_dword v40, v[4:5], off offset:1024
  global_load_dword v41, v[4:5], off offset:1280
  global_load_dword v42, v[6:7], off offset:8
  global_load_dword v43, v[8:9], off offset:8
  global_load_dword v44, v[4:5], off offset:1536
  global_load_dword v45, v[4:5], off offset:1792
  global_load_dword v46, v[6:7], off offset:12
  global_load_dword v47, v[8:9], off offset:12
  global_load_dword v48, v[4:5], off offset:2048
  global_load_dword v49, v[4:5], off offset:2304
  global_load_dword v50, v[6:7], off offset:16
  global_load_dword v51, v[8:9], off offset:16
  global_load_dword v52, v[4:5], off offset:2560
  global_load_dword v53, v[4:5], off offset:2816
  global_load_dword v54, v[6:7], off offset:20
  global_load_dword v55, v[8:9], off offset:20
  global_load_dword v56, v[4:5], off offset:3072
  global_load_dword v57, v[4:5], off offset:3328
  global_load_dword v58, v[6:7], off offset:24
  global_load_dword v59, v[8:9], off offset:24
  global_load_dword v60, v[4:5], off offset:3584
  global_load_dword v61, v[4:5], off offset:3840
  global_load_dword v62, v[6:7], off offset:28
  global_load_dword v63, v[8:9], off offset:28
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_add_co_u32 v8, vcc, 32, v8
  v_addc_co_u32 v9, vcc, 0, v9, vcc
  s_waitcnt vmcnt(32)
  v_mul_f32 v26, v66, v18
  v_add_f32 v64, v26, v64
  v_mul_f32 v26, v66, v19
  v_add_f32 v65, v26, v65
  v_mul_f32 v26, v67, v64
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v67, v65
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v64, off
  global_store_dword v[96:97], v65, off offset:256
  v_mul_f32 v26, v70, v18
  v_add_f32 v68, v26, v68
  v_mul_f32 v26, v70, v19
  v_add_f32 v69, v26, v69
  v_mul_f32 v26, v71, v68
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v71, v69
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v68, off offset:512
  global_store_dword v[96:97], v69, off offset:768
  v_mul_f32 v26, v74, v18
  v_add_f32 v72, v26, v72
  v_mul_f32 v26, v74, v19
  v_add_f32 v73, v26, v73
  v_mul_f32 v26, v75, v72
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v75, v73
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v72, off offset:1024
  global_store_dword v[96:97], v73, off offset:1280
  v_mul_f32 v26, v78, v18
  v_add_f32 v76, v26, v76
  v_mul_f32 v26, v78, v19
  v_add_f32 v77, v26, v77
  v_mul_f32 v26, v79, v76
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v79, v77
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v76, off offset:1536
  global_store_dword v[96:97], v77, off offset:1792
  v_mul_f32 v26, v82, v18
  v_add_f32 v80, v26, v80
  v_mul_f32 v26, v82, v19
  v_add_f32 v81, v26, v81
  v_mul_f32 v26, v83, v80
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v83, v81
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v80, off offset:2048
  global_store_dword v[96:97], v81, off offset:2304
  v_mul_f32 v26, v86, v18
  v_add_f32 v84, v26, v84
  v_mul_f32 v26, v86, v19
  v_add_f32 v85, v26, v85
  v_mul_f32 v26, v87, v84
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v87, v85
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v84, off offset:2560
  global_store_dword v[96:97], v85, off offset:2816
  v_mul_f32 v26, v90, v18
  v_add_f32 v88, v26, v88
  v_mul_f32 v26, v90, v19
  v_add_f32 v89, v26, v89
  v_mul_f32 v26, v91, v88
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v91, v89
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v88, off offset:3072
  global_store_dword v[96:97], v89, off offset:3328
  v_mul_f32 v26, v94, v18
  v_add_f32 v92, v26, v92
  v_mul_f32 v26, v94, v19
  v_add_f32 v93, v26, v93
  v_mul_f32 v26, v95, v92
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v95, v93
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v92, off offset:3584
  global_store_dword v[96:97], v93, off offset:3840
  v_add_co_u32 v96, vcc, 0x1000, v96
  v_addc_co_u32 v97, vcc, 0, v97, vcc
  s_waitcnt vmcnt(16)
  global_load_dword v64, v[4:5], off
  global_load_dword v65, v[4:5], off offset:256
  global_load_dword v66, v[6:7], off
  global_load_dword v67, v[8:9], off
  global_load_dword v68, v[4:5], off offset:512
  global_load_dword v69, v[4:5], off offset:768
  global_load_dword v70, v[6:7], off offset:4
  global_load_dword v71, v[8:9], off offset:4
  global_load_dword v72, v[4:5], off offset:1024
  global_load_dword v73, v[4:5], off offset:1280
  global_load_dword v74, v[6:7], off offset:8
  global_load_dword v75, v[8:9], off offset:8
  global_load_dword v76, v[4:5], off offset:1536
  global_load_dword v77, v[4:5], off offset:1792
  global_load_dword v78, v[6:7], off offset:12
  global_load_dword v79, v[8:9], off offset:12
  global_load_dword v80, v[4:5], off offset:2048
  global_load_dword v81, v[4:5], off offset:2304
  global_load_dword v82, v[6:7], off offset:16
  global_load_dword v83, v[8:9], off offset:16
  global_load_dword v84, v[4:5], off offset:2560
  global_load_dword v85, v[4:5], off offset:2816
  global_load_dword v86, v[6:7], off offset:20
  global_load_dword v87, v[8:9], off offset:20
  global_load_dword v88, v[4:5], off offset:3072
  global_load_dword v89, v[4:5], off offset:3328
  global_load_dword v90, v[6:7], off offset:24
  global_load_dword v91, v[8:9], off offset:24
  global_load_dword v92, v[4:5], off offset:3584
  global_load_dword v93, v[4:5], off offset:3840
  global_load_dword v94, v[6:7], off offset:28
  global_load_dword v95, v[8:9], off offset:28
  v_add_co_u32 v4, vcc, 0x1000, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  v_add_co_u32 v6, vcc, 32, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_add_co_u32 v8, vcc, 32, v8
  v_addc_co_u32 v9, vcc, 0, v9, vcc
  s_waitcnt vmcnt(32)
  v_mul_f32 v26, v34, v18
  v_add_f32 v32, v26, v32
  v_mul_f32 v26, v34, v19
  v_add_f32 v33, v26, v33
  v_mul_f32 v26, v35, v32
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v35, v33
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v32, off
  global_store_dword v[96:97], v33, off offset:256
  v_mul_f32 v26, v38, v18
  v_add_f32 v36, v26, v36
  v_mul_f32 v26, v38, v19
  v_add_f32 v37, v26, v37
  v_mul_f32 v26, v39, v36
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v39, v37
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v36, off offset:512
  global_store_dword v[96:97], v37, off offset:768
  v_mul_f32 v26, v42, v18
  v_add_f32 v40, v26, v40
  v_mul_f32 v26, v42, v19
  v_add_f32 v41, v26, v41
  v_mul_f32 v26, v43, v40
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v43, v41
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v40, off offset:1024
  global_store_dword v[96:97], v41, off offset:1280
  v_mul_f32 v26, v46, v18
  v_add_f32 v44, v26, v44
  v_mul_f32 v26, v46, v19
  v_add_f32 v45, v26, v45
  v_mul_f32 v26, v47, v44
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v47, v45
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v44, off offset:1536
  global_store_dword v[96:97], v45, off offset:1792
  v_mul_f32 v26, v50, v18
  v_add_f32 v48, v26, v48
  v_mul_f32 v26, v50, v19
  v_add_f32 v49, v26, v49
  v_mul_f32 v26, v51, v48
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v51, v49
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v48, off offset:2048
  global_store_dword v[96:97], v49, off offset:2304
  v_mul_f32 v26, v54, v18
  v_add_f32 v52, v26, v52
  v_mul_f32 v26, v54, v19
  v_add_f32 v53, v26, v53
  v_mul_f32 v26, v55, v52
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v55, v53
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v52, off offset:2560
  global_store_dword v[96:97], v53, off offset:2816
  v_mul_f32 v26, v58, v18
  v_add_f32 v56, v26, v56
  v_mul_f32 v26, v58, v19
  v_add_f32 v57, v26, v57
  v_mul_f32 v26, v59, v56
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v59, v57
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v56, off offset:3072
  global_store_dword v[96:97], v57, off offset:3328
  v_mul_f32 v26, v62, v18
  v_add_f32 v60, v26, v60
  v_mul_f32 v26, v62, v19
  v_add_f32 v61, v26, v61
  v_mul_f32 v26, v63, v60
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v63, v61
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v60, off offset:3584
  global_store_dword v[96:97], v61, off offset:3840
  v_add_co_u32 v96, vcc, 0x1000, v96
  v_addc_co_u32 v97, vcc, 0, v97, vcc
  s_waitcnt vmcnt(16)
  v_mul_f32 v26, v66, v18
  v_add_f32 v64, v26, v64
  v_mul_f32 v26, v66, v19
  v_add_f32 v65, v26, v65
  v_mul_f32 v26, v67, v64
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v67, v65
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v64, off
  global_store_dword v[96:97], v65, off offset:256
  v_mul_f32 v26, v70, v18
  v_add_f32 v68, v26, v68
  v_mul_f32 v26, v70, v19
  v_add_f32 v69, v26, v69
  v_mul_f32 v26, v71, v68
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v71, v69
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v68, off offset:512
  global_store_dword v[96:97], v69, off offset:768
  v_mul_f32 v26, v74, v18
  v_add_f32 v72, v26, v72
  v_mul_f32 v26, v74, v19
  v_add_f32 v73, v26, v73
  v_mul_f32 v26, v75, v72
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v75, v73
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v72, off offset:1024
  global_store_dword v[96:97], v73, off offset:1280
  v_mul_f32 v26, v78, v18
  v_add_f32 v76, v26, v76
  v_mul_f32 v26, v78, v19
  v_add_f32 v77, v26, v77
  v_mul_f32 v26, v79, v76
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v79, v77
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v76, off offset:1536
  global_store_dword v[96:97], v77, off offset:1792
  v_mul_f32 v26, v82, v18
  v_add_f32 v80, v26, v80
  v_mul_f32 v26, v82, v19
  v_add_f32 v81, v26, v81
  v_mul_f32 v26, v83, v80
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v83, v81
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v80, off offset:2048
  global_store_dword v[96:97], v81, off offset:2304
  v_mul_f32 v26, v86, v18
  v_add_f32 v84, v26, v84
  v_mul_f32 v26, v86, v19
  v_add_f32 v85, v26, v85
  v_mul_f32 v26, v87, v84
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v87, v85
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v84, off offset:2560
  global_store_dword v[96:97], v85, off offset:2816
  v_mul_f32 v26, v90, v18
  v_add_f32 v88, v26, v88
  v_mul_f32 v26, v90, v19
  v_add_f32 v89, v26, v89
  v_mul_f32 v26, v91, v88
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v91, v89
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v88, off offset:3072
  global_store_dword v[96:97], v89, off offset:3328
  v_mul_f32 v26, v94, v18
  v_add_f32 v92, v26, v92
  v_mul_f32 v26, v94, v19
  v_add_f32 v93, v26, v93
  v_mul_f32 v26, v95, v92
  v_add_f32 v22, v26, v22
  v_mul_f32 v26, v95, v93
  v_add_f32 v23, v26, v23
  global_store_dword v[96:97], v92, off offset:3584
  global_store_dword v[96:97], v93, off offset:3840
  v_add_co_u32 v96, vcc, 0x1000, v96
  v_addc_co_u32 v97, vcc, 0, v97, vcc
  // BF16_ROUND_CORE0
  v_lshrrev_b32 v28, 16, v22
  v_and_b32 v28, 1, v28
  v_add_u32 v28, 0x7fff, v28
  v_add_u32 v28, v22, v28
  v_and_b32 v28, 0xffff0000, v28
  v_and_b32 v29, 0x7fffffff, v22
  v_mov_b32 v30, 0x7f800000
  v_cmp_gt_u32 vcc, v29, v30
  s_and_saveexec_b64 s[24:25], vcc
  v_mov_b32 v28, 0x7fc00000
  s_mov_b64 exec, s[24:25]
  v_mov_b32 v22, v28
  // END_BF16_ROUND_CORE0
  global_store_dword v[12:13], v22, off
  // BF16_ROUND_CORE1
  v_lshrrev_b32 v28, 16, v23
  v_and_b32 v28, 1, v28
  v_add_u32 v28, 0x7fff, v28
  v_add_u32 v28, v23, v28
  v_and_b32 v28, 0xffff0000, v28
  v_and_b32 v29, 0x7fffffff, v23
  v_mov_b32 v30, 0x7f800000
  v_cmp_gt_u32 vcc, v29, v30
  s_and_saveexec_b64 s[24:25], vcc
  v_mov_b32 v28, 0x7fc00000
  s_mov_b64 exec, s[24:25]
  v_mov_b32 v23, v28
  // END_BF16_ROUND_CORE1
  global_store_dword v[12:13], v23, off offset:256
.L99:
  s_endpgm
.Lgdnstate_step_end:
.size gdnstate_step, .Lgdnstate_step_end-gdnstate_step
.rodata
.p2align 6
.amdhsa_kernel gdnstate_step
  .amdhsa_user_sgpr_kernarg_segment_ptr 1
  .amdhsa_system_sgpr_workgroup_id_x 1
  .amdhsa_system_sgpr_workgroup_id_y 1
  .amdhsa_system_vgpr_workitem_id 0
  .amdhsa_kernarg_size 64
  .amdhsa_next_free_vgpr 104
  .amdhsa_next_free_sgpr 29
  .amdhsa_accum_offset 104
  .amdhsa_float_denorm_mode_32 3
.end_amdhsa_kernel
.amdgpu_metadata
---
amdhsa.version: [ 1, 2 ]
amdhsa.target: amdgcn-amd-amdhsa--gfx942
amdhsa.kernels:
  - .name: gdnstate_step
    .symbol: gdnstate_step.kd
    .kernarg_segment_size: 64
    .kernarg_segment_align: 8
    .group_segment_fixed_size: 0
    .private_segment_fixed_size: 0
    .wavefront_size: 64
    .sgpr_count: 35
    .vgpr_count: 104
    .agpr_count: 0
    .max_flat_workgroup_size: 64
    .args:
      - .name: qk
        .offset: 0
        .size: 8
        .value_kind: global_buffer
        .address_space: global
      - .name: value
        .offset: 8
        .size: 8
        .value_kind: global_buffer
        .address_space: global
      - .name: oldstate
        .offset: 16
        .size: 8
        .value_kind: global_buffer
        .address_space: global
      - .name: newstate
        .offset: 24
        .size: 8
        .value_kind: global_buffer
        .address_space: global
      - .name: output
        .offset: 32
        .size: 8
        .value_kind: global_buffer
        .address_space: global
      - .name: decay
        .offset: 40
        .size: 8
        .value_kind: global_buffer
        .address_space: global
      - .name: beta
        .offset: 48
        .size: 8
        .value_kind: global_buffer
        .address_space: global
      - .name: position
        .offset: 56
        .size: 8
        .value_kind: global_buffer
        .address_space: global
...
.end_amdgpu_metadata
