# Unified Rung-6 `omc` Milestone 5 Qualification Receipt (2026-12-18)

## What This Unlocks

One compiler binary (`seed/out/omc`, plus `seed/out/omc-macos` and `seed/out/omc-x86_64`), grown deterministically from the 408-byte `seed0.hex` seed, now compiles directly to all seven GPU and accelerator backends with zero external subprocesses, zero copy-paste forks, and zero multi-MiB static BSS bloat:

- **NVIDIA Blackwell SM121 (`target sm121` / `--target sm121`, `--hxp`, `--cert`, `--mutant`, `--mutant-stall`):** runs the full proof-gated `gpu/tile/emit_sm121.om` pipeline (128-bit SASS + `HXP1` + 96-byte `OM3C01`), byte-for-byte identical to standalone `tilec emit-sm121`, refusing ALU stall underflow (`--mutant-stall`, `rc=72`), bad chip (`rc=73`), dominion (`rc=75`), and observer (`rc=76`) violations fail-closed with empty stdout.
- **NVIDIA Hopper SM90 (`target sm90` / `--target sm90`, `--cert`, `--mutant`):** runs `gpu/tile/emit_sm90.om` (default `h200-sxm`), byte-for-byte identical to standalone `tilec emit-sm90`, killing `--mutant` fail-closed (`rc=72`).
- **Intel Xe (`target intel-xe` / `--target intel-xe` / `xe`, `--memo`, `--cert`, `--mutant`):** runs `gpu/tile/emit_xe.om` + full `xe_model`/`xe_decode`/`xe_dpas`/`xe_swsb`/`xe_evp_bind` verification, byte-for-byte identical to standalone `tilec emit-xe`, with `OMEM` memo cache store/hit, 1-bit cache tamper refusal (`rc=61`), and zero-SWSB `--mutant` refusal (`rc=72`).
- **Tile SPIR-V & Scalar SPIR-V (`target spirv` / `--target spirv` / `spv`):**
  - With `tile\n` or `--op <op>`: runs proof-gated `gpu/tile/emit_spv.om` + `OMEM` `--memo` cache + `OM3C01`, byte-for-byte identical to standalone `tilec emit-spv`.
  - With binary `OSC1IR\0` v1 OR one-shot `.om`/`.omi` source: runs in-memory `seed/spirv/irspirv_lib.om` (`sv_*`), byte-for-byte identical to standalone `seed/spirv/irspirv.om` with exact refusal codes (`20..28`) and stderr diagnostics.
- **WebGPU WGSL (`target wgsl` / `--target wgsl`, `--cert`, `--mutant`):** runs proof-gated `gpu/tile/emit_wgsl.om` compute shaders (`tsnc_mlp_decode`, `coop_vec_matvec`, `quant_int4_gemm`, `flash_attn_coop`, `tsnc_mlp_train_step`), killing `--mutant` (`rc=72`) and `obs 0` (`rc=76`).
- **Tile AArch64 NEON (`target tile-a64` / `--target tile-a64`, `--chip grace-x925|apple-m`, `--cert`, `--mutant`):** runs `gpu/tile/emit_a64.om`, byte-for-byte identical to standalone `tilec emit-a64`, killing `--mutant` (`rc=72`).
- **Canonical `OMGS01` Strand (`OMGS01\0\0` binary or `4f4d475330310000` ASCII hex, `--close-loop`, `--hex`):** verifies CRC32C + SHA-256 `SEMANTIC_ID` (`rc=61` on 1-bit tamper), runs `--close-loop` exact round-trip, and emits SM121 `HXP1` byte-for-byte identical to `tilec emit-sm121 --hxp`.
- **AMD Instinct MI300X `gfx942` (`target gfx942` / `--target gfx942` / `amd-gfx942`):** compiles `.isa` tables purely in memory via `gpu/amd/gfx942/hsaco_lib.om` (`hs_*`, zero `memfd`/seekable fd) to raw HSA v5 ELF64 (`EM_AMDGPU=0x00e0`), byte-for-byte identical to standalone `gpu/amd/gfx942/hsaco.om` across all 34 `.isa` tables, refusing invalid tables (`rc=4`) with empty stdout.

Frozen Rung-5 `seed/omc/omc.om`, all `gpu/tile/*.om` files, and standalone `gpu/amd/gfx942/hsaco.om` and `seed/spirv/irspirv.om` remain completely untouched. `seed/omc/uni/omc_compose.om` adds a Pure OM-2 `tile-unit` transform mode (zero Perl/Python/C), `__DATA` grows by only `+736 KiB` total across all 21 new GPU/accelerator units (saving >23.6 MiB of static BSS vs standalone `irspirv.om`), and the zero-arg OM-1/OM-2 CPU fast path emits a byte-for-byte identical Crucible binary with zero performance regression.

