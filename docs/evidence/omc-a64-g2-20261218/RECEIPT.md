# Milestone G2 Evidence Receipt: Replicated Per-Case `BR X16` Indirect Dispatch Inside `while true`

- **Date:** 2026-12-18
- **Repository:** `omega-mv` (`https://interplane.io/drakestapleton/omega-mv`)
- **Base Commit:** `19b6c3056` (Milestone G1 landed on Interplane `main`)
- **Scope Labels:**
  - `host_cpu_spark_a64=HOST_VERIFIED` (NVIDIA DGX Spark Grace ARMv9 Linux)
  - `host_cpu_macos_a64=HOST_VERIFIED` (Apple Silicon M2 macOS)
  - `qemu_x86_64=EXERCISED_EMULATED` (`qemu-x86_64` on Spark)
  - `physical_gb10_gpu=NOT_RUN` (pure CPU compiler backend milestone; zero GPU device access)

## What Changed (`seed/omc/omc.om`)

1. **Position-independent loop-head replication validator (`sw_tcode` / `sw_canrep`):**
   - Verifies that the loop-head instructions `[lp .. sw_disp)` between the `while true` latch and the dense jump table are `<= 64` bytes and contain zero non-trap PC-relative branches, `ADR`/`ADRP`, or PC-relative literal loads.
   - Any trap sites inside `[lp .. sw_disp)` (such as the loop `bound` trap `104` and opcode-array bounds trap `103`) are re-registered via `trapsite` in each replicated tail so fail-closed safety remains 100% intact.
2. **Per-case replicated fetch + PC-relative `ADR X16` + `BR X16` tail (`sw_copy` / `sw_adr` / `sw_emitrep` / `sw_pdef`):**
   - Replaces the shared back-edge `B lp` at the end of every switch case (`sw_else` / `sw_end`) with a dedicated inline loop-head copy + `CMP Xra, #nc; B.HS default; ADR X16, (tab - pc); LDRSW Xtmp, [X16, Xra, LSL #2]; ADD X16, X16, Xtmp; BR X16`.
   - Patches all head and replicated `B.HS default` sites together in `sw_pdef`.
   - Verified via `otool -tV` on `bench/omc_perf/forge/threaded_interp.om`: `BR_X16_COUNT=5` (1 head + 4 dedicated per-opcode indirect branches).
3. **Positive & Negative Controls (`seed/omc/gate-range.sh`, 56/56 PASS):**
   - `pos_g2_rep_dispatch`: 4-opcode `while true` VM loop exercising all 4 replicated tails + `else` halt arm.
   - `neg_g2_rep_bound_104`: replicated per-case `BR X16` infinite loop still triggers `bound 12` trap `104`.

## Cold Bootstrap & 3x3 Cross-Host Bit-Exact Fixpoint

| Compiler Binary | Target | SHA-256 |
|---|---|---|
| `seed/out/omc` | `a64linux` | `8bac99f95baeda1179039956ca34d801d6d8ad6aeab33dec90c78aa11852dc47` |
| `seed/out/omc-x86_64` | `x86linux` | `e8cf7dfebb5130eea9c0ee28db3cee92fb404053146415b26d083928fb9a5c56` |
| `seed/out/omc-macos` | `a64macos` | `9b35cfe6aabe9c2edc1ef0151ce0217451223acb17a72b9b60fb9443ee0a9c4d` |

- `sh seed/omega-from-seed.sh` PASS (3-stage fixpoint exact, `SIZE_RECORD PASS cases=8`)
- `SPARK_3X3_EXACT` + `MACOS_3X3_FIXPOINT_EXACT`
- Gates PASS: `gate-range.sh` (56/56), `gate-simd.sh` (14/14), `gate-regalloc.sh`, `gate-recursion.sh` (25 cases, 8/8 mutants), `gate-macos-lib.sh` (18/18), `gate-contracts-v2.sh` (21/21), `bench/omc_perf/run.sh` (22/22 `EXACT`).

## Key Benchmark Delta (`G1 -> G2`, Apple M2 `bench/omc_perf/HISTORY.tsv`)

- `threaded_interp`: `167.00 -> 88.74 ms` wall (`80-90 ms` CPU, **`1.88x` speedup vs G1**, **`2.71x` speedup vs F3's `240.20 ms`**), compiling in `3.45 ms`, with all 22/22 workloads bit-for-bit `EXACT`.
