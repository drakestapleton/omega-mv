# Milestone A6 Receipt: Native 128-bit SIMD (AArch64 NEON + x86-64 SSE2 Parity) and Vectorized Array Fill

- **Date (UTC):** 2026-12-18
- **Repository:** `omega-mv` (`seed/omc/omc.om`, `seed/omc/gate-simd.sh`, `seed/omc/size-history.tsv`, `seed/out/omc*`)
- **Base commit:** `ec3447f093f09cc45880c69d23a5318021c05317` (Milestone A5)
- **Hardware / Execution Scope:**
  - `host_cpu_spark_a64=HOST_VERIFIED` (DGX Spark Linux AArch64: cold bootstrap from 408-byte `seed0.hex`, `diaggen`, 8 `size-record` cases, 4 probes, `gate-simd.sh` 10/10, `gate-range.sh` 34/34, `gate-regalloc.sh`, `gate-params8.sh`, `gate-global-view.sh`)
  - `host_cpu_macos_a64=HOST_VERIFIED` (Apple M2 macOS ARM64: 3rd leg of 3x3 cross-host bit-exact fixpoint, `gate-simd.sh` 10/10, and 9-round NEON `W7 Adler-32` benchmark parity and timing)
  - `qemu_x86_64=EXERCISED_EMULATED` (x86-64 Linux via `qemu-x86_64`: cross-host fixpoint, `gate-simd.sh` 10/10 SSE2 parity + `neg_a6_x86_float_vfma` refusal, `gate-range.sh` 34/34, `gate-regalloc.sh`, `gate-params8.sh`, `gate-global-view.sh`)
  - `physical_gb10_gpu=NOT_RUN` (`XID_DELTA=0` / no GPU opened)

## What Changed in `seed/omc/omc.om`

1. **Ported NG Section 12 128-bit Float NEON Vectors + Extended to 128-bit Integer/Byte NEON (OM-2):**
   - Added 5 native 128-bit vector types (`v4f32`, `v2f64`, `v16u8`, `v8u16`, `v4u32`) and 12 vector words (`vload`, `vstore`, `vsplat`, `vext`, `vadd`, `vsub`, `vmul`, `vfma`, `vaddlp`, `vadalp`, `vaddwl`, `vaddwh`, `vdot8`, `vaddv`).
   - **AArch64 NEON (`a64linux`, `a64macos`, baseline ARMv8.0):** Allocates 128-bit vector locals in caller-saved `V16..V31` (`vsl[slot] = 2`), emits full 128-bit `STR Q` / `LDR Q` call-save/restore (`svq = 1`) preserving upper lanes across `BL` calls (AAPCS64 call-clobber safety), enforces NG Section 12 `vfma` register-aliasing safety via scratch `V0`, runs exact range-checked `idx + lanes <= len` bounds checks with Range Propagation v2 BCE (`rg_ebnd`), and lowers `vdot8` to baseline ARMv8.0 `UMULL + UMULL2 + UADDLP + UADDLP + ADDP + ADD`.
   - **x86-64 SSE2 (`x86linux`, baseline SSE2):** Allocates 16-byte stack frame slots (`kind 11` in `[RBP - (256 + 8*(sp + 2))]`), lowers float/int vector loads, stores, broadcasts, adds, subs, and muls to baseline SSE2 (`MOVDQU`, `ADDPS/PD`, `SUBPS/PD`, `MULPS/PD`, `PADDB/W/D`, `PSUBB/W/D`, `PMULLW`) with bit-exact GPR loops for widening/dot/horizontal reductions, and refuses float `vfma` with compile `error 9` (matching scalar `fma` policy: no unfused float FMA fallback on baseline SSE2).
2. **Vectorized Stack Array Fill (`vfill_a` in `sa_arr`, AArch64 OM-2):**
   - Local `new T N v` allocations with `>= 32` bytes lower to `DUP V0.<16B|8H|4S|2D>, reg` + `STP Q0, Q0, [Xp], #32` loop (+ `STR Q0` tail when odd multiple of 16), filling stack arrays at 32 bytes per iteration.

## Verification Receipts

### 1. Cold Bootstrap & 3x3 Cross-Host Bit-Exact Fixpoint

- Cold bootstrap (`sh seed/omega-from-seed.sh` on DGX Spark): `PASS` (`SIZE_RECORD PASS cases=8`, 4 probes `PASS`, `RC=0`).
- 3x3 cross-host bit-exact fixpoint across Spark AArch64, `qemu-x86_64`, and Apple M2 macOS:
  - `seed/out/omc` (`a64linux`): `e930ff35d55d4596e9e2618f39019104f9bb32793240fd8912213e2188ae70c4`
  - `seed/out/omc-x86_64` (`x86linux`): `aadfc306e6dfb9da3e202f5341a2b6c7f9a4125a73e5374a197cf346f7f3014b`
  - `seed/out/omc-macos` (`a64macos`): `4c2341de0378369a184e26cf054f44aa358db894a5ea3b530bc704e77dfb3e78`

### 2. Gate Suites (Positive + Negative Controls)

| Gate | Host / Target | Result |
|---|---|---|
| `seed/omc/gate-simd.sh` (10 cases: `v4f32`/`v2f64` + `BL` clobber + `vfma` aliasing + `v16u8`/`v8u16`/`v4u32` + `vfill` + 7 negative controls `103`, `21`, `20`, `7`, `8`) | Spark AArch64 (`HOST_VERIFIED`) | `GATE-SIMD PASS` (10/10) |
| `seed/omc/gate-simd.sh` (10 cases) | Apple M2 macOS (`HOST_VERIFIED`) | `GATE-SIMD PASS` (10/10) |
| `seed/omc/gate-simd.sh` (10 cases incl. `neg_a6_x86_float_vfma=error 9`) | `qemu-x86_64` (`EXERCISED_EMULATED`) | `GATE-SIMD PASS` (10/10) |
| `seed/omc/gate-range.sh` (34 cases) | Spark AArch64 + `qemu-x86_64` | `GATE-RANGE PASS` (34/34) |
| `seed/omc/gate-regalloc.sh`, `gate-params8.sh`, `gate-global-view.sh` | Spark AArch64 + `qemu-x86_64` | `PASS` |

### 3. `W7 Adler-32` NEON Benchmark (Apple M2 macOS ARM64, 64 MiB/pass, 9-Round Median)

| Implementation | Checksum | Median (ms) | Speedup vs Fire NEON | Speedup vs Omega Scalar |
|---|---:|---:|---:|---:|
| Omega M1 baseline (scalar) | `1295265896` | 31.82 | 0.10x | 0.37x |
| Fire v0.0.3.5 scalar (`adler.fire`) | `1295265896` | 12.82 | 0.26x | 0.92x |
| Omega A5 (8-byte scalar unroll) | `1295265896` | 11.76 | 0.28x | 1.00x |
| Fire v0.0.3.5 NEON (`--grid` / SIMD) | `1295265896` | 3.31 | 1.00x | 3.55x |
| **Omega A6 (32-byte parallel NEON `vaddwl`/`vaddwh`/`vadalp`)** | **`1295265896`** | **`2.64`** (min `2.58`) | **`1.25x` faster** | **`4.45x` faster** |
