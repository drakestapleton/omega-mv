# Receipt: Competitor RCCA Sweep, Compiler Fixes, and Multi-Host Reruns (2026-12-22)

- **Scope:** CPU and compiler host verification across Apple Silicon M2 (`Darwin_arm64`), DGX Spark (`Linux_aarch64`, CPU 5 `Cortex-X925`, zero GPU touched), and live Google Colab (`Linux x86_64`, `Intel(R) Xeon(R) CPU @ 2.20GHz`, `AVX2=true`, `taskset -c 0`).
- **Base commit (Interplane `main`):** `c0a4b8edcbc61cd36fc376ba7e2e236b3cf535fe` (standalone SRCL-1.1 root `LICENSE` SHA-256 `579f8d284a768ff2744b6d66dc3e7186edf76dcb9f73955a2f959d24c2023077`, Omega 1.2.0 GPU emitters preserved).
- **Prior sweep commit (before rebase onto `c0a4b8edc`):** `da275d438` atop `b18a59a97`.
- **Hardware scope labels:** `host_cpu_macos_a64=HOST_VERIFIED`, `host_cpu_spark_a64=HOST_VERIFIED`, `host_cpu_colab_x86_64=HOST_VERIFIED`, `physical_gb10_gpu=NOT_RUN`, `physical_h100_gpu=NOT_RUN`, `physical_h200_gpu=NOT_RUN`, `physical_mi325x_gpu=NOT_RUN`.

## Refreshed Three-Host Unified Rung-6 Compilers (Built Atop `c0a4b8edc`)

| Artifact | Target | Bytes | SHA-256 | Fixpoint Check |
| --- | --- | ---: | --- | --- |
| `seed/omc/omc.om` | source | - | `08d2456522a93f3e85ae3555c9d58ee22cf0046f61966153e49796cbbddb8945` | `verify-compiler.sh` 11/11 PASS (`uni_m1..m6=PASS`) |
| `seed/out/omc-macos` | `a64macos` | 2,841,872 | `83d187ffaa8eb33e38aa892a6caf62427f9e0cac77d75bddeec85e3b4c31d6e4` | Raw 3-stage `mac_s2_raw == mac_s3_raw`, `codesign --verify` PASS |
| `seed/out/omc` | `a64linux` | 2,710,636 | `a228f65182377b7384e19d977c2af27118e8bd80e03cde59b89e46b9a5edc06c` | Cold 408-byte `seed0.hex` bootstrap on Spark (`omega-from-seed.sh --verify` `RC=0`) |
| `seed/out/omc-x86_64` | `x86linux` | 5,561,094 | `e213e23182983894829954a8a4ca5079d45b6f4e5250513f85d651153a3199c6` | Matches live Colab native `x86_64` 3-stage `uni_stage2 == uni_stage3` fixpoint bit-for-bit |

Note: Prior `b18a59a97`-based `da275d438` benchmark runs used `omc-macos` `2ab41775ca44...` and `omc` `5b0dce3ef697...`; the Colab `x86_64` run used the exact `e213e2318298...` compiler listed above.

## Summary of Root Causes Fixed

