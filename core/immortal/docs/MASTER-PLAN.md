# Immortal Omega: Master Architecture Plan (`omega-immortal`)

## What This Unlocks

Most modern AI models are fragile binary blobs: if you lose the checkpoint weights, or if a fine-tune quietly breaks an earlier skill, you start over from scratch and cannot prove what changed. **Immortal Omega** flips that architecture upside down.

Think of it like the difference between a handwritten recipe scribbled on one fragile piece of paper versus an audited engineering blueprint, a parts library, a failure log, and a tiny pocket-sized verifier that can check every calculation from first principles. Even if the original factory is locked away in a vault and never touched again, the system can reconstruct every verified capability from its compact formal contracts, prove it lost zero prior skills, build a stronger successor, and replay its own mathematical trust base bit-for-bit on open-source RISC-V hardware.

Everything in this repository is built in **Pure Seeded Omega (`OM-2`)** compiled by the pinned `omc` binary (`6ac2b1e7...`) with zero C, zero `gcc`, and zero Python or shell hot-path logic.

---

## Honest Current Status (Wave 1 Snapshot)

Nothing in Phases 1 through 5 has been run yet, and Wave 1 sibling tracks (`0B` kernel/proofs and `0C` 6-step mechanism experiments) are being assembled and independently audited by `@verifier`.

| Track / Milestone | Scope | Current Status | Verification Basis |
|---|---|---|---|
| **Architecture Specs & Contract Validator** | `spec/PHASE1_SORT.md`, `PHASE2_ROSETTA.md`, `PHASE3_SYNTH.md`, `OMGN01.md`, `PHASE5_IMMORTAL.md`, `om/contract_check.om`, `tests/test_contracts.sh` | **IMPLEMENTED & VERIFIED** (pending `@verifier` audit) | `omega-inspector --strict CLEAN`, pinned `omc` ELF build, 49/49 positive + negative controls PASS, live `C5_FROZEN_A` SHA-256 verified |
| **Milestone 0B (Trust Base & Formal Proofs)** | Frozen `om/om_kernel.om` (`< 1,500 LOC`), `om/crumb_ledger.om` (`OMCR01`), `om/rns17_reflect.om` (`M > 2^122`), `proofs/OmKernelLaw.lean`, `proofs/RnsSoundness.lean` | **IN_PROGRESS** (owned by `@kernel-author` & `@kernel-prover`) | Pending `tests/test_0b.sh`, Lean 4 proof gate (`sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Classical.choice, Quot.sound]`, `broken_model_controls` refuted), and `@verifier` audit |
| **Milestone 0C (6-Step Mechanism Proof & Atlas)** | `OMUM01` IR, `OMIA01` 7-dimension atlas, 6-step extract/ablate/reconstruct/compose/transfer + 3-arm Meaning-vs-Operator probe (`M1 mask_outer_and`, `M2 array_count`) | **IN_PROGRESS** (owned by `@cortex-0c` & `@verifier`) | Pending Steps 1-5 dev execution + Step 6 sealed unseen generalization by `@verifier` |
| **Phase 1 (Two-Branch Sorting Synthesis)** | Branch `1A_GUIDED` vs isolated Branch `1B_INDEPENDENT` sorting synthesis (`spec/PHASE1_SORT.md`) | **NOT_RUN** | Contract schema & anti-leakage validator verified; synthesis runs start after Wave 1 closes |
| **Phase 2 (Bidirectional Causal Rosetta Stone)** | `Omega C5 <-> Qwen3.6` transfer over `OMUM01` (`spec/PHASE2_ROSETTA.md`); GPU status `verdict=NOT_RUN` | **NOT_RUN** | Contract & causal control gates defined; never touches live `:18091` |
| **Phase 3 (Reverse Design)** | Zero-pretraining minimal Pure-OM-2 neural circuits + `om-kernel` `.omb` proofs (`spec/PHASE3_SYNTH.md`) | **NOT_RUN** | Contract & negative controls defined |
| **Phase 4 (Cumulative Generations `Omega 1..5`)** | Monotonic zero-regression promotion chain over 256-byte `OMGN01` capsules (`spec/OMGN01.md`) | **NOT_RUN** | Binary packer/verifier + negative controls verified; generation runs start after Wave 1 |
| **Phase 5 (Immortal Omega `Omega 6`)** | Non-destructive isolated zero-checkpoint reconstruction + open RISC-V RTL replay (`spec/PHASE5_IMMORTAL.md`) | **NOT_RUN** | Isolation validator & non-destructive lock verified; final milestone after `Omega 1..5` |

