# Milestone G3 Evidence Receipt: Automatic 4x-Unrolled Strict-IEEE-754 NEON `f64` AXPY Vectorizer, Paired `STP Q`/`LDP Q`, and 1-Instruction `X19`-Relative Global Addressing

- **Date:** 2026-12-18
- **Repository:** `omega-mv` (`https://interplane.io/drakestapleton/omega-mv`)
- **Base Commit:** `00449df26` (Milestone G2 landed on Interplane `main`)
- **Scope Labels:**
  - `host_cpu_spark_a64=HOST_VERIFIED` (NVIDIA DGX Spark Grace ARMv9 Linux)
  - `host_cpu_macos_a64=HOST_VERIFIED` (Apple Silicon M2 macOS)
  - `qemu_x86_64=EXERCISED_EMULATED` (`qemu-x86_64` on Spark)
  - `physical_gb10_gpu=NOT_RUN` (pure CPU compiler backend milestone; zero GPU device access)

## What Changed (`seed/omc/omc.om`)

1. **Strict IEEE-754 Automatic 4x-Unrolled 128-Bit NEON `f64` AXPY Vectorizer (`vf_try` / `vf_emit` in `sf_num`):**
   - Recognizes both 2-statement (`ci = add bc j; put C ci add get C ci mul s get B add bb j`) and 1-statement (`put C add bc j add get C add bc j mul s get B add bb j`) unit-stride `f64` AXPY `for` loops with constant trip count `K >= 8`, strictly distinct non-aliasing fixed arrays (`C != B`), and `bn == 0 || bn >= K`.
   - Emits fail-closed entry bounds checks (`CMP Xbase, #(len - K); B.HI trap3`) before touching any element, broadcasts `s` via `DUP V0.2D`, and runs a 4x-unrolled 8-double-per-iteration `LDP Q` + `FMUL.2D` + `FADD.2D` + `STP Q` kernel (using only scratch `V0..V6`) plus an exact scalar `FMUL` + `FADD` tail for `K % 8`.
   - Preserves strict IEEE-754 double-rounding (zero `-ffast-math` or silent FMA contraction; verified by `gate-fma.sh` PASS + bit-exact `add mul a b -1.0f64 == 0` check in `gate-simd.sh`).
2. **Paired 256-Bit `STP Q` / `LDP Q` Callee-Saved SIMD Prologue & Epilogue (`stpldpq` in `sp_pro` / `epi`):**
   - Pairs `Q8..Q15` saves (`STP Q, Q, [SP, #imm]`) and restores (`LDP Q, Q, [X29, #imm]`) when `qoff + cn <= 63`.
3. **1-Instruction `X19`-Relative Global Addressing (`matpin` in `mataddr` + `pin_inlo` in `pinlo`):**
   - Any unpinned global address within 4 KiB above `pinv[0]` lowers to a single `ADD Xr, X19, #delta` instead of 3-instruction `MOV + MOVK + ADD X28`, on both `a64macos` and `a64linux`, without stealing callee-saved registers.
4. **Positive & Negative Controls (`seed/omc/gate-simd.sh`, 18/18 PASS across `a64linux`, `a64macos`, and `x86linux`):**
   - `pos_g3_auto_axpy`: 2-line and 1-line forms, odd trip count `13` (8-wide NEON + 5-element scalar tail), and strict IEEE-754 double-rounding check.
   - `neg_g3_axpy_alias`: same-array aliasing (`ga == ga`) stays scalar and preserves sequential recurrence (`13`).
   - `neg_g3_axpy_oob_c_103` & `neg_g3_axpy_oob_b_103`: runtime OOB base offsets trap `103`.

## Cold Bootstrap & 3x3 Cross-Host Bit-Exact Fixpoint

| Compiler Binary | Target | SHA-256 |
|---|---|---|
| `seed/out/omc` | `a64linux` | `92941a6b3e3e97785478ce594419af71f56831d2905a23b7e1254a205bc133a9` |
| `seed/out/omc-x86_64` | `x86linux` | `587083beea8944d5444185685020288dc4ad757a0f3f1de241c1ca91cce1cb8c` |
| `seed/out/omc-macos` | `a64macos` | `b1a1be8963f2a21de46c28b4a4c256bf4716d93e08b86852b304adb933ed9af7` |

- `sh seed/omega-from-seed.sh` PASS (3-stage fixpoint exact, `SIZE_RECORD PASS cases=8`)
- `SPARK_3X3_EXACT` + `MACOS_3X3_FIXPOINT_EXACT`
- Gates PASS: `gate-simd.sh` (18/18 on `a64linux`, `x86linux`, `a64macos`), `gate-fma.sh` (fused control + 4 mutants), `gate-range.sh` (56/56), `gate-regalloc.sh` (incl. `sim100`), `gate-recursion.sh` (25 cases, 8/8 mutants), `gate-macos-lib.sh` (18/18), `gate-contracts-v2.sh` (21/21), `bench/omc_perf/run.sh` (22/22 `EXACT`).

## Key Benchmark Deltas (`G2 -> G3`, Apple M2 `bench/omc_perf/HISTORY.tsv`)

- **Scalar `matmul.om`:** `360.00 -> 70.00 ms` CPU (`378.80 -> 80.62 ms` wall, **`5.14x` speedup vs G2**, **`6.57x` vs A9**, beating Forge v0.2.3 `94.3 ms` and matching/beating LLVM `-O3` `81.1 ms` in pure scalar Omega source with `3.63 ms` compile time!).
- `mandelbrot`: `940.00 -> 900.00 ms` CPU (`1.04x`).
- `sieve`: `210.00 -> 190.00 ms` CPU (`198.49 ms` wall, `1.11x`).
- `spectral_norm`: `150.00 -> 140.00 ms` CPU (`143.27 ms` wall, `1.07x`).
- `threaded_interp`: `80.00 ms` CPU (`88.81 ms` wall).
- All 14 scalar Forge workloads total wall on Omega G3: **`3653.8 ms`** vs Forge v0.2.3 `4355.2 ms` (`1.19x` faster) and LLVM `-O3` `4619.9 ms` (`1.26x` faster), with all 22/22 workloads bit-for-bit `EXACT`.
