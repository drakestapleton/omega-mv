# Unified Rung-6 `omc` Milestone 6 Qualification Receipt (2026-12-18)

## What This Unlocks

One compiler binary (`seed/out/omc`, plus `seed/out/omc-macos` and `seed/out/omc-x86_64`), grown deterministically from the 408-byte `seed0.hex` seed, now compiles a **single Pure OM-2 source file containing both host CPU logic and embedded GPU/accelerator `kernel <name> target <gpu> [chip <id>] ... end` blocks** into ONE self-contained static native executable with zero sidecar files, zero runtime JIT, zero external subprocesses, and `+0 bytes` of static BSS growth:

- **Zero-overhead normal `.om`/`.omi` fast path:** `umx_has_kernel` tracks top-level block depth (`depth == 0`) so ordinary `.om` files (including functions or calls named `kernel` inside `fn ... end`) skip mixed rewriting with zero AIEN Crucible regression (`189.52 ms` vs `190.33 ms` base on Apple Silicon).
- **All 7 GPU & accelerator targets (8 paths) inside one `.om` host file:**
  - `sm121` (Blackwell 128-bit SASS + 96B `OM3C01` cert + `HXP1` capsule)
  - `sm90` (Hopper 128-bit SASS + 96B `OM3C01` cert)
  - `intel-xe` / `xe` (Xe EU ISA + SWSB verification + 96B `OM3C01` cert)
  - `spirv` / `spv` Tile IR body (`emit_spv.om` + 96B `OM3C01` cert)
  - `spirv` / `spv` Scalar `.om` function body (in-memory `omc.om` IR lowering + arena reset -> `irspirv_lib.om`)
  - `wgsl` (proof-gated WGSL compute shaders + 96B `OM3C01` cert)
  - `tile-a64` (NEON AArch64 + 96B `OM3C01` cert)
  - `gfx942` / `amd-gfx942` (`.isa` table -> raw HSA v5 ELF64 via `hsaco_lib.om`)
- **Multi-kernel single-file composition:** multiple heterogeneous kernels (e.g. `sm121` + `intel-xe` + scalar `spirv`) compile and bake cleanly in one host program, exposing read-only `<name>_len`, `<name>_cert_len`, `<name>_hxp_len`, `<name>_sha256`, `<name>_bin_hex`/`<name>_load`, `<name>_cert_hex`/`<name>_load_cert`, and `<name>_hxp_hex`/`<name>_load_hxp`.
- **Fail-closed physics & contract enforcement:** if ANY embedded kernel fails observer (`rc=76`), domain (`rc=75`), ALU stall / Xe SWSB / budget (`rc=72`), bad `gfx942` table (`rc=4`), or malformed/unclosed `kernel` syntax (`rc=61`), compilation aborts immediately with that exact exit code, empty stdout, and no `--out` file created.
- **Single-file Blackwell SM121 host+GPU test (`seed/omc/tests/mixed_gb10_m6.om`):** declares `kernel k_mxfp4 target sm121 chip sm121` (`op mxfp4_moe_gemm`, `obs 1`, `dom 1`), verifies decoded SASS SHA-256 against `k_mxfp4_sha256`, validates the 96-byte `OM3C01` FNV-1a-64 certificate and `HXP1` header under `--host-only`, and supports `--dump-sass`/`--dump-cert`/`--dump-hxp` for live 48-SM GB10 silicon execution & oracle parity.

Frozen Rung-5 `seed/omc/omc.om`, all `gpu/tile/*.om` files, `tests/gates/`, `.aien/`, and `train/forge/` remain completely untouched.

## Audit & Hardware Scope

- **Date (UTC):** `2026-12-19` (milestone batch `2026-12-18`)
- **Base commit (`origin/main`):** `e48c54004`
- **Frozen Rung-5 `seed/omc/omc.om` SHA-256:** `2da855ad72af473b2ea1ccdf040545e2bcfb2674a096cf07a7b44e342722f6b4` (zero modifications)
- **Hosts verified:**
  - DGX Spark (`Linux_aarch64`, 20-core Grace CPU) in isolated `/tmp/` clone (`host_cpu_spark_a64=HOST_VERIFIED`, RV64 cross-checked under `/usr/bin/qemu-riscv64` `EXERCISED_EMULATED`)
  - Apple Silicon Mac (`Darwin_arm64`) (`host_cpu_macos_a64=HOST_VERIFIED`)
- **GPU / accelerator silicon status:** `verdict=PASS`, `physical_gb10_gpu=FULL_WORKLOAD_GPU_PASS` (`workload_kind=gemm`, `payload_bytes=409600` (`W=98,304 B + X=294,912 B + Y=16,384 B`), `4,096` `mxfp4_moe_gemm` tiles, `XID_DELTA=0`, `0`-ULP bit-exact parity vs `gpu/tile/oracle.om`); H200 / Intel Xe / AMD MI300X backends are host-compiled and parity-verified against standalone emitters (no physical H200/Intel/AMD hardware executed in this run)
- **Protected paths untouched:** `seed/omc/omc.om`, `gpu/tile/*.om`, `tests/gates/`, `.aien/`, `train/forge/`, existing `evidence/`

