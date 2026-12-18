# Evidence Receipt: Milestone H1 (`omc` Narrowing-Cast Erasure, Pow2 `mul->LSL`, `inl_rgx`, and Loop-Local Register Recycling)

- **Date:** 2026-12-18
- **Repository:** `omega-mv`
- **Cold-Bootstrapped SHA-256s (408-byte `seed0.hex` -> 3x3 cross-host bit-exact fixpoint):**
  - `seed/out/omc` (`a64linux`): `c3b5e20b26e325a319fd30715b4918e6dea3fe555b08a30c6488881418579608`
  - `seed/out/omc-x86_64` (`x86linux`): `f65f078f08a41f527c42aa87677bcc013c0d63e9753951fdc4e7b11b7a658fe0`
  - `seed/out/omc-macos` (`a64macos`): `d6d6e0d8942355465b563453016663aa1c26e35f89fbdf0fc7e9c499677b1046`
- **Hardware Scope:** `host_cpu_spark_a64=HOST_VERIFIED`, `host_cpu_macos_a64=HOST_VERIFIED`, `qemu_x86_64=EXERCISED_EMULATED`, `physical_gb10_gpu=NOT_RUN`.

## Changes in `seed/omc/omc.om`

1. **Range-proved narrowing-cast trap erasure (`rg_convok`, `vt_conv`, `xconv`):** Erases `LSR #s + CBNZ trap_105` on AArch64 and x86-64 whenever biased range tracking proves `0 <= x <= (1 << s) - 1`.
2. **Power-of-2 `mul -> LSL` strength reduction + `rg_umulok` + OM-2 constant-LHS commutation (`bo_comm`, `canmulp2`, `bo_mulp2`, `bo_domul`):** Lowers `ulong` (and overflow-proved `long`) power-of-2 multiplies to single-cycle `LSL #k` and propagates exact unsigned `[lo*c, hi*c]` ranges.
3. **Inline-call caller-range preservation (`inl_rgx`):** Preserves caller register ranges `< npar + il_ns` across explicit `inline` functions (`fn_inl == 1`), eliminating 65M redundant array bounds checks in Crucible Stage 0.
4. **Loop-local dead-register recycling (`sp_lln`, `sp_cloop2`, `sp_rechw`):** Tracks per-loop-depth start lines so variables first defined inside a loop are recycled cleanly after their last use instead of spilling to stack.

## Verification Gates

- `sh seed/omega-from-seed.sh` PASS (`SIZE_RECORD PASS cases=8`, fixpoint `c3b5e20b...`).
- 3x3 cross-host fixpoint PASS (`SPARK_3x3_X86_FIXPOINT=PASS`, `MACOS_3x3_FIXPOINT=PASS`).
- All 9 compiler gate suites PASS: `gate-range.sh` (60/60 incl. `pos_h1_cast_mul_inl`, `neg_h1_cast_105`, `neg_h1_mul_oob_103`, `neg_h1_signed_mul_101`), `gate-simd.sh` (18/18), `gate-fma.sh` (4/4), `gate-regalloc.sh` (`sim100`), `gate-recursion.sh` (25+8/8), `gate-params8.sh`, `gate-global-view.sh`, `gate-contracts-v2.sh` (21/21), `gate-macos-lib.sh` (18/18).
- `bench/omc_perf/run.sh --record H1`: `22/22 EXACT` (`nbody` `310 -> 280 ms` CPU, `strings` `30 -> 20 ms` CPU).
- `bench/aien_crucible`: `64 MiB` Omega dropped from `277.30 ms` (`270 ms` CPU) to `252.32 ms` (`240 ms` CPU) idle (`259.24 ms` min post-sweep), `AIEN_CRUCIBLE_C1_GATE PASS golden=3/3 mutants=7/7`.
