# Omega Physis Wave 2 Integration Evidence Receipt

- Date: 2026-12-17
- Repository: `omega-mv` (`core/physis/`, `core/physis/self/`, `apps/omega-wattd/{watt_physis,gate_watt_physis}.om`)
- Base integration commit: `5a9f5c0f40f960c06639390728fe8b8defb3ee0d`
- Hardware scope: `CPU_ONLY` (`host_cpu_macos_a64=HOST_VERIFIED`, `host_cpu_spark_a64=HOST_VERIFIED`, `x86linux_cross_compile=HOST_VERIFIED`, `physical_gb10_gpu=NOT_RUN`, `physical_intel_gpu=NOT_RUN`, `physical_amd_gpu=NOT_RUN`, `hw_writes=0`, `xid_delta=N/A`)
- Language purity: 100% Pure Seeded OM-2 (`.om`) + native Evidentia `OMEV02` (`.evp`/`.omev2`), standalone Pure Omega/Lean files added, zero HVAC/Kaggle/GB10 constants inside `core/physis/`.

## 1. Merged Verified Branches & Retired Temporary Stub

| Branch | Verified Commit | Scope |
|---|---|---|
| `physis/m1-m3-core` | `46b8d9568d5315483d9cf56c5cd6210ff29e5fc0` | M1-M3 `types`, `units`, `intervals`, `witness`, `graph`, `conservation`, `gate_m1_m3` |
| `physis/m4-m7-opt` | `db162b06ef9d122dd372691463f642c7c57f7ab8` | M4-M7 `identification`, `forward`, `inverse`, `reachability`, `counterfactual`, `elimination`, `storage`, `barrier`, `pareto`, `optimization`, `specialize`, `gate_m4_m7`, `examples/conserved_storage` |
| `physis/m8-m10-proofs-watt` | `dc51ef7aac09d26b5e9ad9df02daf450e5907c27` | M8 `verification`, `lineage`, `gate_m8_verify`, `physis_foundation.{evp,omev2}` + 3 broken controls; M10 `watt_physis`, `gate_watt_physis` |
| `physis/m13-m16-self` | `cc220215f610de3364b591da66a2a6299620db8c` | M13-M16 `core/physis/self/*.om`, `external_breaker_main.om`, `physis_self_trust.{evp,omev2}` + 2 broken controls, `gate_m14_self_opt`, `gate_m15_compounding` |

- `core/physis/tests/stub_m1_m3.om` removed after verifying `gate_m4_m7.om` and `examples/conserved_storage.om` compile and pass linked against real `core/physis/{types,units,intervals,witness,graph,conservation}.om`.
- Frozen `apps/omega-wattd/{watt_cbf,watt_sense,wattd_main,gate_wattd}.om` and `seed/ng/physics/phys_solver.om` remain 100% unmodified.

## 2. Independent Evidentia `OMEV02` Formal Proof Replays

Replayed with `/Users/drakestapleton/workspace/omega-evidentia/build/macos/evidentia_kernel_v2 --verify-v2 <slab> --no-axioms`:

| Slab | Decls | Axiom Mask | Slab Merkle Root | Payload SHA-256 | Verdict |
|---|---:|---:|---|---|---|
| `core/physis/proofs/physis_foundation.omev2` | 126 | 0 (`NONE`) | `24fa5e6d95637118f9337d8a959724832b55acc9e9ffa435986bbc185669aa2b` | `38807934863a9d332b62893f10220674668ba2d1bc864ff81447b274d79890df` | `OMEV02_KERNEL_V2_PASS` |
| `core/physis/self/proofs/physis_self_trust.omev2` | 80 | 0 (`NONE`) | `df87d67b0e1b350d69ffa710eccd9b546bdc840cb5dcaa108ba837ebe410d774` | `a45bee7fb722ed1846054a17a8c247cae359f3e09f0879b75c4b097ccb75cb49` | `OMEV02_KERNEL_V2_PASS` |

- Broken negative controls (`physis_broken_{dim,elim,cbf}.evp`, `physis_self_broken_{accept,profit}.evp`): 5/5 rejected with `OMEV02_KERNEL_V2_REJECT rc=76`.

## 3. All 9 Units Verified Across `a64macos`, `x86linux`, and Spark `a64linux`

Every unit in `core/physis/units.tsv` (also registered in `core/units.tsv`) compiled cleanly for `a64macos`, `x86linux`, and Spark `a64linux` (`seed/out/omc`):

| Unit | `a64macos` Gate Output | Spark `a64linux` `seed/out/omc` SHA-256 (bytes) | `x86linux` Cross-Compile |
|---|---|---|---|
| `physis_gate_m1_m3` | `GATE_PHYSIS_M1_M3 PASS pos_checks=12/12 neg_controls=9/9 enlarge_ops=26` | `1c77e0f71ec07363...` (`103,224 B`) | `PASS` (`7a0839cd0ce6...`) |
| `physis_gate_m4_m7` | `GATE PASS physis-m4-m7 checks=6/6 neg_controls=28` | `b0473ca6d7b0cf0d...` (`199,104 B`) | `PASS` (`7ede1ee4b94c...`) |
| `physis_conserved_storage` | `PASS M11_conserved_storage_third_domain` (`savings_pct=46`, `tension=0`, `48/48`) | `3bfd2c582c2025e3...` (`186,764 B`) | `PASS` (`87bdec38aa81...`) |
| `physis_gate_m8_verify` | `GATE_M8_VERIFY PASS checks=6/6 neg_controls=22` | `4c425372781e07c5...` (`121,320 B`) | `PASS` (`189471318658...`) |
| `physis_gate_watt_physis` | `GATE_WATT_PHYSIS PASS checks=8/8 neg_controls=21 hw_writes=0` | `13f767c646ba9593...` (`161,200 B`) | `PASS` (`b6d0f09aa238...`) |
| `physis_external_breaker` | `PHSLF_EXTERNAL_BREAKER_PASS checks=10/10` (`self_accept=rc76`) | `e16a8bddea53dad1...` (`17,280 B`) | `PASS` (`9fbeffde356a...`) |
| `physis_gate_m14_self_opt` | `GATE_M14_SELF_OPT_PASS` (`breaker_pid_sep=1`, `2.06x` Mac / `2.28x` Spark, `0xff431da793fe5ad5`) | `0378bb0236e864b9...` (`95,244 B`) | `PASS` (`82f722cd3ab8...`) |
| `physis_gate_m15_compounding` | `GATE_M15_COMPOUNDING_PASS` (`4.30x`/`1.36x` Mac, `5.51x`/`1.90x` Spark, `0xefa7475c`/`0xcfe3d676`) | `f4debee97dd2a275...` (`94,064 B`) | `PASS` (`1e91e65e4f4b...`) |
| `physis_gate_m11_reuse` | `GATE_M11_REUSE PASS domains=3/3 checks=5/5 hw_writes=0` | `77702c9ed8eebd6a...` (`382,504 B`) | `PASS` (`70a9ec225209...`) |

