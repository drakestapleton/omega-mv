# Unified Rung-6 `omc` Milestone 4 Qualification Receipt (2026-12-18)

## What This Unlocks

One compiler binary (`seed/out/omc`, plus `seed/out/omc-macos` and `seed/out/omc-x86_64`), grown deterministically from the 408-byte `seed0.hex` seed, now compiles both binary `OSC1IR` and one-shot `.om` / `.omi` source directly to four new portable and RISC-V targets with zero external subprocesses and zero static BSS bloat:

- **WebAssembly (`target wasm` / `--target wasm`):** emits deterministic `.wasm` modules for `OSC1IR` v1 and v7 (100% byte-for-byte identical to standalone `seed/wasm/irwasm.om`, preserving exact refusal exit codes `20..28` and stderr diagnostics).
- **StableHLO MLIR (`target stablehlo` / `--target stablehlo`, `--n <u64>`, `--fn <name>`):** lifts elementwise scalar `OSC1IR` v1 and v7 (including `f32`/`f64`) functions to StableHLO MLIR text (default `N=8`, first function when `--fn` is omitted; 100% byte-for-byte identical to standalone `seed/stablehlo/irstablehlo.om`, preserving refusal codes `20..30`).
- **AWS NKI (`target nki` / `--target nki`, `--f32`):** emits `nki.isa` Python tile kernels in `uint32` (default) or `float32` (`--f32`) lane mode (100% byte-for-byte identical to standalone `seed/nki/irnki.om`, preserving refusal codes `20..30`).
- **RISC-V 64 (`target rv64` / `--target rv64`):** compiles scalar `OSC1IR` v1 units directly to static Linux ELF64 `EM_RISCV=243` (`0x00f3`), strict `W^X` (`p_flags=5`, `PF_R|PF_X`) RV64IM executables with full Omega trap semantics (`101` signed overflow, `102` div/rem by zero, `104` loop bound, `105` checked cast overflow, `107` shift out of range, `100+code` explicit traps), independently verified by standalone Pure OM-2 `seed/rv64/rv64_sim.om` and live `qemu-riscv64` on DGX Spark.

Frozen Rung-5 `seed/omc/omc.om`, `seed/ng/ng.units`, and all standalone reference translators (`seed/wasm/irwasm.om`, `seed/stablehlo/irstablehlo.om`, `seed/nki/irnki.om`) remain completely untouched. Dynamic `enlarge` I/O pools eliminate >25.5 MiB of static BSS bloat (`__DATA` delta only `+896 KiB` across all 4 backends combined), and one-shot `.om`/`.omi` compilation captures `ir_run` output in memory via an `a_out` hook with zero CPU fast-path overhead (`ut_st[0] == 0` -> straight passthrough to `omc_a_out_orig`).

## Audit & Hardware Scope

- **Date (UTC):** `2026-12-19` (milestone batch `2026-12-18`)
- **Base commit (`origin/main`):** `78b0d14fc23639e66e79f0b561cc5b73bd0a9c04`
- **Integrated source commit (pre-binaries/receipt):** `ed9d91030` (incorporating `m4-portable` `dc59d08ee`, `m4-rv64` `e2e0021a8`, and `m4-uni` `0ef06f045`)
- **Frozen Rung-5 `seed/omc/omc.om` SHA-256:** `2da855ad72af473b2ea1ccdf040545e2bcfb2674a096cf07a7b44e342722f6b4` (zero modifications)
- **Hosts verified:**
  - DGX Spark (`Linux_aarch64`, 20-core Grace CPU) in isolated `/tmp/` archive (`host_cpu_spark_a64=HOST_VERIFIED`, RV64 also cross-checked under `/usr/bin/qemu-riscv64` `EXERCISED_EMULATED`)
  - Apple Silicon Mac (`Darwin_arm64`) (`host_cpu_macos_a64=HOST_VERIFIED`)
- **GPU / accelerator silicon status:** `physical_gb10_gpu=NOT_RUN`, `physical_riscv64_hardware=NOT_RUN`, `physical_trainium_hardware=NOT_RUN` (CPU compiler, portable/RV64 backend emitters, bootstrap, and host/simulator/emulated qualification only; zero GPU or accelerator hardware claims)
- **Protected paths untouched:** `seed/omc/omc.om`, `seed/ng/ng.units`, `seed/wasm/irwasm.om`, `seed/stablehlo/irstablehlo.om`, `seed/nki/irnki.om`, `tests/gates/`, `.aien/`, `train/forge/`, existing `evidence/`

## Cold 408-Byte Bootstrap & 3x2 Cross-Host Bit-Exact Reproducibility

### Cold Bootstrap on DGX Spark (`Linux_aarch64`)

Commands run in isolated `/tmp/` archive of `ed9d91030` (zero mutations to `~/omega-mv`):

