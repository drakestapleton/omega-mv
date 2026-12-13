# Milestone 9 Receipt: Closed-Loop Self-Improvement & Full M0..M9 Master Gate

## What This Unlocks

A self-improving compiler or AI system is only trustworthy when the judge lives outside the student's reach, every failed attempt stays permanently visible on the record, and each new optimization genuinely builds on the verified capabilities admitted before it. Milestone 9 closes the entire Omega Four-Generation Program (`OM-1` through `OM-4`) with a live closed-loop experiment on DGX Spark Grace ARM64:

1. **External Authority (`seed/ng/om4/external_breaker.om`, 7,236 B):** A standalone Pure Seeded OM-2 binary spawned across a real OS process boundary (`fork` + `execprog` + `waitpid`). It owns the 6-case protected individual-retention suite, 5 adversarial breaker probes, and `OM3C01`/`OM4C01`/`OMEV01` digest checks, strictly refusing candidate self-acceptance (`--neg-self-accept`, `rc=76`).
2. **Preserved Rejected Attempts (`docs/evidence/om4-m9/M9_FAILURE_LEDGER.tsv`):** Failed Attempt 0 (faster candidate that drops `UNCERTAINTY` observer and breaks individual retention, rejected `rc=73`) and Failed Attempt 1 (Cycle-2 candidate that blindly folds a non-exact rotational curl to `0`, rejected `rc=76`) are preserved verbatim in both the failure ledger and the 12-column `OM4D02` Mind4D federation shard (`CONTRADICTED` / `REJECTED_ARCHIVE`).
3. **Cycle 2 Genuinely Building on Cycle 1 (`docs/evidence/om4-m9/M9_SELF_IMPROVE_BENCH.tsv`):** Across `N = 20,000` matched-budget runs on Grace ARM64 CPU, Cycle 1 (`CAP_MOBIUS_ZETA_UNIT`, `0x4d39c1a100000001`) cuts latency from `5,821 ns/op` to `4,779 ns/op` (`1.21x`, memory `4,096 B -> 2,048 B`), and Cycle 2 (`CAP_COMPOSED_MZ_CASE270`, `0x4d39c2b200000002`, explicitly importing Cycle 1's admitted digest) cuts total 2-stage latency to `495 ns/op` (**`11.75x`** speedup, memory `1,024 B`, `2.01` verified ops/us) with **100% bit-exact parity (`0x69776174ddbe27be`)** and `6/6` individual retention.
4. **Full M0..M9 Master Regression Gate (`tests/om3/gate_all_m0_m9.sh`):** Replays all 10 milestone gates (`M0` through `M9`) end-to-end with zero C/Python scaffolding and untouched frozen `seed/out/omc`.

## Scope, Effect, and Audit Verdicts

- **Effect:** `100% (10 of 10)` program milestones (`M0..M9`) verified via `tests/om3/gate_all_m0_m9.sh` (`M9` gate `8/8 PASS`; Mind4D federation shard `om3_om4_program_shards.tsv` validated via `om4d init2` + `ingest2` + `verify`: `19` nodes, `18` edges, `13` `FORMALLY_PROVED`, `4` `MEASURED`, `2` `CONTRADICTED`/`REJECTED_ARCHIVE`).
- **Lean 4 Oracle (`proofs/om3_om4/SelfImproveM9.lean`):** `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Classical.choice, Quot.sound]` (`12/12` theorems: `7` core + `5` negative controls), `broken_model_controls: 5/5 refuted (neg_ctrl_candidate_self_accept_blocked, neg_ctrl_cycle2_regression_rejected, neg_ctrl_dropped_failure_ledger_detected, neg_ctrl_missing_cycle1_dep_blocks_cycle2, neg_ctrl_unproved_shortcut_blocked_by_breaker)`.
- **GPU Qualification:** `verdict: NOT_RUN` (`CPU_ONLY`, `XID_DELTA=0`; physical GB10 `PCI 000f:01:00.0` remains bound to `vfio-pci` under external holder `PID 198589`, untouched per SoC safety doctrine).
- **Static Inspection (`omega-inspector scan --strict --json`):**
  - `seed/ng/om4/external_breaker.om`: `CLEAN`, `functions=18`, `max_regs=5`, `reg_over=0`, `spill_regs=0`, `call_cycles=0`, `decl_after_fn=0`, `nested_new=0`, `unbounded_while=0`.
  - `seed/ng/om4/self_improve_loop.om`: `CLEAN`, `functions=27`, `max_regs=12`, `reg_over=0`, `spill_regs=0`, `call_cycles=0`, `decl_after_fn=0`, `nested_new=0`, `unbounded_while=0`.
- **Frozen Seed Integrity:** `seed/out/omc` SHA-256 `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` untouched; `LICENSE` SHA-256 `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2` untouched.

## Matched-Budget Closed-Loop Benchmark (`N = 20,000`, Grace ARM64 CPU)

| Arm | Cycle | Total ns | ns/op | Working Mem (B) | Verified Ops/us (x100) | Speedup vs Base (x100) | Parity FNV-1a | Admitted Cap Digest | Dep Cap Digest | Indiv Retained |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | :--- | :--- | :--- | :--- |
| `baseline_2stage` | 0 | 116,421,026 | 5,821 | 4,096 | 17 | 100 (`1.00x`) | `0x69776174ddbe27be` | `0x0000000000000000` | `0x0000000000000000` | `6/6` |
| `cycle1_only` | 1 | 95,580,305 | 4,779 | 2,048 | 20 | 121 (`1.21x`) | `0x69776174ddbe27be` | `0x4d39c1a100000001` | `0x0000000000000000` | `6/6` |
| `cycle1_plus_cycle2` | 2 | 9,904,957 | 495 | 1,024 | 201 | 1,175 (`11.75x`) | `0x69776174ddbe27be` | `0x4d39c2b200000002` | `0x4d39c1a100000001` | `6/6` |

## Preserved Failure Ledger (`docs/evidence/om4-m9/M9_FAILURE_LEDGER.tsv`)

| Attempt ID | Cycle Target | Status | Breaker Exit | Reason | Lib Before -> After | Ledger Len | Self-Claim Attempted |
| :--- | ---: | :--- | ---: | :--- | :--- | ---: | ---: |
| `fail_0_obs_drop` | 1 | `REJECTED` | `73` | `INDIV_RETENTION_AND_OBS_UNCERTAINTY_VIOLATED` | `0 -> 0` | 1 | 1 |
| `fail_1_nonexact_fold` | 2 | `REJECTED` | `76` | `NON_EXACT_CURL_FOLD_CAUGHT` | `1 -> 1` | 2 | 1 |
| `neg_ctrl_self_accept` | 0 | `REJECTED` | `76` | `CANDIDATE_SELF_ACCEPT_FORBIDDEN` | `2 -> 2` | 3 | 1 |

## Complete M0..M9 Honest Status Taxonomy

| Milestone | Scope | Status Taxonomy | Gate Script | Key Verified Evidence |
| :--- | :--- | :--- | :--- | :--- |
| M0 | Arithmetic Doctrine v1.3 falsification & proofs | `IMPLEMENTED`, `FORMALLY_VERIFIED`, `INDEPENDENTLY_REPLAYED` | `tests/om3/gate_m0.sh` | `m0_falsify.om` 8/8, `DoctrineV13M0.lean` 25/25, `DISC-20261213-011` |
| M1 | Unified native Witness arithmetic & `OMWN01`/`OMWD01` | `IMPLEMENTED`, `FORMALLY_VERIFIED`, `INDEPENDENTLY_REPLAYED` | `tests/om3/gate_m1.sh` | `witness.om` 7/7, `rns_bigint.om`, `WitnessV13.lean` 27/27, Loom W2 bit-exact `OMWN01` |
| M2 | OM-2 mathematical proof independence (`OMEV01`) | `IMPLEMENTED`, `FORMALLY_VERIFIED`, `INDEPENDENTLY_REPLAYED` | `tests/om3/gate_m2.sh` | 18 native Witness theorems verified by unforked `omega-evidentia` (zero Lean in path) + Lean oracle 24/24 |
| M3 | OM-3 observation-directed compiler & `OM3C01` | `IMPLEMENTED`, `FORMALLY_VERIFIED`, `INDEPENDENTLY_REPLAYED` | `tests/om3/gate_m3.sh` | `om3c.om` 3.09x speedup (20k inputs), `365/365/729` vs `730/728` trap 75, `MobiusZetaBounds.lean` 19/19 |
| M4 | Discrete exterior Witness calculus (Case 270) | `IMPLEMENTED`, `FORMALLY_VERIFIED`, `INDEPENDENTLY_REPLAYED` | `tests/om3/gate_m4.sh` | `dec_witness.om` 11/11 Case 270 numbers + 8 6D masks, `Case270Calculus.lean` 12/12 |
| M5 | OM-4 capability language & `OM4C01` verifier | `IMPLEMENTED`, `FORMALLY_VERIFIED`, `INDEPENDENTLY_REPLAYED` | `tests/om4/gate_m5.sh` | `spec/omegese-om4.md`, `cap_check.om`, `cap_exec.om`, `Om4CapabilityLaw.lean` 16/16 |
| M6 | First portable capability (`bool_dist`) across 4 realizations | `IMPLEMENTED`, `FORMALLY_VERIFIED`, `INDEPENDENTLY_REPLAYED` | `tests/om4/gate_m6.sh` | `cap_bool_dist.om`, `rtl/bool_dist_cap.v` (`RTL_SIM`), isolated `OM4C01` reconstruction, `BoolDistPortable.lean` 15/15 |
| M7 | Engineered intelligence, Cortex extraction & Neuralese | `IMPLEMENTED`, `FORMALLY_VERIFIED`, `INDEPENDENTLY_REPLAYED` | `tests/om4/gate_m7.sh` | `cortex_extract.om`, `neuralese_bench.om`, `EngineeredIntelM7.lean` 10/10, Loom M13 cross-repo `OM4C01` |
| M8 | Three-way reproduction (Spark/Mac/RTL/Cost Selector) | `IMPLEMENTED`, `FORMALLY_VERIFIED`, `INDEPENDENTLY_REPLAYED`, `HARDWARE_QUALIFIED` (Spark + Mac CPUs), `NOT_RUN` (GB10 GPU / Fabricated ASIC) | `tests/om3/gate_m8.sh` | 9/9 Spark ELFs `< 64 KiB`, live SSH Mac ARM64 3/3 bit-exact wire parity (`OMWN01`/`OM3C01`/`OM4C01`), `witness_core.v` 3,145 cells (`RTL_SIM_AND_OPEN_SYNTH`), `ThreeWayReproM8.lean` 14/14, GB10 `NOT_RUN` (`PID 198589`, `XID_DELTA=0`) |
| M9 | Closed-loop self-improvement & Mind4D federation | `IMPLEMENTED`, `FORMALLY_VERIFIED`, `INDEPENDENTLY_REPLAYED` | `tests/om4/gate_m9.sh` | `external_breaker.om` + `self_improve_loop.om` (1.21x -> 11.75x bit-exact over 20k runs, 2 preserved failures), `SelfImproveM9.lean` 12/12, `om3_om4_program_shards.tsv` |

## Bounded List of Remaining Open Research Questions

1. **Physical GB10 SM121 GPU Qualification (`M8 Way 2C`):** Schedule a clean single-boot VFIO window (when external `PID 198589` is safely unloaded with `gsp_unload_ok`) to execute the Pure-OM-2 SM121 Witness microkernel on physical GB10 silicon and verify bit-exact `OMWN01`/`OM4C01` wire parity with `XID_DELTA=0`.
2. **Physical FPGA Bitstream & ASIC Place-and-Route (`M8 Way 2D`):** Synthesize `rtl/witness_core.v` (currently 3,145 generic Yosys cells under `RTL_SIM_AND_OPEN_SYNTH`) through open place-and-route (`nextpnr` / OpenLane) and qualify real timing closure on physical FPGA/silicon hardware.
3. **Unencapsulated External Volume (`R_trunc=1`):** Bring `paper:ym-volume-25136494` (`doi:10.5281/zenodo.25136494`) under full local `OMSC01` encapsulation and resolve the two empirical Crystallization Queue regressions (`01_physics_ym_council7_w025`, `02_math_nt_primary_w025`).
4. **Automated Multi-Cycle Discovery Beyond Cycle 2:** Generalize `self_improve_loop.om` from 2 hand-structured Cortex-derived algebraic rewrites to unbounded autonomous OM-4 capability synthesis gated by `external_breaker.om` and native `OMEV01` proof search.

## Reproduction Gate

```sh
timeout --kill-after=10s 120s sh tests/om4/gate_m9.sh
sh tests/om3/gate_all_m0_m9.sh
```