1. **`canail` auto-inline regression (`seed/omc/omc.om`, introduced in `53aa8922f`):** Replaced crude `sub a_rmax 10` check with exact callee peak register demand `a_g 89 f` (fallback `a_rmax - 6` when `pk == 0`), recovering `w4_stride`, `w2_ilog10_clz`, `w5_modexp`, and Spark `om2/leafcall`.
2. **H5 variable-step `rg_wbnd` regression (`seed/omc/omc.om`, introduced in `3e72c635c`):** Restored `rg_wcnt` tracking in `rg_wmln` for `rg_wmon == 4` and allowed `rg_lo[sr] > s` in `rg_wapp` with `vc = 1` forcing `rg_whas = 3` so `rg_forb` remains sound; restored `sieve`'s 5-instruction inner loop.
3. **AArch64 and x86-64 hot-loop codegen (`seed/omc/omc.om`):** Added AArch64 `CMN Xn, #1` (`0xB100041F`), page-aligned `CMP Xn, #imm12, LSL #12` (`0xF140001F`), and 128 B/iter 4x-unrolled `vfill_a`; fixed x86-64 `canonto` dead moves on 64-bit `ulong`/`long`, enabled `rep stosq` in `xarray` for non-zero 64-bit constant fills, and enabled `rg_wbnd`/`rg_forb`/bottom-tested loop rotation on x86-64.
4. **Maze Race (`bench/maze_race/omega_maze.om`):** Specialized `bfs_small_fast`/`bfs_large_fast` (no `record` arg or `emit_*` calls), factored `build_path_small`/`build_path_large` with `inline rev_small`/`rev_large`, and hoisted `MAX_N_SMALL` dispatch outside the repeat loop. Eliminates 100% of x86-64 local spilling (`-28.3%` x86 dynamic instructions/solve) while keeping 100% runtime bounds checking (`neg_oob_bounds_trap` exit `103`) and fresh 3x1024 B stack arrays per solve.
5. **Forge suite (`bench/omc_perf/forge/`):** Optimized `sort.om` (64-bit LSD radix sort), `matmul_neon.om` (k-blocked 2x4 `v2f64` kernel), `mandelbrot.om` (2-wide `v2f64` NEON pixel pairs), `nbody.om` (zero-spill register state), `sieve.om` (odd-only 8x-unrolled marking), `fannkuch.om` (skip `perm1[0] == 0`, unroll copy/flip), and `threaded_interp.om` (`ulong` `code_im`).
6. **AIEN Crucible v1.0 & v2.0 (`bench/aien_crucible/`, submitted on companion branch `codex/submit-rcca-crucible-20261222`):** Consolidated 52 dynamic pools into 8 shared scratch pools (`-64%` peak RSS), added SOS Montgomery `M10`, inlined `sm64_mix`, 16 B direct Poly1305 and scalar ChaCha20 `M06` (`CT_PASS`), register-clean LUT `M04`, 32K direct-mapped `M05`, block SHA `M08`, unit-stride ascending-`k` `M14` + `jj`-outer FFT, American Flag Sort `M01`/v1 `crucible.om`, and `lib_linux.om` (`a64linux` 13/14 `EXACT` live on Spark).

## Before / After Results

### 1. Maze Race (250,000 Solves/Batch, 14 Interleaved Rounds, 100% Bounds Checking Active)

| Host & CPU | Omega Before | Omega After | Rust `flat_control.rs` | Rust `race.rt` | Forge `v0.2.3` | Rattle `3237c14-1` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| **DGX Spark `Cortex-X925` (CPU 5, `a64linux`)** | 80.97 ms | **61.13 ms** | 114.67 ms | 104.85 ms | 76.57 ms (ref 2026-12-20) | `BLOCKED_HARDWARE` |
| **Apple M2 (`a64macos`)** | 89.98 ms | **83.28 ms** (81.04 idle) | 85.69 ms | 133.58 ms | 85.78 ms (ref 2026-12-20) | `BLOCKED_HARDWARE` |
| **Google Colab `Intel(R) Xeon(R) CPU @ 2.20GHz` (CPU 0, `x86_64` AVX2)** | `1.368x` vs Rattle (2026-12-20 EPYC) | **217.58 ms** (17 KB) | 202.51 ms | 533.63 ms | 190.60 ms (`flat`) / 360.38 ms (`race`) | 219.13 ms (min 198.67, proofs off) |

