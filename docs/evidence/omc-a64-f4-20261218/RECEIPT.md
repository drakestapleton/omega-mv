# Milestone F4 Evidence Receipt: Dense Contiguous PC-Relative Jump-Table Dispatch, Direct-Threaded `while true`, and Final 22-Workload & 14-Program Scoreboard

- **Date:** 2026-12-18
- **Repository:** `omega-mv` (`https://interplane.io/drakestapleton/omega-mv`)
- **Base Commit:** `5ae35abb3` (Milestone F3 landed on Interplane `main`)
- **Scope Labels:**
  - `host_cpu_spark_a64=HOST_VERIFIED` (NVIDIA DGX Spark Grace ARMv9 Linux)
  - `host_cpu_macos_a64=HOST_VERIFIED` (Apple Silicon M2 macOS)
  - `qemu_x86_64=EXERCISED_EMULATED` (`qemu-x86_64` on Spark)
  - `physical_gb10_gpu=NOT_RUN` (pure CPU compiler backend milestone; zero GPU device access)

## What Changed

1. **Zero-branch `while true` on AArch64 OM-2 (`seed/omc/omc.om`, `cond` & `patch19`):**
   - Extended `patch19` to accept sentinel `~0` as a no-op patch target.
   - In OM-2 AArch64 `cond`, when `c == 1 && tok == 22` (`while true`), skips emitting the dead `MOV X6, #1; CBZ X6, exit` pair and returns `~0` for the exit patch.
   - Guarded by `ne get om2 0 0` so OM-1 `om4` bootstrap parity stays bit-exact.

2. **Dense contiguous PC-relative jump-table dispatch & direct-threaded back-edge (`sw_sav`/`sw_rst`/`sw_case`/`sw_skip`/`sw_ends`/`sw_tail`/`sw_go`/`sw_try`/`sw_else`/`sw_end`):**
   - Recognizes contiguous `if eq <var> <k0> ... else if eq <var> <k0+1> ... else ... end` chains (at least 4 dense cases on an integer slot in OM-2 AArch64) with zero new syntax.
   - Emits a single range check (`CMP X6, #N; B.HS default`) followed by PC-relative table dispatch: `ADR X16, #16; LDRSW X8, [X16, X6, LSL #2]; ADD X16, X16, X8; BR X16` and an inline 4-byte signed offset table.
   - Tracks switch blocks as block kind `7` (`s_break` and `s_cont` skip kind `7` to target the enclosing loop).
   - When the dispatch sits as the tail statement of a `while true` loop, emits a direct-threaded unconditional `B <loop_head>` at the end of each case body instead of hopping through a shared merge block.
   - Verified via `otool -tV` on `bench/omc_perf/forge/threaded_interp.om`: exact 4-entry `ADR + LDRSW + ADD + BR X16` table + direct-threaded `b` at the end of every opcode case + zero `mov x6, #1; cbz`.

3. **Positive and fail-closed negative controls (`seed/omc/gate-range.sh`, 51/51 PASS):**
   - `pos_f4_jump_table`: exercises a 4-case dense dispatch inside `while true` across all 4 cases + default arm + `break`, verifying exact return value.
   - `neg_f4_jtab_neg_default`: verifies negative and out-of-range discriminants route to the `else` default arm (unsigned `B.HS` bounds guard).
   - `neg_f4_while_true_104`: verifies a `while true bound 5` loop without `break` still enforces the loop bound trap `104` even with zero-branch `while true`.

## Cold Bootstrap & 3x3 Cross-Host Bit-Exact Fixpoint

Command on Spark (`HOST_VERIFIED`):
```sh
sh seed/omega-from-seed.sh
```
Cold-bootstrapped from 408-byte `seed/rung0/seed0.hex` (`stage1 == stage2 == stage3` exact) and 3x3 self-hosting cross-host verified across Spark `a64linux`, `qemu-x86_64`, and Apple M2 `a64macos` (`MACOS_3X3_FIXPOINT_EXACT`):

| Compiler Binary | Target | SHA-256 |
|---|---|---|
| `seed/out/omc` | `a64linux` | `22e833c44a337a5cbec0f26136c253307e699ae519dacebbcfaaf76bf93bb836` |
| `seed/out/omc-x86_64` | `x86linux` | `c5fc4dd01cee5ac055318fd6b2a7ada3a50f9295d5d110dab83930ac6ce67044` |
| `seed/out/omc-macos` | `a64macos` | `b47b2af2b81530fe7a992aac3876b214b4b5be766fc2a704f79b96ade65c0344` |

## Compiler Gate Verification