## Cold 408-Byte Bootstrap & 3x2 Cross-Host Bit-Exact Reproducibility

### Cold Bootstrap on DGX Spark (`Linux_aarch64`)

Commands run in isolated `/tmp/` clone of `origin/main` + M6 sources (zero mutations to `~/omega-mv`):

```sh
sh seed/omega-from-seed.sh
sh seed/omega-from-seed.sh --verify
```

Observed results:

- Rung-0..4: `seed0` (408 bytes), `hex1` (776 bytes), `asm2` (2464 bytes), `om4.bin` (16200 bytes) PASS.
- Rung-5 `omc_boot` 3-stage fixpoint: `dfa14d05c086d8eca776fb0627a1d2e0af4091bedd476a102ff15f0766be32bc` PASS (`SIZE_RECORD PASS cases=8`).
- Rung-6 M6 `omc_compose` + `seed/omc/uni/omc-uni.units` -> `uni_stage1 -> uni_stage2 == uni_stage3` bit-exact fixpoint: `7b9a72400e1e701bb2b5226b144a5683564aa9bf43d580caf181b13bcbe9eae7` PASS (`RC=0`).
- Read-only `--verify` replay: PASS (`RC=0`).

### Cross-Host Bit-Exact Compiler Artifacts (Spark `Linux_aarch64` vs Mac `Darwin_arm64`)

| Artifact | Target | Size (bytes) | Spark (`Linux_aarch64`) SHA-256 | Mac (`Darwin_arm64`) SHA-256 | Cross-Host Parity |
|---|---|---:|---|---|---|
| `seed/out/omc` | `a64linux` | 2,463,124 | `7b9a72400e1e701bb2b5226b144a5683564aa9bf43d580caf181b13bcbe9eae7` | `7b9a72400e1e701bb2b5226b144a5683564aa9bf43d580caf181b13bcbe9eae7` | `BIT_EXACT` |
| `seed/out/omc-macos` | `a64macos` | 2,576,032 | `6bd89bf668eedaaa854965cb4dbae398a7cea462f089da1397a1675fab6b7cf4` | `6bd89bf668eedaaa854965cb4dbae398a7cea462f089da1397a1675fab6b7cf4` | `BIT_EXACT` (`codesign --verify` PASS, `__DATA` `675807232` = `+0 bytes` vs M5) |
| `seed/out/omc-x86_64` | `x86linux` | 5,118,359 | `8c1be04509e56faf54863b5a6c2f2663c5ad8dfce3b0b91f9682349a877a30f8` | `8c1be04509e56faf54863b5a6c2f2663c5ad8dfce3b0b91f9682349a877a30f8` | `BIT_EXACT` |

## Full 11-Stage `verify-compiler.sh` & AIEN Crucible 64 MiB Performance

Commands:

- Spark (`Linux_aarch64`, isolated `/tmp/` clone): `BASE_OMC="$TMPB/m5_base_omc" sh seed/omc/verify-compiler.sh seed/out/omc`
- Mac (`Darwin_arm64`): `BASE_OMC="$BASE_BIN" sh seed/omc/verify-compiler.sh seed/out/omc-macos`

| Stage | DGX Spark (`Linux_aarch64`) | Apple Silicon (`Darwin_arm64`) |
|---|---|---|
| `[1/11] gate-corpus.sh` | `PASS` (`targets=15 skipped=0 preexisting=0`) | `PASS` (`targets=11 skipped=4 preexisting=0`) |
| `[2/11] gate_diff.om` | `PASS` (`cases=32`) | `PASS` (`cases=32`) |
| `[3/11] gate_enc.om` | `PASS` (`tags=2`, `probe-vf`, `probe-vtconv`, `probe-enhelp`) | `PASS` (`tags=2`, `probe-vf`, `probe-vtconv`, `probe-enhelp`) |
| `[4/11] compiler suites` | `PASS` (all 8 suites) | `PASS` (`GATE-MACOS-LIB PASS`, all 18 checks) |
| `[5/11] AIEN Crucible gate` | `PASS` (`golden=3/3 mutants=7/7`) | `PASS` (`golden=3/3 mutants=7/7`) |
| `[5/11] AIEN Crucible 64 MiB` | `EXACT` `270.54 ms` (zero regression vs M5 `BASE_OMC`) | `EXACT` `189.52 ms` (`min 189.16 ms`, `cpu 180.00 ms`, `337.7 MiB/s`, `build 10.77 ms`, `bin 32.4 KB` vs M5 `BASE_OMC` `190.33 ms`, zero regression) |
| `[6/11] gate-uni-m1.sh` | `PASS` (`checks=25`) | `PASS` (`checks=25`) |
| `[7/11] gate-uni-m2.sh` | `PASS` (`checks=23`) | `PASS` (`checks=23`) |
| `[8/11] gate-uni-m3.sh` | `PASS` (`checks=15`) | `PASS` (`checks=15`) |
| `[9/11] gate-uni-m4.sh` | `PASS` (`checks=13`, incl. `qemu-riscv64`) | `PASS` (`checks=13`) |
| `[10/11] gate-uni-m5.sh` | `PASS` (`checks=12`) | `PASS` (`checks=12`) |
| `[11/11] gate-uni-m6.sh` | `PASS` (`checks=18`, all 7 targets/8 paths, multi-kernel, 7 neg controls, `mixed_gb10_m6 --host-only`, M6 fixpoint) | `PASS` (`checks=18`, all 7 targets/8 paths, multi-kernel, 7 neg controls, `mixed_gb10_m6 --host-only`, M6 fixpoint) |