## Audit & Hardware Scope

- **Date (UTC):** `2026-12-19` (milestone batch `2026-12-18`)
- **Base commit (`origin/main`):** `76a0c6fbd1bea46ad9003d8a676e2ceacf0c8161`
- **Contributor library commit (`m5-amd-spv`):** `940a7c753f4bcd30d396086f4b77c62a01547e41`
- **Frozen Rung-5 `seed/omc/omc.om` SHA-256:** `2da855ad72af473b2ea1ccdf040545e2bcfb2674a096cf07a7b44e342722f6b4` (zero modifications)
- **Hosts verified:**
  - DGX Spark (`Linux_aarch64`, 20-core Grace CPU) in isolated `/tmp/` clone (`host_cpu_spark_a64=HOST_VERIFIED`, RV64 cross-checked under `/usr/bin/qemu-riscv64` `EXERCISED_EMULATED`)
  - Apple Silicon Mac (`Darwin_arm64`) (`host_cpu_macos_a64=HOST_VERIFIED`)
- **GPU / accelerator silicon status:** `physical_gb10_gpu=NOT_RUN`, `physical_h200_gpu=NOT_RUN`, `physical_intel_gpu=NOT_RUN`, `physical_amd_gpu=NOT_RUN` (CPU compiler, proof-gated GPU backend emitters, bootstrap, and host verification only; zero physical GPU execution claims)
- **Protected paths untouched:** `seed/omc/omc.om`, `seed/ng/ng.units`, `gpu/tile/*.om`, `gpu/amd/gfx942/hsaco.om`, `seed/spirv/irspirv.om`, `tests/gates/`, `.aien/`, `train/forge/`, existing `evidence/`

## Cold 408-Byte Bootstrap & 3x2 Cross-Host Bit-Exact Reproducibility

### Cold Bootstrap on DGX Spark (`Linux_aarch64`)

Commands run in isolated `/tmp/` clone of `76a0c6fbd` + M5 sources (zero mutations to `~/omega-mv`):

```sh
timeout --kill-after=10s 120s sh seed/omega-from-seed.sh
timeout --kill-after=10s 120s sh seed/omega-from-seed.sh --verify
```

Observed results:

- Rung-0..4: `seed0` (408 bytes), `hex1` (776 bytes), `asm2` (2464 bytes), `om4.bin` (16200 bytes) PASS.
- Rung-5 `omc_boot` 3-stage fixpoint: `dfa14d05c086d8eca776fb0627a1d2e0af4091bedd476a102ff15f0766be32bc` PASS (`SIZE_RECORD PASS cases=8`).
- Rung-6 M5 `omc_compose` + `seed/omc/uni/omc-uni.units` (90,127 composed OM-2 lines, 0 collisions, Pure OM-2 `tile-unit` transform mode) -> `uni_stage1 -> uni_stage2 == uni_stage3` bit-exact fixpoint: `6d9054c671d6c19e025393eeddedfa1a5bc032076dfaec18f8b045ed1e86c544` PASS (`RC=0`).
- Read-only `--verify` replay: PASS (`RC=0`).

### Cross-Host Bit-Exact Compiler Artifacts (Spark `Linux_aarch64` vs Mac `Darwin_arm64`)

| Artifact | Target | Size (bytes) | Spark (`Linux_aarch64`) SHA-256 | Mac (`Darwin_arm64`) SHA-256 | Cross-Host Parity |
|---|---|---:|---|---|---|
| `seed/out/omc` | `a64linux` | 2,433,304 | `6d9054c671d6c19e025393eeddedfa1a5bc032076dfaec18f8b045ed1e86c544` | `6d9054c671d6c19e025393eeddedfa1a5bc032076dfaec18f8b045ed1e86c544` | `BIT_EXACT` |
| `seed/out/omc-macos` | `a64macos` | 2,543,008 | `dc7b06a431b23ced10b09a8f65a1862e9f362b44711a79a5b0987c7af500064c` | `dc7b06a431b23ced10b09a8f65a1862e9f362b44711a79a5b0987c7af500064c` | `BIT_EXACT` (`codesign --verify` PASS, `__DATA` `0x28480000` = `+736 KiB` vs M4) |
| `seed/out/omc-x86_64` | `x86linux` | 5,060,480 | `f433ec8a38e1cbaad8af7f2c95a88cbcf65d9cd22d86cb8121a88d2d17014028` | `f433ec8a38e1cbaad8af7f2c95a88cbcf65d9cd22d86cb8121a88d2d17014028` | `BIT_EXACT` |

