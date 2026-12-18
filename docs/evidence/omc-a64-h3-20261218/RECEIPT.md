# Evidence Receipt: Milestone H3 (`omc` Multi-Pin Global Base Addressing, Guarded-Break Dispatch Replication, `wlmark` Fix, Explicit-Inline Constant Folding, Zero-Copy `recl_rw`, and 64-Bit Loop Constant Hoisting)

- **Date:** 2026-12-18
- **Repository:** `omega-mv`
- **Cold-Bootstrapped SHA-256s (408-byte `seed0.hex` -> 3x3 cross-host bit-exact fixpoint):**
  - `seed/out/omc` (`a64linux`): `409f58b7b6b4c7b4958996f0293cca60c40a22735b518b4646c8b9e1a3323e77`
  - `seed/out/omc-x86_64` (`x86linux`): `0273c156480bf8d3b015bcfdd656e1c5f83935d497203641717a6fc719b517c1`
  - `seed/out/omc-macos` (`a64macos`): `c2ffb56b1f893658c7d4af11e257148e7e08575055230f07e99fddbef310a5e4`
- **Hardware Scope:** `host_cpu_spark_a64=HOST_VERIFIED`, `host_cpu_macos_a64=HOST_VERIFIED`, `qemu_x86_64=EXERCISED_EMULATED`, `physical_gb10_gpu=NOT_RUN`.

## Changes in `seed/omc/omc.om`

1. **Multi-pin global base addressing (`matpin`):** Scans all `0..npin-1` pinned global base registers (`X19..X22`), emitting 1-instruction `MOV`/`ADD`/`SUB` within `+/-4095 B` instead of 3-4 instruction address materialization.
2. **Guarded-break dispatch replication (`sw_canrep`, `sw_copy`, `sw_isbrk`):** Raises prelude cap to `128 B`, remaps enclosing-loop `break` branches onto `nbrk` (`a_rb 70/71`) in every replicated copy, and copies internal local forward `B.cond` verbatim (`BR_X16_COUNT=16` on `crucible.om`).
3. **`wlmark` parameter-offset bugfix (`add get npar 0 sh`):** Fixes `wlmark` comparing `regidx` against `held` instead of `npar + held`, activating bottom-tested `while` loop rotation in parameterized functions.
4. **Redundant `STRB` `AND #0xff` peephole (`eaem`) + `dst` forwarding into integer casts (`rdval` / `vt_conv`):** Eliminates redundant byte-truncation masks before `STRB` and copy moves on cast results.
5. **Explicit-inline read-only-param promotion (`fn_inl == 3`, `ail_hdr`, `ail_one`, `fn_tail`, `canail`, `inl_ail`):** Always-inlined explicit `inline` functions whose parameters are read-only now receive zero-copy parameter passing and constant folding (folding `sub shl ulong 1 nb 1` into `AND #0xf`).
6. **Zero-copy in-place `Rd` temp reclamation (`recl_opok`, `recl_rw`, `recl`) + `sp_tlhs` threshold:** Rewrites the previous non-flag-setting ALU/load instruction's `Rd` directly to `poolc base` at zero instruction cost, enabling shifted-register fusion (`ORR ..., LSL #8/#16`) and eliminating `[x29]` spills in `stage1_decode` (`STAGE1_SPILLS=0`).
7. **Loop-invariant 64-bit constant hoisting (`lc_heavy`, `lc_find`, `lc_sadd`, `lc_scan_fn`, `lc_pop`, `lc_hoist`, `matreg`, `force`):** Scans leaf loops (including 1-level explicit `inline` bodies and `rg_wmln` steps) and hoists up to 4 multi-instruction 64-bit constants into held loop registers before the loop header (turning Stage 0 SplitMix64 into 6 pure ALU instructions per word).

## Verification Gates

- `sh seed/omega-from-seed.sh` PASS (`SIZE_RECORD PASS cases=8`, fixpoint `409f58b7...`).
- 3x3 cross-host fixpoint PASS (`SPARK_3x3_X86_FIXPOINT=PASS`, `MACOS_3x3_FIXPOINT=PASS`).
- All 9 compiler gate suites PASS: `gate-range.sh` (66/66 incl. `pos_h3_vm_rep_lc_recl`, `neg_h3_rep_brk_bound_104`, `neg_h3_inl3_trap_103`), `gate-simd.sh` (18/18), `gate-fma.sh` (4/4), `gate-regalloc.sh` (`sim100`), `gate-recursion.sh` (25+8/8), `gate-params8.sh`, `gate-global-view.sh`, `gate-contracts-v2.sh` (21/21), `gate-macos-lib.sh` (18/18).
- `bench/omc_perf/run.sh --record H3 --baseline H2`: `22/22 EXACT` (`push_bytes` `1.22x`, `w3_queens9` `1.51x`, `w6_lev_myers` `1.29x`, `w2_ilog10_clz` `1.15x`, `w1_isqrt_fsqrt` `1.13x`).
- `bench/aien_crucible`: `64 MiB` Omega dropped from `277.30 ms` (G3) -> `252.32 ms` (H1) -> `209.34 ms` (H2) -> **`189.19 ms` wall (`189.11 ms` min, `180.00 ms` CPU, `338.3 MiB/s`, `32.4 KB` bin, `14.88 ms` build)**, `AIEN_CRUCIBLE_C1_GATE PASS golden=3/3 mutants=7/7` on both Apple Silicon and Spark AArch64.
