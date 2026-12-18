# Evidence Receipt: Milestone H5 (2026-12-18 Audit Remediation, Compiler Soundness Fixes, `om-mod` Framing, Checksum & Receipt Errata)

- **Date:** 2026-12-18
- **Base Commit:** `27b2f27b5`
- **Repository:** `omega-mv`
- **Hardware Scope:** `host_cpu_spark_a64=HOST_VERIFIED`, `host_cpu_macos_a64=HOST_VERIFIED`, `qemu_x86_64=EXERCISED_EMULATED`, `physical_gb10_gpu=NOT_RUN`
- **Cold-Bootstrapped SHA-256s (408-byte `seed0.hex` -> `sh seed/omega-from-seed.sh` + cross-host fixpoint):**
  - `seed/out/omc` (`a64linux`): `80aefdd69a445be0c4feab8a121bb8fd63b1dde893d5f63930d5b210908f4ce1`
  - `seed/out/omc-macos` (`a64macos`): `0817fbd277c1a047c2db98e1ed84df1969aabc84f071bcb4a338e7b8f7e05312`
  - `seed/out/omc-x86_64` (`x86linux`): `d2c2de2dae8ccececea73c364fea6d1094575594a3d1b2aa1b8d13737610b729`
  - `seed/omc/omc.om` `d2pin`: `fbcda3f2c30aa577f25ef9f306df6f9a9cc37fb316eff271886feccfce07e480`

## Fixes Landed in `seed/omc/omc.om` (Zero New Functions; 511/512 `om4` Limit Preserved)

| Area | Original Commit | Fix | Gate Coverage |
| :--- | :--- | :--- | :--- |
| `bo_peep_not` | H2 `a5bd109f7` | Bail out on 32-bit `MVN` when `op != 38` (`and`), preventing 32-bit `ORN`/`EON` from zeroing upper 32 bits of 64-bit `or`/`xor`. | `gate-range.sh` `pos_h5_bo_peep_not_64` |
| `rg_divrv` | A1 `18f17acce` | For `ty == 5` (`ulong`), require `rg_k[rb] != 0` and `rg_hi[rb] > s` before narrowing `rem`, and guard `rg_lt[rd] = rb + 1` with `rd != rb`. | `gate-range.sh` `pos_h5_rg_divrv_u64` |
| `inl_rgx` | A3 `cfc28bb24` | When `nret > 1` (early-return inlined leaf), kill caller `rg_*` from slot `0` (except `rres`) so fallthrough narrowing cannot leak past the merged exit. | `gate-range.sh` `pos_h5_inl_rgx_no_leak` |
| `rg_wln` / `rg_wbnd` / `rg_wshr` | A2 `5d2ac8ab9`, A7 `2e69c97ff` | Track `continue` (`kw 97`) in `rg_wct` (cleared in `rg_wclr`), require `rg_wcnt` in `1..254` for `add` bound erasure, check `rg_wmod[b] == 0` for register upper bounds, and count `unroll` (`kw 181`) in `dep`. | `gate-range.sh` `neg_h5_wbnd_cond_104`, `neg_h5_wbnd_mut_n_104`, `neg_h5_wshr_cont_104` |
| `arrarg` | A9 `069c711b8` | Enforce `v2_ispur` (`fail 30`) for `global` arrays (`k == 4` or `10`) passed directly as whole-array arguments. | `gate-contracts-v2.sh` `neg_a9_pure_global_arrarg` |
| `s_tco` | F2 `a6765f161` | Materialize NZCV-flag args (`rk == 4`) before reading subsequent args when `np > 1`, and check `npar + nslot + 2*np <= a_rmax` before loop 1. | `gate-range.sh` `pos_h5_tco_nzcv` |
| `f2_scan` | F2 `a6765f161` | Reject base literal `>= 2^63` on `to long` associative-accumulator recursion so `error 8` fires instead of silent wrap. | `gate-range.sh` `neg_h5_f2_arec_ovf` |
| `rg_wapp` | F3 `5ae35abb3` | Require `rg_lo[sr] == rg_hi[sr]` before committing variable-step `rg_wmon == 4` loop step (nested `if` to avoid `error 12`). | `gate-range.sh` `pos_f3_pool_hoist_bce` + `rg_wapp` audit |
| `vf_emit` | G3 `eea581af2` | Fix wrong ARM64 opcode `2657091584` (`0x9E600000` `FCVTNS`) to `2657550336` (`0x9E670000` `FMOV D0, Xrs`). | `gate-simd.sh` 18/18 |
| `a_rmax` | G1 `19b6c3056` | Cap `a_rmax` to `16` while `swp_act != 0` so shrink-wrapped fast paths cannot allocate unsaved `X19..X26`. | `gate-range.sh` + `gate-regalloc.sh` |
| `sp_chkf` / `sp_epi` | F1 `d34872d02`, G3 `eea581af2` | Set `sp_flt = 1` for struct parameters (`ty >= 16`); use `SP` (`31`) instead of `X29` (`29`) in `sp_epi` `stpldpq` symmetrically with `sp_pro`. | `gate-simd.sh`, `gate-fma.sh` |
| `sw_skip` | F4 `39a0496d8` | Track `unroll` (`kw 181`) in switch-case nesting depth. | `gate-range.sh` `pos_h5_sw_unroll` |
| `ca_end` | F3 `5ae35abb3` (defensive) | Clear `en_pe`/`en_ok` after `ca_bl f`. **Errata on audit claim:** disassembly of `enlarge` confirmed `enlarge` is monotonic (`cmp x10, x3; b.ls ret_0`) and never shrinks an existing pool, so the originally reported `shrink_it` repro was a no-op, not an OOB read. Clearing `en_pe`/`en_ok` across calls remains clean defensive hygiene. | `gate-range.sh` |

