// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// LLVM18 independent encoding oracle only.
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text
.globl rmsnorm5120
.p2align 8
.type rmsnorm5120,@function
rmsnorm5120:
  s_load_dwordx4 s[4:7], s[0:1], 0
  s_load_dwordx2 s[8:9], s[0:1], 16
  s_load_dword s10, s[0:1], 24
  s_waitcnt lgkmcnt(0)
  s_sub_u32 s28, s2, s10
  s_cbranch_scc0 .L99
  s_sub_u32 s28, s3, 1
  s_cbranch_scc0 .L99
  v_and_b32 v0, 0x3ff, v0
  v_lshlrev_b32 v1, 2, v0
  v_mov_b32 v26, 0x5000
  v_mov_b32 v25, s2
  v_mul_lo_u32 v2, v25, v26
  v_mul_hi_u32 v3, v25, v26
  v_lshlrev_b32 v25, 4, v0
  v_add_co_u32 v2, vcc, v25, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  v_mov_b32 v6, v2
  v_mov_b32 v7, v3
  v_mov_b32 v27, s5
  v_add_co_u32 v2, vcc, s4, v2
  v_addc_co_u32 v3, vcc, v27, v3, vcc
  v_mov_b32 v27, s9
  v_add_co_u32 v6, vcc, s8, v6
  v_addc_co_u32 v7, vcc, v27, v7, vcc
  v_mov_b32 v18, v2
  v_mov_b32 v19, v3
  v_mov_b32 v4, v25
  v_mov_b32 v5, 0
  v_mov_b32 v27, s7
  v_add_co_u32 v4, vcc, s6, v4
  v_addc_co_u32 v5, vcc, v27, v5, vcc
  v_mov_b32 v16, 0
  global_load_dwordx4 v[32:35], v[2:3], off
  v_add_co_u32 v2, vcc, 0x400, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  global_load_dwordx4 v[36:39], v[2:3], off
  v_add_co_u32 v2, vcc, 0x400, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  global_load_dwordx4 v[40:43], v[2:3], off
  v_add_co_u32 v2, vcc, 0x400, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  global_load_dwordx4 v[44:47], v[2:3], off
  v_add_co_u32 v2, vcc, 0x400, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  global_load_dwordx4 v[48:51], v[2:3], off
  v_add_co_u32 v2, vcc, 0x400, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  global_load_dwordx4 v[52:55], v[2:3], off
  v_add_co_u32 v2, vcc, 0x400, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  global_load_dwordx4 v[56:59], v[2:3], off
  v_add_co_u32 v2, vcc, 0x400, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  global_load_dwordx4 v[60:63], v[2:3], off
  v_add_co_u32 v2, vcc, 0x400, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  global_load_dwordx4 v[64:67], v[2:3], off
  v_add_co_u32 v2, vcc, 0x400, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  global_load_dwordx4 v[68:71], v[2:3], off
  v_add_co_u32 v2, vcc, 0x400, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  global_load_dwordx4 v[72:75], v[2:3], off
  v_add_co_u32 v2, vcc, 0x400, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  global_load_dwordx4 v[76:79], v[2:3], off
  v_add_co_u32 v2, vcc, 0x400, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  global_load_dwordx4 v[80:83], v[2:3], off
  v_add_co_u32 v2, vcc, 0x400, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  global_load_dwordx4 v[84:87], v[2:3], off
  v_add_co_u32 v2, vcc, 0x400, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  global_load_dwordx4 v[88:91], v[2:3], off
  v_add_co_u32 v2, vcc, 0x400, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  global_load_dwordx4 v[92:95], v[2:3], off
  v_add_co_u32 v2, vcc, 0x400, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  global_load_dwordx4 v[96:99], v[2:3], off
  v_add_co_u32 v2, vcc, 0x400, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  global_load_dwordx4 v[100:103], v[2:3], off
  v_add_co_u32 v2, vcc, 0x400, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  global_load_dwordx4 v[104:107], v[2:3], off
  v_add_co_u32 v2, vcc, 0x400, v2
  v_addc_co_u32 v3, vcc, 0, v3, vcc
  global_load_dwordx4 v[108:111], v[2:3], off
  s_waitcnt vmcnt(0)
  v_fmac_f32 v16, v32, v32
  v_fmac_f32 v16, v33, v33
  v_fmac_f32 v16, v34, v34
  v_fmac_f32 v16, v35, v35
  v_fmac_f32 v16, v36, v36
  v_fmac_f32 v16, v37, v37
  v_fmac_f32 v16, v38, v38
  v_fmac_f32 v16, v39, v39
  v_fmac_f32 v16, v40, v40
  v_fmac_f32 v16, v41, v41
  v_fmac_f32 v16, v42, v42
  v_fmac_f32 v16, v43, v43
  v_fmac_f32 v16, v44, v44
  v_fmac_f32 v16, v45, v45
  v_fmac_f32 v16, v46, v46
  v_fmac_f32 v16, v47, v47
  v_fmac_f32 v16, v48, v48
  v_fmac_f32 v16, v49, v49
  v_fmac_f32 v16, v50, v50
  v_fmac_f32 v16, v51, v51
  v_fmac_f32 v16, v52, v52
  v_fmac_f32 v16, v53, v53
  v_fmac_f32 v16, v54, v54
  v_fmac_f32 v16, v55, v55
  v_fmac_f32 v16, v56, v56
  v_fmac_f32 v16, v57, v57
  v_fmac_f32 v16, v58, v58
  v_fmac_f32 v16, v59, v59
  v_fmac_f32 v16, v60, v60
  v_fmac_f32 v16, v61, v61
  v_fmac_f32 v16, v62, v62
  v_fmac_f32 v16, v63, v63
  v_fmac_f32 v16, v64, v64
  v_fmac_f32 v16, v65, v65
  v_fmac_f32 v16, v66, v66
  v_fmac_f32 v16, v67, v67
  v_fmac_f32 v16, v68, v68
  v_fmac_f32 v16, v69, v69
  v_fmac_f32 v16, v70, v70
  v_fmac_f32 v16, v71, v71
  v_fmac_f32 v16, v72, v72
  v_fmac_f32 v16, v73, v73
  v_fmac_f32 v16, v74, v74
  v_fmac_f32 v16, v75, v75
  v_fmac_f32 v16, v76, v76
  v_fmac_f32 v16, v77, v77
  v_fmac_f32 v16, v78, v78
  v_fmac_f32 v16, v79, v79
  v_fmac_f32 v16, v80, v80
  v_fmac_f32 v16, v81, v81
  v_fmac_f32 v16, v82, v82
  v_fmac_f32 v16, v83, v83
  v_fmac_f32 v16, v84, v84
  v_fmac_f32 v16, v85, v85
  v_fmac_f32 v16, v86, v86
  v_fmac_f32 v16, v87, v87
  v_fmac_f32 v16, v88, v88
  v_fmac_f32 v16, v89, v89
  v_fmac_f32 v16, v90, v90
  v_fmac_f32 v16, v91, v91
  v_fmac_f32 v16, v92, v92
  v_fmac_f32 v16, v93, v93
  v_fmac_f32 v16, v94, v94
  v_fmac_f32 v16, v95, v95
  v_fmac_f32 v16, v96, v96
  v_fmac_f32 v16, v97, v97
  v_fmac_f32 v16, v98, v98
  v_fmac_f32 v16, v99, v99
  v_fmac_f32 v16, v100, v100
  v_fmac_f32 v16, v101, v101
  v_fmac_f32 v16, v102, v102
  v_fmac_f32 v16, v103, v103
  v_fmac_f32 v16, v104, v104
  v_fmac_f32 v16, v105, v105
  v_fmac_f32 v16, v106, v106
  v_fmac_f32 v16, v107, v107
  v_fmac_f32 v16, v108, v108
  v_fmac_f32 v16, v109, v109
  v_fmac_f32 v16, v110, v110
  v_fmac_f32 v16, v111, v111
  v_xor_b32 v28, 0x80, v1
  ds_bpermute_b32 v27, v28, v16
  s_waitcnt lgkmcnt(0)
  v_add_f32 v16, v16, v27
  v_xor_b32 v28, 64, v1
  ds_bpermute_b32 v27, v28, v16
  s_waitcnt lgkmcnt(0)
  v_add_f32 v16, v16, v27
  v_xor_b32 v28, 32, v1
  ds_bpermute_b32 v27, v28, v16
  s_waitcnt lgkmcnt(0)
  v_add_f32 v16, v16, v27
  v_xor_b32 v28, 16, v1
  ds_bpermute_b32 v27, v28, v16
  s_waitcnt lgkmcnt(0)
  v_add_f32 v16, v16, v27
  v_xor_b32 v28, 8, v1
  ds_bpermute_b32 v27, v28, v16
  s_waitcnt lgkmcnt(0)
  v_add_f32 v16, v16, v27
  v_xor_b32 v28, 4, v1
  ds_bpermute_b32 v27, v28, v16
  s_waitcnt lgkmcnt(0)
  v_add_f32 v16, v16, v27
  v_mul_f32 v16, 0x394ccccd, v16
  v_add_f32 v16, 0x358637bd, v16
  v_rsq_f32 v17, v16
  s_nop 0
  global_load_dwordx4 v[112:115], v[4:5], off
  v_add_co_u32 v4, vcc, 0x400, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  global_load_dwordx4 v[116:119], v[4:5], off
  v_add_co_u32 v4, vcc, 0x400, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  global_load_dwordx4 v[120:123], v[4:5], off
  v_add_co_u32 v4, vcc, 0x400, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  global_load_dwordx4 v[124:127], v[4:5], off
  v_add_co_u32 v4, vcc, 0x400, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  global_load_dwordx4 v[128:131], v[4:5], off
  v_add_co_u32 v4, vcc, 0x400, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  global_load_dwordx4 v[132:135], v[4:5], off
  v_add_co_u32 v4, vcc, 0x400, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  global_load_dwordx4 v[136:139], v[4:5], off
  v_add_co_u32 v4, vcc, 0x400, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  global_load_dwordx4 v[140:143], v[4:5], off
  v_add_co_u32 v4, vcc, 0x400, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  global_load_dwordx4 v[144:147], v[4:5], off
  v_add_co_u32 v4, vcc, 0x400, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  global_load_dwordx4 v[148:151], v[4:5], off
  v_add_co_u32 v4, vcc, 0x400, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  global_load_dwordx4 v[152:155], v[4:5], off
  v_add_co_u32 v4, vcc, 0x400, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  global_load_dwordx4 v[156:159], v[4:5], off
  v_add_co_u32 v4, vcc, 0x400, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  global_load_dwordx4 v[160:163], v[4:5], off
  v_add_co_u32 v4, vcc, 0x400, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  global_load_dwordx4 v[164:167], v[4:5], off
  v_add_co_u32 v4, vcc, 0x400, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  global_load_dwordx4 v[168:171], v[4:5], off
  v_add_co_u32 v4, vcc, 0x400, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  global_load_dwordx4 v[172:175], v[4:5], off
  v_add_co_u32 v4, vcc, 0x400, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  global_load_dwordx4 v[176:179], v[4:5], off
  v_add_co_u32 v4, vcc, 0x400, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  global_load_dwordx4 v[180:183], v[4:5], off
  v_add_co_u32 v4, vcc, 0x400, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  global_load_dwordx4 v[184:187], v[4:5], off
  v_add_co_u32 v4, vcc, 0x400, v4
  v_addc_co_u32 v5, vcc, 0, v5, vcc
  global_load_dwordx4 v[188:191], v[4:5], off
  s_waitcnt vmcnt(0)
  v_mul_f32 v32, v17, v32
  v_add_f32 v112, 1.0, v112
  v_mul_f32 v32, v112, v32
  global_store_dword v[6:7], v32, off
  v_mul_f32 v33, v17, v33
  v_add_f32 v113, 1.0, v113
  v_mul_f32 v33, v113, v33
  global_store_dword v[6:7], v33, off offset:4
  v_mul_f32 v34, v17, v34
  v_add_f32 v114, 1.0, v114
  v_mul_f32 v34, v114, v34
  global_store_dword v[6:7], v34, off offset:8
  v_mul_f32 v35, v17, v35
  v_add_f32 v115, 1.0, v115
  v_mul_f32 v35, v115, v35
  global_store_dword v[6:7], v35, off offset:12
  v_add_co_u32 v6, vcc, 0x400, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mul_f32 v36, v17, v36
  v_add_f32 v116, 1.0, v116
  v_mul_f32 v36, v116, v36
  global_store_dword v[6:7], v36, off
  v_mul_f32 v37, v17, v37
  v_add_f32 v117, 1.0, v117
  v_mul_f32 v37, v117, v37
  global_store_dword v[6:7], v37, off offset:4
  v_mul_f32 v38, v17, v38
  v_add_f32 v118, 1.0, v118
  v_mul_f32 v38, v118, v38
  global_store_dword v[6:7], v38, off offset:8
  v_mul_f32 v39, v17, v39
  v_add_f32 v119, 1.0, v119
  v_mul_f32 v39, v119, v39
  global_store_dword v[6:7], v39, off offset:12
  v_add_co_u32 v6, vcc, 0x400, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mul_f32 v40, v17, v40
  v_add_f32 v120, 1.0, v120
  v_mul_f32 v40, v120, v40
  global_store_dword v[6:7], v40, off
  v_mul_f32 v41, v17, v41
  v_add_f32 v121, 1.0, v121
  v_mul_f32 v41, v121, v41
  global_store_dword v[6:7], v41, off offset:4
  v_mul_f32 v42, v17, v42
  v_add_f32 v122, 1.0, v122
  v_mul_f32 v42, v122, v42
  global_store_dword v[6:7], v42, off offset:8
  v_mul_f32 v43, v17, v43
  v_add_f32 v123, 1.0, v123
  v_mul_f32 v43, v123, v43
  global_store_dword v[6:7], v43, off offset:12
  v_add_co_u32 v6, vcc, 0x400, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mul_f32 v44, v17, v44
  v_add_f32 v124, 1.0, v124
  v_mul_f32 v44, v124, v44
  global_store_dword v[6:7], v44, off
  v_mul_f32 v45, v17, v45
  v_add_f32 v125, 1.0, v125
  v_mul_f32 v45, v125, v45
  global_store_dword v[6:7], v45, off offset:4
  v_mul_f32 v46, v17, v46
  v_add_f32 v126, 1.0, v126
  v_mul_f32 v46, v126, v46
  global_store_dword v[6:7], v46, off offset:8
  v_mul_f32 v47, v17, v47
  v_add_f32 v127, 1.0, v127
  v_mul_f32 v47, v127, v47
  global_store_dword v[6:7], v47, off offset:12
  v_add_co_u32 v6, vcc, 0x400, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mul_f32 v48, v17, v48
  v_add_f32 v128, 1.0, v128
  v_mul_f32 v48, v128, v48
  global_store_dword v[6:7], v48, off
  v_mul_f32 v49, v17, v49
  v_add_f32 v129, 1.0, v129
  v_mul_f32 v49, v129, v49
  global_store_dword v[6:7], v49, off offset:4
  v_mul_f32 v50, v17, v50
  v_add_f32 v130, 1.0, v130
  v_mul_f32 v50, v130, v50
  global_store_dword v[6:7], v50, off offset:8
  v_mul_f32 v51, v17, v51
  v_add_f32 v131, 1.0, v131
  v_mul_f32 v51, v131, v51
  global_store_dword v[6:7], v51, off offset:12
  v_add_co_u32 v6, vcc, 0x400, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mul_f32 v52, v17, v52
  v_add_f32 v132, 1.0, v132
  v_mul_f32 v52, v132, v52
  global_store_dword v[6:7], v52, off
  v_mul_f32 v53, v17, v53
  v_add_f32 v133, 1.0, v133
  v_mul_f32 v53, v133, v53
  global_store_dword v[6:7], v53, off offset:4
  v_mul_f32 v54, v17, v54
  v_add_f32 v134, 1.0, v134
  v_mul_f32 v54, v134, v54
  global_store_dword v[6:7], v54, off offset:8
  v_mul_f32 v55, v17, v55
  v_add_f32 v135, 1.0, v135
  v_mul_f32 v55, v135, v55
  global_store_dword v[6:7], v55, off offset:12
  v_add_co_u32 v6, vcc, 0x400, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mul_f32 v56, v17, v56
  v_add_f32 v136, 1.0, v136
  v_mul_f32 v56, v136, v56
  global_store_dword v[6:7], v56, off
  v_mul_f32 v57, v17, v57
  v_add_f32 v137, 1.0, v137
  v_mul_f32 v57, v137, v57
  global_store_dword v[6:7], v57, off offset:4
  v_mul_f32 v58, v17, v58
  v_add_f32 v138, 1.0, v138
  v_mul_f32 v58, v138, v58
  global_store_dword v[6:7], v58, off offset:8
  v_mul_f32 v59, v17, v59
  v_add_f32 v139, 1.0, v139
  v_mul_f32 v59, v139, v59
  global_store_dword v[6:7], v59, off offset:12
  v_add_co_u32 v6, vcc, 0x400, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mul_f32 v60, v17, v60
  v_add_f32 v140, 1.0, v140
  v_mul_f32 v60, v140, v60
  global_store_dword v[6:7], v60, off
  v_mul_f32 v61, v17, v61
  v_add_f32 v141, 1.0, v141
  v_mul_f32 v61, v141, v61
  global_store_dword v[6:7], v61, off offset:4
  v_mul_f32 v62, v17, v62
  v_add_f32 v142, 1.0, v142
  v_mul_f32 v62, v142, v62
  global_store_dword v[6:7], v62, off offset:8
  v_mul_f32 v63, v17, v63
  v_add_f32 v143, 1.0, v143
  v_mul_f32 v63, v143, v63
  global_store_dword v[6:7], v63, off offset:12
  v_add_co_u32 v6, vcc, 0x400, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mul_f32 v64, v17, v64
  v_add_f32 v144, 1.0, v144
  v_mul_f32 v64, v144, v64
  global_store_dword v[6:7], v64, off
  v_mul_f32 v65, v17, v65
  v_add_f32 v145, 1.0, v145
  v_mul_f32 v65, v145, v65
  global_store_dword v[6:7], v65, off offset:4
  v_mul_f32 v66, v17, v66
  v_add_f32 v146, 1.0, v146
  v_mul_f32 v66, v146, v66
  global_store_dword v[6:7], v66, off offset:8
  v_mul_f32 v67, v17, v67
  v_add_f32 v147, 1.0, v147
  v_mul_f32 v67, v147, v67
  global_store_dword v[6:7], v67, off offset:12
  v_add_co_u32 v6, vcc, 0x400, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mul_f32 v68, v17, v68
  v_add_f32 v148, 1.0, v148
  v_mul_f32 v68, v148, v68
  global_store_dword v[6:7], v68, off
  v_mul_f32 v69, v17, v69
  v_add_f32 v149, 1.0, v149
  v_mul_f32 v69, v149, v69
  global_store_dword v[6:7], v69, off offset:4
  v_mul_f32 v70, v17, v70
  v_add_f32 v150, 1.0, v150
  v_mul_f32 v70, v150, v70
  global_store_dword v[6:7], v70, off offset:8
  v_mul_f32 v71, v17, v71
  v_add_f32 v151, 1.0, v151
  v_mul_f32 v71, v151, v71
  global_store_dword v[6:7], v71, off offset:12
  v_add_co_u32 v6, vcc, 0x400, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mul_f32 v72, v17, v72
  v_add_f32 v152, 1.0, v152
  v_mul_f32 v72, v152, v72
  global_store_dword v[6:7], v72, off
  v_mul_f32 v73, v17, v73
  v_add_f32 v153, 1.0, v153
  v_mul_f32 v73, v153, v73
  global_store_dword v[6:7], v73, off offset:4
  v_mul_f32 v74, v17, v74
  v_add_f32 v154, 1.0, v154
  v_mul_f32 v74, v154, v74
  global_store_dword v[6:7], v74, off offset:8
  v_mul_f32 v75, v17, v75
  v_add_f32 v155, 1.0, v155
  v_mul_f32 v75, v155, v75
  global_store_dword v[6:7], v75, off offset:12
  v_add_co_u32 v6, vcc, 0x400, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mul_f32 v76, v17, v76
  v_add_f32 v156, 1.0, v156
  v_mul_f32 v76, v156, v76
  global_store_dword v[6:7], v76, off
  v_mul_f32 v77, v17, v77
  v_add_f32 v157, 1.0, v157
  v_mul_f32 v77, v157, v77
  global_store_dword v[6:7], v77, off offset:4
  v_mul_f32 v78, v17, v78
  v_add_f32 v158, 1.0, v158
  v_mul_f32 v78, v158, v78
  global_store_dword v[6:7], v78, off offset:8
  v_mul_f32 v79, v17, v79
  v_add_f32 v159, 1.0, v159
  v_mul_f32 v79, v159, v79
  global_store_dword v[6:7], v79, off offset:12
  v_add_co_u32 v6, vcc, 0x400, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mul_f32 v80, v17, v80
  v_add_f32 v160, 1.0, v160
  v_mul_f32 v80, v160, v80
  global_store_dword v[6:7], v80, off
  v_mul_f32 v81, v17, v81
  v_add_f32 v161, 1.0, v161
  v_mul_f32 v81, v161, v81
  global_store_dword v[6:7], v81, off offset:4
  v_mul_f32 v82, v17, v82
  v_add_f32 v162, 1.0, v162
  v_mul_f32 v82, v162, v82
  global_store_dword v[6:7], v82, off offset:8
  v_mul_f32 v83, v17, v83
  v_add_f32 v163, 1.0, v163
  v_mul_f32 v83, v163, v83
  global_store_dword v[6:7], v83, off offset:12
  v_add_co_u32 v6, vcc, 0x400, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mul_f32 v84, v17, v84
  v_add_f32 v164, 1.0, v164
  v_mul_f32 v84, v164, v84
  global_store_dword v[6:7], v84, off
  v_mul_f32 v85, v17, v85
  v_add_f32 v165, 1.0, v165
  v_mul_f32 v85, v165, v85
  global_store_dword v[6:7], v85, off offset:4
  v_mul_f32 v86, v17, v86
  v_add_f32 v166, 1.0, v166
  v_mul_f32 v86, v166, v86
  global_store_dword v[6:7], v86, off offset:8
  v_mul_f32 v87, v17, v87
  v_add_f32 v167, 1.0, v167
  v_mul_f32 v87, v167, v87
  global_store_dword v[6:7], v87, off offset:12
  v_add_co_u32 v6, vcc, 0x400, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mul_f32 v88, v17, v88
  v_add_f32 v168, 1.0, v168
  v_mul_f32 v88, v168, v88
  global_store_dword v[6:7], v88, off
  v_mul_f32 v89, v17, v89
  v_add_f32 v169, 1.0, v169
  v_mul_f32 v89, v169, v89
  global_store_dword v[6:7], v89, off offset:4
  v_mul_f32 v90, v17, v90
  v_add_f32 v170, 1.0, v170
  v_mul_f32 v90, v170, v90
  global_store_dword v[6:7], v90, off offset:8
  v_mul_f32 v91, v17, v91
  v_add_f32 v171, 1.0, v171
  v_mul_f32 v91, v171, v91
  global_store_dword v[6:7], v91, off offset:12
  v_add_co_u32 v6, vcc, 0x400, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  s_waitcnt vmcnt(32)
  v_mul_f32 v92, v17, v92
  v_add_f32 v172, 1.0, v172
  v_mul_f32 v92, v172, v92
  global_store_dword v[6:7], v92, off
  v_mul_f32 v93, v17, v93
  v_add_f32 v173, 1.0, v173
  v_mul_f32 v93, v173, v93
  global_store_dword v[6:7], v93, off offset:4
  v_mul_f32 v94, v17, v94
  v_add_f32 v174, 1.0, v174
  v_mul_f32 v94, v174, v94
  global_store_dword v[6:7], v94, off offset:8
  v_mul_f32 v95, v17, v95
  v_add_f32 v175, 1.0, v175
  v_mul_f32 v95, v175, v95
  global_store_dword v[6:7], v95, off offset:12
  v_add_co_u32 v6, vcc, 0x400, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mul_f32 v96, v17, v96
  v_add_f32 v176, 1.0, v176
  v_mul_f32 v96, v176, v96
  global_store_dword v[6:7], v96, off
  v_mul_f32 v97, v17, v97
  v_add_f32 v177, 1.0, v177
  v_mul_f32 v97, v177, v97
  global_store_dword v[6:7], v97, off offset:4
  v_mul_f32 v98, v17, v98
  v_add_f32 v178, 1.0, v178
  v_mul_f32 v98, v178, v98
  global_store_dword v[6:7], v98, off offset:8
  v_mul_f32 v99, v17, v99
  v_add_f32 v179, 1.0, v179
  v_mul_f32 v99, v179, v99
  global_store_dword v[6:7], v99, off offset:12
  v_add_co_u32 v6, vcc, 0x400, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mul_f32 v100, v17, v100
  v_add_f32 v180, 1.0, v180
  v_mul_f32 v100, v180, v100
  global_store_dword v[6:7], v100, off
  v_mul_f32 v101, v17, v101
  v_add_f32 v181, 1.0, v181
  v_mul_f32 v101, v181, v101
  global_store_dword v[6:7], v101, off offset:4
  v_mul_f32 v102, v17, v102
  v_add_f32 v182, 1.0, v182
  v_mul_f32 v102, v182, v102
  global_store_dword v[6:7], v102, off offset:8
  v_mul_f32 v103, v17, v103
  v_add_f32 v183, 1.0, v183
  v_mul_f32 v103, v183, v103
  global_store_dword v[6:7], v103, off offset:12
  v_add_co_u32 v6, vcc, 0x400, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mul_f32 v104, v17, v104
  v_add_f32 v184, 1.0, v184
  v_mul_f32 v104, v184, v104
  global_store_dword v[6:7], v104, off
  v_mul_f32 v105, v17, v105
  v_add_f32 v185, 1.0, v185
  v_mul_f32 v105, v185, v105
  global_store_dword v[6:7], v105, off offset:4
  v_mul_f32 v106, v17, v106
  v_add_f32 v186, 1.0, v186
  v_mul_f32 v106, v186, v106
  global_store_dword v[6:7], v106, off offset:8
  v_mul_f32 v107, v17, v107
  v_add_f32 v187, 1.0, v187
  v_mul_f32 v107, v187, v107
  global_store_dword v[6:7], v107, off offset:12
  v_add_co_u32 v6, vcc, 0x400, v6
  v_addc_co_u32 v7, vcc, 0, v7, vcc
  v_mul_f32 v108, v17, v108
  v_add_f32 v188, 1.0, v188
  v_mul_f32 v108, v188, v108
  global_store_dword v[6:7], v108, off
  v_mul_f32 v109, v17, v109
  v_add_f32 v189, 1.0, v189
  v_mul_f32 v109, v189, v109
  global_store_dword v[6:7], v109, off offset:4
  v_mul_f32 v110, v17, v110
  v_add_f32 v190, 1.0, v190
  v_mul_f32 v110, v190, v110
  global_store_dword v[6:7], v110, off offset:8
  v_mul_f32 v111, v17, v111
  v_add_f32 v191, 1.0, v191
  v_mul_f32 v111, v191, v111
  global_store_dword v[6:7], v111, off offset:12