| Gate Suite | Host / Environment | Result |
|---|---|---|
| `sh seed/omega-from-seed.sh` | Spark `a64linux` | `PASS` (3-stage fixpoint exact) |
| `seed/omc/gate-range.sh` | Spark `a64linux` + `qemu-x86_64` | `PASS` (51/51 positive & negative controls) |
| `seed/omc/gate-simd.sh` | Spark `a64linux`, `qemu-x86_64`, macOS `a64macos` | `PASS` (14/14) |
| `seed/omc/gate-regalloc.sh` | Spark `a64linux` + `qemu-x86_64` | `PASS` |
| `seed/omc/gate-recursion.sh` | Spark `a64linux` | `PASS` (25 cases, 8/8 mutants) |
| `seed/omc/gate-macos-lib.sh` | Apple M2 `a64macos` | `PASS` (18/18 incl. 8/8 live dylib/callback fixtures) |
| `seed/omc/gate-contracts-v2.sh` | Spark `a64linux`, `qemu-x86_64`, macOS `a64macos` | `PASS` (21/21) |
| `sh bench/omc_perf/run.sh --omc ~/.local/bin/omc --record F4 --baseline A9 --rounds 3` | Apple M2 `a64macos` | `BENCH_HARNESS PASS` (22/22 `EXACT`) |
| `tests/gates/run.sh zero-disk-secrets` | Apple M2 `a64macos` | `PASS` |

## 22-Workload Regression Progression (`bench/omc_perf/HISTORY.tsv`, Apple M2 `Darwin-arm64`)

All 22 workloads (7 Fire + 15 Forge) verified `EXACT` bit-for-bit across `A9 -> F1 -> F2 -> F3 -> F4` with 3.4-5.4 ms single-file compiles and static 32.4 KB Mach-O binaries:

| Suite / Workload | A9 CPU (ms) | F1 CPU (ms) | F2 CPU (ms) | F3 CPU (ms) | F4 CPU (ms) | A9 Wall (ms) | F4 Wall (ms) | Parity |
|---|---:|---:|---:|---:|---:|---:|---:|---|
| `fire/w1_isqrt_fsqrt` | 20.00 | 20.00 | 20.00 | 10.00 | 10.00 | 25.42 | 19.59 | EXACT |
| `fire/w2_ilog10_clz` | 20.00 | 20.00 | 20.00 | 20.00 | 20.00 | 29.98 | 24.26 | EXACT |
| `fire/w3_queens9` | 0.00 | 0.00 | 0.00 | 0.00 | 0.00 | 8.86 | 3.53 | EXACT |
| `fire/w4_stride` | 30.00 | 30.00 | 30.00 | 30.00 | 30.00 | 37.93 | 36.18 | EXACT |
| `fire/w5_modexp` | 80.00 | 80.00 | 80.00 | 80.00 | 80.00 | 77.08 | 85.22 | EXACT |
| `fire/w6_lev_myers` | 4.94 | 5.87 | 4.08 | 4.07 | 4.07 | 4.94 | 4.07 | EXACT |
| `fire/w7_adler_neon` | 3.84 | 3.84 | 1.97 | 2.04 | 2.04 | 3.84 | 2.04 | EXACT |
| `forge/binary_trees` | 220.00 | 210.00 | 270.00 | 280.00 | 270.00 | 222.98 | 281.54 | EXACT |
| `forge/dyn_dispatch` | 290.00 | 290.00 | 300.00 | 300.00 | 300.00 | 298.72 | 303.76 | EXACT |
| `forge/fannkuch` | 150.00 | 150.00 | 150.00 | 150.00 | 150.00 | 166.64 | 156.29 | EXACT |
| `forge/fibonacci` | 320.00 | 330.00 | 240.00 | 240.00 | 240.00 | 329.22 | 252.14 | EXACT |
| `forge/hashmap` | 30.00 | 30.00 | 40.00 | 40.00 | 30.00 | 45.05 | 41.49 | EXACT |
| `forge/mandelbrot` | 2350.00 | 920.00 | 930.00 | 930.00 | 940.00 | 2415.13 | 940.90 | EXACT |
| `forge/matmul` | 460.00 | 340.00 | 350.00 | 360.00 | 350.00 | 465.29 | 370.25 | EXACT |
| `forge/matmul_neon` | 320.00 | 150.00 | 150.00 | 150.00 | 140.00 | 327.56 | 151.32 | EXACT |
| `forge/nbody` | 650.00 | 310.00 | 310.00 | 320.00 | 310.00 | 662.58 | 318.13 | EXACT |
| `forge/push_bytes` | 490.00 | 470.00 | 460.00 | 460.00 | 460.00 | 516.19 | 459.24 | EXACT |
| `forge/sieve` | 220.00 | 230.00 | 220.00 | 200.00 | 190.00 | 234.90 | 201.67 | EXACT |
| `forge/sort` | 420.00 | 470.00 | 440.00 | 440.00 | 440.00 | 436.08 | 456.61 | EXACT |
| `forge/spectral_norm` | 140.00 | 140.00 | 140.00 | 140.00 | 140.00 | 144.13 | 147.21 | EXACT |
| `forge/strings` | 20.00 | 30.00 | 30.00 | 20.00 | 20.00 | 33.48 | 29.73 | EXACT |
| `forge/threaded_interp` | 170.00 | 170.00 | 170.00 | 170.00 | 160.00 | 195.09 | 163.24 | EXACT |