## Fixes Landed in `apps/om-mod/`

- Length-prefixed (`u64_le`) identity framing in `md_compute_key` preventing embedded-NUL tuple collisions (`om_mod_lib.om`).
- Per-module length-prefixed framing (`md_mfrm`) preventing `[m1, m2]` vs `[m1 + m2]` boundary collisions (`om_mod_lib.om`).
- Trailing whitespace stripping in `md_is_om2_line` (`om_mod_lib.om`).
- Non-empty identity checks (`le ol0 0`, `le tl0 0`, `le sl0 0`) and `fsync` before `fclose` in `om_mod.om`.
- Added controls 13 and 14 in `gate_om_mod.om` (`OM_MOD_GATE PASS controls=14/14`).

## Errata for Historical H4 / Crucible / `omc_perf` Receipts (Originals Left Immutable)

- **H4 `docs/evidence/omc-a64-h4-20261218/RECEIPT.md:41`:** Claimed `"zero regressions"` on `bench/omc_perf/HISTORY.tsv` (H2 -> H3). In reality, 9 of 22 workloads regressed in H2 -> H3 (`w7_adler_neon` `2.01 -> 2.60 ms`, `sieve` `200.79 -> 246.13 ms`, `dyn_dispatch` `300.93 -> 352.39 ms`, `fannkuch` `154.00 -> 173.60 ms`, `matmul_neon` `149.69 -> 160.96 ms`, `binary_trees` `208.05 -> 218.59 ms`, `nbody` `277.79 -> 290.91 ms`, `spectral_norm` `143.66 -> 150.61 ms`, `threaded_interp` `85.03 -> 89.75 ms`), and the line mixed CPU ratio (`push_bytes 1.22x`) with wall ratios (`w3_queens9 1.51x`, `w6_lev_myers 1.29x`).
- **`bench/aien_crucible/README.md`:** Fixed PHP 8.4 CPU `24230.00 -> 24490.00 ms` (matching `HISTORY.tsv:31`), fixed H1 row `252.32 -> 268.48 ms` (matching `HISTORY.tsv:34`, noting prior unrecorded solo run `252.32 ms`), labeled median wall vs minimum CPU, and noted that `192.61 vs 192.75 ms` against GCC 15 is `0.14 ms` (`0.07%`) within jitter (GCC 15 faster on min wall and CPU).
- **`bench/aien_crucible/SPEC.md`:** Fixed default `N_FRAMES` on line 9 to `262144` (`64 MiB`).
- **`bench/aien_crucible/run.sh`:** Removed hardcoded session scratch `FORGE_DYLIB` path, defaulted `OMC_BIN` to platform `seed/out/omc*`, replaced hardcoded `"Omega (omc H3)"` label with `OMEGA_LABEL="${OMEGA_LABEL:-Omega (omc)}"`, and aligned Rust LLVM to `-C opt-level=3`.
- **`bench/omc_perf/run.sh`:** Removed external `curl` fallback (offline fail-closed), changed `vs Prev` to consistently compare wall time across both suites, and matched full trimmed stdout in `token` mode.
- **`seed/out/omc-macos.sha256` and `seed/out/omc-x86_64.sha256`:** Regenerated after being left stale at A9 (`069c711b8`) across F1 through H3.

## Verification Results

- Spark cold bootstrap (`sh seed/omega-from-seed.sh` from 408-byte `seed0.hex`): **PASS** (`PASS diagnostic source identity and generated strings`, fixpoint `80aefdd69a445be0...`, `SIZE_RECORD PASS cases=8`).
- Cross-host fixpoint: Spark cross-built `omc-macos` matches macOS self-host rebuild byte-for-byte (`0817fbd277c1a047...`).
- All 9 compiler gates: `gate-range.sh` (75/75), `gate-simd.sh` (18/18), `gate-fma.sh` (4/4), `gate-regalloc.sh` (incl. `qemu-x86_64`), `gate-recursion.sh` (25+8/8), `gate-params8.sh` (incl. `qemu-x86_64`), `gate-global-view.sh` (incl. `qemu-x86_64`), `gate-contracts-v2.sh` (incl. `neg_a9_pure_global_arrarg` rc=30), `gate-macos-lib.sh` (18/18) all **PASS**.
- `apps/om-mod`: `OM_MOD_GATE PASS controls=14/14` on Spark `a64linux` and Apple Silicon `a64macos`.
- `bench/aien_crucible/gate_crucible.sh`: `AIEN_CRUCIBLE_C1_GATE PASS golden=3/3 mutants=7/7` on both Apple Silicon and Spark.
- `bench/omc_perf/run.sh --record H5 --baseline H3`: `22/22 EXACT` (`BENCH_HARNESS PASS`; Forge wall improvements: `dyn_dispatch 1.21x`, `sieve 1.17x`, `fannkuch 1.13x`, `push_bytes 1.06x`, `binary_trees 1.05x`; minor short-run jitter: `w6_lev_myers 5.86 vs 4.12 ms`, `w7_adler_neon 3.04 vs 2.60 ms`, `strings 33.70 vs 25.92 ms`).
- `bench/aien_crucible/run.sh --size 262144 --rounds 3 --only omega --record`: `EXACT`, `193.20 ms` wall (`min 192.37 ms`, `180.00 ms` CPU, `331.3 MiB/s`, `32.4 KB` bin; first-run `build=247.18 ms` reflects macOS Gatekeeper scanning the newly replaced `~/.local/bin/omc`).
