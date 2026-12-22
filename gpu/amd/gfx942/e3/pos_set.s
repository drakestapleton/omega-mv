// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// E3 MI300X (gfx942) pos_set: sets *position = value (B) at end of batched prefill.
// Grid: (1, 1), workgroup: 64 lanes.
// ABI (12 bytes): position(0:8), value(8:4).
.amdgcn_target "amdgcn-amd-amdhsa--gfx942"
.text
.p2align 8
.globl pos_set
.type pos_set,@function
pos_set:
    s_load_dwordx2 s[4:5], s[0:1], 0x0      // s[4:5]=position
    s_load_dword s6, s[0:1], 0x8            // s6=value
    s_waitcnt lgkmcnt(0)
    v_and_b32 v0, 0x3ff, v0
    v_cmp_eq_u32 vcc, v0, 0
    s_and_saveexec_b64 s[8:9], vcc
    v_mov_b32 v1, 0
    v_mov_b32 v2, s6
    global_store_dword v1, v2, s[4:5]
    s_endpgm
