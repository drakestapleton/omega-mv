# omc M1.1 Adaptive Loop-Depth & Call-Arity `sp_need` Receipt

Date: 2026-12-18
Hosts: Apple Silicon macOS (`Darwin_arm64`) and DGX Spark AArch64 Linux (`Linux_aarch64`)
Scope: Host CPU compiler optimization (`seed/omc/omc.om`); no GPU opened.

## Root Cause Fixed
Commit `53aa8922f` changed AArch64 `sp_need` from expression-scaled headroom (`-3` / `-5`) to a flat `a_rmax - 8`, reserving 8 scratch registers inside every spilling function. In tight leaf loops (`bench/aien_crucible/omega/crucible.om`), this cut live registers from 13 to 8 (`a_rmax = 16` under 8 pinned globals), inflating stack spill accesses (`[x29]`) from 56 to 193 and regressing 64 MiB Crucible wall time from `~193 ms` to `350.8 ms` (macOS) and `305.2 ms` (Spark).

## Fix
- Track per-function max loop nesting depth (`sp_mld`) and max callee parameter slots (`sp_call`) in `sp_presc` / `sp_line` / `sp_word`, and keep `canail` at `a_rmax - 10`.
- Compute AArch64 `sp_need` headroom dynamically: `hd = min(8, max(expr_hd(sp_mop), sp_call + 1) + 3 * max(0, sp_mld - cur_ld))` (falling back to `8` on `sp_ovf != 0`). Outer scopes reserve `3` registers per deeper loop level so `for ... bound` never starves scratch registers, while innermost leaf hot loops (`cur_ld == sp_mld`, `sp_call == 0`, `sp_mop <= 10`) recover full `a_rmax - 3` live registers (`x29_mem = 57`).

## Cold-Bootstrapped Compiler Digests
- `seed/out/omc` (AArch64 Linux): `dfa14d05c086d8eca776fb0627a1d2e0af4091bedd476a102ff15f0766be32bc`
- `seed/out/omc-macos` (Apple Silicon Mach-O, `codesign --verify` PASS, macOS self-host bit-exact): `b308ac5f565e49beba5dca2016ba5e686679e3680009946532f8af957d109675`
- `seed/out/omc-x86_64` (x86-64 Linux): `3219e4fc102b45e8a94bfdf0e3e754bef166575e1e34061565f40325d3add9ed`

## Verification Gates
- **Spark 408-byte cold bootstrap (`sh seed/omega-from-seed.sh`):** PASS (`seed0 -> hex1 -> asm2 -> om4 -> omc` 3-stage fixpoint, `diaggen`, 8-case size-record, 4 names-pass probes).
- **Spark `sh seed/omc/verify-compiler.sh`:** PASS (`gate-corpus.sh` 15/15, `gate_diff.om` 32/32, `gate_enc.om` 4/4, `gate-range.sh` incl. `pos_ail_regpool_headroom` & M1 cases, `RECURSION` 25/25 + 8/8 mutants, `GATE-PARAMS8`, `GATE-GLOBAL-VIEW`, `GATE-CONTRACTS-V2`, `omc_om_sha256=2da855ad72af473b2ea1ccdf040545e2bcfb2674a096cf07a7b44e342722f6b4`).
- **Spark `realizer/build.sh` (81,865-line 5-organ binary):** PASS (`47c98230870c35eef524d5915eca115ff4cc0e7eb9bbbdf43d247b7799465950`).
- **AIEN Crucible Gate (`sh bench/aien_crucible/gate_crucible.sh`):** PASS (3/3 golden vectors + 7/7 mutants).

## AIEN Crucible 64 MiB (`N_FRAMES=262144`, 5 rounds, exact root `341a1c14...2aea416`)
- **Apple Silicon (`Darwin_arm64`):** `189.44 ms` median (`189.28 ms` min, `337.8 MiB/s`, `11.19 ms` build, `32.4 KB` bin) vs `350.76 ms` pre-fix (`-46.0%` wall, `+85.1%` MiB/s; beats H3 `192.61 ms`, Go `258.70 ms`, Swift `305.17 ms`, Java `363.21 ms`; within 3.8% of Clang `-O3` `182.47 ms`). `C++ Unchecked (Control)` disqualified (`DISQUALIFIED_CTRL`).
- **DGX Spark (`Linux_aarch64`):** `156.18 ms` median (`155.96 ms` min, `409.8 MiB/s`, `6.61 ms` build, `16.0 KB` bin) vs `305.19 ms` pre-fix (`-48.8%` wall, `+95.4%` MiB/s; beats Go `198.69 ms`, 77% of Rust LLVM `-O3` `120.47 ms`).
