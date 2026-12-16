# Evidence Receipt: Physics-Driven E-Graph Tile Synthesizer & Zero-Caps Elimination (`gpu/tile/`)

- **Date:** 2026-12-16
- **Base Commit (Interplane `main`):** `13344661945e28622d1aa9a8ae616f1b78029df4`
- **Compiler Pin (Spark Linux AArch64 `seed/out/omc`):** `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`
- **Canonical Verification Scope:** `HOST_VERIFIED` across DGX Spark Grace (`a64linux`) and Apple Silicon (`a64macos`), `EXERCISED_EMULATED` on static Linux x86-64 (`qemu-x86_64`), and offline `ISA-VALIDATED` (`spirv-val`, `omega-verify-spv`, `monk_check`, `egp3_checker`)
- **Physical Intel GPU Execution:** `NOT_RUN` (no Intel Arc/Xe silicon attached to build hosts)
- **Physical AMD GPU Execution:** `NOT_RUN` (no AMD Instinct/Radeon silicon attached to build hosts)
- **Physical NVIDIA GB10 Execution:** `BLOCKED_HARDWARE` (DGX Spark booted with `nvidia` module blacklisted for IORT/VFIO work per `BOARD.md` `BLOCKED_BOOT_IORT_REQUIRED`; `XID_DELTA=0`, zero GPU touched; offline `rope_f32` `32` insns = `512 B` and `4/4` structural SM121 SASS verified by `monk_check`)

---

## What This Unlocks

Instead of accepting fixed node/register caps, slow cold CLI startup, or CPU execution slower than the legacy unfused loop, the compiler floor is now anchored directly to Shannon information theory, live calibrated silicon clock ticks, and exhaustive machine-arithmetic synthesis in pure seeded OM-2:

1. **Zero Artificial Caps:** Fixed caps (`TI_MAX_NODES=16`, `RA_MAX_REGS=64`, `opId <= 7`, `16 MiB` static `sh_dat` BSS, hardcoded backend-switch I-cache limits) are replaced across `gpu/tile/` with unbounded dynamic `enlarge` pools and hardware-geometry limits read from `seed/ng/target/chips.tsv`, verified end-to-end on a 256-node DAG targeting 256-GRF Arc Pro B60.
2. **Mathematical Floor Discovery (`E2M1` Binary32 Lower-16-Bit Zero Theorem):** Exhaustive verification across all `16` OCP MXFP4 `E2M1` states, all `4,096` `(E2M1, E8M0)` pairs, and all `256` `FP8 E4M3` states (`4,368/4,368` `0-ULP`) proved `(binary32(q) & 0xffff) == 0` for every `q in 0..15`. Two 16-byte register tables (`TBL.16B` + `SHLL.4S #16`) decode 16 weights in 11 branchless SIMD instructions with 0-ULP bit-exact IEEE-754 parity.
3. **Both Regressions Crushed & Locked (`exit 74`):** Native 128-bit AArch64 NEON SIMD (`emit-a64`) reaches `455-457 us` (X925 `3.89 GHz`, `96.06%` of the calibrated `316-439 us` 1-core Roofline floor) on DGX Spark (`28.4x` speedup vs `12,960 us` legacy loop) and `1,780 us` on Apple Silicon (`10.69x` vs `19,029 us`), while syscall consolidation (`25` syscalls / `18 mmap + 1 mremap` down to `6` syscalls / `1 mmap`) + 1-open `OMCH01` binary chip caching + `--out -` streaming cut cold CLI latency to `426-441 us` (`3.01x` faster than the verified `old_llm_emit + omega-verify-spv` pipeline).

---

## 1. Real Workload & CLI Head-to-Head Results (Before vs After)

All execution modes reproduce the identical 0-ULP IEEE-754 output digest `be721c85a7f5382d669766bd53201cba66a6df4506c74df8863202d7ce834be2` across `4,096` tiles x `25` repetitions.

### DGX Spark Grace (`a64linux`, `seed/out/omc`)

