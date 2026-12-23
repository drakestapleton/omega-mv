# Phase 2 Specification: Bidirectional Causal Rosetta Stone (`Omega C5 <-> Qwen3.6`)

**Status:** Contract `SPEC_DEFINED`; Phase 2 execution `NOT_RUN` (gated on Milestone 0C + Milestone 1 closure; live GPU status `verdict=NOT_RUN`).
**Owner Gate:** `OMUM01` Universal Mechanism IR + `OMIA01` 7-Dimension Atlas + sealed control suites held by `@verifier`.

## What This Unlocks

Phase 2 tests whether mechanisms extracted into `OMUM01` are portable, architecture-independent computational structures rather than private weight quirks of a single checkpoint. By translating mechanisms bidirectionally between immutable Omega `C5` (`frozen/A`) and `Qwen3.6` (`q36-35b`) through the shared `OMUM01` intermediate representation, Phase 2 establishes a causal Rosetta Stone between two completely distinct model architectures.

No transfer claim is accepted on correlation, cosine similarity, or probe accuracy alone. Every claim is gated behind **causal ablation parity** and **bidirectional interventions that beat both magnitude-matched random controls and channel/layer-shuffled controls** on `@verifier`'s sealed panels.

---

## 1. Strict Live-Service & Immutable Weight Isolation (Amendment #1)

Phase 2 operates under a non-negotiable hardware and data isolation boundary:

1. **NEVER touch live serving endpoints:** Phase 2 processes MUST NOT pause, mutate, inject weights into, or interfere with live `q36-serve` on `127.0.0.1:18091` or `omega-router` on `127.0.0.1:18090`.
2. **Read-only immutable sources:**
   - Immutable `C5` (`frozen/A`): `/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/wsp-astra-63/frozen/A`, pinned SHA-256 `063aa2377d560295fb59226ab4373ede85e0ab01c269b3e893edd1c8705d6ed1`.
   - `Qwen3.6` weights: accessed strictly read-only from pinned checkpoint shards, never modified in place.
   - Full SHA-256 of immutable `C5` and pinned `Qwen3.6` shard manifests MUST be verified BEFORE and AFTER every Phase 2 run.
