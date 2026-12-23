# OMIA01: Explicit Cumulative Interference Atlas Specification (Amendment #5)

**What this unlocks:** Instead of throwing away failed edits or guessing whether two neural circuits will collide, `OMIA01` is an append-only, tamper-evident binary memory of *every* circuit intervention (successes, partials, nulls, and failures alike). Every run logs all 7 causal interference dimensions, and the atlas continuously refits its pre-edit interference predictor from prior runs so later interventions become measurably better at forecasting collateral damage before touching a single weight.

## 1. Mandatory 7-Dimension Measurement Contract

Every intervention executed during Milestone 0C (extraction controls, selective ablation, random-neuron negative controls, reconstruction, counterfactual sign-flip/reversed-output controls, naive vs protected composition, cross-checkpoint transfer, and 3-way Meaning-vs-Operator probes) MUST append a fixed 256-byte record to the cumulative `OMIA01` atlas containing all 7 dimensions (stored in signed milli-units, `1000 = 1.000`):

1. **Positive Reinforcement (`dim1_pos_reinforce_milli`):** Mean margin improvement (or pass-rate gain x 1000) on target and synergistic contexts after the intervention.
2. **Destructive Interference (`dim2_dest_interfere_milli`):** Observed collateral damage (mean/peak margin drop on non-target control and rival contexts; positive values indicate damage, zero indicates clean preservation).
3. **Shared Mechanisms (`dim3_shared_mech_milli`):** Measured structural overlap (`0..1000`) between target and rival/control active neuron supports or shared residual-stream tokens.
4. **Redundant Representations (`dim4_redundant_repr_milli`):** Residual capability survival fraction (`0..1000`) when a subset of top causal neurons is ablated, quantifying backup circuitry.
5. **Context-Dependent Activation (`dim5_ctx_activation_milli`):** Activation selectivity spread (`0..1000`) across phrasings, variable swaps `(a, b) <-> (b, a)`, and prompt-context prefixes.
6. **Causal Dependencies (`dim6_causal_dep_milli`):** Downstream step-margin coupling (`0..1000`) measuring how strongly an intervention at step `t` shifts logits at dependent steps `t + k`.
7. **Recoverability (`dim7_recoverability_milli`):** Post-ablation reconstruction recovery fraction (`0..1000`) achieved without original weights, or exact bit-for-bit patch rollback verification (`1000 = bit-exact`).

## 2. Binary Wire Layout (Little-Endian)

### 2.1 Atlas Header (128 bytes, offset `0..127`)

| Offset | Size | Type | Field | Description |
|---:|---:|---|---|---|
| 0 | 8 | bytes | `magic` | ASCII `"OMIA01\0\0"` |
| 8 | 4 | u32 | `version` | Format version (`1`) |
| 12 | 4 | u32 | `record_size` | Fixed record size (`256` bytes) |
| 16 | 8 | u64 | `entry_count` | Number of appended intervention records |
| 24 | 8 | u64 | `total_bytes` | Exact expected file size (`128 + 256 * entry_count`) |
| 32 | 32 | bytes | `atlas_chain_sha256` | Rolling SHA-256 hash chain tip across all records `1..entry_count` |
| 64 | 32 | f64[4] | `predictor_weights` | Online ridge-fitted weights `[w_bias, w_cos_overlap, w_rival_energy, w_relu_leak]` |
| 96 | 32 | bytes | `file_sha256` | SHA-256 over `bytes[0..96) || bytes[128..total_bytes)` |

### 2.2 Intervention Record (256 bytes per entry)

