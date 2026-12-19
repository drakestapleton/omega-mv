# AIEN Crucible v2.0 Integration Receipt (2026-12-19)

Integrated branch: `crucible-v2-integrated` (based on `spark/main` `83b1deb94`, pulling exact committed paths from all 16 M1-M5 worktrees plus `bench/aien_crucible/v2/gpu_serving_v2.sh` and updated `bench/aien_crucible/run_v2.sh`, `bench/aien_crucible/HISTORY_V2.tsv`, and `bench/aien_crucible/README.md`).

## Summary

- **19 wired entries** in `bench/aien_crucible/run_v2.sh`: `omega`, `cpp_clang`, `cpp_gcc15`, `rust_llvm`, `rust_forge`, `swift`, `go`, `java`, `fortran`, `firelang`, `metal`, `rattle`, `node`, `deno`, `lua`, `php`, `ruby`, `perl`, and adversarial control `cpp_unchecked_ctrl`.
- **Three harness bugs caught and fixed during integration:**
  1. POSIX `sh` `IFS='\t'` collapsed adjacent empty `rbuild`/`rbin` fields for interpreters, running `node`/`deno`/`lua`/`php`/`ruby`/`perl` inside the build phase with zero args. Fixed with `"-"` sentinels in `add_reg`.
  2. `count_shared_libs` ran `otool -L "$bp" | sed '1d' | grep -c '\.dylib' || echo "0"`, emitting `"0\n0"` on non-Mach-O files (`java` `.class`) and corrupting `BUILT_TSV` row indexing. Fixed by capturing `|| true` and stripping non-digits.
  3. Anti-cheat nonce override previously overwrote honest self-disqualifications (`ruby` stdlib `M02:DISQUALIFIED_UTF8`, `cpp_unchecked_ctrl` `M01:DISQUALIFIED_OVF`) with `DISQUALIFIED_CHEAT`. Fixed to preserve `DISQUALIFIED_*` statuses while still overriding any module claiming `EXACT` that fails the random nonce (`fake_cheat` still caught as `DISQUALIFIED_CHEAT`, `anti_cheat_seed_ok:false`).

## M2 (`Darwin_arm64`) Verified Sweeps

- **Quick sweep receipt:** `crucible_v2_quick_m2.jsonl` (SHA-256 `c84ef71f609eb4537450d3638ccf7b5d7eac5e240bd79844f20293b82989caba`, 29 rows recorded to `HISTORY_V2.tsv`, 3 interleaved rounds, `--warmup 1 --leak-cycles 3 --timeout 60 --ct-check --seed-check`).
  - `pure` Tier 1 (`14/14 EXACT`, `ALL` `74194a0ddcea865917918aa5f8becb8b4f33a2bf902bb405e05d5f1dd53df1c6`): `swift` `70.52 ms`, `omega` `85.05 ms` (`build=101.44 ms`, `CT_PASS`), `cpp_clang` `104.14 ms`, `cpp_gcc15` `117.50 ms`, `rust_llvm` `161.94 ms`, `go` `225.68 ms`, `rust_forge` `315.56 ms`, `java` `407.87 ms`, `deno` `582.22 ms`, `node` `626.21 ms`, `firelang` `1317.09 ms`, `php` `10856.84 ms`, `perl` `13240.90 ms`, `ruby` `14315.68 ms`.
  - `pure` Tier 2: `cpp_unchecked_ctrl` (`13/14 PARTIAL`, `M01:DISQUALIFIED_OVF`), `fortran` (`13/14 PARTIAL`, `M08:MISSING_PRIMITIVE(sockets)`), `lua` (`12/14 PARTIAL`, `M07`/`M08` `MISSING_PRIMITIVE`), `metal` (`NOT_SUPPORTED_ON_ARCH` on macOS), `rattle` (`NOT_SUPPORTED_ON_ARCH` on ARM64).
  - `stdlib` Tier 1 (`14/14 EXACT`, `ALL` `684db141ad104c3b1894eeb3eef66d559b300a42390bf78bba6bbc5b78ebf101`): `swift` `71.15 ms`, `go` `99.95 ms`, `cpp_clang` `102.94 ms`, `cpp_gcc15` `122.19 ms`, `rust_llvm` `153.06 ms`, `rust_forge` `332.80 ms`, `java` `442.69 ms`, `node` `588.18 ms`, `deno` `729.14 ms`, `perl` `4171.55 ms`, `php` `4840.76 ms`.
  - `stdlib` Tier 2: `ruby` (`13/14 PARTIAL`, `M02:DISQUALIFIED_UTF8`, stock Ruby 2.6.10 `JSON.parse` accepts lone surrogate `\uDC00` and mangles `\uD800\u0041`).