3. **Isolated read-only weight-delta overlays:** Every causal intervention (`ablate`, `project`, `compose`, `random_ctrl`, `shuffled_ctrl`) applies strictly as an explicit additive/masking weight-delta file inside `/home/drakestapleton/work/omega-immortal-runs/phase2/`, leaving base checkpoints untouched on disk.
4. **Zero sealed leakage (Amendment #2):** All mechanism discovery, basis alignment, and delta calibration run strictly on open development prompts. Final causal transfer and control comparisons execute exclusively on sealed evaluation panels held by `@verifier` under `/home/drakestapleton/work/omega-immortal-sealed/`.
5. **GPU execution discipline:** Any future GB10 execution of Phase 2 MUST coordinate via `~/handoffs/BOARD.md` (`CLAIM` before run, `RELEASE` immediately after, confirming `:18091` health after window close) and emit a receipt complying with the 2026-11-28 audit standard (full-workload GPU scope label with explicit `workload_kind`, `payload_bytes > 512`, `layers`, `tokens`, and fail-closed zero XID delta telemetry, or honest `FAIL` / `NOT_RUN`). Current Phase 2 GPU state: `verdict=NOT_RUN`.

---

## 2. Bidirectional Translation Protocol over `OMUM01`

`OMUM01` serves as the architecture-neutral hub. Neither model's raw weight tensor is copied directly into the other.

### 2.1 Forward Direction (`C5 -> OMUM01 -> Qwen3.6`)

1. **Extract from `C5`:** Capture mechanism `M` from read-only `C5` into a canonical binary `OMUM01` contract (feature topology, input/output semantic contract, causal hook sites, activation bounds, and selective ablation signature).
2. **Verify source ablation on `C5`:** Confirm that ablating `M` via an isolated delta on `C5` drops target capability on open dev prompts while leaving untouched retention controls intact.
3. **Project onto `Qwen3.6` delta overlay:** Map `OMUM01` contract `M` into an isolated read-only weight-delta overlay `Delta_Q(M)` targeting the aligned functional subspace of `Qwen3.6` (zero changes to live `:18091`).
4. **Evaluate on sealed panels (`@verifier`):** Run `Qwen3.6 + Delta_Q(M)` against baseline `Qwen3.6`, ablated `Qwen3.6`, and both randomized negative controls.

### 2.2 Reverse Direction (`Qwen3.6 -> OMUM01 -> C5`)

1. **Extract from `Qwen3.6`:** Capture mechanism `M'` from an isolated read-only `Qwen3.6` copy into canonical `OMUM01`.
2. **Verify source ablation on `Qwen3.6`:** Confirm targeted behavioral drop on `Qwen3.6` with preserved retention on untouched control prompts.
3. **Project onto `C5` delta overlay:** Map `OMUM01` contract `M'` into an isolated weight-delta overlay `Delta_C(M')` applied to a working copy of `C5` under `/home/drakestapleton/work/omega-immortal-runs/phase2/`.
4. **Evaluate on sealed panels (`@verifier`):** Run `C5 + Delta_C(M')` against baseline `C5`, ablated `C5`, and both randomized negative controls.

### 2.3 Round-Trip Consistency (`C5 -> OMUM01 -> Qwen3.6 -> OMUM01' -> C5'`)

To prove the Rosetta mapping is genuinely bidirectional rather than one-way overfitting, re-extract `OMUM01'` from `Qwen3.6 + Delta_Q(M)` and project back to `C5'`. `C5'` MUST recover the target mechanism's sealed behavior within declared tolerance `epsilon_rt`, while corrupting `OMUM01'` (1-bit or scrambled hook contract) MUST fail the round-trip check.

### 2.4 Semantic-Equivalence ID, Distinguishing Witness & `CXNEUR01` Weight-Binding Alignment

To guarantee interoperability with the live Cortex meaning-record lineage (`wsp-bind-64/cell/library/`, 32-file manifest, read-only):

1. **Behavioral-Equivalence Semantic ID & 4-Point Boolean Fingerprint:** Distinct implementations of the same mathematical mechanism (for example, `(a XOR b) AND 623` and `(a AND 623) XOR (b AND 623)`) receive an identical canonical `OMUM01` semantic ID while retaining separate physical-implementation, model-checkpoint, and evidence hashes. The 4-point Boolean semantic fingerprint covers 2-variable pointwise Boolean grammars across all `2^128` input pairs and explicitly excludes arithmetic addition (`+`), shifts, and multiplication (`*`).
2. **Mandatory `distinguishing_witness`:** Every mapped Rosetta mechanism MUST carry a concrete `distinguishing_witness` counterexample input separating the target mechanism from its closest competing near-neighbor (for example, separating Meaning A `(a XOR b) AND m` from Meaning B `a XOR (b AND m)` via the exact difference `F ^ G = a & ~m`). Both `C5` and `Qwen3.6` interventions MUST match target semantics on the witness input and reject near-neighbor drift.
3. **Direct Rebuilt-Neuron `(in_vec, out_vec)` Binding (`CXNEUR01` Lineage):** Every isolated read-only weight-delta overlay binds directly to the exact incoming expansion (`side 0` / `in_vec`) and outgoing contraction (`side 1` / `out_vec`) parameters of each targeted or rebuilt unit, anchored by 4 ordered SHA-256 digests (`patch_sha256`, `intact_sha256`, `damaged_sha256`, `resulting_sha256`). Verified read-only anchor bindings on disk: Omega `C5` rebuilt Neuron `1229` (`2,048` weights / `131,072` catalogued bits / `58,140` changed bits) and Omega `C3` rebuilt Neuron `3612` (`2,048` weights / `131,072` catalogued bits / `58,302` changed bits).
4. **Mandatory 3-Way Meaning-vs-Operator-vs-Syntax Discrimination Gate:** Before claiming that any mapped circuit transfers mathematical meaning rather than superficial output spelling, BOTH `C5` and `Qwen3.6` MUST execute the 3-arm factorial probe across unseen masks `m`, swapped variables `(b, a)`, and equivalent phrasings held by `@verifier`:
   - **Arm 1:** `(a XOR b) AND m` (Meaning A, Outermost `AND`)
   - **Arm 2:** `(a AND m) XOR (b AND m)` (Meaning A, Outermost `XOR`)
   - **Arm 3:** `a XOR (b AND m)` (Meaning B, Outermost `XOR`)
   - **Honest 4-Way Classification (logged into `OMIA01`):**
     - `Arm1 ~ Arm2 != Arm3` -> **Semantic Representation** (tracks mathematical meaning across outermost-operator change)
     - `Arm2 ~ Arm3 != Arm1` -> **Outermost-Operator / Spelling Circuit** (tracks emitted operator syntax; CANNOT be claimed as semantic meaning transfer)
     - Shifts across equivalent phrasings within the same arm -> **Surface Syntax Sensitivity**
     - Separation across layer depth -> **Distributed Circuit Factorization**
   - Null and operator-only findings MUST be published honestly and logged into `OMIA01`.
5. **Fail-Closed Verdict Hygiene:** `@verifier` runs explicit negative controls rejecting deliberately misgraded answers, truncated verdict files, mismatched parent checkpoints, and overlapping/non-disjoint row edits before admitting any Rosetta transfer verdict.

---

## 3. Hard Causal Transfer Acceptance Gates

A Phase 2 Rosetta Stone claim is **REFUSED** (`PASS` disallowed) unless ALL FIVE gates hold simultaneously on `@verifier`'s sealed panels:

| Gate | Requirement | Negative Control / Failure Criterion |
|---|---|---|
| **G1: Causal Ablation Parity** | Targeted ablation drops the intended mechanism by `>= tau_target` in BOTH `C5` and `Qwen3.6` while untouched retention panels stay within `<= epsilon_collateral` drop. | Fails if ablation is non-selective (breaks unrelated capabilities) or fails to move target output. |
| **G2: Magnitude-Matched Random Control** | Over `K >= 10` deterministic seeds, generate random delta overlays matching exact per-layer L2 norm, L-inf bound, and sparsity mask of `Delta_Q(M)` / `Delta_C(M')`. The Rosetta intervention MUST strictly outperform `max(random_ctrl_1..K)` on target gain and selectivity. | Fails if random noise of identical norm reproduces comparable gain or steering. |
| **G3: Channel/Layer Shuffled Control** | Over `K >= 10` deterministic seeds, permute the exact weight-delta values across channels/neurons within the same layer footprint. The Rosetta intervention MUST strictly outperform `max(shuffled_ctrl_1..K)` on target gain and selectivity. | Fails if mere scalar rescaling or unaligned weight magnitude drives the observed effect. |
| **G4: Bidirectional Parity** | BOTH directions (`C5 -> Qwen3.6` AND `Qwen3.6 -> C5`) clear G1, G2, and G3, and round-trip consistency passes while corrupted round-trip fails. | One-directional transfer is reported honestly as `UNIDIRECTIONAL_ONLY`, never as Bidirectional Rosetta Stone `PASS`. |
| **G5: `OMIA01` 7-Dimension Disclosure (Amendment #5)** | Every Phase 2 intervention (success, partial, null, or failure) MUST be logged into `OMIA01` across all 7 dimensions: `positive_reinforcement`, `destructive_interference`, `shared_mechanisms`, `redundant_representations`, `context_dependent_activation`, `causal_dependencies`, `recoverability`. | Fails if negative controls, collateral regressions, or failed mappings are omitted from `OMIA01` or the receipt. |

---

## 4. Exact-Margin Verification Boundary (Amendment #4)

Whenever Phase 2 compares near-tie logits or activation margins between `C5` and `Qwen3.6`, exact margin decisions MUST route through the 17-prime RNS exact reflector (`om/rns17_reflect.om`, modulus `M > 2^122`) backed by a verified `SOUNDNESS_CERT` in `OMCR01` certifying both dynamic range dominance and IEEE-754 rounding error enclosure.

---

## 5. Relation to Cumulative Generation Promotion (`OMGN01`)

A verified Phase 2 bidirectional mechanism set feeds `Omega 3` promotion under `spec/OMGN01.md`. Failed or partial translations emit signed `REFUSAL_TUPLE` records in `OMCR01` plus `OMIA01` atlas entries so `Omega 4..6` inherit explicit cross-architecture interference maps.