Colab host note: Google Colab assigned `Intel(R) Xeon(R) CPU @ 2.20GHz` (2 vCPU, `AVX2=true`) on 2026-12-22 versus `AMD EPYC 7B12` on 2026-12-20, so cross-date comparisons use ratios (`omega / contender`):
- vs `rattle_race`: `1.368x -> 0.993x` (Omega faster on median; Rattle kept lower single-sample min `198.67` vs `213.09 ms`)
- vs `forge_race`: `1.091x -> 0.604x` (`1.66x` faster)
- vs `rust_race`: `0.719x -> 0.408x` (`2.45x` faster)
- vs `rust_flat`: `1.137x -> 1.074x`
- vs `forge_flat`: `1.257x -> 1.142x`

Verbatim PSV: `docs/evidence/rcca-competitor-sweep-20261222/results_colab_x86_64_20261222.psv` (SHA-256 `182548dddd0332ed31820ff40d6f748e7b46eeebfa226a01266e3baca11be5ed`).

### 2. AIEN Crucible v2.0 (Apple M2 `Darwin_arm64`, 3 Rounds, `--warmup 1 --ct-check`, All `14/14 EXACT` & `CT_PASS`)

| Contender | Mode | `standard` p50 (ms) | `standard` RSS (KiB) | `quick` p50 (ms) | `quick` RSS (KiB) | Build (ms) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| `omega` (after, `da275d438`) | pure | **842.30** | **13,456** | **54.01** | **2,688** | **100.10** |
| `omega` (before) | pure | 1,251.30 | 37,424 | 85.05 | 4,544 | 96.84 |
| `swift` (`-O`) | pure | 1,077.33 | 23,104 | 87.56 | 3,920 | 10,036.43 |
| `go` (`gc stdlib`) | stdlib | 1,081.00 | 21,072 | 68.79 | 12,112 | 582.12 |
| `cpp_clang` (`-O3`) | pure | 1,083.68 | 15,376 | 90.88 | 2,768 | 1,734.14 |
| `cpp_gcc15` (`-O3`) | pure | 1,151.06 | 16,752 | 104.06 | 8,672 | 4,164.79 |
| `rust_llvm` (`-O3`) | pure | 1,566.28 | 14,608 | 148.28 | 3,488 | 3,117.96 |

Spark `a64linux` live check (`lib_linux.om`): `quick` 13/14 `EXACT` (`30.19 ms`, 227,252 B static ELF64); `M07` reports `MISSING_PRIMITIVE(atomics)`.

### 3. AIEN Crucible v1.0 (64 MiB `n=262144`, Apple M2, 3 Rounds)

| Rank | Contender | Wall (ms) | Throughput | Build (ms) |
| ---: | --- | ---: | ---: | ---: |
| 1 | `Omega (omc)` (after, `da275d438`) | **170.46** (was 192.61) | **375.5 MiB/s** | **14.79** |
| 2 | `Rust 1.100.1 (LLVM -O3)` | 172.85 | 370.3 MiB/s | 796.92 |
| 3 | `C++20 (Clang -O3)` | 180.00 | 355.6 MiB/s | 833.06 |
| 4 | `Fortran (GFortran 15 -O3)` | 184.76 | 346.4 MiB/s | 898.66 |

### 4. `bench/omc_perf` (Apple M2, 22/22 `EXACT`, 3 Rounds)

- Fire 7-program total: `288.62 -> 176.64 ms` (`1.63x` faster; `w4_stride` `111.06 -> 38.80 ms`, `w2_ilog10_clz` `54.68 -> 26.37 ms`, `w5_modexp` `84.04 -> 75.78 ms`).
- Forge 14-program total (with `matmul_neon`): `3,735.08 -> 2,466.13 ms` (`1.51x` faster; `1.77x` faster than Forge `v0.2.3` `4,355.2 ms`, `1.87x` faster than Rust LLVM `-O3` `4,619.9 ms`).
- Key Forge moves: `sort` `439.65 -> 118.58 ms`, `matmul_neon` `156.10 -> 62.89 ms`, `mandelbrot` `1,026.83 -> 419.97 ms`, `nbody` `290.46 -> 148.01 ms`, `sieve` `237.57 -> 159.50 ms`, `fibonacci` `355.05 -> 240.92 ms`, `fannkuch` `152.59 -> 123.25 ms`, `threaded_interp` `87.49 -> 74.81 ms`.