```sh
timeout --kill-after=10s 120s sh seed/omega-from-seed.sh
timeout --kill-after=10s 120s sh seed/omega-from-seed.sh --verify
```

Observed results:

- Rung-0..4: `seed0` (408 bytes), `hex1` (776 bytes), `asm2` (2464 bytes), `om4.bin` (16200 bytes) PASS.
- Rung-5 `omc_boot` 3-stage fixpoint: `dfa14d05c086d8eca776fb0627a1d2e0af4091bedd476a102ff15f0766be32bc` PASS (`diaggen` identity PASS, `SIZE_RECORD PASS cases=8`, all 4 names-pass probes PASS; `seed/omc/size-history.tsv` unchanged).
- Rung-6 M4 `omc_compose` + `seed/omc/uni/omc-uni.units` (69,892 composed OM-2 lines, 0 collisions, 1 new `omc-core` hook rename `fn a_out -> fn omc_a_out_orig`) -> `uni_stage1 -> uni_stage2 == uni_stage3` bit-exact fixpoint: `8e826252ababa651736aac8008c97dd62c0a5729c00f8c5d90422a8b682c9d8b` PASS (`RC=0`).
- Read-only `--verify` replay: PASS (`RC=0`, zero tracked file mutations).

### Cross-Host Bit-Exact Compiler Artifacts (Spark `Linux_aarch64` vs Mac `Darwin_arm64`)

| Artifact | Target | Size (bytes) | Spark (`Linux_aarch64`) SHA-256 | Mac (`Darwin_arm64`) SHA-256 | Cross-Host Parity |
|---|---|---:|---|---|---|
| `seed/out/omc` | `a64linux` | 1,727,432 | `8e826252ababa651736aac8008c97dd62c0a5729c00f8c5d90422a8b682c9d8b` | `8e826252ababa651736aac8008c97dd62c0a5729c00f8c5d90422a8b682c9d8b` | `BIT_EXACT` |
| `seed/out/omc-macos` | `a64macos` | 1,832,992 | `0a7fa8acbf5d0b4af6f3adee224a81033e9a12c2b242048c03b46631d27eb1fc` | `0a7fa8acbf5d0b4af6f3adee224a81033e9a12c2b242048c03b46631d27eb1fc` | `BIT_EXACT` (`codesign --verify` PASS, `__DATA` `0x283c8000` = `+896 KiB` vs M3) |
| `seed/out/omc-x86_64` | `x86linux` | 3,522,131 | `b834742fe7e1e7ea4265db477b394616459809a4d3c7a202c3e78e37dbe7153c` | `b834742fe7e1e7ea4265db477b394616459809a4d3c7a202c3e78e37dbe7153c` | `BIT_EXACT` |

## Full 9-Stage `verify-compiler.sh` & AIEN Crucible 64 MiB Performance

Commands:

- Spark (`Linux_aarch64`, isolated `/tmp/` archive): `timeout --kill-after=10s 180s sh seed/omc/verify-compiler.sh ./seed/out/omc`
- Mac (`Darwin_arm64`): `BASE_OMC="$HOME/.local/bin/omc" sh seed/omc/verify-compiler.sh ./seed/out/omc-macos`

| Stage | DGX Spark (`Linux_aarch64`) | Apple Silicon (`Darwin_arm64`) |
|---|---|---|
| `[1/9] gate-corpus.sh` | `PASS` (`targets=15 skipped=0 preexisting=0`) | `PASS` (`targets=11 skipped=4 preexisting=0`) |
| `[2/9] gate_diff.om` | `PASS` (`cases=32`) | `PASS` (`cases=32`, 0 divergences vs `BASE_OMC`) |
| `[3/9] gate_enc.om` | `PASS` (`tags=2`, `probe-vf`, `probe-vtconv`, `probe-enhelp`) | `PASS` (`tags=2`, `probe-vf`, `probe-vtconv`, `probe-enhelp`) |
| `[4/9] compiler suites` | `PASS` (all 8 suites: range, simd, fma, regalloc, recursion, params8, global-view, contracts-v2) | `PASS` (`GATE-MACOS-LIB PASS`, all 18 checks) |
| `[5/9] AIEN Crucible gate` | `PASS` (`golden=3/3 mutants=7/7`) | `PASS` (`golden=3/3 mutants=7/7`) |
| `[5/9] AIEN Crucible 64 MiB` | `EXACT` `157.02 ms` (`min 157.00 ms`, `cpu 150.00 ms`, `407.6 MiB/s`, `build 5.98 ms`, `bin 16.0 KB`; M3 baseline `155.63 ms`, identical `150.00 ms` CPU, zero regression) | `EXACT` `187.54 ms` (`min 187.49 ms`, `cpu 180.00 ms`, `341.3 MiB/s`, `build 11.53 ms`, `bin 32.4 KB` vs `BASE_OMC` `195.94 ms` / `min 189.61 ms`, zero regression) |
| `[6/9] gate-uni-m1.sh` | `PASS` (`checks=25`) | `PASS` (`checks=25`) |
| `[7/9] gate-uni-m2.sh` | `PASS` (`checks=23`) | `PASS` (`checks=23`) |
| `[8/9] gate-uni-m3.sh` | `PASS` (`checks=15`) | `PASS` (`checks=15`) |
| `[9/9] gate-uni-m4.sh` | `PASS` (`checks=13`, including live `qemu-riscv64` parity) | `PASS` (`checks=13`) |

