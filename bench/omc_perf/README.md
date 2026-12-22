<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Unified `omc` Performance & Regression Harness (`bench/omc_perf/`)

One-command regression and performance tracking suite covering **all 22 pure-Omega benchmark workloads** across both the Fire comparison suite (`fire/`, 7 workloads) and the Forge comparison suite (`forge/`, 15 workloads including `matmul_neon`).

Every run checks **100% exact stdout / checksum parity** before reporting timings and appends timestamped rows to `HISTORY.tsv` when `--record <label>` is passed, so no prior milestone result is ever lost and every compiler change is checked for regressions across all 22 workloads automatically.

## Usage

```sh
# Run all 22 workloads on the current host (auto-detects macOS ARM64, Linux AArch64, Linux x86-64)
sh bench/omc_perf/run.sh

# Record a named milestone snapshot into HISTORY.tsv and compare against a previous baseline
sh bench/omc_perf/run.sh --record F1 --baseline A9

# Run a single suite or filtered subset during development
sh bench/omc_perf/run.sh --suite fire --rounds 5
sh bench/omc_perf/run.sh --suite forge --filter nbody
```

## Suites

- **`fire/` (7 workloads):** `w1_isqrt_fsqrt`, `w2_ilog10_clz`, `w3_queens9`, `w4_stride`, `w5_modexp`, `w6_lev_myers`, `w7_adler_neon` (exact parity against Fire v0.0.3.5 `0e94cbb`).
- **`forge/` (15 workloads):** `binary_trees`, `dyn_dispatch`, `fannkuch`, `fibonacci`, `hashmap`, `mandelbrot`, `matmul`, `matmul_neon`, `nbody`, `push_bytes`, `sieve`, `sort`, `spectral_norm`, `strings`, `threaded_interp` (exact byte-for-byte stdout parity against Forge v0.2.3 `1a743bd` and LLVM `rustc 1.100.1 -O3`).
- **`HISTORY.tsv`:** Append-only tab-separated ledger (`timestamp_utc`, `label`, `git_sha`, `omc_sha256`, `host`, `suite`, `workload`, `compile_ms`, `cpu_ms`, `wall_ms`, `bin_bytes`, `parity`).
