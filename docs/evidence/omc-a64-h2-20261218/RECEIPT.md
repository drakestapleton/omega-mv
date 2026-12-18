# Evidence Receipt: Milestone H2 (`omc` Nested Branchless `if/else-if`, `ORN`/`BIC`, Shifted-Register ALU, Logical-Imm `ORR`/`EOR`, and `sp_rhs_atom` 1-Op Lookahead)

- **Date:** 2026-12-18
- **Repository:** `omega-mv`
- **Cold-Bootstrapped SHA-256s (408-byte `seed0.hex` -> 3x3 cross-host bit-exact fixpoint):**
  - `seed/out/omc` (`a64linux`): `f3b8df68ba58154e8e2db503c1000788a111ad88b05ffd6c001e44070bf7de3e`
  - `seed/out/omc-x86_64` (`x86linux`): `8663806f4eda9dd98e730fa5a7fa9fcbf0594f8df12c89291ea25dafa24985d6`
  - `seed/out/omc-macos` (`a64macos`): `a509fd3a9b8bb20552d6ef71f31165b492d82f08702d81ca3c2944380be4818d`
- **Hardware Scope:** `host_cpu_spark_a64=HOST_VERIFIED`, `host_cpu_macos_a64=HOST_VERIFIED`, `qemu_x86_64=EXERCISED_EMULATED`, `physical_gb10_gpu=NOT_RUN`.

## Changes in `seed/omc/omc.om`

1. **Nested branchless `if / else-if` and `if / else` (`cs_is_kw`, `cs_pure_c2`, `cs_eval`, `cs_arm`, `cs_elseif`, `cs_else`, `if_csel`):** Converts side-effect-free `if c1 / x = e1 / else / if c2 / x = e2 / end / end` (with strict pure-`ulong` trap-free `c2` verification) and `if c1 / x = e1 / else / x = e2 / end` into zero-branch `CSET + CINC/CSEL` sequences; extends `cs_rhs` with `and/or/xor`.
2. **AArch64 `ORN`/`BIC`/`EON` & Shifted-Register ALU Peepholes (`is_tmp`, `bo_peep_not`, `bo_peep_sh`):** Fuses dead-temp `MVN` (`64-bit` and `32-bit`) into `ORN`/`BIC`/`EON`, and fuses dead-temp `UBFM` (`LSL`/`LSR #imm`) into `AND`/`ORR`/`EOR`/`ADD`/`SUB` shifted-register instructions.
3. **Bitmask Logical-Immediate `ORR`/`EOR #(2^k-1)`, `shr` Range Propagation, Redundant `AND` No-Op Erasure, and MSB `CMP` Fusion (`canlogi`, `bo_logi`, `rg_shre`, `rg_andnoop`, `bo_cmp_msb`):** Lowers `and/or/xor` bitmask immediates to 1 instruction, tracks `[0, (1<<(64-s))-1]` on constant `ulong shr`, erases provably redundant `and x (2^k-1)`, and collapses `ne/eq (shr x 63) 0` into `CMP Xx, #0` (`LT`/`GE`).
4. **1-Op Expression Lookahead in `sp_rhs_atom` (`sp_tok_atom`):** Eliminates unnecessary `[x29]` temp spills when >= 3 free GPRs remain and the RHS is a single pure binary op on two register/literal atoms (eliminating 28.6M spills in Crucible Stage 3 and enabling `EOR ..., LSR #4` fusion).

## Verification Gates

- `sh seed/omega-from-seed.sh` PASS (`SIZE_RECORD PASS cases=8`, fixpoint `f3b8df68...`).
- 3x3 cross-host fixpoint PASS (`SPARK_3x3_X86_FIXPOINT=PASS`, `MACOS_3x3_FIXPOINT=PASS`).
- All 9 compiler gate suites PASS: `gate-range.sh` (63/63 incl. `pos_h2_csel_alu_peep`, `neg_h2_elseif_div0_102`, `neg_h2_elseif_sh107`), `gate-simd.sh` (18/18), `gate-fma.sh` (4/4), `gate-regalloc.sh` (`sim100`), `gate-recursion.sh` (25+8/8), `gate-params8.sh`, `gate-global-view.sh`, `gate-contracts-v2.sh` (21/21), `gate-macos-lib.sh` (18/18).
- `bench/omc_perf/run.sh --record H2`: `22/22 EXACT` (`nbody` `270 ms` CPU, `sort` `420 ms` CPU, `spectral_norm` `143.66 ms` wall, `threaded_interp` `85.03 ms` wall, `w7_adler_neon` `2.01 ms`).
- `bench/aien_crucible`: `64 MiB` Omega dropped from `277.30 ms` (G3) -> `252.32 ms` (H1) -> **`209.34 ms` wall (`209.20 ms` min, `200.00 ms` CPU, `305.7 MiB/s`)**, cold build `12.03 ms`, `AIEN_CRUCIBLE_C1_GATE PASS golden=3/3 mutants=7/7`.