.L99:
  s_endpgm
.Lrmsnorm5120_end:
.size rmsnorm5120, .Lrmsnorm5120_end-rmsnorm5120
.rodata
.p2align 6
.amdhsa_kernel rmsnorm5120
  .amdhsa_user_sgpr_kernarg_segment_ptr 1
  .amdhsa_system_sgpr_workgroup_id_x 1
  .amdhsa_system_sgpr_workgroup_id_y 1
  .amdhsa_system_vgpr_workitem_id 0
  .amdhsa_kernarg_size 28
  .amdhsa_next_free_vgpr 192
  .amdhsa_next_free_sgpr 29
  .amdhsa_accum_offset 192
  .amdhsa_float_denorm_mode_32 3
.end_amdhsa_kernel
.amdgpu_metadata
---
amdhsa.version: [ 1, 2 ]
amdhsa.target: amdgcn-amd-amdhsa--gfx942
amdhsa.kernels:
  - .name: rmsnorm5120
    .symbol: rmsnorm5120.kd
    .kernarg_segment_size: 28
    .kernarg_segment_align: 8
    .group_segment_fixed_size: 0
    .private_segment_fixed_size: 0
    .wavefront_size: 64
    .sgpr_count: 35
    .vgpr_count: 192
    .agpr_count: 0
    .max_flat_workgroup_size: 64
    .args:
      - .name: input
        .offset: 0
        .size: 8
        .value_kind: global_buffer
        .address_space: global
      - .name: weight
        .offset: 8
        .size: 8
        .value_kind: global_buffer
        .address_space: global
      - .name: output
        .offset: 16
        .size: 8
        .value_kind: global_buffer
        .address_space: global
      - .name: rows
        .offset: 24
        .size: 4
        .value_kind: by_value
...
.end_amdgpu_metadata
