# Evidence Receipt: Milestone H4 (Full Side-by-Side 64 MiB AIEN Crucible Re-Benchmark & H1-H4 Closeout)

- **Date:** 2026-12-18
- **Repository:** `omega-mv`
- **Tested Compiler Commit:** `81783474b` (Interplane `main`) / `7f4f448ff` (GitHub `main`), cold-bootstrapped from 408-byte `seed0.hex`:
  - `seed/out/omc` (`a64linux`): `409f58b7b6b4c7b4958996f0293cca60c40a22735b518b4646c8b9e1a3323e77`
  - `seed/out/omc-x86_64` (`x86linux`): `0273c156480bf8d3b015bcfdd656e1c5f83935d497203641717a6fc719b517c1`
  - `seed/out/omc-macos` (`a64macos`): `c2ffb56b1f893658c7d4af11e257148e7e08575055230f07e99fddbef310a5e4`
- **Hardware Scope:** `host_cpu_macos_a64=HOST_VERIFIED`, `host_cpu_spark_a64=HOST_VERIFIED`, `qemu_x86_64=EXERCISED_EMULATED`, `physical_gb10_gpu=NOT_RUN`.

## Reproducible Command

```sh
sh bench/aien_crucible/run.sh --size 262144 --rounds 3 --timeout 45 --record \
  --only omega,cpp_clang,cpp_gcc15,rust_llvm,rust_forge,swift,fortran,go,java,lua,deno,node,cpp_unchecked_ctrl
```

Golden `n=262144` (`64.0 MiB`) contract:
`AIEN_CRUCIBLE v1 n=262144 valid=223575 ovf=15421 oob=12986 tag=10162 cyc=920 root=341a1c148e6d038fad44c70e11c2ca1d9e9c0a685ecaa52089e84d0202aea416`

## Side-by-Side 64 MiB Scoreboard (Apple M2 `Darwin_arm64`, 3-Round Median)

| Rank | Language / Compiler | Status | Wall (ms) | Min (ms) | CPU (ms) | MiB/s | Build (ms) | Cold Start (ms) | Bin (KB) |
|---:|---|---|---:|---:|---:|---:|---:|---:|---:|
| 1 | Rust 1.100.1 (Forge v0.2.3) | `EXACT` | 167.61 | 165.78 | 160.00 | 381.8 | 188.10 | 355.71 | 450.9 |
| 2 | Rust 1.100.1 (LLVM -O) | `EXACT` | 175.27 | 174.55 | 170.00 | 365.2 | 855.72 | 1030.99 | 480.6 |
| 3 | C++20 (Clang -O3) | `EXACT` | 178.23 | 177.55 | 170.00 | 359.1 | 1001.00 | 1179.23 | 35.1 |
| 4 | Fortran (GFortran 15 -O3) | `EXACT` | 187.25 | 186.13 | 180.00 | 341.8 | 601.42 | 788.67 | 34.0 |
| 5 | **Omega (omc H3)** | **`EXACT`** | **192.61** | **187.67** | **180.00** | **332.3** | **15.54** | **208.15** | **32.4** |
| 6 | C++20 (GCC 15 -O3) | `EXACT` | 192.75 | 182.20 | 170.00 | 332.0 | 1049.71 | 1242.46 | 33.6 |
| 7 | Go 1.24 (gc) | `EXACT` | 254.54 | 250.93 | 240.00 | 251.4 | 379.88 | 634.42 | 2364.1 |
| 8 | Swift 6.2 (-O) | `EXACT` | 309.74 | 307.02 | 300.00 | 206.6 | 2271.27 | 2581.01 | 76.3 |
| 9 | Java 17 (OpenJDK C2 JIT) | `EXACT` | 368.91 | 366.28 | 460.00 | 173.5 | 658.63 | 1027.54 | 9.2 |
| 10 | Lua 5.4 (PUC-Rio VM) | `EXACT` | 6849.55 | 6244.61 | 6180.00 | 9.3 | 0.00 | 6849.55 | - |
| 11 | JavaScript (Deno 2.9 V8) | `EXACT` | 8522.15 | 8090.22 | 8060.00 | 7.5 | 0.00 | 8522.15 | - |
| 12 | JavaScript (Node v22 V8) | `EXACT` | 9471.84 | 9406.91 | 9200.00 | 6.8 | 0.00 | 9471.84 | - |
| - | C++ Unchecked (Control) | `DISQUALIFIED_CTRL` | 458.36 | - | 210.00 | - | 878.80 | - | 35.1 |

## Regression & Integrity Checks

- `bench/omc_perf/HISTORY.tsv` (`H3`): `22/22 EXACT` (`BENCH_HARNESS PASS`), zero regressions (`push_bytes` `1.22x`, `w3_queens9` `1.51x`, `w6_lev_myers` `1.29x`).
- `bench/aien_crucible/gate_crucible.sh`: `AIEN_CRUCIBLE_C1_GATE PASS golden=3/3 mutants=7/7` on both Apple Silicon (`a64macos`) and DGX Spark (`a64linux`).
- All 9 compiler gates PASS across Spark AArch64, `qemu-x86_64`, and Apple Silicon (`gate-range.sh` 66/66, `gate-simd.sh` 18/18, `gate-fma.sh` 4/4, `gate-regalloc.sh`, `gate-recursion.sh` 25+8/8, `gate-params8.sh`, `gate-global-view.sh`, `gate-contracts-v2.sh` 21/21, `gate-macos-lib.sh` 18/18).