| Rel Offset | Size | Type | Field | Description |
|---:|---:|---|---|---|
| 0 | 8 | u64 | `run_id` | Strictly monotonic 1-based sequence index |
| 8 | 8 | u64 | `step_kind` | `1`: EXTRACT, `2`: ABLATE, `3`: RECONSTRUCT, `4`: COMPOSE, `5`: TRANSFER, `6`: MEANING_VS_OP, `7`: NEG_CONTROL |
| 16 | 8 | u64 | `outcome_code` | `0`: FAILURE, `1`: NULL, `2`: PARTIAL, `3`: SUCCESS |
| 24 | 8 | u64 | `mech_a_id` | Low 64 bits of primary `OMUM01` `semantic_id` |
| 32 | 8 | u64 | `mech_b_id` | Low 64 bits of secondary/rival `OMUM01` `semantic_id` (or `0`) |
| 40 | 8 | u64 | `host_ckpt_id` | Checkpoint ID (`5`: C5, `4`: C4, `3`: C3) |
| 48 | 8 | u64 | `neurons_modified` | Count of modified neurons |
| 56 | 8 | u64 | `locked_neurons` | Count of permanently disabled/locked original neurons |
| 64 | 8 | i64 | `feat_cos_overlap_milli` | Pre-edit key-subspace cosine overlap (milli-units) |
| 72 | 8 | i64 | `feat_rival_energy_milli` | Pre-edit update energy on rival contrast axis (milli-units) |
| 80 | 8 | i64 | `feat_shared_frac_milli` | Pre-edit shared-neuron fraction (milli-units) |
| 88 | 8 | i64 | `feat_relu_leak_milli` | Pre-edit max positive ReLU activation on exclusion cues (milli-units) |
| 96 | 8 | i64 | `dim1_pos_reinforce_milli` | Dim 1: Positive reinforcement (milli-units) |
| 104 | 8 | i64 | `dim2_dest_interfere_milli` | Dim 2: Destructive interference (milli-units) |
| 112 | 8 | i64 | `dim3_shared_mech_milli` | Dim 3: Shared mechanisms (milli-units) |
| 120 | 8 | i64 | `dim4_redundant_repr_milli` | Dim 4: Redundant representations (milli-units) |
| 128 | 8 | i64 | `dim5_ctx_activation_milli` | Dim 5: Context-dependent activation (milli-units) |
| 136 | 8 | i64 | `dim6_causal_dep_milli` | Dim 6: Causal dependencies (milli-units) |
| 144 | 8 | i64 | `dim7_recoverability_milli` | Dim 7: Recoverability (milli-units) |
| 152 | 8 | i64 | `pred_interfere_cold_milli` | Cold-start (zero-history) prior prediction of Dim 2 |
| 160 | 8 | i64 | `pred_interfere_atlas_milli` | Strictly causal online prediction using only entries `1..run_id-1` |
| 168 | 8 | u64 | `observed_flips` | Observed task regressions / flips |
| 176 | 8 | u64 | `observed_gains` | Observed task wins |
| 184 | 32 | bytes | `label` | Zero-padded ASCII run identifier |
| 216 | 32 | bytes | `prev_chain_sha256` | Chain SHA-256 prior to appending this record |
| 248 | 8 | u64 | `rec_crc32c` | Low 32 bits = CRC-32C of record bytes `0..248` |

## 3. Quantitative Predictive Improvement Protocol

To prevent circularity, `om/atlas_omia.om` evaluates predictive accuracy **strictly causally** (prequential / walk-forward evaluation):
- **Cold-Start Prior (`pred_cold`):** Fixed zero-history heuristic baseline `y_cold = 0.5 * feat_cos_overlap + 0.5 * feat_rival_energy` (ignores ReLU gating silence and historical calibration).
- **Atlas-Informed Online Predictor (`pred_atlas`):** Before observing run `k`'s outcome, `atlas_omia` solves the 4x4 ridge-regularized normal equations `(X^T X + lambda I) w = X^T y` over strictly earlier records `1..(k-1)` with feature vector `x = [1, feat_cos_overlap, feat_rival_energy, feat_relu_leak]` and target `y = dim2_dest_interfere_milli`, then predicts `y_hat_k = max(0, w . x_k)` (clamped non-negative since destructive interference is non-negative).
- **Quantitative Acceptance Proof (`atlas_omia calibration <atlas.omia01> <split_k>`):** Compares Mean Absolute Error (MAE), Root Mean Squared Error (RMSE), and high-interference warning accuracy on held-out later runs `k > split_k` between the cold-start prior and the `OMIA01`-trained predictor. `OMIA01` passes only when `MAE_atlas < MAE_cold` AND `RMSE_atlas < RMSE_cold` on unseen later runs!

## 4. Fail-Closed Integrity Invariants

1. Any 1-bit flip in header or any record fails `atlas_omia verify` (both SHA-256 and per-record CRC-32C checked).
2. Truncation (`file_size != total_bytes` or `entry_count * 256 + 128 != total_bytes`) fails closed with exit code `65`.
3. Hash-chain break (`record[i].prev_chain_sha256 != chain_after(i-1)`) or non-monotonic `run_id` fails closed with exit code `65`.