---

## All Six Non-Negotiable Amendments

Every specification, binary capsule, and automated check in this repository enforces all six user amendments mechanically:

| Amendment | Plain-English Guarantee | Mechanical Enforcement |
|---|---|---|
| **#1: Immutable Parent PIN** | Anchor checkpoint `C5` (`frozen/A`) and all pinned tools (`omc`, `rsi-raw`, `merges4096.bin`, `C3`, `C4`, `C6`) are strictly read-only and never modified. | `PIN` + `build/contract-check verify-pin` verifies exact FIPS 180-4 SHA-256 before and after every run (`C5` = `063aa237...`). |
| **#2: Independent Sealed Custody** | Unseen evaluation prompts, masks, variable swaps, and sorting arrays live in an exclusive `@verifier` directory (`chmod 700` / `chmod 400`). Builders never see test answers. | Separate custody in `/home/drakestapleton/work/omega-immortal-sealed/`; `check-phase1` rejects `sealed_custody_isolated=0` or any path leak; `@verifier` rejects misgraded answers and truncated verdict files. |
| **#3: Strict Phase 1 Branch Split** | Guided synthesis (algorithmic hints allowed) and independent synthesis (pure mathematical sortedness + permutation spec only, zero hints, zero examples, zero gradients) are never mixed. | `spec/PHASE1_SORT.md` + `build/contract-check check-phase1` hard-rejects 28 algorithmic/gradient/example leakage tokens on `1B_INDEPENDENT`. |
| **#4: Reflector Soundness + 17-Prime RNS Bridge** | A bytecode hash only proves *which* reflector ran, never *that it is mathematically sound*. Exact RNS math must prove zero wraparound and bound IEEE-754 float error. | `OMCR01` + `om-kernel` `REFLECT_STATIC_VM` refuses any reflector lacking a verified `SOUNDNESS_CERT`; `OMGN01` requires `FLAG_REFLECTOR_SOUNDNESS_CERT` (`0x02`); `rns17_reflect.om` + `RnsSoundness.lean` prove `M > 2^122` range dominance and float error enclosure. |
| **#5: Explicit 7-Dimension Interference Atlas (`OMIA01`)** | Every intervention (success, partial, null, or failure) is permanently recorded across all 7 interference dimensions, and the atlas must measurably improve its interference predictions over time. | `OMIA01` binary ledger logs all 7 dimensions (`positive_reinforcement`, `destructive_interference`, `shared_mechanisms`, `redundant_representations`, `context_dependent_activation`, `causal_dependencies`, `recoverability`); `OMGN01` refuses both promotions and refusal records that omit `OMIA01` recording (`0x08`). |
| **#6: Non-Destructive Isolated Reconstruction** | We NEVER delete immutable checkpoints. Phase 5 keeps originals safely archived outside a zero-checkpoint sandbox while proving full retention, a stronger successor, and bit-exact open RISC-V RTL replay. | `spec/PHASE5_IMMORTAL.md` + `build/contract-check check-phase5` + `check-omgn01` hard-reject `delete_checkpoints=1`, flag bit `0x20`, destructive shell tokens (`rm -rf`, `unlink`, `shred`), and `sandbox_checkpoint_access=1`. |

---

## Core Architecture Layers