## Full 10-Stage `verify-compiler.sh` & AIEN Crucible 64 MiB Performance

Commands:

- Spark (`Linux_aarch64`, isolated `/tmp/` clone): `BASE_OMC="$W/base_omc" timeout --kill-after=10s 180s sh seed/omc/verify-compiler.sh ./seed/out/omc`
- Mac (`Darwin_arm64`): `BASE_OMC="$HOME/.local/bin/omc" sh seed/omc/verify-compiler.sh ./seed/out/omc-macos`

| Stage | DGX Spark (`Linux_aarch64`) | Apple Silicon (`Darwin_arm64`) |
|---|---|---|
| `[1/10] gate-corpus.sh` | `PASS` (`targets=15 skipped=0 preexisting=0`) | `PASS` (`targets=11 skipped=4 preexisting=0`) |
| `[2/10] gate_diff.om` | `PASS` (`cases=32`) | `PASS` (`cases=32`, 0 divergences vs `BASE_OMC`) |
| `[3/10] gate_enc.om` | `PASS` (`tags=2`, `probe-vf`, `probe-vtconv`, `probe-enhelp`) | `PASS` (`tags=2`, `probe-vf`, `probe-vtconv`, `probe-enhelp`) |
| `[4/10] compiler suites` | `PASS` (all 8 suites: range, simd, fma, regalloc, recursion, params8, global-view, contracts-v2) | `PASS` (`GATE-MACOS-LIB PASS`, all 18 checks) |
| `[5/10] AIEN Crucible gate` | `PASS` (`golden=3/3 mutants=7/7`, byte-exact identical Crucible binary vs M4) | `PASS` (`golden=3/3 mutants=7/7`) |
| `[5/10] AIEN Crucible 64 MiB` | `EXACT` `187.93 ms` (`min 186.35 ms`, `cpu 150.00 ms`, `340.6 MiB/s`, `build 10.67 ms`, `bin 16.0 KB` vs `BASE_OMC` `228.69 ms` / `cpu 150.00 ms`, zero regression) | `EXACT` `190.98 ms` (`min 190.05 ms`, `cpu 180.00 ms`, `335.1 MiB/s`, `build 11.39 ms`, `bin 32.4 KB` vs `BASE_OMC` `191.37 ms` / `cpu 180.00 ms`, zero regression) |
| `[6/10] gate-uni-m1.sh` | `PASS` (`checks=25`) | `PASS` (`checks=25`) |
| `[7/10] gate-uni-m2.sh` | `PASS` (`checks=23`) | `PASS` (`checks=23`) |
| `[8/10] gate-uni-m3.sh` | `PASS` (`checks=15`) | `PASS` (`checks=15`) |
| `[9/10] gate-uni-m4.sh` | `PASS` (`checks=13`, including live `qemu-riscv64`) | `PASS` (`checks=13`) |
| `[10/10] gate-uni-m5.sh` | `PASS` (`checks=12`, including standalone `hsaco.om` parity) | `PASS` (`checks=12`) |

## Author Mutation Self-Checks (9/9 Mutants Killed)

- AMD gfx942 & Scalar SPIR-V libraries (`@amd-spv-emit`, 3/3 killed in `/tmp/` scratch): broken `hsaco_lib` table validation (`rc=0 != 4`), broken `irspirv_lib` magic check (`rc=0 != 20`), broken `irspirv_lib` unsupported-op (`rc=26 != 24`).
- Unified M5 router & gate (`@uni-m5`, 6/6 killed by `gate-uni-m5.sh` in `/tmp/` scratch):
  1. `m1_sm121_stall`: suppressed `u_mut` in SM121 emit -> caught at `1b sm121 --mutant` (`rc=1`).
  2. `m2_sm90_mutant`: suppressed `u_mut` in SM90 emit -> caught at `2b sm90 --mutant expected rc=72 got 0`.
  3. `m3_xe_swsb`: suppressed `u_mut` in Intel Xe emit -> caught at `3b intel-xe --mutant expected rc=72 got 0`.
  4. `m4_spv_magic`: suppressed `sv_emagic` stderr diagnostic -> caught at `9b spirv sv_neg_20.ir stderr mismatch vs irspirv`.
  5. `m5_tile_obs`: skipped `ug_has_tile_overrides` pre-check -> caught at `1b sm121 obs 0 expected rc=76 got 0`.
  6. `m6_gfx942_bad`: ignored nonzero `hs_run_in` return -> caught at `8b gfx942 bad table expected rc=4 got 0`.
