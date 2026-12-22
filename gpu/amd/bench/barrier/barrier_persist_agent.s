// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// barrier_persist_agent.s: gfx942 persistent sense-reversing grid barrier (agent scope, sc0).
// 100 MHz s_memrealtime watchdog aborts cleanly after deadline_ticks (zero GPU hang risk).
.text
s_load_dwordx4 s[4:7], s[0:1], 0x0
s_load_dwordx4 s[8:11], s[0:1], 0x10
s_waitcnt lgkmcnt(0)
v_and_b32_e32 v0, 0x3ff, v0
v_cmp_eq_u32_e64 vcc, v0, 0
s_and_saveexec_b64 s[24:25], vcc
s_sub_u32 s12, s11, 1
s_mov_b32 s13, 0
s_mov_b32 s14, 0
v_mov_b32_e32 v2, 1
v_mov_b32_e32 v3, 0
v_mov_b32_e32 v4, s4
v_mov_b32_e32 v5, s5
s_add_u32 s26, s4, 4
s_addc_u32 s27, s5, 0
v_mov_b32_e32 v6, s26
v_mov_b32_e32 v7, s27
v_mov_b32_e32 v8, s6
v_mov_b32_e32 v9, s7
s_memrealtime s[16:17]
s_waitcnt lgkmcnt(0)
s_add_u32 s18, s16, s8
s_addc_u32 s19, s17, s9
s_cmp_lg_u32 s2, 0
s_cbranch_scc1 loop
v_mov_b32_e32 v12, s16
v_mov_b32_e32 v13, s17
global_store_dwordx2 v[8:9], v[12:13], off offset:8
s_waitcnt vmcnt(0)
loop:
s_cmp_ge_u32 s13, s10
s_cbranch_scc1 done
s_xor_b32 s14, s14, 1
buffer_wbl2 sc1
s_waitcnt vmcnt(0) lgkmcnt(0)
global_atomic_add v1, v[4:5], v2, off sc0
s_waitcnt vmcnt(0)
v_readfirstlane_b32 s23, v1
s_cmp_eq_u32 s23, s12
s_cbranch_scc0 spin
global_store_dword v[4:5], v3, off sc1
buffer_wbl2 sc1
s_waitcnt vmcnt(0)
v_mov_b32_e32 v10, s14
global_store_dword v[6:7], v10, off sc1
buffer_wbl2 sc1
s_waitcnt vmcnt(0)
s_branch after_bar
spin:
buffer_inv sc1
global_load_dword v1, v[6:7], off sc1
s_waitcnt vmcnt(0)
v_readfirstlane_b32 s23, v1
s_cmp_eq_u32 s23, s14
s_cbranch_scc1 after_bar
s_memrealtime s[20:21]
s_waitcnt lgkmcnt(0)
s_cmp_lt_u32 s21, s19
s_cbranch_scc1 spin_ok
s_cmp_gt_u32 s21, s19
s_cbranch_scc1 timed_out
s_cmp_lt_u32 s20, s18
s_cbranch_scc1 spin_ok
s_branch timed_out
spin_ok:
s_sleep 1
s_branch spin
after_bar:
buffer_inv sc1
s_waitcnt vmcnt(0)
s_add_u32 s13, s13, 1
s_cmp_lg_u32 s2, 0
s_cbranch_scc1 loop
s_memrealtime s[20:21]
s_waitcnt lgkmcnt(0)
s_lshl_b32 s26, s13, 3
s_add_u32 s26, s26, 8
s_add_u32 s28, s6, s26
s_addc_u32 s29, s7, 0
v_mov_b32_e32 v10, s28
v_mov_b32_e32 v11, s29
v_mov_b32_e32 v12, s20
v_mov_b32_e32 v13, s21
global_store_dwordx2 v[10:11], v[12:13], off
s_branch loop
done:
s_cmp_lg_u32 s2, 0
s_cbranch_scc1 exit_ok
v_mov_b32_e32 v12, 0
v_mov_b32_e32 v13, s13
global_store_dwordx2 v[8:9], v[12:13], off sc0 sc1
buffer_wbl2 sc0 sc1
s_waitcnt vmcnt(0)
exit_ok:
s_mov_b64 exec, s[24:25]
s_endpgm
timed_out:
global_store_dword v[8:9], v2, off sc0 sc1
buffer_wbl2 sc0 sc1
s_waitcnt vmcnt(0)
s_mov_b64 exec, s[24:25]
s_endpgm