```text
+-------------------------------------------------------------------------+
| Layer 4: Cumulative Lineage & Immortality (OMGN01, Phase 1-5 Contracts) |
|   - Omega 1..6 monotonic 256-byte SHA-256 promotion ratchet             |
|   - Phase 1A/1B split, Phase 2 Rosetta, Phase 3 Reverse Design, Phase 5 |
|   - Enforced by Pure-OM-2 om/contract_check.om                          |
+-------------------------------------------------------------------------+
                                    |
                                    v
+-------------------------------------------------------------------------+
| Layer 3: Universal Mechanism IR & Cumulative Atlas (OMUM01 + OMIA01)    |
|   - Weight-free behavioral equivalence IDs (4-point Boolean fingerprint)|
|   - Concrete distinguishing_witness (e.g., F^G = a & ~m)                |
|   - 3-way Meaning vs Outermost-Operator vs Surface-Syntax factorial gate|
|   - Rebuilt-neuron (in_vec, out_vec) CXNEUR01 bindings (C5 N1229/C3 3612)|
|   - 7-dimension online-learning interference atlas (all outcomes logged)|
+-------------------------------------------------------------------------+
                                    |
                                    v
+-------------------------------------------------------------------------+
| Layer 2: Frozen Trust Base & Crumb Ledger (om-kernel + OMCR01 + RNS17)  |
|   - < 1,500 LOC Pure-OM-2 HOL/MM0 kernel, static arenas, 0 heap, 0 GC   |
|   - REFLECT_STATIC_VM requires SHA-256 + OMCR01 SOUNDNESS_CERT          |
|   - 17-prime RNS exact near-tie margin reflector (M > 2^122)            |
|   - Signed REFUSAL_TUPLE permanent failure memory                       |
+-------------------------------------------------------------------------+
                                    |
                                    v
+-------------------------------------------------------------------------+
| Layer 1: Independent Formal Proofs & Pinned Silicon Substrate           |
|   - Lean 4 proofs (OmKernelLaw.lean, RnsSoundness.lean; 0 sorry,        |
|     0 native_decide, standard axioms, broken_model_controls refuted)    |
|   - Pinned omc (6ac2b1e7...) & read-only immutable C5 (063aa237...)     |
|   - Open RISC-V RTL replay target for Phase 5 bit-exact kernel parity   |
+-------------------------------------------------------------------------+
```

---

## Semantic-Equivalence & Meaning-vs-Operator Discrimination Anchor

Live read-only verification in `wsp-bind-64/cell/library/` (32-file manifest) anchors the semantic layer of Milestones 0C through Phase 5:

1. **Behavioral-Equivalence Identity:** Distinct implementations of the same pointwise Boolean function (such as `(a XOR b) AND 623` and `(a AND 623) XOR (b AND 623)`) share one canonical `OMUM01` semantic ID via the 4-point Boolean fingerprint (valid across all `2^128` input pairs for 2-variable pointwise Boolean grammar; explicitly excludes `+`, shifts, and `*`).
2. **Concrete Distinguishing Witness:** Near-neighbor rivals such as `a XOR (b AND 623)` are separated automatically by a concrete counterexample satisfying `F ^ G = a & ~m != 0`.
3. **Physical Rebuilt-Neuron Bindings (`CXNEUR01`):** Meaning records bind directly to exact incoming expansion (`side 0` / `in_vec`) and outgoing contraction (`side 1` / `out_vec`) weights, anchored to verified read-only checkpoints: Omega `C5` rebuilt Neuron `1229` (`2,048` weights / `131,072` catalogued bits / `58,140` changed bits) and Omega `C3` rebuilt Neuron `3612` (`2,048` weights / `131,072` catalogued bits / `58,302` changed bits).
4. **3-Way Meaning-vs-Operator-vs-Syntax Gate:** Milestones 0C, Phase 2, and Phase 5 run a 3-arm factorial probe across unseen masks `m`, swapped variables `(b, a)`, and equivalent phrasings:
   - Arm 1: `(a XOR b) AND m` (Meaning A, Outermost `AND`)
   - Arm 2: `(a AND m) XOR (b AND m)` (Meaning A, Outermost `XOR`)
   - Arm 3: `a XOR (b AND m)` (Meaning B, Outermost `XOR`)
   - Results are classified honestly into `semantic_representation` (`Arm1 ~ Arm2 != Arm3`), `outermost_operator_circuit` (`Arm2 ~ Arm3 != Arm1`), `surface_syntax_sensitivity`, or `distributed_circuit_factorization` and logged in `OMIA01`. An operator-spelling circuit is never overstated as abstract meaning transfer.