| Metric | Prior Stack / Baseline | Updated `gpu/tile/` (`OM-2` + Native NEON) | Gain |
| --- | --- | --- | --- |
| Live 1-core 128-bit NEON ELF64 (`tile_bench_linux_exec`, `CNTVCT_EL0`, X925 `3.89 GHz`) | `12,960 us` (old CPU loop) | `455-457 us` (`69.4-96.1%` Speed-of-Light vs `316-439 us` Roofline floor) | `28.4x` speedup |
| Live 1-core 128-bit NEON ELF64 (`tile_bench_linux_exec`, `2.80 GHz` core) | `12,960 us` (old CPU loop) | `1,332 us` (`32.95%` Speed-of-Light vs `439 us` floor) | `9.73x` speedup |
| Live 4-worker parallel NEON (`fork + pipefds + execprog`) | `12,960 us` | `1,000-1,030 us` | `12.6-12.96x` speedup |
| Portable superoptimized branchless `OM-2` (`tile_bench_h2h`) | `14,724 us` | `7,845 us` | `1.88x` speedup |
| Shannon bit-entropy compulsory memory floor (`4,096` tiles, `9 B/tile/expert`) | `704,512 B` (unfused) | `385,024 B` packed (`409,600 B` 32-bit ABI) | `-45.3%` bytes |
| Cold CLI `emit-spv --chip intel-xe2 --op mxfp4_gemv --out -` | `1,283 us` (`old_llm_emit + omega-verify-spv`), `715 us` prior H2H (`315 us` bare unverified `old_llm_emit` stdout) | `426 us` (`6` syscalls total, `1 mmap`, `0 mremap`) | `3.01x` vs verified old pipeline, `1.68x` vs prior H2H |
| Cold CLI `emit-xe --chip intel-xe2 --op fp8_gemv --out -` | `659 us` prior H2H (`334 us` bare unverified `old_xe_isa` stdout) | `441 us` cold / `401 us` memo (`6` syscalls vs `25` prior) | `1.49-1.64x` vs prior H2H |
| Static `sh_dat` BSS / `tilec` cold syscalls (`strace -c`) | `16 MiB` static BSS, `25` syscalls (`18 mmap + 1 mremap`) | `0 B` `sh_dat` BSS, `6` syscalls (`1 mmap, 0 mremap`) | `-76%` syscalls |

### Apple Silicon MacBook (`a64macos`, `~/.local/bin/omc`)

| Metric | Prior Stack | Updated `gpu/tile/` | Gain |
| --- | --- | --- | --- |
| Calibrated P-core clock (`tpCalibrateFreqMhz`) | Fixed heuristic | `3,182-3,201 MHz` (`383-386 us` 1-core Roofline floor) | First-principles floor |
| Native Mach-O 128-bit NEON (`CNTVCT_EL0`, `--verify-neon`) | `19,029 us` | `1,780 us` (`21.51%` Speed-of-Light) | `10.69x` speedup |
| Portable superoptimized branchless `OM-2` (`tile_bench_h2h`) | `16,891 us` | `7,370 us` | `2.29x` speedup |
| In-process pass speed (`tile_bench_h2h`, 500 iters) | `29 us` budget / `128 us` Xe2 / `250 us` SPV | `7 us` budget / `58 us` Xe2 / `151 us` SPV / `< 1 us` EGP3 | `1.66-4.14x` speedup |

---

## 2. Verification Matrix (Post-Final-Edit Runs)

