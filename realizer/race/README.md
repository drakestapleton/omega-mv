<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Realizer Rung 2: Split-Class Racing Lowerer (`RACE` Stage)

**What this unlocks:** Before committing a compute loop to production, `race_harness` compiles and races candidate lowerers head-to-head on your actual CPU in isolated copy-on-write forks, throws out any candidate that drops even a single bit of its FIPS 180-4 SHA-256 digest, refuses illegal optimizations by workload class, and fuses winning kernels into a single zero-FFI static binary.

Every file in `realizer/race/` is 100% pure seeded Omega (`.om`) built by `seed/out/omc` in standalone Pure Omega, C, or `gcc` scaffolding. Licensed under `Apache-2.0 WITH LLVM-exception`.

## Two Workload Classes (Kept Strictly Separated)

| Class | Workload | Arms Raced | Policy & Verification |
| --- | --- | --- | --- |
| **Workload A (Static)** | `300x64` quantized int32 matvec across `2000` steps (`38.4M` MACs) + ReLU + `>> 8` + streaming FIPS 180-4 SHA-256 over `2,400,000` LE32 bytes | `A1_SCALAR` (`WEIGHT_RAM_BYTES=256`), `A2_PE_JIT_0BRAM` (`WEIGHT_RAM_BYTES=0`, constant-weight straight-line source emission), `A3_NG_NEON_OPT` (`@ng opt` + `@ng a64`, `vec f32 4` `FMLA.4S`), `A3_NG_NEON_NO` (`@ng a64` without `@ng opt`, `vec f32 4` `FMLA.4S`) | Exact int32 parity in IEEE-754 f32 (`max |dot| = 524,288 << 2^24`). 1-bit mutant (`w[0] xor 1`) must be caught and quarantined. |
| **Workload B (Dynamic)** | Dynamic `CXLOG001` record scan/search/hash (`cortex.rzl`, case-insensitive substring search + CRC-32C + FNV-1a + per-shard SHA-256 + deterministic 20-shard fold) | `B1_SCALAR` (single-core X925), `B3_SPARK_20CORE` (20-core Grace `10x X925 + 10x A725`, byte-weighted `200:100` CoW shard scan) | **PE JIT forbidden** (`REFUSED_CLASS_POLICY`). 1-bit query mutant (`'c' xor 1`) runs in an isolated CoW fork and must be caught and quarantined. |

## Files

- `race_matvec.om`: Workload A scalar baseline, 0-B-RAM PE JIT source emitter (with 1-bit weight mutant mode), and gap-free ΩIR 128-bit NEON (`vec f32 4`) emitter.
- `race_cortex_scan.om`: Workload B `CXLOG001` loader, byte-weighted heterogeneous 20-shard partitioner, dynamic policy gate (`rcs_pe_policy_allowed` always returns `false`), scalar baseline, and 20-core Grace CoW fork/pipe worker scanner.
- `race_harness.om`: Orchestrator that compiles and runs every arm in isolated forks, collects 1-warmup + 9-timed-pass `med9` `monons` active/wall timings, enforces bit-exact FIPS 180-4 SHA-256 parity, verifies both 1-bit mutants are quarantined, and emits/compiles/verifies the fused zero-FFI static ELF (`realizer_r2_fused`).
- `build.sh`: Pure POSIX shell wrapper invoking `omc` directly on `om/sha256/sha256-om2.om` plus the three `.om` files.

## Build and Run (Spark AArch64 CPU-Only)

```sh
OMC=seed/out/omc RACE_BUILD_DIR=realizer/race/build sh realizer/race/build.sh
./realizer/race/build/race_harness \
  <cortex.rzl> \
  om/sha256/sha256-om2.om \
  seed/out/omc \
  <path/to/ng> \
  <path/to/ngas> \
  <path/to/ngcheck> \
  <work_dir> \
  realizer/race/race_cortex_scan.om
```

## Honest Scope Notes

- **Active-time proxy only:** Spark `hwmon0..2` expose `temp*_input` only with no `power*_input` or RAPL powercap. Timings are `monons` wall/active nanoseconds (`POWER_SENSOR=UNAVAILABLE`), with zero fabricated watts or joules.
- **NG SIMD scope:** `seed/ng/src/a64.om` implements packed 128-bit float NEON (`vec f32 4` and `vec f64 2`), not integer `vec u8 16` byte-lane NEON.
- **Fused binary seam:** `@ng a64` currently rejects `host 236` (`cpuset`). Because of that backend limit, the standalone `A3_NG_NEON_NO` binary cannot fuse directly with `B3_SPARK_20CORE`'s core-pinned 20-core workers yet; `realizer_r2_fused` fuses the fastest `omc`-compatible winning pair (`A2_PE_JIT_0BRAM` + `B3_SPARK_20CORE`) into a single zero-FFI static ELF beating scalar on both classes.
- **CPU-only:** Does not touch the GB10 GPU, live `:18080`, or `realizer/src/`.