- Spark Linux AArch64 deterministic unit gate (`core/physis/units-gate.om` built with `~/omega-mv/seed/out/omc`):
  `OMEGA-PHYSIS-UNITS PASS units=9 controls=1 caught=1 hardware=NOT_RUN`
- Spark Linux AArch64 live execution of `physis_gate_m11_reuse`:
  `GATE_M11_REUSE PASS domains=3/3 checks=5/5 hw_writes=0`

## 4. M11 Shared-Core Mutation Regression Detection & Rollback

- Negative-control mutation in `/tmp` (dropping `mul tau dx` from `phb_h_upper` in `core/physis/barrier.om:64`) recompiled against `core/physis/tests/gate_m11_reuse.om`:
  - `FAIL D1_watt_compute_shared_core`
  - `FAIL D2_conserved_storage_48step_shared_core`
  - `GATE_M11_REUSE FAIL checks=3/5` (`rc=1`)
- Rollback to unmutated `core/physis/barrier.om`:
  - `GATE_M11_REUSE PASS domains=3/3 checks=5/5 hw_writes=0` (`rc=0`)

## 5. Hygiene & Static Scans

- `omega-inspector scan core/physis/tests/gate_m11_reuse.om --strict --json`: `CLEAN` (`rc=0, spill_regs=0, eager_bounds=0, call_cycles=0`).
- `omega-inspector scan core/physis/units-gate.om --strict --json`: `CLEAN` (`rc=0, spill_regs=0, call_cycles=0`).
- `tests/gates/run.sh zero-disk-secrets`: `PASS` (`Zero plaintext .env files verified.`).
- `shasum -a 256 -c core/physis/docs/SHA256SUMS.txt` (from repository root): `PASS`.

## 6. M17 Mandatory Out-of-Process Breaker Enforcement

- Removed the in-process rule emulation and synthetic `bpid = self_pid + 1000` fallback from `core/physis/self/tests/gate_m14_self_opt.om` and `core/physis/self/tests/gate_m15_compounding.om`.
- **Fail-closed negative control (omitting `--ipc-dir`):** Both `gate_m14_self_opt` and `gate_m15_compounding` refuse immediately with `rc=76` (`GATE_M14_REFUSED_NO_EXTERNAL_BREAKER` / `GATE_M15_REFUSED_NO_EXTERNAL_BREAKER`) on both `a64macos` and Spark `a64linux`.
- **Genuine two-process `a64macos` (`external_breaker_main --co-daemon` + `--ipc-dir`, `breaker_pid_sep=1`):**
  - M14 (`N=6000`): `base_ns=322,243,458`, `cand_ns=150,233,917`, `breaker_verify_ns=1,463,375`, `upfront_ns=6,144,978`, `e2e_net_ns=156,378,895`, `n_breakeven=215`, `net_speedup_x100=206` (`2.06x`), `parity_fnv64=0xff431da793fe5ad5`, `ood_rollback=GEN0_RESTORED`, `fail_a=REJECTED(73)`, `fail_b=DO_NOT_OPTIMIZE(2)`, `neg_self_accept=REJECTED(76)`.
  - M15 (`N=5000`): HVAC Gen 0..3 `735.0 ms -> 170.8 ms` (`4.30x`, `0xefa7475cb2107e56`); Watt Gen 0..3 `35.8 ms -> 26.3 ms` (`1.36x`, `0xcfe3d676726d6319`).
- **Genuine two-process Spark `a64linux` (`seed/out/omc`, `external_breaker_main --co-daemon` + `--ipc-dir`, `breaker_pid_sep=1`, CPU-only, `hw_writes=0`):**
  - M14 (`N=6000`): `base_ns=248,508,344`, `cand_ns=99,382,669`, `breaker_verify_ns=5,927,209`, `upfront_ns=9,506,255`, `e2e_net_ns=108,888,924`, `n_breakeven=384`, `net_speedup_x100=228` (`2.28x`), `parity_fnv64=0xff431da793fe5ad5`, `ood_rollback=GEN0_RESTORED`.
  - M15 (`N=5000`): HVAC Gen 0..3 `586.9 ms -> 106.4 ms` (`5.51x`, `0xefa7475cb2107e56`); Watt Gen 0..3 `29.0 ms -> 15.2 ms` (`1.90x`, `0xcfe3d676726d6319`).
  - `OMEGA-PHYSIS-UNITS PASS units=9 controls=1 caught=1 hardware=NOT_RUN`.
