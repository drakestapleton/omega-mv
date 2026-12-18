# Evidence Receipt: `omc` Regression Fixes (`swp_skbl` `error 6` & Forward-Call `canail` `error 3`) + Live GB10 `gpu/tile` T3 Verification

- **Date:** 2026-12-18
- **Repository:** `omega-mv`
- **Cold-Bootstrapped SHA-256s (408-byte `seed0.hex` -> 3x3 cross-host bit-exact fixpoint):**
  - `seed/out/omc` (`a64linux`): `3b1d13b6c918316842d3272719b09993e07474afcdc8cf71f0d947247acdd57c`
  - `seed/out/omc-x86_64` (`x86linux`): `c3beed2df80f4f8e1d69a3b54a9ffb9a8e8082bd784bcffc4e20b392df9c56fe`
  - `seed/out/omc-macos` (`a64macos`): `6d2dae3f42dacdb42f4a1ccc6eea3f03f2489d889ad3ffcb98dab8397a4da9da`
- **Hardware Scope:** `host_cpu_spark_a64=HOST_VERIFIED`, `host_cpu_macos_a64=HOST_VERIFIED`, `qemu_x86_64=EXERCISED_EMULATED`, `physical_gb10_gpu=FULL_WORKLOAD_GPU_PASS`, `XID_DELTA=0`.
- **Workload Scope:** `FULL_WORKLOAD_GPU_PASS workload_kind=transformer payload_bytes=20937965568 gemm_shape=qwen3.6_35b_a3b_w4_tile_t3_27slots` (exclusive `spark-window` `20261218T164628Z-41b768`, `nvrm_errors_delta=0`).

## Root Causes Fixed in `seed/omc/omc.om`

1. **G1 regression (`19b6c3056`, `omc: line 9789: error 6` in `swp_skbl`):** `swp_skbl` called `tok` inside `note` comment lines instead of `skipnl`, so comment text containing `..` (e.g., `note Token loop: t = 0 .. B - 1 (R58)` in `om/gpu/q36/emit_prefill.om`) triggered `tok_num` `error 6`. Replaced the inner `tok` loop with `skipnl`.
2. **F1 regression (`d34872d02`, `omc: line 32799: error 3` in `canail`):** Expanding `canail` headroom caused auto-inline leaf promotion (`fn_inl == 2`) to inline forward-called leaf `outid` (defined in `checkpoint_tokenizer.om`) into an earlier caller (`tokenizer.om`), where `global q36TokCount` had not yet been declared. Guarded `canail` so auto-inlining (`m == 2`) refuses forward calls (`gt a_g 28 sub fe 1 get cur 0`).

## Verification Gates

- `sh seed/omega-from-seed.sh` PASS (`SIZE_RECORD PASS cases=8`, fixpoint `3b1d13b6...`).
- 3x3 cross-host fixpoint PASS (`SPARK_3x3_X86_FIXPOINT=PASS`, `MACOS_3x3_FIXPOINT=PASS`).
- All 9 compiler gates PASS: `gate-range.sh` (67/67 incl. `pos_h3fix_swp_note_fwd_ail`), `gate-simd.sh`, `gate-fma.sh`, `gate-regalloc.sh`, `gate-recursion.sh`, `gate-params8.sh`, `gate-global-view.sh`, `gate-contracts-v2.sh`, `gate-macos-lib.sh`.
- `bench/omc_perf/run.sh --record H3fix --baseline H3`: `22/22 EXACT` (`BENCH_HARNESS PASS`).
- `bench/aien_crucible/gate_crucible.sh`: `AIEN_CRUCIBLE_C1_GATE PASS golden=3/3 mutants=7/7`.
- `OMC=$PWD/seed/out/omc sh om/gpu/q36/build.sh ~/tortoise-bench/q36-tile-h3fix`: `PASS gpucoord built` (all 7 binaries built cleanly; `q36-serve` `1.2M` `e5a500289b7b66f723be9a87d4d8240e951db1ca66d8c32d52cb575b5d5a5ae7`, `q36-tile-manifest` `673K`).

## Live Spark GB10 `gpu/tile` T3 Verification (`q36-serve`, W4, NVRM / `nvidia.ko`)

Window `20261218T164628Z-41b768` (`load_ms=23254`, `gpu_W_mean=36.96 W`, `nvrm_errors_delta=0`, `XID_DELTA=0`, receipt `~/yardsticks/receipts/2026-12-18-h2h-omega-q36-tile-h3fix-w4.json`):

| Case | OK | E2E Median (tok/s) | Decode Median (tok/s) | Prefill Mean (ms) | Unique 4-gram |
|---|---:|---:|---:|---:|---:|
| `short_prose` | 3/3 | 68.87 | 70.38 | 91.7 | 1.000 |
| `short_code` | 3/3 | 68.72 | 70.23 | 92.0 | 1.000 |
| `i256_o256_prose` | 3/3 | 65.99 | 69.12 | 188.7 | 1.000 |
| `i256_o256_code` | 3/3 | 65.73 | 69.22 | 210.7 | 0.987 |
| `long_ctx_2k` | 3/3 | 49.49 | 65.70 | 1288.3 | 0.998 |