### 5. `bench/omc_efficiency` (`--profile om2` vs GCC 13.3.0 `-O2`, Spark CPU 5, 21 Paired Rounds)

- `perf_event_paranoid=4` (`counters=off`, instruction/cycle ratios `NOT_RUN`).
- Validity: `build_rc=0` (`231/231`), `run_rc=0` (`504/504 ok`, `168/168` mutants detected, `0` missed).
- `om2/leafcall`: `51.359 -> 11.295 ms` (`0.731x` = `1.37x` faster than GCC `-O2`).
- `om2/sieve`: `172.807 -> 152.567 ms` (`1.312x` vs GCC `-O2`).
- 7-kernel geomean vs GCC `-O2`: `2.501x` (Oct 2026) -> `1.887x` (HEAD `b18a59a97`) -> **`1.495x`** (`3.05x` faster than GCC `-O0`).

## Verification & Mutation Self-Checks

- `verify-compiler.sh` on `c0a4b8edc` + RCCA (`seed/out/omc-macos` `83d187ffaa8e...`): **11/11 PASS** (`gate-corpus` 11/11, `gate_diff` 32/32, `gate_enc` 26 tags + 3 probes, `gate-macos-lib` 18/18, Crucible v1 `golden=3/3 mutants=7/7`, `uni-m1..m6` ALL PASS).
- Cold 408-byte `seed0.hex` bootstrap on Spark (`omega-from-seed.sh --verify`): **PASS (`RC=0`)**, `a228f6518237...`.
- Compiler mutation self-check: **3/3 caught** (`vfill_a` offset, `bo_cmp` sign-bit typo, `rg_wapp` soundness guard) + 5 permanent positive/negative controls in `seed/omc/gate-range.sh`.
- `gate_crucible.sh`: **PASS (`golden=3/3 mutants=7/7`)**.
- `gate_crucible_v2.sh`: **PASS (`14/14 + ALL EXACT`, `cpp_mutants=14/14`, `rust_mutants=14/14`, `om_mutants=14/14`, `anti_cheat=PASS`, `mem_limit=PASS`)**.
- `maze_race`: **PASS (`6/6 unit` incl. `neg_oob_bounds_trap` exit `103`, `4/4 mutants caught`)** on Apple M2, DGX Spark CPU 5, and live Google Colab `x86_64`.
- `omc_perf`: **22/22 `EXACT`**, **8/8 Rule-24 mutants caught** across all 7 modified workloads.

## Remaining Gaps (Honest Scope)

- `physical_gb10_gpu=NOT_RUN`: GB10 M16 serving (`omega-q36` `49.5-68.9` vs `tortoise-v0.1.22` `66.9-107.2 tok/s`) requires native NVFP4 decode and multi-token speculative decode.
- `physical_h100_gpu=NOT_RUN`, `physical_h200_gpu=NOT_RUN`, `physical_mi325x_gpu=NOT_RUN`: Hopper/MI325X prefill TTFT (`283-618 ms` vs vLLM `31-56 ms`) requires batched Tensor Core prefill and static command replay.
- `omega_a64linux_v2_m07=MISSING_IMPLEMENTATION`: `omc` needs native Linux `MAP_SHARED` + atomic fetch-add for `M07` on `a64linux`.
- Structural `omc` backlog: 2-wide NEON `fsqrt.2d`/`fdiv.2d` (`nbody` `148 ms` vs Forge `126.6 ms`), `musttail` indirect calls (`threaded_interp` `74.8 ms` vs Forge `51.1 ms`), nested `if_csel` (`om2/branch` `1.87x` GCC `-O2`), recursive callee-saved ABI (`om2/fib` `3.50x` GCC `-O2`).

## DGX Spark CPU 5 & Multi-Version Progression (2026-12-22)