## Unified M4 Gate (`gate-uni-m4.sh`) & Standalone Reference Parity (13/13 PASS)

1. **`wasm` (`--target wasm` / `target wasm\n`):** direct binary `OSC1IR` v1 (`integers`, `control`, `mutant`, `--out`) and one-shot `.om` (`target wasm\n`, `om2\n`) + `.omi` infix source match standalone `seed/wasm/irwasm.om` byte-for-byte (`\0asm\1\0\0\0`); negative controls match standalone exit codes and exact stderr (`20` magic, `21` version, `22` truncated, `24` unsupported op, `25` unsupported tag, `26` bad register) with empty stdout and no `--out` file.
2. **`stablehlo` (`--target stablehlo` / `target stablehlo\n`, `--n`, `--fn`):** direct `OSC1IR` v1 (default `N=8` first fn `vaddi32`, explicit `--n 16 --fn madi32`), wire v7 `f32` (`vaddf32`), and one-shot `.om` / `.omi` match standalone `seed/stablehlo/irstablehlo.om` byte-for-byte; negative controls refuse `divi32` (`24`), `--n 0` (`29`), missing `--fn` (`30`), non-numeric `--n abc` (`2`), and bad magic (`20`) with empty stdout and no `--out` file.
3. **`nki` (`--target nki` / `target nki\n`, `--f32`):** direct `OSC1IR` v1 (`vecadd`, `ops`) and one-shot `.om` / `.omi` in both default `uint32` and `--f32` (`float32`) lane modes match standalone `seed/nki/irnki.om` byte-for-byte; negative controls refuse non-elementwise shape (`29`), wrong `i32` tag (`25`), bad magic (`20`), and bad version (`21`) with empty stdout and no `--out` file.
4. **`rv64` (`--target rv64` / `target rv64\n`):** emits strict `W^X` (`p_flags=5`) static Linux ELF64 `EM_RISCV=243` (`0x00f3`) executables from both direct `OSC1IR` v1 and one-shot `.om` / `.omi` (byte-identical across both paths); standalone Pure OM-2 `seed/rv64/rv64_sim.om` (plus `/usr/bin/qemu-riscv64` on Spark) executes emitted binaries with bit-exact exit-code parity against native `$OMC` across arithmetic, bitwise, helper calls, branches, bounded loops (`85`), `.omi` (`42`), and all Omega runtime traps (`101` signed overflow, `102` div-by-zero, `105` checked cast overflow, `107` shift out of range); negative controls refuse `20`/`21`/`22`/`24`, bad `--target bogus99` (`2`), and bad `target bogus99\n` header (`25`) with empty stdout and no `--out` file.
5. **Rung-6 M4 Self-Host Fixpoint:** `omc_compose` -> `uni_s1 -> uni_s2 == uni_s3` bit-exact on both Spark (`8e826252...`) and macOS (`0a7fa8ac...`, `codesign --verify` PASS) with live 4-target smoke checks on `uni_s3`.

## Author Mutation Self-Checks (13/13 Mutants Killed)

- Portable backend libraries (`@portable-emit`, 4/4 killed in `/tmp/` scratch): broken wasm magic check (`rc=0 != 20`), broken stablehlo `divi32` refusal (`rc=0 != 24`), broken nki invalid-shape refusal (`rc=25 != 29`), dropped wasm v7 bounds check (output diverged 867B vs 804B).
- RV64 backend library (`@rv64-emit`, 5/5 killed in `/tmp/` scratch): `EM_RISCV 243->183` (`rv64_sim` `rc=91`), `W^X p_flags 5->7` (`rv64_sim` `rc=91`), disabled signed `ADD` overflow trap `101` (`0 != 101`), disabled bad-magic check `20` (`0 != 20`), disabled shift-oob trap `107` (`0 != 107`).
- Unified M4 router & gate (`@uni-m4`, 4/4 killed by `gate-uni-m4.sh` in `/tmp/` scratch): `M1_break_aout_capture` (caught in `1b`), `M2_break_f32_flag` (caught in `3a`), `M3_break_n_flag` (caught in `2a`), `M4_break_binary_stdin_route` (caught in `1c`, `rc=16 != 20`).
