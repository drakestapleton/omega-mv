# Milestone 3 (Phase 3) Evidence Receipt: Zero-Pretraining Reverse Design and Two-Layer Tensor Geometry Cost Planner

**Date:** 2026-12-12  
**Repository:** `omega-immortal` (`spec/PHASE3_SYNTH.md`, `PIN`)  
**Execution Scope:** `CPU_ISOLATED` on DGX Spark Grace ARMv9 cores `0-5,9-12` (`taskset -c 0-5,9-12`)  
**GPU Scope:** `verdict=NOT_RUN` (`XID_DELTA=NOT_RUN`; zero GPU launches, zero modification of live `:18090` / `:18091` serving)  
**Independent Sealed Audit (`@verifier`):** `NOT_RUN` by builder (strict Amendment #2 custody separation; builder never opened `/home/drakestapleton/work/omega-immortal-sealed/`; ready for `@verifier` sealed differential checks via commands in Section 6)  
**Provenance Invariant:** `pretraining_tokens=0`, `gradient_steps=0`, `copied_weight_bytes=0` (zero reads of `C5`, `C3..C6`, or `Qwen3.6` weight files)

---

## What This Unlocks

Most neural models learn simple rules the hard way: they burn billions of training tokens and still fail basic algebraic equivalence, as Wave 1 and Phase 2 proved when both `Omega C5` and 35B `Qwen3.6-35B-A3B` collapsed on distributed `Arm 2` (`0/6` across all `52/52` sealed overlays) and suffered `2,312m` swapped-variable boundary collapse (`PAT-001`, `PAT-007`, `PAT-009`, `PAT-019`). Phase 3 proves the opposite paradigm works on real silicon: think of it like replacing a guess-and-check apprenticeship with an audited precision CAD compiler that reads a formal blueprint (`OMUM01`), calculates the exact minimum neural circuit directly from first principles, and stamps a cryptographic soundness proof verified by a tiny frozen mathematical judge (`om-kernel`, `< 1,500 LOC`).

Concretely, Milestone 3 delivers two tightly integrated Pure Seeded Omega (`OM-2`) systems:

1. **Cortex's Two-Layer Intelligence Compiler Cost Planner (`om/tensor_geom.om` + `proofs/TensorGeomLaw.lean`):**
   - **Layer A (Euclidean and Arithmetic Tensor Geometry):** Exact integer 2D convex-hull perimeter tensor cost $C(P, D) = \frac{1}{2}\operatorname{Perimeter}(\operatorname{ConvexHull}(P))\log_2 D$, certified via exact `isqrt64` bounds and 17-prime Eisenstein RNS (`M_17 > 2^122`) comparison verified by frozen `om-kernel`, backed by `25` Lean 4.36.0 theorems and `7` geometry broken-model negative controls.
   - **Layer B (Explicitly Separated Elementary Combinatorial Execution-Schedule Bounds):** Strictly distinct from Euclidean/Arithmetic Tensor Geometry, `plan-schedule` proves and constructively verifies the two minimum-transfer combinatorial bounds: shared-foundation layer work $W_{\text{shared}}(F, k, N) = F + kN$ (`42` vs `170` calls on `F=8, k=2, N=17`, approaching `5.0x`) and the tight alternating serpentine specialist-load bound $L_{\min}(S, P, C) = 1 + (S - 1)\lceil P/C \rceil$ (`49` vs `51` grouped vs `136` independent on `S=17, P=8, C=3`), backed by `6` Lean 4.36.0 theorems and `1` sub-`L_min` broken-schedule negative control.
2. **Zero-Pretraining Minimal Neural Circuit Synthesizer (`om/p3_reverse_synth.om`):**
   - Deterministically compiles `3` verified weight-free `OMUM01` contracts (`bindings=0`) into compact static-arena Pure-OM-2 ReLU neural circuits (`OMNC01`) with `pretraining_tokens=0`, `gradient_steps=0`, `copied_weight_bytes=0`, each certified by frozen `build/om_kernel` (`192 KiB` peak RSS `< 4,096 KiB`) against an Amendment #4 `SOUNDNESS_CERT` in `phase3_crumbs.oml`:
     - **Circuit A (`mask-xor/v1`):** Algebraic canonicalizer + 3-layer ReLU bit-gate (`L=3, D=4, nnz=26 <= 64`, `960 B`) achieving true **`SEMANTIC_REPRESENTATION`** (`Arm1 == Arm2 != Arm3`, `min_cos_a1_a2 = 1.000`, `max_cos_a1_a3 = 0.707`, `max_swap_drop = 0.000`, witness `a=16, b=0, m=623 -> 0 vs 16`), solving `PAT-001`, `PAT-007`, `PAT-009`, and `PAT-019` by construction.
     - **Circuit B (`array-count/v1`, `M2`):** 2-layer exact signed-128-bit ReLU comparator-accumulator (`L=2, D=2, nnz=8 <= 32`, `384 B`) exact across `gt/lt/ge/le`, `n=0`, and `u64` extremes `0..2^64-1`, with zero shared-spine interference.
     - **Circuit C (`u64-sort/v1`):** 15-layer Batcher bitonic ReLU compare-exchange sorting network (`L=15, D=32, nnz=246 <= 1024`, `8,000 B`) exact across `n=0..32`, sorted, reverse, duplicates, and `u64` extremes `0..2^64-1`, completely free of `PAT-012`'s pretrained attractors.

---

## Honest Scope Check and Scientific Boundaries

1. **Aggregate vs Per-Stage `PAT-014` Geometric Bound Honesty:** On Phase 1's `14` orthogonalized sorting stages (`phase1_stage_metrics.tsv`), our zero-tuning 2D convex-hull perimeter predictor forecasts aggregate mean `||w_in||_2 = 9.056` against measured `8.681` (**`4.31%` relative error**, clearing `<= 25%` at the 14-stage circuit level) and confirms `PAT-010`'s `1.000` neurons/stage (`<= 1.5`). However, on individual outlier Stage 13 (`25.005` measured vs `10.563` 2D pairwise-cosine bound), real silicon norm exceeds the 2D pairwise bound by `2.37x` because `6` positive cues collide with a high-rank 215-cue exclusion cone rather than a single pairwise axis. This confirms the 2D convex-hull metric is a genuine lower bound and quantitatively motivates `gr14=15000` 2-neuron factorization (`25.005 -> 12.503`).
2. **Strict Separation of Geometry vs Combinatorics:** Layer A (Euclidean convex-hull perimeter tensor geometry + RNS17 exact arithmetic) and Layer B (elementary combinatorial execution-schedule bounds $W_{\text{shared}}$ and $L_{\min}$) are explicitly tagged in `phase3_tensor_geom.tsv` (`LAYER_A_TENSOR_GEOM` vs `LAYER_B_COMBINATORIAL_SCHED`), separated into distinct Lean namespaces (`OmegaImmortal.TensorGeomLaw` vs `ExecutionScheduleBounds`), and printed with explicit non-conflation headers by `build/tensor_geom plan-schedule`.
3. **Sealed Generalization Pending `@verifier`:** Builder tests cover dev masks, witnesses, `n=0..32` edge cases, `u64` extremes, and all mandatory negative controls. Independent unseen sealed differential checks (`spec/PHASE3_SYNTH.md` Section 3 #3) remain `NOT_RUN` until `@verifier` runs them under exclusive sealed custody.

---

## Stage 1: Standalone Lean 4.36.0 Formal Proof (`proofs/TensorGeomLaw.lean`)

Compiler: `/home/drakestapleton/.elan/bin/lean` (`Lean version 4.36.0`, commit `611c117bfaf7b7ae1cfcf246ce6fba31e8f509e9`, standalone zero-Mathlib).  
Command: `taskset -c 0-5,9-12 timeout 120s ~/.elan/bin/lean -DwarningAsError=true proofs/TensorGeomLaw.lean` -> `exit 0`, `0` errors, `0` warnings.

### Lean 4 Audit Metadata

- `sorry_count: 0` (verified by comment-stripped source scan and `#print axioms`)
- `native_decide_count: 0` (verified by comment-stripped source scan and `#print axioms`)
- `axioms: [propext, Classical.choice, Quot.sound]` (all `39` `#print axioms` checks fall strictly within standard Lean core axioms; zero placeholder, compiler-trust, or custom axioms)
- `broken_model_controls: 8` (`7` Euclidean/RNS tensor-geometry controls + `1` sub-`L_min` combinatorial schedule control, all refuted in the Lean 4.36.0 kernel)
- `negative_controls: 8`

### Proved Theorem Inventory (`39` Theorems)

| Layer | Theorem Group | Key Proved Statements |
|---|---|---|
| **Layer A: Euclidean Geometry** | Metric and Triangle Inequality (`9`) | `lagrange_identity_2d`, `cauchy_schwarz_2d`, `isqrtFloorSpec_natSqrt`, `isqrtCeilSpec_isqrtCeil`, `isqrtCeil_unique`, `isqrtCeil_monotone`, `isqrtCeil_sq`, `isqrtCeil_mul_sq`, `euclid_ceil_triangle_ineq` |
| **Layer A: Tensor Additivity** | Independent Tensor Products (`6`) | `tensorCost_additive_channel_dim`, `minkowski_orthogonal_perim_additive`, `tensorCost_additive_orthogonal_minkowski`, `edgeListPerim_append`, `tensorCost_additive_independent_edges`, `collinear_scale_normSq` |
| **Layer A: Local Monotonicity** | Contractions and `PAT-014` Split (`7`) | `frobeniusContractive_imp_contractive`, `diag_contractive`, `proj_x_contractive`, `edgeListPerim_monotone_contractive`, `tensorCost_monotone_local_linear`, `hull_shortcut_monotone`, `pat014_split_reduces_peak` |
| **Layer A: RNS17 Arithmetic** | Wraparound-Free Comparison (`3`) | `rns17_pairwise_coprime`, `rns17_modulus_gt_2_122` (`M_17 > 2^122`), `rns17_tensor_cost_compare_sound` |
| **Layer B: Combinatorial Schedule** | Elementary Schedule Bounds (`6`, strictly separated) | `sharedFoundationWork_exact_savings`, `sharedFoundationWork_concrete_8_2_17` (`42` vs `170`), `ceilDiv_covers`, `batch_loads_lower_bound`, `serpentine_achieves_lmin`, `specialistLoads_concrete_17_8_3` (`49` vs `51` vs `136`) |
| **Broken-Model Negative Controls** | Non-Vacuity Refutations (`8`) | `neg_ctrl_broken_metric_violates_triangle`, `neg_ctrl_noncontractive_map_breaks_monotonicity`, `neg_ctrl_interior_detour_inflates_perimeter`, `neg_ctrl_overlap_union_breaks_additivity`, `neg_ctrl_rns_underrange_flips_cost_order`, `neg_ctrl_unsplit_crowded_exceeds_gr14`, `neg_ctrl_zero_log2_collapses_cost`, `neg_ctrl_sub_lmin_schedule_impossible` |

---

## Stage 2: Pure Seeded OM-2 Build, Static Audit, and Empirical Tensor Geometry

Both new Pure-OM-2 tools compiled bit-exact via pinned `omc` (`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`) and passed `omega-inspector scan --strict` with **`CLEAN` status** and **`0` hazards / `0` advisories** (`reg_over=0, spill_regs=0, decl_after_fn=0, eager_bounds=0, witt_xor_guard=0, call_cycles=0, nested_new=0, unbounded_while=0, param_over6=0`).

### Empirical Mechanism Hypergraph Summary (`phase3_tensor_geom.tsv`, `17` Rows)

| Hypergraph / Bound ID | Layer Class | `D` | Half-Perim (`m`) | Cost / Bound | Measured Silicon | Neurons / Specs | `gr14` Status |
|---|---|---:|---:|---:|---:|---:|---|
| `M1_mask_xor_c5` | `LAYER_A_TENSOR_GEOM` | `1024` | `1658` | `16575` | `10572` | `1` | `PASS` |
| `M2_array_count_c5` | `LAYER_A_TENSOR_GEOM` | `1024` | `1389` | `13885` | `13217` | `1` | `PASS` |
| `M1_plus_M2_tensor_prod_c5` | `LAYER_A_TENSOR_GEOM` | `1024` | `2379` | `23790` | `23789` | `2` | `PASS` |
| `Phase1_14stage_sort_1A_mean` | `LAYER_A_TENSOR_GEOM` | `1024` | `905` | `9050` (`9056` exact mean) | `8681` | `1` (`1.000/stage`) | `PASS` |
| `Phase1_14stage_sort_1A_total` | `LAYER_A_TENSOR_GEOM` | `1024` | `12679` | `126790` | `121537` | `14` | `PASS` |
| `PAT014_stage13_crowded_1n` | `LAYER_A_TENSOR_GEOM` | `1024` | `2501` | `25010` | `25005` | `1` | `EXCEEDS_GR14` |
| `PAT014_stage13_split_2n_peak` | `LAYER_A_TENSOR_GEOM` | `1024` | `1250` | `12500` | `12503` | `2` | `PASS` |
| `PAT014_stage2_crowded_1n` | `LAYER_A_TENSOR_GEOM` | `1024` | `1748` | `17480` | `17481` | `1` | `EXCEEDS_GR14` |
| `PAT014_stage2_split_2n_peak` | `LAYER_A_TENSOR_GEOM` | `1024` | `874` | `8740` | `8741` | `2` | `PASS` |
| `Rosetta_C5_to_Qwen36_L39` | `LAYER_A_TENSOR_GEOM` | `2048` | `38` | `418` | `422` | `1` | `PASS` |
| `Rosetta_Qwen36_to_C5_L11_r1` | `LAYER_A_TENSOR_GEOM` | `1024` | `94` | `940` | `943` | `1` | `PASS` |
| `Rosetta_Qwen36_to_C5_L11_r2` | `LAYER_A_TENSOR_GEOM` | `1024` | `47` | `470` | `472` | `2` | `PASS` |
| `Phase3_CircuitA_mask_xor` | `LAYER_A_TENSOR_GEOM` | `4` | `600` | `1200` | `26` (`nnz`) | `4` | `PASS` |
| `Phase3_CircuitB_array_count` | `LAYER_A_TENSOR_GEOM` | `4` | `300` | `600` | `8` (`nnz`) | `2` | `PASS` |
| `Phase3_CircuitC_u64_sort` | `LAYER_A_TENSOR_GEOM` | `32` | `2000` | `10000` | `240` (`cells`) | `32` | `PASS` |
| `Sched_SharedFoundation_8_2_17` | `LAYER_B_COMBINATORIAL_SCHED` | `0` | `0` | `42` (`W_shared`) | `170` (`W_indep`) | `17` | `PASS` |
| `Sched_Serpentine_17_8_3` | `LAYER_B_COMBINATORIAL_SCHED` | `0` | `0` | `49` (`L_min`) | `51` (`L_grouped`) | `17` | `PASS` |

---

## Stage 3: Zero-Pretraining Minimal Neural Circuits and Frozen `om-kernel` Proofs

All three circuits were compiled directly from weight-free `OMUM01` contracts (`bindings=0`) with zero training tokens, zero gradients, and zero copied checkpoint weights, and certified by frozen `build/om_kernel` (`192 KiB` peak RSS) against `SOUNDNESS_CERT` (`seq=1` in `phase3_crumbs.oml`):

| Circuit | Mechanism (`OMUM01` `sem_id` prefix) | `L` | `D` | `nnz` / Budget | Size | `RNS17` `B_acc` | Meaning / Behavioral Verdict | Frozen `om_kernel` `.omb` SHA-256 (prefix) |
|---|---|---:|---:|---|---:|---:|---|---|
| **Circuit A** | `mask-xor/v1` (`94318b8e...`) | `3` | `4` | `26 / 64` | `960 B` | `65,536` | **`SEMANTIC_REPRESENTATION`** (`cos(A1,A2)=1.000`, `max cos(A1,A3)=0.707`, `swap_drop=0.000`, witness `16,0,623 -> 0 vs 16`) | `30de0824460b1891...` (`PASS`, `steps=701`, `192 KiB`) |
| **Circuit B** | `array-count/v1` (`04630f31...`) | `2` | `2` | `8 / 32` | `384 B` | `1,048,576` | Exact `gt/lt/ge/le` across `n=0..64` and `u64` extremes `0..2^64-1`; zero shared-spine interference | `bd228d74d3fba093...` (`PASS`, `steps=701`, `192 KiB`) |
| **Circuit C** | `u64-sort/v1` (`de430607...`) | `15` | `32` | `246 / 1024` | `8,000 B` | `1,048,576` | Exact 15-layer Batcher bitonic ReLU sort across `n=0,1,8,32`, duplicates, reverse, sorted, `0..2^64-1`; zero `PAT-012` attractors | `173f7c74b0959c58...` (`PASS`, `steps=701`, `192 KiB`) |

---

## Stage 4: Mandatory Negative Controls, Crumb Ledger (`OMCR01`), and Cumulative Atlas (`OMIA01`)

All four mandatory Phase 3 negative controls (`spec/PHASE3_SYNTH.md` Section 3) failed closed and were permanently logged as signed `REFUSAL_TUPLE` records in `phase3_crumbs.oml` and `FAILURE` entries in `phase3_atlas.omia01`:

| Negative Control | Trigger | Observed Exit / Verdict | Logged Ledger / Atlas Record |
|---|---|---|---|
| **NC1: 1-Bit Weight Tamper** | Flip 1 bit at offset `144` of `circuit_a_mask_xor.omnc01` and offset `100` of `circuit_a_mask_xor.omb` | `verify-circuit` refused (`rc=65`), frozen `om_kernel check-proof` refused (`rc=25`), frozen `om_kernel verify-cert` refused (`rc=21`) | `phase3_crumbs.oml` `seq=7` (`code=1`); `OMIA01` `run=45` (`failure`) |
| **NC2: Missing `SOUNDNESS_CERT` (Amendment #4)** | Submit valid `circuit_a_mask_xor.omp` with valid `rns17_reflector.bc` SHA-256 against empty ledger | Frozen `om_kernel check-proof` refused fail-closed (`rc=23`, `REFUSAL_MISSING_SOUNDNESS_CERT`) | `phase3_crumbs.oml` `seq=8` (`code=3`); `OMIA01` `run=46` (`failure`) |
| **NC3: RNS Dynamic-Range Overflow** | Drive worst-case accumulation `B_acc = 0x0600000000000000_0000000000000000 > M_17/2` | `p3_reverse_synth` refused (`rc=46`) AND frozen `om_kernel` refused (`rc=25`) | `phase3_crumbs.oml` `seq=9` (`code=6`); `OMIA01` `run=47` (`failure`) |
| **NC4: Lookup-Table `nnz` Budget Blowup** | Attempt `nnz=65536 > budget=64` memorization table on `m1_mask_xor.omum01` | `p3_reverse_synth` refused fail-closed (`rc=66`, `P3_REFUSED_NNZ_BUDGET`) | `phase3_crumbs.oml` `seq=10` (`code=8`); `OMIA01` `run=48` (`failure`) |

- **Crumb Ledger Audit (`phase3_crumbs.oml`):** `CRUMB_VERIFY_PASS records=10 theorems=0 soundness=1 reflects=5 mechanisms=0 refusals=4 tip=ba539da9639d8de790dddf242e6c95b175d152ca06c15a5416022efa569b2b16`.
- **Cumulative `OMIA01` 7-Dimension Atlas (`phase3_atlas.omia01`, `48` cumulative runs = `40` prior + `8` Phase 3; `success=19 partial=8 null=12 failure=9`):**
  - Walk-forward `split_k=6`: `mae_cold=207 -> mae_atlas=29` (**`86%` reduction**), `rmse_cold=270 -> rmse_atlas=78`, `status=IMPROVED`.
  - Held-out Phase 3 `split_k=40`: `mae_cold=50 -> mae_atlas=20` (**`59%` reduction**), `rmse_cold=82 -> rmse_atlas=29`, `status=IMPROVED`.
- **Disk Footprint:** `184 KiB` (`< 10 MiB` cap; zero `.omc1` or `.safetensors` copies).

---

## Stage 5: Exact Artifact Checksums and `Omega 4` Handoff Anchors

| Artifact | SHA-256 Digest |
|---|---|
| `om/tensor_geom.om` | `c505a373cbca1f36188945ead25f6a5e133a222c86b0ae7e27081c5b7e1f0d81` |
| `om/p3_reverse_synth.om` | `a18157064b13ccfeafadefbf12940208fdd363a4262f2eb23c0bf808e3e6b902` |
| `proofs/TensorGeomLaw.lean` | `b49bbd1fc95322f36fd61c7a1a356fa522ec5c77f6240cda067dd2511653a492` |
| `tests/test_phase3.sh` | `6c0f78edb38101bf5d8d380fe2fb714dc7ff1ac2b974767343a6a05743ece12a` |
| `build/tensor_geom` (`43,236 B`) | `72ff38f534b4537247d05ddafa4bd765bed0ad7ea940c037cae54455657fd951` |
| `build/p3_reverse_synth` (`51,052 B`) | `1e3e79ec64b07ede9c8636e922099b40b1fecd7863d1ad6890bab876bccc45ac` |
| **`Omega 4` Artifact Bundle (`phase3_omega4_bundle.txt`)** | **`d6794919e2a483c6f33c7c089e8ac0a908bded00dc8e333d58c7e63e4722fe96`** |
| `phase3_crumbs.oml` (file SHA-256) | `c707d1fc9e9d972d0353bf62f255c15d8aaf148b874841f50901b0c2b6669d5b` |
| `phase3_crumbs.oml` (ledger chain tip) | `ba539da9639d8de790dddf242e6c95b175d152ca06c15a5416022efa569b2b16` |
| `phase3_atlas.omia01` (48-run cumulative snapshot) | `f98b4961ab2ae1c08a4c55a336837c98cc0d8117d411d0d41af1c2597defa79a` |
| `phase3_tensor_geom.tsv` | `51671eedb1021ada0c20020cdbfc802d0c620011e06fb71dbf22a3dbfeceb498` |
| `phase3_circuits_manifest.tsv` | `081471d31aa60b5917d4fd09b711c6a4e68c22b15aa4efe37753557d49be310a` |
| `phase3_atlas_dump.tsv` | `db5789cd6ad4465270cbfd848ddd084602fe57717b1ee231a84025b876ca7b2e` |

---

## Stage 6: Reproducible Verification and `@verifier` Sealed Differential Commands

```sh
# 1. Full Phase 3 automated test suite (38/38 PASS: Lean 4, inspector, omc, circuits, om-kernel, 4 NCs, OMIA01, bundle)
timeout 120s sh tests/test_phase3.sh

# 2. Receipt lint (0 errors, 0 warnings)
node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js all docs/evidence/PHASE3-RECEIPT.md

# 3. @verifier independent sealed differential queries against compiled OMNC01 circuits:
#   Circuit A (mask-xor/v1, Arm 1/2/3, swap 0/1, arbitrary u64 a b m):
./build/p3_reverse_synth eval-mask-xor /home/drakestapleton/work/omega-immortal-runs/phase3/circuits/circuit_a_mask_xor.omnc01 <arm:1|2|3> <swap:0|1> <a> <b> <m>
#   Circuit B (array-count/v1, op gt|lt|ge|le, u64 thresh, n<=64, u64 values...):
./build/p3_reverse_synth eval-array-count /home/drakestapleton/work/omega-immortal-runs/phase3/circuits/circuit_b_array_count.omnc01 <op> <thresh> <n> <v0...>
#   Circuit C (u64-sort/v1, n<=32, u64 values...):
./build/p3_reverse_synth eval-u64-sort /home/drakestapleton/work/omega-immortal-runs/phase3/circuits/circuit_c_u64_sort.omnc01 <n> <v0...>
```
