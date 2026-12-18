# Milestone G1 Evidence Receipt: Shrink-Wrapped Callee-Saved Frames, Zero-Load Call Args, Paired Prologue/Epilogue, and Atomic-RHS Spill Guard

- **Date:** 2026-12-18
- **Repository:** `omega-mv` (`https://interplane.io/drakestapleton/omega-mv`)
- **Base Commit:** `39a0496d8` (Milestone F4 landed on Interplane `main`)
- **Scope Labels:**
  - `host_cpu_spark_a64=HOST_VERIFIED` (NVIDIA DGX Spark Grace ARMv9 Linux)
  - `host_cpu_macos_a64=HOST_VERIFIED` (Apple Silicon M2 macOS)
  - `qemu_x86_64=EXERCISED_EMULATED` (`qemu-x86_64` on Spark)
  - `physical_gb10_gpu=NOT_RUN` (pure CPU compiler backend milestone; zero GPU device access)

## What Changed (`seed/omc/omc.om`)

1. **Zero-Load Register-Direct Call Argument Setup (`sv_ca` + `sv_clob` in `loadarg` / `ca_end`):**
   - Tracks clobbered argument registers in `sv_clob` during user-call argument setup (`ca_end`), emitting `0` instructions when `t == v`, 0-cycle `MOV Xt, Xv` when `v` has not been overwritten, and `FMOV Xt, D(vtw v)` for float twins (`k == 9`), falling back to `LDR Xt, [SP, #off]` only when an earlier argument clobbered `v`.
   - Eliminates the Apple M2 `STP`-to-`LDR` partial-overlap store-forwarding stall introduced by F2 paired call saves.
2. **Paired `STP`/`LDP` Callee-Saved Prologue & Epilogue (`sp_pro` / `epi`):**
   - Pairs `X26..X19` saves (`STP [SP, #imm]`) in `sp_pro` and restores (`LDP [X29, #imm]`) in `epi` when `cap + cn + 1 <= 63`.
3. **Shrink-Wrapped Leaf Early-Exit Fast Path (`swp_try` / `swp_act`):**
   - For OM-2 AArch64 functions with `hasfp != 0` whose first statement is a pure scalar leaf guard `if <cond> ret <expr> end`, defers `sp_pro` until after the guard `end`, letting the early-exit path return via a single bare `RET` with zero stack-frame traffic while keeping `sp_pro`/`epi` intact on the slow/recursive path.
4. **Atomic-RHS `sp_tlhs` Guard (`sp_rhs_atom`):**
   - Skips spilling LHS temporaries to `[X29]` when the binary operator's RHS is a plain integer literal or register-resident scalar local (`npar + nslot < a_rmax - 1`), eliminating redundant `STR X26, [X29]; LDR X17, [X29]` pairs in hot comparison loops such as `qsort_sv`.
5. **Positive & Negative Controls (`seed/omc/gate-range.sh`, 54/54 PASS):**
   - `pos_g1_shrinkwrap`: recursive `cs_n > 0` function verifying caller `X19..X26` preservation across both fast early-exit and slow recursive paths.
   - `pos_g1_call_swap`: multi-arg swapped/overlapping call order `(d, c, b, a)` + float arg verifying `sv_clob` fallback.
   - `neg_g1_swp_stk_106`: shrink-wrapped unbounded recursion still enforces stack-overflow trap `106`.

## Cold Bootstrap & 3x3 Cross-Host Bit-Exact Fixpoint

| Compiler Binary | Target | SHA-256 |
|---|---|---|
| `seed/out/omc` | `a64linux` | `7d199459e5bf334fe1e28a833d34088d4040b2a6b476fff019d12f7ffd3bfc38` |
| `seed/out/omc-x86_64` | `x86linux` | `f681fa4a33247659e7fbb03c71585262196d2709d493d9aa008eafdfbb8d7d5e` |
| `seed/out/omc-macos` | `a64macos` | `9f57bc748c5f912b9e995fcf8ca7a243491373ca65ac0ffa4f7ab8471e5baa85` |

- `sh seed/omega-from-seed.sh` PASS (3-stage fixpoint exact, `SIZE_RECORD PASS cases=8`)
- `SPARK_3X3_EXACT` + `MACOS_3X3_FIXPOINT_EXACT`
- Gates PASS: `gate-range.sh` (54/54), `gate-simd.sh` (14/14 a64 + macOS), `gate-regalloc.sh`, `gate-recursion.sh` (25 cases, 8/8 mutants), `gate-macos-lib.sh` (18/18), `gate-contracts-v2.sh` (21/21 a64 + macOS), `bench/omc_perf/run.sh` (22/22 `EXACT`).

## Key Benchmark Deltas (`F4 -> G1`, Apple M2 `bench/omc_perf/HISTORY.tsv`)

- `binary_trees`: `270.00 -> 200.00 ms` CPU (`281.54 -> 208.70 ms` wall, **`1.35x` speedup**, faster than F1 `210 ms` and A9 `220 ms`).
- `push_bytes`: `460.00 -> 430.00 ms` CPU (`1.07x`).
- `mandelbrot`: `940.00 -> 910.00 ms` CPU (`1.03x`).
- `sort`: `440.00 -> 430.00 ms` CPU (`456.61 -> 434.00 ms` wall, `1.02x`).
- `dyn_dispatch`: `300.00 -> 290.00 ms` CPU (`1.03x`).
- All 22/22 workloads bit-for-bit `EXACT`.
