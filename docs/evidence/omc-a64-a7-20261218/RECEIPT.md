# Milestone A7 Receipt: NG Loop Optimizer, Non-Zero Narrowing, Bitmask AND, Rotated While & Constant-Arg Specialization

- **Date (UTC):** 2026-12-18
- **Repository:** `omega-mv` (`seed/omc/omc.om`, `seed/omc/gate-range.sh`, `seed/omc/size-history.tsv`, `seed/out/omc*`)
- **Base commit:** `b65ded7772ed02f4e3715cdefd13676b2e31ff5d` (Milestone A6)
- **Hardware / Execution Scope:**
  - `host_cpu_spark_a64=HOST_VERIFIED` (DGX Spark Linux AArch64: cold bootstrap from 408-byte `seed0.hex`, `diaggen`, 8 `size-record` cases, 4 probes, `gate-range.sh` 39/39, `gate-simd.sh` 10/10, `gate-regalloc.sh`, `gate-params8.sh`, `gate-global-view.sh`)
  - `host_cpu_macos_a64=HOST_VERIFIED` (Apple M2 macOS ARM64: 3rd leg of 3x3 cross-host bit-exact fixpoint, `gate-simd.sh` 10/10, and 9-round `W5 modexp` benchmark parity and timing)
  - `qemu_x86_64=EXERCISED_EMULATED` (x86-64 Linux via `qemu-x86_64`: cross-host fixpoint, `gate-range.sh` 39/39, `gate-simd.sh` 10/10, `gate-regalloc.sh`, `gate-params8.sh`, `gate-global-view.sh`)
  - `physical_gb10_gpu=NOT_RUN` (`XID_DELTA=0` / no GPU opened)

## What Changed in `seed/omc/omc.om`

1. **Non-Zero Range Tracking (`rg_nz` / `rg_snz`) & Unsigned Narrowing (`rg_nrrw`):**
   - Tracks a dedicated per-register non-zero bit (`rg_nz`) independently of signed/unsigned upper bounds so `gt x 0`, `ge x k` (`k > 0`), and `ne x 0` safely erase AArch64 `CBZ` divide/remainder-by-zero checks without falsely assuming `x < 2^63` (verified by negative control `neg_a7_nz_cast_trap`, rc=105).
2. **Geometric Shift-Right Loop-Bound Erasure (`rg_wmln`, `rg_wshr`, `rg_wbnd`):**
   - Proves exact iteration upper bounds for `while gt x 0 bound B` and `while ne x 0 bound B` loops when `x` is shifted right unconditionally (`dep == 1`, `uty == 5`, `op == 42`) by constant `s >= 1` (`ceil(64 / s) <= B`), erasing the runtime loop-bound counter while preserving trap `104` whenever `B` is 1 too small or the shift sits inside a conditional branch (`neg_a7_shr_bound_63`, `neg_a7_shr_in_if`).
3. **1-Instruction Bitmask `AND` (`bo_andi`) & `for`-Loop Constant Limit LICM Hoisting (`sf_hoist`):**
   - Emits 1-instruction AArch64 `AND Xd, Xn, #(2^k - 1)` for `and x (2^k - 1)` (`1 <= k <= 63`), eliminating `MOVZ/MOVK` scratch materialization in inner loops.
   - Hoists constant `for`-loop upper bounds (`sf_num`) into a loop-invariant register once before the loop header instead of re-materializing multi-instruction limits on every back-edge.
4. **NG `while`-Loop Rotation with `CBZ`/`CBNZ` Latch Fusion (`wlmark`, `wlback`, `lpback`):**
   - Rotates eligible `while` loops so the back-edge tests the exit condition directly at the latch and branches back to the body top in a single `CBZ`/`CBNZ` or `CMP + B.<cc>` instruction, eliminating the unconditional back-edge `B` instruction on every iteration while keeping `break` and `continue` targets exact.
5. **Small Single-Loop Constant-Arg Specialization (`ail_one`, `canail`, `inl_ail`):**
   - Extends `fn_inl` (`4..67`, encoding a 6-bit parameter-mutation mask) so small single-loop pure helpers called with constant arguments (such as `modexp(b, e, 1000000007)`) specialize inline at the call site, turning `rem ... m` into Warren reciprocal multiplication (`UMULH + LSR + MSUB`), erasing provably satisfied `requires` guards, and preserving trap `109` on failing `requires` (`neg_a7_spec_req_trap`).

## Verification Receipts

### 1. Cold Bootstrap & 3x3 Cross-Host Bit-Exact Fixpoint

- Cold bootstrap (`sh seed/omega-from-seed.sh` on DGX Spark): `PASS` (`SIZE_RECORD PASS cases=8`, 4 probes `PASS`, `RC=0`).
- 3x3 cross-host bit-exact fixpoint across Spark AArch64, `qemu-x86_64`, and Apple M2 macOS:
  - `seed/out/omc` (`a64linux`): `e2d71500630143e72d13bd18f60c6cfd295f95c60ba3be8721105d6a517e9a7c`
  - `seed/out/omc-x86_64` (`x86linux`): `3fdba3c9517665b77a3024a8a73ef64e931762c4134a8105d9b73d05a07a5c2d`
  - `seed/out/omc-macos` (`a64macos`): `8f7b8a8fcbf89058607bc0a994770b0bfb26aa41a5232da9fc385e50f9a0e9d4`

### 2. Gate Suites (Positive + Negative Controls)

| Gate | Host / Target | Result |
|---|---|---|
| `seed/omc/gate-range.sh` (39 cases: A1-A5 + `pos_a7_loop_opt` + `neg_a7_shr_bound_63` rc=104 + `neg_a7_shr_in_if` rc=104 + `neg_a7_nz_cast_trap` rc=105 + `neg_a7_spec_req_trap` rc=109) | Spark AArch64 (`HOST_VERIFIED`) | `GATE-RANGE PASS` (39/39) |
| `seed/omc/gate-range.sh` (39 cases) | `qemu-x86_64` (`EXERCISED_EMULATED`) | `GATE-RANGE PASS` (39/39) |
| `seed/omc/gate-simd.sh` (10 cases) | Spark AArch64 + Apple M2 macOS + `qemu-x86_64` | `GATE-SIMD PASS` (10/10) |
| `seed/omc/gate-regalloc.sh`, `gate-params8.sh`, `gate-global-view.sh` | Spark AArch64 + `qemu-x86_64` | `PASS` |

### 3. `W5 modexp` Benchmark (Apple M2 macOS ARM64, 1,000,000 Modular Exponentiations, 9-Round Median)

| Implementation | Checksum | Median (ms) | Ratio vs Fire |
|---|---:|---:|---:|
| Omega A5/A6 (`omc`) | `371891436` | 84.56 | 1.07x slower |
| Fire v0.0.3.5 (`modexp.fire`) | `371891436` | 79.24 | 1.00x |
| **Omega A7 (`omc`, constant-arg specialization + Warren reciprocal + rotated `while` + `and #1`)** | **`371891436`** | **`72.39`** (min `71.27`) | **`1.09x` faster** |
