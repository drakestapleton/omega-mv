# Receipt: Milestone 1 -- Solver-Free Local Range Propagation & `rule=range-proved` in `omc`

- Date: `2026-12-17`
- Base commit: `cae233fa1`
- Scope: `seed/omc/omc.om` (OM-2 only; OM-1 untouched), `seed/omc/gate-range.sh`
- Hardware scope:
  - `host_cpu_spark_a64`: `HOST_VERIFIED` (NVIDIA DGX Spark, Linux aarch64)
  - `host_cpu_macos_a64`: `HOST_VERIFIED` (Apple Silicon macOS arm64)
  - `qemu_x86_64`: `EXERCISED_EMULATED` (`qemu-x86_64 8.2.2` on DGX Spark, pinned core 9)
  - `native_x86_64_hardware`: `NOT_RUN`
  - `physical_gb10_gpu`: `NOT_RUN`

## Summary of Changes

1. **Biased-64 Signed Interval Lattice + Symbolic Upper Bounds (`rg_*` in `seed/omc/omc.om`)**: Tracks `[lo, hi]` using biased unsigned representation (`x xor 2^63`) plus symbolic `< reg` bounds (`rg_lt`) per register slot `0..17` in OM-2 mode, with zero external solver and zero heap allocation.
2. **Control-Flow Precision & Fail-Closed Soundness**: Saves/restores snapshots per block (`rg_push`/`rg_rest`/`rg_endk`) with 18-bit per-block modification masks (`rg_mod`), narrows on `if`/`else`/dead-`then` branches (`rg_nrrw`/`rg_negop`), runs single-pass loop mutation and monotone-up prescan (`rg_wscan`/`rg_wmln`/`rg_wapp`) for `while` and `for` loops, narrows on dominating array bounds checks and checked `requires`/`invariant` clauses (never assuming `om2 release` policy-erased clauses), and never touches runtime pool checks (`ea_pool`/`xepool`).
3. **Sound Trap & Contract Erasure**: Erases provably safe signed `add`/`sub` overflow traps (`bo_add`/`xarith`), `div`/`rem` zero and `INT64_MIN/-1` traps (`bo_div`/`xdiv`), variable shift traps (`bo_schk`/`xshift`), sized/unsized array bounds checks (`elemaddr`/`xelem`), and provably true `requires`/`ensures`/`invariant` clauses with explicit `omc-check 1 erased line=L rule=range-proved kind=...` receipts.
4. **Negative-Control Bug Catch (`xenlarge`)**: `neg_pool_bounds` in `gate-range.sh` caught `xcheck 48` clobbering `RAX` before `push rax` in `xenlarge` on `target x86linux`; fixed by running `xcheck 48` before `xload 0 nv`.

## Verification Receipts

### 1. Cold Bootstrap (`sh seed/omega-from-seed.sh` on Spark)
- `PASS seed0 408 bytes, rebuilds itself`
- `PASS hex1 776 bytes, born from seed0`
- `PASS asm2 2464 bytes, born from hex1`
- `PASS om4 om4.bin 16200 bytes`
- `PASS diagnostic source identity and generated strings`
- `PASS omc fixpoint f56685a312fb1fe62053de0bacb0766ad46069d231b1f70d1082c991549251c7`
- `SIZE_RECORD PASS cases=8`, `RC=0`

### 2. 3x3 Cross-Host Self-Hosting Bit-Exact Fixpoint
| Target | SHA-256 | Verified Across |
|---|---|---|
| `linux-aarch64` (`seed/out/omc`) | `f56685a312fb1fe62053de0bacb0766ad46069d231b1f70d1082c991549251c7` | Spark `a64linux`, Spark `qemu-x86_64` self-host, MacBook `a64macos` |
| `linux-x86_64` | `1e86b4b591a0b8a97f12647794b11476e46694130fa64bdff1a40fe92f756558` | Spark `a64linux`, Spark `qemu-x86_64` self-host, MacBook `a64macos` |
| `macos-arm64` (embedded ad-hoc) | `86c264d891575717c43c66ccec405732d0a7817dc41aa5a9098bc4e4ea198a0d` | MacBook `a64macos` stage2 == stage3 |

### 3. Gates & Negative Controls
- `sh seed/omc/gate-range.sh seed/out/omc`: `GATE-RANGE PASS` (`13/13` positive + negative controls on both native AArch64 and `qemu-x86_64`, including `omc-check 1 erased line=5/6 rule=range-proved kind=ensures`, 1-off bounds `103`, negative index `103`, `INT64_MAX+1` `101`, `0-INT64_MIN` `101`, non-monotone loop `103`, div-by-0 `102`, `INT64_MIN/-1` `101`, shift-64 `107`, broken `requires` `109`, `om2 release` non-assumption `103`, and runtime pool bounds `103`).
- `sh seed/omc/gate-regalloc.sh seed/out/omc`: `GATE-REGALLOC PASS`
- `sh seed/omc/gate-params8.sh seed/out/omc`: `GATE-PARAMS8 PASS`
- `sh seed/omc/gate-global-view.sh seed/out/omc`: `GATE-GLOBAL-VIEW PASS`

### 4. Matched CLI Benchmark Progression (`Suite.om`, `EXERCISED_EMULATED` `qemu-x86_64`, core 9)
- Static x86-64 ELF size: `187,760 B` (Orig) -> `58,077 B` (Pre-M1) -> `51,266 B` (M1, **3.66x smaller** than Orig)
- Parity: `96/96` tasks (`15,360` inputs) exact byte-identical stdout vs `gcc -O3`
- Pure-compute 20x workload (`3,200` inputs minus 1-arg startup baseline `Orig=4.23 ms`, `PreM1=3.84 ms`, `M1=3.79 ms`, `GCC-O3=9.81 ms`):

| Task | Orig (ms) | Pre-M1 (ms) | M1 (ms) | GCC-O3 (ms) | M1 vs Pre-M1 | M1 vs Orig |
|---|---:|---:|---:|---:|---:|---:|
| `edit` | 50.28 | 28.55 | 20.66 | 5.46 | 1.38x | 2.43x |
| `pairs` | 15.21 | 8.47 | 8.68 | 4.80 | 0.98x | 1.75x |
| `common` | 36.98 | 19.45 | 18.68 | 5.76 | 1.04x | 1.98x |
| `partition` | 54.73 | 23.38 | 19.48 | 6.52 | 1.20x | 2.81x |
| `lis` | 17.56 | 10.00 | 9.58 | 4.09 | 1.04x | 1.83x |
| `inversions` | 6.91 | 4.23 | 3.22 | 3.71 | 1.31x | 2.15x |
| `josephus` | 22.32 | 18.22 | 17.42 | 12.99 | 1.05x | 1.28x |
| `balanced` | 15.08 | 6.62 | 4.94 | 2.40 | 1.34x | 3.05x |
| `insertion` | 6.78 | 3.77 | 3.22 | 1.62 | 1.17x | 2.11x |
| `bigrams` | 5.82 | 3.55 | 2.83 | 1.72 | 1.26x | 2.06x |