## Live 48-SM GB10 Silicon Qualification (`@verifier-m6`)

- **Spark GPU window:** `20261219T101611Z-a32a88` (`spark-window open omc-uni-m6-live --lease 5 --gb10 shared --quiet none`, closed cleanly)
- **Single-file mixed host+GPU binary:** `91,244` bytes (SHA-256 `c50a19d1ed06350fa185a2ac6b208a95493379eceb0f4638ade7947ca1effa96`), compiled in ONE `seed/out/omc --target a64linux` invocation (`kernel k_mxfp4 target sm121 chip sm121`, `op mxfp4_moe_gemm`, `obs 1`, `dom 1` + `gpu/nvidia/native/{nvrm/context,blackwell/{vector,launch,batch}}.om`), baking the exact `9,728`-byte SM121 SASS (`8bd8d3d8e1e98162e5ebe09703a6d9140026ac6baec0d8017b5df879bdbf73c5`, byte-identical to `seed/omc/tests/mixed_gb10_m6.om --dump-sass`)
- **Live physical GB10 execution (4,096 tiles / 128 CTAs x 32 threads):** `MIXED_GB10_LIVE PASS tiles=4096 sass_bytes=9728 sass_sha256=8bd8d3d8e1e98162e5ebe09703a6d9140026ac6baec0d8017b5df879bdbf73c5`
- **Independent CPU reference oracle (`gpu/tile/oracle.om check mxfp4_moe_gemm`):** `CONFORM mxfp4_moe_gemm n=4096 wrong=0 unwritten=0 first=none sha256=be721c85a7f5382d669766bd53201cba66a6df4506c74df8863202d7ce834be2` (0 ULP, 0 mismatches, 0 unwritten lanes)
- **Hardware telemetry & serving recovery:** `XID_PRE=0`, `XID_POST=0`, `XID_DELTA=0`; `q36-serve` on `127.0.0.1:18091` restored and verified healthy (`{"status":"ok","model":"qwen3.6-35b-a3b-fp8","engine":"omega-zero-cuda","context_window":131072,"precision":"w4","arboris_enabled":true}`)
- **Independent verifier replay:** macOS 3-stage fixpoint BIT_EXACT + 11/11 `verify-compiler.sh` (`crucible_wall_ms=204.58`), Spark 408B cold bootstrap + `--verify` + 3x2 cross-host BIT_EXACT + 11/11 `verify-compiler.sh` (`crucible_wall_ms=167.64`)

## Mutation Self-Checks (9/9 Mutants Killed)

### Author Mutation Self-Checks (`@uni-m6`, 3/3 Killed)

Executed in isolated `/tmp/m6-mut.*` against `seed/omc/gate-uni-m6.sh`:

1. `MUTANT_1(disable_scan)`: bypassed `umx_is_kernel_at` in `umx_has_kernel` -> caught by `gate-uni-m6.sh` (`rc=1`).
2. `MUTANT_2(skip_budget_fail)`: bypassed `tbVerifyBudget` non-OK refusal in `umx_compile_tile` -> caught by `gate-uni-m6.sh` (`rc=1`, `obs 0` negative control).
3. `MUTANT_3(corrupt_hex_nibble)`: flipped 1 bit in low hex nibble in `umx_push_hex_byte` -> caught by `gate-uni-m6.sh` (`rc=1`, `1a_sm121` byte-exact check).

### Independent Verifier Mutation Self-Checks (`@verifier-m6`, 6/6 Killed)

1. `M1_disable_obs76` -> KILLED (`rc=1`, `3 obs0 expected rc=76 got 0`).
2. `M2_disable_sm121_stall72` -> KILLED (`rc=1`, `3 sm121_mutant_stall expected rc=72 got 0`).
3. `M3_corrupt_baked_sha256` -> KILLED (`rc=1`, `1a_sm121 baked k_sha256 mismatch`).
4. `M4_break_spirv_scalar` -> KILLED (`rc=1`, `1e_spirv_scalar baked bytes mismatch`).
5. `M5_break_gfx942_rc4` -> KILLED (`rc=1`, `3 gfx942_bad_table expected rc=4 got 0`).
6. `M5b_swallow_gfx942_rc4` -> KILLED (`rc=1`, `3 gfx942_bad_table expected rc=4 got 0`).
