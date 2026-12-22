// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// flush576.s: gfx942 streaming L2+MALL cache-line eviction kernel (1 load per 64 B cache line).
// Kernargs (24 bytes): 0:buf_ptr(u64), 8:out_ptr(u64), 16:n_bytes(u32), 20:n_groups(u32).
.text
s_load_dwordx4 s[4:7], s[0:1], 0x0
s_load_dwordx2 s[8:9], s[0:1], 0x10
s_waitcnt lgkmcnt(0)
v_and_b32_e32 v0, 0x3ff, v0
s_lshl_b32 s10, s2, 6
v_add_u32_e32 v1, s10, v0
v_lshlrev_b32_e32 v1, 6, v1
s_lshl_b32 s11, s9, 12
v_mov_b32_e32 v4, 0
v_mov_b32_e32 v2, 0
floop:
v_cmp_lt_u32_e64 vcc, v1, s8
s_and_saveexec_b64 s[12:13], vcc
s_cbranch_execz fdone
v_add_co_u32_e32 v6, vcc, s4, v1
v_mov_b32_e32 v7, s5
v_addc_co_u32_e32 v7, vcc, v7, v2, vcc
global_load_dword v5, v[6:7], off
s_waitcnt vmcnt(0)
v_add_u32_e32 v4, v4, v5
v_add_u32_e32 v1, s11, v1
s_mov_b64 exec, s[12:13]
s_branch floop
fdone:
s_mov_b64 exec, s[12:13]
s_cmp_lg_u32 s2, 0
s_cbranch_scc1 fexit
v_cmp_eq_u32_e64 vcc, v0, 0
s_and_saveexec_b64 s[12:13], vcc
v_mov_b32_e32 v6, s6
v_mov_b32_e32 v7, s7
global_store_dword v[6:7], v4, off
s_waitcnt vmcnt(0)
s_mov_b64 exec, s[12:13]
fexit:
s_endpgm