- **Standard sweep receipt:** `crucible_v2_standard_m2.jsonl` (SHA-256 `fd33897ce2d82dbb0d479e6240026caf343b4636a64e06a942135524d3db26c7`, 20 rows recorded to `HISTORY_V2.tsv`, 3 interleaved rounds, `--warmup 1 --leak-cycles 3 --timeout 90 --ct-check --seed-check`).
  - `pure` Tier 1 (`14/14 EXACT`, `ALL` `ac5954f1d3747b3dd73bd29253a151aef80622680aa9cccb3bc49ee0cb22dd66`): `cpp_clang` `1131.27 ms`, `swift` `1199.55 ms`, `cpp_gcc15` `1231.13 ms`, `omega` `1251.30 ms` (`0.9041x`, `jitter=1.000`, `build=96.84 ms`, `CT_PASS`), `rust_llvm` `1540.69 ms`, `go` `2061.14 ms`, `java` `2473.22 ms`, `rust_forge` `2656.89 ms`, `node` `5850.26 ms`, `deno` `6133.69 ms`.
  - `pure` Tier 2: `fortran` (`13/14 PARTIAL`, `p50=1444.74 ms`, `M08:MISSING_PRIMITIVE(sockets)`).
  - `stdlib` Tier 1 (`14/14 EXACT`, `ALL` `677fa0207a5b17b1b88dc89d0ba9e4ea0ea6d8721d9ac14b2ef3b218f6137c73`): `go` `992.96 ms`, `swift` `1160.55 ms`, `cpp_gcc15` `1305.04 ms`, `cpp_clang` `1310.39 ms`, `rust_llvm` `1482.54 ms`, `java` `2312.70 ms`, `rust_forge` `2678.76 ms`, `deno` `5793.95 ms`, `node` `6486.14 ms`.
- **Energy counters on Darwin:** `NOT_RUN` (no RAPL counter exposed on macOS).

## DGX Spark GB10 Live Verification (`M15`, `M16`, `Linux_aarch64`)