---

## Execution Order & Single-Milestone Finish Rules

Each milestone closes completely (code, tests, negative controls, independent `@verifier` audit, receipt lint, SHA-256 manifest, commit, Interplane-first landing, GitHub sync) before the next wave begins:

1. **Wave 1 (Active):** Milestone 0B (`om-kernel`, `OMCR01`, `rns17_reflect`, Lean 4 proofs) + Milestone 0C (6-step mechanism proof, 3-arm Meaning-vs-Operator probe, `OMUM01`, `OMIA01`) + Phase 1-5 Contracts & Pure-OM-2 `contract_check.om`.
2. **Wave 2 (`NOT_RUN`):** Phase 1 Sorting Synthesis across isolated Branches `1A_GUIDED` and `1B_INDEPENDENT` -> `Omega 2` promotion capsule.
3. **Wave 3 (`NOT_RUN`):** Phase 2 Bidirectional Causal Rosetta Stone (`C5 <-> Qwen3.6` on isolated read-only weight deltas, never touching live `:18091`) -> `Omega 3` promotion capsule.
4. **Wave 4 (`NOT_RUN`):** Phase 3 Reverse Design (zero-pretraining minimal Pure-OM-2 neural circuits + `om-kernel` `.omb` proofs) + multi-mechanism `OMIA01`-guided composition -> `Omega 4` and `Omega 5` promotion capsules.
5. **Wave 5 (`NOT_RUN`):** Phase 5 Immortal Omega (`Omega 6`) inside a non-destructive, zero-checkpoint isolated sandbox with bit-exact open RISC-V RTL replay of frozen `om-kernel`.

---

## Specification & Verification Index

| Document / Tool | Purpose |
|---|---|
| [`PIN`](../PIN) | Canonical SHA-256 pins for `omc`, `C5` (`frozen/A`), `rsi-raw`, `merges4096.bin`, `C3`, `C4`, `C6` |
| [`spec/OMCR01.md`](../spec/OMCR01.md) | 288-byte `.omb` certificate & `.oml` crumb ledger format + Amendment #4 `SOUNDNESS_CERT` rule |
| [`spec/OMUM01.md`](../spec/OMUM01.md) | Weight-free Universal Mechanism IR + 4-point fingerprint + `distinguishing_witness` + `CXNEUR01` binding |
| [`spec/OMIA01.md`](../spec/OMIA01.md) | 7-dimension Explicit Cumulative Interference Atlas + online interference predictor (Amendment #5) |
| [`spec/PHASE1_SORT.md`](../spec/PHASE1_SORT.md) | Phase 1 isolated Branch `1A_GUIDED` vs `1B_INDEPENDENT` sorting synthesis contract (Amendment #3) |
| [`spec/PHASE2_ROSETTA.md`](../spec/PHASE2_ROSETTA.md) | Phase 2 bidirectional `C5 <-> Qwen3.6` causal Rosetta Stone + controls + 3-arm Meaning-vs-Operator gate |
| [`spec/PHASE3_SYNTH.md`](../spec/PHASE3_SYNTH.md) | Phase 3 reverse-designed zero-pretraining Pure-OM-2 neural circuits + `.omb` soundness proofs |
| [`spec/OMGN01.md`](../spec/OMGN01.md) | 256-byte monotonic `Omega 1..6` promotion capsule + permanent refusal rules |
| [`spec/PHASE5_IMMORTAL.md`](../spec/PHASE5_IMMORTAL.md) | Phase 5 non-destructive isolated reconstruction + open RISC-V RTL replay (Amendment #6) |
| [`om/contract_check.om`](../om/contract_check.om) | Pure Seeded OM-2 executable contract validator (`sha256`, `verify-pin`, `pack-omgn01`, `check-omgn01`, `check-phase1`, `check-phase5`) |
| [`tests/test_contracts.sh`](../tests/test_contracts.sh) | Positive + negative-control contract test suite (49 checks) |