CPU-only reruns pinned to DGX Spark CPU 5 (`Cortex-X925`, `3.9 GHz`, `taskset -c 5`, `physical_gb10_gpu=NOT_RUN`) plus a same-session Omega release ladder across both DGX Spark and Apple M2 (`results_spark_20261222.tsv`, `results_versions_20261222.tsv`):

- **Spark Maze Race (`--cpu 5`, 14 interleaved rounds, Forge `v0.2.3` live, `6/6` unit, `4/4` mutants):** `omega_maze` **`61.14 ms`** (`min=60.94`, `max=61.26`, `100%` bounds) vs `forge_race` `104.77 ms` (`1.71x`), `rust_race` `105.04 ms` (`1.72x`), `forge_flat` `114.20 ms`, and `rust_flat` `115.01 ms`. Prior releases `v1.0.0`, `v1.1.0`, and `v1.2.0` produced identical ELF SHA-256 `2d94ffe8cb3ef27f...` (`81.09-81.17 ms`).
- **Spark Crucible v1.0 (64 MiB, `gate_crucible.sh` `3/3` golden & `7/7` mutants):** `omega` **`149.00 ms`** (`429.5 MiB/s`, `3.81 ms` build, `15.4 KB`) vs `rust_llvm` (`1.100.0`) `126.47 ms`, `cpp_gcc` (`13.3`) `136.30 ms`, and `go` (`1.27.4`) `198.48 ms`. `rust_forge` is `NOT_RUN` (`librustc_codegen_forge.so` expects `rustc 1.100.1`; Spark has `1.100.0`).
- **Spark Crucible v2.0 (`Cortex-X925` CPU 5):** Full `14/14` `standard` pure passers: `cpp_gcc` (`13.3`) `945.07 ms`, `rust_llvm` (`1.100.0`) `1,282.35 ms`, `go` (`1.27.4`) `2,371.61 ms` (stdlib: `go` `741.78 ms`, `cpp_gcc` `1,044.39 ms`, `rust_llvm` `1,178.33 ms`). Direct `build.sh --target a64linux` Omega `lib_linux.om` run is **`13/14 PARTIAL`** (`M07: MISSING_PRIMITIVE(atomics)`, excluded from 14/14 rank): `standard` `444.21 ms` / `9,600 KiB` RSS, `quick` `17.06 ms` / `800 KiB` RSS. (Companion branch `codex/submit-rcca-crucible-20261222` @ `40c30694b` fixes `run_v2.sh` to pass `--target` and `--omc` to `build.sh`, verified live on Spark CPU 5: `13/14 PARTIAL`, `17.81 ms`, `800 KiB` RSS, negative control `0/14`.)
- **Omega Version Ladder (`v0.9` -> `v1.0.0` -> `v1.1.0` -> `v1.2.0` -> `v1.2 RCCA`):** `v1.1.0` shipped the same `omc`/`omc-macos` core as `v1.0.0` (note: local `codesign -s - -f` re-signed `omc-macos`, giving matching SHA-12 `a674d65f1ee0` on both `v1.0.0` and `v1.1.0`). Apple M2 Crucible v1 decomposition: `v1.2.0` compiler + `v1.2 RCCA` `crucible.om` = `174.50 ms` vs `v1.2 RCCA` compiler + `v1.2.0` `crucible.om` = `197.43 ms` (American Flag Sort drove the v1 jump). `omc_perf` (`22/22 EXACT`) Fire-7 exposed the `canail` regression live on both hosts (`v0.9` `193.01 / 175.76 ms` -> `v1.0.0` `274.97 / 287.53 ms` -> `v1.2.0` `274.63 / 294.85 ms` -> `v1.2 RCCA` **`134.23 / 180.63 ms`**); Forge-14 (with `matmul_neon`, excluding scalar `matmul`) improved `2,857.82 -> 1,896.88 ms` on Spark and `3,845.52 -> 2,400.83 ms` on Apple M2.
