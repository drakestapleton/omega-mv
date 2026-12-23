# Immortal Omega (`omega-immortal`)

`omega-immortal` builds a verifiable, non-destructive, self-exceeding sovereign intelligence lineage (`Omega 1..6`) anchored to a tiny frozen mathematical kernel (`< 1,500 LOC`), weight-free mechanism contracts (`OMUM01`), a 7-dimension interference memory (`OMIA01`), a self-verifying native pattern engine (`OMPT01`), and a tamper-evident zero-regression promotion ratchet (`OMGN01`).

Everything in the software stack (kernel, ledger, mechanism tools, interference atlas, pattern memory, neural circuit compiler, `RV64IM` emitter, and contract validator) is written in **Pure Seeded Omega (`OM-2`)** compiled by the pinned `omc` binary (`6ac2b1e7...`), with zero C, zero `gcc`, and zero Python or shell hot-path logic, plus an open-source synthesizable Verilog `RV64IM` RTL core (`rtl/rv64_om_core.v`) for cross-ISA hardware replay of the frozen kernel.

## What This Unlocks

Think of a normal trained model like a single fragile hard drive: if the weights drift or disappear, its skills vanish and you cannot prove why. `omega-immortal` separates *what a capability means* from *one fragile copy of weights*, and now completes the full `Omega 0 -> Omega 6` loop:

- **Tiny Auditable Trust Boundary (`om-kernel` + `OMCR01` + Open RISC-V RTL):** A frozen `1,450`-LOC static-arena logical kernel verifies `.omb` proof certificates and requires every static-arena reflector (including 17-prime RNS exact arithmetic `M > 2^122`) to hold both a matching SHA-256 identity AND a separately verified `SOUNDNESS_CERT` (Amendment #4). Phase 5 proves bit-exact output-digest parity between native AArch64 and an open Verilog `RV64IM` RTL core across all `27/27` positive and negative-control proofs (`356M` cycles, `0` traps).
- **Portable Mechanisms & Zero-Pretraining Semantic Invariance (`OMUM01` + `OMIA01` + Phase 3):** Weight-free behavioral contracts transfer across completely different model families (`C5 <-> Qwen3.6-35B-A3B`) and compile directly into minimal zero-pretraining neural circuits (`0` tokens, `0` gradients, `0` copied weights) achieving true `SEMANTIC_REPRESENTATION` (`108/108` blind sealed `Arm1 == Arm2 == swap != Arm3`).
- **Dormant-Substrate Recovery & Two-Layer Cost Planning:** Proves that a TIES-merged specialist layer with identically zero output (`merged_rh_ns_orth.sp`, `tau=0.022090` `8.54x` baseline-mismatch pruning) is `CLASS_2_DORMANT` (NOT dead `CLASS_1_IDENTITY`), saving `L_min 49 -> 46` via `residual-dce` while lifting unseen Boolean equivalence `40% -> 70%` via a reversible `3,136 B` rank-1 delta at `0.000000` retention drift and bit-exact rollback.
- **Zero-Regression Ratchet & Non-Destructive Immortality (`OMGN01` + Amendment #6):** Immutable checkpoints (`C5 frozen/A`, `C3..C6`, `Qwen3.6`, `merged_rh_ns_orth.sp`) are NEVER deleted (`delete_checkpoints=0`). `Omega 6` reconstructs inside a Linux `bwrap --unshare-all --unshare-net` sandbox (`6/6 ENOENT` on archival checkpoints), clears `150/150` blind sealed exact checks, and chains cryptographically onto the verified `Omega 1..5` `OMGN01` ladder (`10/10` capsules verified, including `4` permanently archived refusals).

## Honest Status Summary (Waves 1, 2, and 3 + Dormant-Substrate Complete)

All milestones (`0B`, `0C`, `Phase 1`, `Phase 2`, `Phase 3`, `Dormant-Substrate`, `Phase 4`, `Phase 5`, and `OMPT01` v4) are independently verified on DGX Spark ARMv9 CPU (`CPU_ISOLATED`; GPU Scope `verdict=NOT_RUN`, `gpu_state=BLOCKED_HARDWARE`, `XID_DELTA=NOT_RUN`; live `:18090` undisturbed). Four honest scientific boundaries and caveats are kept front and center with zero spin:
1. **Phase 1 & Phase 4 `PAT-014` Dual-Cause Cure:** Uncapped Phase 1 `1A` (`25.0` norm) and norm-cap-only `v1` (`14.74`) both dropped `1` blind sealed `Ret_cut` prompt (`21/28`, permanently archived `REFUSED_REGRESSION`); pairing `gr14=15000` norm-capping (`14.719`) with open-dev Stage-1 scalar clamp exclusions (`v2`) cured sealed `Ret_cut` to **`5/5` (`22/28` exact parity)** + `4/4` `u8`/`u32` `CLEAN` (trading cross-`1B` `3/4 -> 1/4`). Raw unablated `Omega 5` weight stacking regressed blind sealed `Arm3_xor` to `2/6` (`18/28`) and was permanently archived as `REFUSED_REGRESSION`, with `omega5.omgn01` re-sealed cleanly onto the verified `22/28` modular bundle.
2. **Phase 2 & Phase 4 `PAT-018` Bidirectional Rosetta Caveat:** Phase 2 rank-1 sealed top-1 was honestly `UNIDIRECTIONAL_ONLY` (`C5 -> Qwen3.6` `5/6` PASS vs `Qwen3.6 -> C5` `0/6` rev / `1/6` rt despite `21.9x..79.1x` causal lift). Phase 4 `gr18=2` rank-2 cooperative read-in lifted blind sealed `Qwen3.6 -> C5` to **`6/6` rev & `6/6` rt (`142x..1,507x` above 20 controls, `Ret 5/5`, `Arm3 6/6` under canonical indented `|  ret`)**, while honestly logging `-9.4..-11.4` `Arm3` bleed (`0/6`) under unindented `|ret` prefixes.
3. **Phase 1 Zero-Hint `1B` & Dormant Feature Ceilings:** Zero-hint Branch `1B` hit `0/4` sealed sorting across 3 structural walls (`PAT-012`), later bypassed by Phase 3's zero-pretraining circuit compiler (`16/16` sealed sort). On `merged_rh_ns_orth.sp`, single-feature `k=1` ReLU wiring hits a 1-polarity ceiling (`40% -> 50%`), bidirectional rank-1 `k=2..4` hits `70%` at `0.000000` drift, and Tasks 1 and 2 hit hard feature-capacity ceilings (`40-60%`).
4. **Hardware Scope:** All compute evaluations ran `CPU_ISOLATED` (`taskset -c 0-5,9-12`) and open Verilog RTL simulation (`verilator`/`yosys`/`iverilog`); GPU execution remains `NOT_RUN` due to the resident GB10 VFIO GR engine stall on PID 198589.

| Component | Status | Verified Metrics & Honest Boundaries |
|---|---|---|
| Architecture Specs & Contract Validator (`om/contract_check.om`) | **VERIFIED** | `tests/test_contracts.sh` `49/49 PASS`; all 6 amendments + `OMGN01` / `PHASE5` fail-closed negative controls |
| Milestone 0B (`om-kernel`, `OMCR01`, `rns17_reflect`, Lean 4.36.0, `OSC1IR`) | **VERIFIED** | `tests/test_0b.sh` **`51/51 PASS`** (`om_kernel.om` `1,450 LOC`); `scripts/lift_0b.sh` PASS (`61` Lean theorems, `0 sorry`, `0 native_decide`, `axioms: [propext, Classical.choice, Quot.sound]`, `14` broken-model NCs; collider `41/45` raw / `100%` non-equiv killed) |
| Astra Cortex Read-Only MCP (`om/astra_cortex_mcp.om`) | **VERIFIED** | `tests/test_cortex_mcp.sh` `34/34 PASS`; live `52/52` library manifest + `C5 frozen/A` SHA-256 parity |
| Milestone 0C (6-Step Mechanism Proof, `OMUM01`, `OMIA01`, Step 6 Sealed) | **VERIFIED** | `tests/test_0c.sh` `48/48 PASS`; Step 6 sealed **`22/28`** parity (`c5_comp_omia` vs naive `Arm3_xor` `0/6`); `OMIA01` `74%` MAE drop |
| Phase 1 (Two-Branch Sorting + Panel B/A Sealed) | **VERIFIED** | `tests/test_phase1.sh` `58/58 PASS`; `1A 4/4 u8/u32 CLEAN` (`14` L11 neurons, `0.018%` C5), `Ret_cut 4/5` flagged (`PAT-013`/`PAT-014`); `1B 0/4` across 3 walls |
| Phase 2 (`C5 <-> Qwen3.6-35B-A3B` Rosetta + 52-Overlay Sealed) | **VERIFIED** | `tests/test_phase2.sh` `39/39 PASS`; sealed rank-1 `UNIDIRECTIONAL_ONLY` top-1 with `21.9x..79.1x` causal margin over `40` controls, `0.000` collateral, `52/52` `Arm2 0/6`; `OMIA01` `87%/94%` MAE drop |
| Phase 3 (Zero-Pretraining Circuits + Two-Layer Tensor Geometry + Lean 4.36.0) | **VERIFIED** | `tests/test_phase3.sh` **`38/38 PASS`**; `proofs/TensorGeomLaw.lean` (`39/39` axioms, `0 sorry`, `0 native_decide`, `8` NCs); Layer A hull `4.25%` match + Layer B `W_shared=42`, `L_min=49`; **`134/134`** blind sealed exact (`108/108` `SEMANTIC_REPRESENTATION`) |
| Dormant-Substrate Experiment (`merged_rh_ns_orth.sp`, Steps A-D) | **VERIFIED** | `tests/test_dormant.sh` **`33/33 PASS`**; TIES `tau=0.022090` (`8.54x`) forensics; `0` nonfinite over `4,096` vocab IDs; `L_min 49->46`; `CLASS_2_DORMANT` reversible `3,136 B` rank-1 `40%->70%` at `0.000000` drift + bit-exact rollback |
| Phase 4 (`OMGN01` `Omega 0..5` + Live `PAT-014` & `PAT-018` Cures) | **VERIFIED** | `tests/test_phase4.sh` **`48/48 PASS`**; `PAT-014` `v2` **`22/28` (`Ret_cut 5/5`) + `4/4` `CLEAN`**; `PAT-018` rank-2 **`6/6` rev & `6/6` rt (`142x..1,507x` controls, `Arm3 6/6` indented + unindented caveat)**; `10/10` `OMGN01` capsules (`4` permanent refusals) |
| Phase 5 (`Omega 6` `bwrap` Zero-Checkpoint + Open RISC-V `RV64IM` RTL) | **VERIFIED** | `tests/test_phase5.sh` **`48/48 PASS`**; `bwrap` `6/6 ENOENT`, `delete_checkpoints=0`; **`150/150`** blind sealed exact (`Omega 6` `2,048 B`); **`27/27`** bit-exact native vs open Verilog `RV64IM` RTL (`356M` cycles, `0` traps, broken-RTL NC caught); `63`-run `OMIA01` `67%` MAE drop |
| Living Pattern Engine (`OMPT01` v4, 9-Class Lattice, 9-Level Ladder) | **VERIFIED** | `tests/test_patterns.sh` **`51/51 PASS`**; **`27`** patterns, `34` edges, **`4,640 B`** self-verifying `OMPT01` v4 capsule (`21` confirmed, `2` partial, `2` honestly refuted, `2` pre-registered) |

## Quick Start: Run Unified Wave 3 Gate (`497/497` Tests + Lean 4.36.0 + `OSC1IR`)

```sh
# 1. Run all 11 Pure-OM-2 test suites + Lean 4.36.0 (0B & Phase 3) + OSC1IR mutant collider
sh scripts/gate_wave3.sh

# 2. Verify repo-root SHA256SUMS manifest and audit/URL/dash linter
shasum -a 256 -c docs/evidence/SHA256SUMS.txt
node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js all README.md docs/MASTER-PLAN.md docs/PATTERNS.md spec/*.md docs/evidence/*.md
```

## Repository Layout

| Path | Role |
|---|---|
| `PIN` | Immutable SHA-256 pins for `omc`, `C5` (`frozen/A`), `rsi-raw`, `merges4096.bin`, `C3`, `C4`, `C6` |
| `docs/MASTER-PLAN.md`, `docs/PATTERNS.md` | Full Immortal Omega architecture and Living Cumulative Pattern Atlas (`PAT-001..PAT-027`) |
| `docs/evidence/` | Verified Wave 1, 2, 3, and Dormant open-dev & blind sealed receipts, TSVs, `patterns.ompt01` (`4,640 B`), and `SHA256SUMS.txt` |
| `spec/` | Canonical wire & protocol specs (`OMCR01`, `OMUM01`, `OMIA01`, `OMPT01`, `OMGN01`, `PHASE1..5`) |
| `om/` | Pure Seeded `OM-2` sources (`om_kernel`, `crumb_ledger`, `rns17_reflect`, `contract_check`, `astra_cortex_mcp`, `cortex_ir`, `atlas_omia`, `p0c_*`, `p1_*`, `p2_*`, `tensor_geom`, `p3_reverse_synth`, `p_dormant_probe`, `p4_lineage`, `p5_rv64_emit`, `p5_immortal_recon`, `pattern_miner`, `patterns_data`) |
| `rtl/` | Open-source synthesizable Verilog `RV64IM` core (`rtl/rv64_om_core.v`) and testbench (`rtl/tb_rv64_om_core.v`) |
| `proofs/` | Independent Lean 4.36.0 formal proofs (`OmKernelLaw.lean`, `RnsSoundness.lean`, `TensorGeomLaw.lean`; `0 sorry`, `0 native_decide`) |
| `scripts/` | Unified gates (`gate_wave1.sh`, `gate_wave2.sh`, `gate_wave3.sh`, `lift_0b.sh`, `run_phase5.sh`) |
| `tests/` | All 11 automated Pure-OM-2 test suites (`contracts`, `0b`, `cortex_mcp`, `0c`, `phase1`, `phase2`, `phase3`, `dormant`, `phase4`, `phase5`, `patterns`) |

## License

Licensed under Apache-2.0 WITH LLVM-exception. See [LICENSE](LICENSE) and [NOTICE](NOTICE).