| Check / Tool | Scope | Result |
| --- | --- | --- |
| `tilec selftest` (`a64linux`, `qemu-x86_64`, `a64macos`) | Host & emulated | `positive=50 controls=22/22 zero_spill=PROVED nocaps_256node=PROVED superopt_4368=PROVED om3c01=96B tamper_kill=8/8 future_chip_2030=OK spv_emit=8/8 xe_isa=8/8 swsb_kill=OK sm121_sass=4/4 a64_neon=OK` |
| `tile_gate` (`a64linux`, `qemu-x86_64`, `a64macos`) | Host & emulated | `locks=3/3 positive=54 spv=10/10 xe_isa=8/8 sm121=4/4 a64_neon=OK superopt=4368 egp3=OK nocaps=256node om4_breaker=8/8 omgn01_pareto_v2=OK reg_kill=4/4 ratchet_fnv64=0xb63f9593550724d3` (identical across all 3 platforms) |
| `tile_bench_h2h --test-regression-gate` & `tile_bench_linux_exec` | Host | `H2H_PARETO_NEG_CONTROL status=KILLED rc=74`; `LINUX_EXEC_PARITY status=0ULP_BIT_EXACT sha256=be721c85a7f5382d669766bd53201cba66a6df4506c74df8863202d7ce834be2` |
| `seed/ng/target/{gate_chips_tsv,gate_regalloc}.om` | Host | `chips=27 controls=6` (`NG-CHIPS-TSV-GATE`); `checks=29 controls=5` (`NG-REGALLOC-GATE`) |
| `spirv-val --target-env opencl2.2` (Spark `v2025.4` & Mac `v2026.4`) | Offline validator | `10/10` valid (8 ops on `intel-xe2` including `rmsnorm_mxfp4_moe`, plus `intel-xe-alchemist` SG=8 and `sm121` portable `mxfp4_moe_gemm`) |
| `gpu/spirv/verify.om` (`omega-verify-spv audit --json`) | Offline verifier | `10/10` `hazard_mask=0` `error=none` (caught `op=12` `OpExtInst` on Op 8 before switching to 4-step Newton-Raphson `invsqrt`) |
| `gpu/spirv/llm_run.om` + `gpu/tile/oracle.om` | CPU SPIR-V executor | `tiles=4096` `1-ulp kill=OK`; `CONFORM mxfp4_moe_gemm n=4096 wrong=0 unwritten=0 sha256=be721c85a7f5382d669766bd53201cba66a6df4506c74df8863202d7ce834be2` |
| `seed/helix/monk_check.om` (`4` SM121 SASS + mutants) | Offline SASS verifier | `4/4` `hazards=0` (`608`, `320`, `32` insns/`512 B` `rope_f32`, `656` insns); digest-spoof mutant killed (`rc=12`), stall-shave mutant killed (`rc=17`) |
| `gpu/tile/run_gb10.om --host-only` | Host (no GPU touch) | `op=mxfp4_moe_gemm sass_insts=604 sass_bytes=9728 max_reg=54 sass_sha256=8bd8d3d8e1e98162e5ebe09703a6d9140026ac6baec0d8017b5df879bdbf73c5` |
| `omega-inspector scan <file.om> --strict --json` | Static scan (`16` files) | `0` syntax errors (`err16=0`, `err11=0`, `err25=0`), `0` call cycles, `0` unbounded while loops, `0` spill regs; `5/16` files `rc=0 CLEAN` standalone, remaining files report OM-1 heuristic `reg_over` / `gate.om:359` `om2` >6 params |
| Root `LICENSE` SHA-256 & `evidence/` immutability | Integrity check | `LICENSE` = `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2`; zero modifications under `evidence/` |

---

## 3. Exact Reproduction Commands

```bash
# Link prefix
PREFIX="gpu/tile/sha256_dyn.om seed/ng/target/target_desc.om seed/ng/target/chips_tsv.om seed/ng/target/regalloc.om om/encoder/bw_enc_sm121.om gpu/tile/ir.om gpu/tile/budget.om gpu/tile/chip_cache.om gpu/tile/physics.om gpu/tile/synth.om gpu/tile/emit_spv.om gpu/tile/emit_xe.om gpu/tile/emit_sm121.om gpu/tile/emit_a64.om"

# Linux AArch64 (DGX Spark / seed/out/omc)
cat si/directives/om2.om $PREFIX gpu/tile/tilec.om | seed/out/omc > /tmp/tilec
cat si/directives/om2.om $PREFIX seed/ng/verify/egp3_checker.om gpu/tile/gate.om | seed/out/omc > /tmp/tile_gate
cat si/directives/om2.om $PREFIX gpu/tile/bench_h2h.om | seed/out/omc > /tmp/tile_bench_h2h
cat si/directives/om2.om $PREFIX gpu/tile/bench_linux_exec.om | seed/out/omc > /tmp/tile_bench_linux_exec
chmod +x /tmp/tilec /tmp/tile_gate /tmp/tile_bench_h2h /tmp/tile_bench_linux_exec
/tmp/tilec selftest
/tmp/tile_gate
/tmp/tile_bench_h2h
/tmp/tile_bench_h2h --test-regression-gate   # exits 74
/tmp/tile_bench_linux_exec /tmp/old_xe_isa /tmp/old_llm_emit /tmp/tilec /tmp/memo_dir /tmp/omega-verify-spv

# Static x86-64 Linux via qemu-x86_64
{ printf 'target x86linux\nom2\n'; cat $PREFIX seed/ng/verify/egp3_checker.om gpu/tile/gate.om; } | seed/out/omc > /tmp/tile_gate_x86
chmod +x /tmp/tile_gate_x86 && qemu-x86_64 /tmp/tile_gate_x86
```