Collected by `m6-spark-gpu` (#140) on physical DGX Spark (`Linux 7.0.0-1019-nvidia aarch64`, driver `580.173.02`, source `~/git/omega-mv.git` at `83b1deb94`):

### M15: GPU Kernel Tier

```
verdict=PASS
scope=FULL_WORKLOAD_GPU_PASS
workload_kind=gemm
payload_bytes=409600
tiles=4096
xid_pre=0
xid_post=0
xid_delta=0
XID_DELTA=0
```

- Payload breakdown: `W=98304 + X=294912 + Y=16384 = 409600 B`.
- GPU window: `20261219T115301Z-4e7fff` (`spark-window open crucible-v2-m15 --lease 10 --gb10 exclusive --quiet none --wait`; closed cleanly).
- Single-file mixed host+GPU compile (`seed/omc/tests/mixed_gb10_m6.om`, `seed/out/omc --target a64linux`): `build=153 ms`, `bin=37,744 B` (`e68e73546d0ebe77d7b5c9bc32778cee5c7b8f06215372c95884450db14d47eb`), `MIXED_GB10_M6_HOST_ONLY PASS len=9728 cert=96 hxp=2504 sha256=8bd8d3d8e1e98162e5ebe09703a6d9140026ac6baec0d8017b5df879bdbf73c5`.
- Live 48-SM GB10 execution (`gpu/tile/run_gb10.om` emitting byte-identical 9,728 B SM121 SASS `8bd8d3d8e1e98162e5ebe09703a6d9140026ac6baec0d8017b5df879bdbf73c5`, `604` insts, `max_reg=54`): `GB10_TILE_PASS op=mxfp4_moe_gemm tiles=4096 single_us=3667 batch100_us=13019 out_sha256=be721c85a7f5382d669766bd53201cba66a6df4506c74df8863202d7ce834be2` (`RUN_GB10_WALL_MS=136`, `OUT_BYTES=16384`).
- Oracle parity (`gpu/tile/oracle.om`): `TILE_ORACLE_SELFTEST PASS ... neg_1ulp_kill=PASS` and `CONFORM mxfp4_moe_gemm n=4096 wrong=0 unwritten=0 first=none sha256=be721c85a7f5382d669766bd53201cba66a6df4506c74df8863202d7ce834be2`.
- Negative control (`--mutant`): `out_sha256=21480ee1e0da5f24e990b728a7ac05d75aaeee94eebf0fc12c74694c7f11c6cc`, killed by `tile_oracle check` (`wrong=4034 unwritten=0 first=0`, `rc=1`).
- Telemetry: `NVIDIA GB10, 580.173.02, P8, 208 MHz, 58 C, 5.80 W`.
- Prior live `mixed_gb10_m6` receipt reference: commit `305c74f94` (window `20261219T101611Z-a32a88`, `91,244 B`, `MIXED_GB10_LIVE PASS`).

### M16: Serving Tier (`:18090` / `:18091` + H2H `~/tortoise-bench/results/*.json`)

- Post-window health (both `status=ok`, `q36-serve` PID `2885303`, `27789 MiB` untouched):
  - `127.0.0.1:18090/health`: `{"status":"ok","engine":"omega-router","mode":"b8-mux","gpu_phase":"idle","active_gpu_model":"none","active_gpu_streams":0,"gpu_pid":0,"cpu_pid":0}`
  - `127.0.0.1:18091/health`: `{"status":"ok","model":"qwen3.6-35b-a3b-fp8","engine":"omega-zero-cuda","context_window":131072,"precision":"w4","arboris_enabled":true,"arboris_hits":551995,"arboris_total":1813216,"arboris_hit_pct":30}`
- H2H table (`runs=3`, `warmup=1`, `max_tokens=256`, mean e2e tok/s / mean wall ms):

| Engine | Precision / Spec | `short_prose` | `short_code` | `i256_o256_prose` | `i256_o256_code` | `long_ctx_2k` |
|---|---|---:|---:|---:|---:|---:|
| `omega-q36-tile-t3-h3fix-w4` | Zero-CUDA W4 + Arboris | `68.88` / `3716.42` | `68.70` / `3726.26` | `66.05` / `3875.72` | `65.64` / `3900.12` | `49.47` / `5175.09` |
| `omega-q36-zero-cuda-w4` | Zero-CUDA W4 + Arboris | `64.78` / `3952.10` | `64.67` / `3958.87` | `61.82` / `4141.15` | `61.15` / `4186.39` | `43.96` / `5823.91` |
| `tortoise-v0.1.22-plain` | CUDA NVFP4, no spec | `76.95` / `3327.10` | `75.64` / `3384.64` | `73.69` / `3474.46` | `72.75` / `3523.28` | `62.57` / `4101.74` |
| `tortoise-v0.1.22-run-default` | CUDA NVFP4, `dflash2+sam` | `93.20` / `2750.03` | `107.24` / `2395.59` | `94.99` / `2696.28` | `106.39` / `2427.10` | `66.92` / `3828.03` |

*(Decode tok/s and prefill ms are recorded for both Omega engines in #140; Tortoise JSONs report e2e tok/s and wall ms only.)*

### Spark `Linux_aarch64` Cross-Arch Spot-Check

- `v2/cpp/crucible_v2_pure.cpp` (`g++ 13.3.0 -std=c++20 -O3 -fwrapv -ffp-contract=off -fno-fast-math -fno-associative-math -pthread`): `14/14 EXACT`, `ALL(pure)=74194a0ddcea865917918aa5f8becb8b4f33a2bf902bb405e05d5f1dd53df1c6` (bit-exact vs `Darwin_arm64`), `wall_ms=219.228`, `build=8263 ms`, `bin=213,584 B`.
- `v2/metal/crucible_v2.metl` (`2cbfc66e5`, `metal-cross --io --opt --no-solver --target aarch64` via `qemu-x86_64`, run natively on Spark `aarch64`): `12/14 EXACT`, `ALL=97d9c10a062577763d4d2e2361b5fcdbc1b59095cc6a1e295635b8095ffa0991`, `wall_ms=881.392`, `M07:MISSING_PRIMITIVE(atomics)`, `M08:MISSING_PRIMITIVE(sockets)`.
- Honest issue found: `v2/omega` (`4cd986869`) `build.sh --target a64linux` failed at `line 5114: error 3 ... tok=dl_sym_str` because `08_m07.om` calls Darwin-only `lib_darwin.om` helpers (`dl_sym_str`/`dl_p64`/`dl_init`). Tracked as follow-up; not silently patched in this integration commit.

## Unrun / Not Supported

- `stress` profile (`M01..M14`): `NOT_RUN`.
- `energy_j_per_run` on Darwin: `NOT_RUN`.
- `rattle` on ARM64: `NOT_SUPPORTED_ON_ARCH` (x86-64 Linux AVX2 Bazel only).
- `metal` on macOS: `NOT_SUPPORTED_ON_ARCH` (verified on Spark `Linux_aarch64`).
- `v2/omega` on `Linux_aarch64`: `MISSING_IMPLEMENTATION` (`a64linux` dlopen shim for `M07`).