Note: `binary_trees` moved from `210 ms` (F1) to `270 ms` (F2-F4) due to F2's paired `STP`/`LDP` call-frame trade-off on non-TCO deep recursive allocation, while still beating Forge v0.2.3 by `4.0x` (`279.9 ms` vs `1123.0 ms`) and LLVM `-O3` by `4.6x` (`1289.8 ms`).

## Clean Idle 14-Program Side-by-Side Scoreboard (Apple M2, 3 Rounds Median Wall / Best CPU, 100% `EXACT` Parity)

Compared on the same idle Apple M2 session against Forge v0.2.3 (`rustc 1.100.1 -O3 -Zcodegen-backend=forge`) and LLVM (`rustc 1.100.1 -O3`):

| Benchmark | Omega F4 Wall (ms) | Forge v0.2.3 Wall (ms) | LLVM `-O3` Wall (ms) | Omega / Forge | Omega / LLVM | Parity |
|---|---:|---:|---:|---:|---:|---|
| `binary_trees` | **279.9** | 1123.0 | 1289.8 | **0.25x** | **0.22x** | EXACT |
| `dyn_dispatch` | **302.0** | 415.9 | 419.4 | **0.73x** | **0.72x** | EXACT |
| `fannkuch` | 156.3 | **138.7** | 174.4 | 1.13x | **0.90x** | EXACT |
| `fibonacci` | **247.6** | 307.0 | 286.4 | **0.81x** | **0.86x** | EXACT |
| `hashmap` | **41.7** | 109.8 | 155.7 | **0.38x** | **0.27x** | EXACT |
| `mandelbrot` | 957.4 | 875.4 | **871.8** | 1.09x | 1.10x | EXACT |
| `matmul` (scalar) | 359.0 | 94.3 | **81.1** | 3.81x | 4.43x | EXACT |
| `matmul` (NEON `v2f64`) | 150.7 | 94.3 | **81.1** | 1.60x | 1.86x | EXACT |
| `nbody` | 315.9 | **126.6** | 139.3 | 2.50x | 2.27x | EXACT |
| `push_bytes` | 457.0 | **412.3** | 417.5 | 1.11x | 1.09x | EXACT |
| `sieve` | 203.7 | **160.3** | 169.0 | 1.27x | 1.21x | EXACT |
| `sort` | 456.4 | **317.4** | 336.0 | 1.44x | 1.36x | EXACT |
| `spectral_norm` | 149.2 | **146.0** | 149.1 | 1.02x | 1.00x | EXACT |
| `strings` | **27.0** | 77.4 | 78.3 | **0.35x** | **0.35x** | EXACT |
| `threaded_interp` | 162.3 | **51.1** | 51.9 | 3.18x | 3.13x | EXACT |
| **14-Program Total (scalar)** | **4115.6** | 4355.2 | 4619.9 | **0.95x** | **0.89x** | 14/14 EXACT |
| **14-Program Total (w/ NEON `matmul`)** | **3907.3** | 4355.2 | 4619.9 | **0.90x** | **0.85x** | 14/14 EXACT |

Remaining honest gaps:
- `threaded_interp` (`162.3 ms` vs `51.1 ms`): Forge/LLVM compile 4 distinct function-pointer tail-call sites (`musttail`-style indirect jump per opcode handler, giving M2 4 separate BTB branch targets), whereas Omega F4 shares one centralized `BR X16` jump-table site.
- `matmul` (`150.7 ms` NEON vs `81.1-94.3 ms`) and `nbody` (`315.9 ms` vs `126.6-139.3 ms`): LLVM/Forge apply deeper inner-loop register blocking / FMADD unrolling and `f64` reciprocal-sqrt pipelining.
