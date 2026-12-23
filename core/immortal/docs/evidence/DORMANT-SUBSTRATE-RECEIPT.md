# Computational Necessity and Dormant-Substrate Experiment Receipt (`merged_rh_ns_orth.sp`, Steps A-D)

**Date:** 2026-12-12  
**Repository:** `omega-immortal` (`om/p_dormant_probe.om`, `tests/test_dormant.sh`)  
**Target Artifact (100% Read-Only):** `/home/drakestapleton/work/omega_principia_1/strands/merged_rh_ns_orth.sp` (`14,165,040` bytes, SHA-256 `7c2834bb5e83d47bc20ca416b6120fc70e329094cceaad8bd54dbfd4bd6d5341`)  
**Parent Foundation (100% Read-Only):** `/home/drakestapleton/work/arxiv-model/run/gb10/ck.bin` (`OLLMCK02`, `V=4096, T=256, D=384, H=12, F=1536, L=8`, SHA-256 `f9d54a025c6c8bbf80d95060726c781c0d273d049bb533269bd1b3a8f1dada3a`)  
**Execution Scope:** `CPU_ISOLATED` on DGX Spark Grace ARMv9 cores `0-5,9-12` (`taskset -c 0-5,9-12`)  
**GPU Scope:** `verdict=NOT_RUN` (`XID_DELTA=NOT_RUN`; zero GPU launches, zero modification of live `:18090` / `:18091` serving)  
**Compiler & Static Audit:** Pure Seeded `OM-2` compiled with pinned `omc` (`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`), `omega-inspector scan --strict CLEAN` (`rc=0`, `0` hazards)

---

## What This Unlocks

When a neural compiler audits a model and finds a layer whose output contribution is identically zero, the naive conclusion is that the layer is useless dead weight. Think of it like finding a fully built hydroelectric turbine whose power lines are disconnected at the main breaker: from outside the plant it outputs `0` watts (so a runtime scheduler can safely bypass it today and save compute), yet inside the plant the turbine is spinning at full speed and computing live, structured signals.

This experiment directly tests that distinction on a real `14.16 MB` production `OLLMSP01` specialist pack (`merged_rh_ns_orth.sp`) with **zero writes to original files, zero gradient updates, zero changes to the shared foundation, and 100% Pure Seeded Omega (`OM-2`) tooling**:

1. **Exact Smoking-Gun Origin Forensics (Step A):** We prove why `merged_rh_ns_orth.sp` has `W_O == 0`, `W_down == 0`, and `gf == gf_parent` bit-for-bit (`0 ULP`), while retaining `1,032,960` trained internal weights. It was NOT intentional zero-initialization: `ollm spmerge` Mode 2 (TIES trimmed sign-consensus merge, `SPMRG 2 2 9 1770624`) subtracted a mismatched random `grow` baseline (`oinit`) instead of the `growpro` Layer-7 clone baseline used to train `s1_rh_grh.sp` and `s2_ns_euler.sp`, inflating the global TIES threshold to `tau = 0.022090` (8.5x larger than `max(|W_O|, |W_down|, |delta gf|) <= 0.002587`), which silently pruned 100% of both outgoing projections and `delta gf` back to exact zero / parent gain.
2. **Exhaustive Bit-Exact Identity and Schedule Savings (Step A):** We verify `0` bit differences across `8,192` held-out tokens (`33,554,432` logits) AND all `4,096` distinct vocabulary token IDs `0..4095` (`0` `NaN`/`Inf` across `1,572,864` Attention and `6,291,456` FFN activations, proving IEEE-754 `0.0 * Inf/NaN` cannot break `x'' = x`). Eliminating this identity residual layer via `residual-dce` cuts active specialists from `17 -> 16`, reducing the tight serpentine load bound `L_min(S, 8, 3)` from `49 -> 46` loads and shared-foundation work `W_shared(8, 2, S)` from `42 -> 40` layer calls.
3. **Honest Taxonomy Classification: `CLASS_2_DORMANT`, NOT `CLASS_1_IDENTITY` (Step B):** Before the zero projections, Layer 8 computes high-energy (`mean_l2 = 13.46` FFN, `12.08` Attention), full-rank (`num_rank = 79/79`, spectral effective rank `10.85` FFN and `15.46` Attention, `861/1536` active neurons), linearly discriminative representations (`100%` unseen held-out linear separability on zero-confound Boolean distributivity equivalence in both `A(x)` and `h(x)`).
4. **Reversible Zero-Gradient Rank-1 Wiring and Honest Capacity Boundaries (Steps C and D):** Starting from `merged_rh_ns_orth.sp`, writing ONLY ONE row of `W_down` (`W_D = v e_481^T`, `384` f64s = `0.0217%` of the pack, `3,136`-byte reversible `OMRD01` delta, zero gradient updates) shifts unseen Boolean equivalence `held_pos` margin by `+0.132929` (`-0.093593 -> +0.039336`, `40% -> 60%`), beats `21/21` matched negative controls (sign flip reverses symmetrically to `-0.226531`; `10/10` matched-norm random directions fail at `<= -0.075825`), preserves `20/20` untouched arXiv retention prompts with `0` flips and `0.000000` max drift, matches uncached full 9-layer disk execution to `0` bit differences across `81,920` logits, and rolls back bit-for-bit to the exact original SHA-256 (`7c2834bb...`). Where a single non-negative ReLU neuron hits its sign-polarity ceiling (`held_acc: 40% -> 50%`), bidirectional rank-1 wiring (`W_D = v a^T`, `k=2..4` neurons, still exact matrix rank 1) lifts unseen held-out accuracy `40% -> 70%` (`held_neg: 40% -> 100%`, margin separation `-0.1266 -> +1.2264`) while STILL keeping `20/20` retention at `0.000000` max drift. Conversely, on Tasks 1 and 2 where Step B internal separability is weak (`50%` and `60%`), wiring hits honest feature-capacity ceilings (`40%` and `50%` at `k=1`, `60%` at `k=8`), proving Step B accurately predicts what a dormant substrate can and cannot supply.

---

## Honest Scope Check and Scientific Boundaries

1. **No Overclaim on Single-Neuron (`k=1`) Completion:** Single-feature rank-1 wiring (`W_D = v e_j^T`, `k=1`) does NOT solve all three tasks to `100%`. On Task 0 (zero-confound Boolean equivalence where parent fails on BOTH polarities, `40%` pos / `40%` neg), a single non-negative ReLU neuron (`h_481 >= 0`) can only move one polarity (`held_pos: 40% -> 60%`, `+0.133` shift, `held_neg` unchanged). Pushing BOTH polarities requires at least `k=2..4` signed neurons in a rank-1 outer product (`W_D = v a^T`), which reaches `70%` unseen accuracy (`+1.226` margin gap) with `0.000000` retention drift.
2. **Hard Feature-Capacity Ceilings Confirmed on Tasks 1 and 2:** On Task 1 (swapped-number boundary comparison, where frozen Layer-8 internal probe accuracy is `50%`), rank-1 wiring cannot invent numeric comparison from uninformative features (`held_acc: 50% -> 40%` at `k=1`, `60%` at `k=8` with `1` retention flip). On Task 2 (RH/NS math sign, internal probe `60%`), single-neuron wiring (`j=891`, `alpha=64`) produces a strong `-3.368` margin swing on the failed negative class (`0% -> 20%`, `20/20` retention) while partially leaking onto `1/5` positive prompts (`100% -> 80%`), hitting a genuine selectivity ceiling (`50%` at `k=1`, `60%` at `k=8..16` with `1-2` retention flips).
3. **Zero Confounds Enforced:** Every prompt pair in Task 0 uses identical prefixes and identical suffixes (`"Boolean law: (a xor b) and m vs (a and m) xor (b and m). These two expressions are"` vs `"... (a xor m) and (b xor m) ..."`), with overlapping token lengths (`36..42` vs `37..43`), exact single-token BPE targets (`" equivalent"` `2634` vs `" different"` `871`), strict `50/50` disjoint `cal`/`held` splits, and calibration strictly isolated to `cal` prompts and `cal` retention (`split == 0`).
4. **Architecture Note (`W_gate` and Biases):** The `OLLMCK02`/`OLLMSP01` transformer architecture uses plain ReLU FFN (`ReLU(rms(h, g2) . W_up) . W_down`) with no SwiGLU `W_gate`, no attention/FFN biases (`b_O`, `b_D`), and no extra skip paths bypassing `W_O` or `W_down`. Every tensor slot is audited explicitly in `dormant_tensors.tsv`.

---

## Step A: Structural Audit, Origin Forensics, Exhaustive Identity, and Schedule Impact

### A1. Exhaustive Tensor Audit of `merged_rh_ns_orth.sp` (`dormant_tensors.tsv`)

| Layer | Tensor | Elements | `nnz_bits` | `nnz_val` | `L2` Norm | `L_inf` Norm | `L2` Diff vs Parent | `L_inf` Diff vs Parent | Bit-Eq Parent | Verdict |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 8 | `g1` | 384 | 384 | 384 | `17.210952` | `1.000000` | `0.064593` | `0.023507` | 0 | `NONZERO_TRAINED` |
| 8 | `W_Q` | 147,456 | 147,456 | 147,456 | `17.925930` | `0.251847` | `2.776670` | `0.024382` | 0 | `NONZERO_TRAINED` |
| 8 | `W_K` | 147,456 | 147,456 | 147,456 | `17.191851` | `0.270721` | `2.825491` | `0.024235` | 0 | `NONZERO_TRAINED` |
| 8 | `W_V` | 147,456 | 147,456 | 147,456 | `14.906428` | `0.254040` | `2.982705` | `0.024396` | 0 | `NONZERO_TRAINED` |
| **8** | **`W_O`** | **147,456** | **0** | **0** | **`0.000000`** | **`0.000000`** | `14.111508` | `0.296848` | 0 | **`EXACT_ZERO`** |
| 8 | `g2` | 384 | 384 | 384 | `21.766282` | `1.296632` | `0.073672` | `0.021937` | 0 | `NONZERO_TRAINED` |
| 8 | `W_up` | 589,824 | 589,824 | 589,824 | `46.452991` | `0.388996` | `5.158891` | `0.024431` | 4,465 | `NONZERO_TRAINED` |
| 8 | `W_gate` | 0 | 0 | 0 | `0.000000` | `0.000000` | `0.000000` | `0.000000` | 0 | `ABSENT_RELU_ARCH` |
| **8** | **`W_down`** | **589,824** | **0** | **0** | **`0.000000`** | **`0.000000`** | `38.467676` | `0.529712` | 0 | **`EXACT_ZERO`** |
| 8 | `biases_skip` | 0 | 0 | 0 | `0.000000` | `0.000000` | `0.000000` | `0.000000` | 0 | `ABSENT_ZERO_BIAS_SKIP` |
| **99** | **`gf`** | **384** | **384** | **384** | **`23.728136`** | **`1.410609`** | **`0.000000`** | **`0.000000`** | **384 / 384** | **`PARENT_BIT_EQ`** |

- Header integrity: `base_L=8`, `spec_L=9`, `nspec=1,770,624`, `base_hash_ok=1`, `payload_fnv_ok=1`, **`nonfinite_weights=0`**, **`structural_identity=YES`**.
- All `4` audited sibling packs in `/home/drakestapleton/work/omega_principia_1/strands/` (`s1_rh_grh.sp`, `s2_ns_euler.sp`, `s4_yang_mills.sp`, `s7_om2_sm121.sp`) report **`structural_identity=NO`** with dense trained `W_O`, `W_down`, and `gf != gf_parent`.

### A2. Origin Forensics: Why `W_O`, `W_down`, and `delta gf` Were Zeroed (`dormant_siblings_cmp.tsv`)

Inspecting `/home/drakestapleton/work/omega_principia_1/logs/spmerge.log` (`SPMRG 2 2 9 1770624`), `omega-helix/build/ollm-loom.om` (`osp_init0` lines 10758-10776 and `osp_ties_tau` lines 10814-10826), and our pairwise sibling tensor comparison reveals the exact root cause to 6 significant digits:

| Forensic Evidence | `s1_rh_grh.sp` | `s2_ns_euler.sp` | `merged_rh_ns_orth.sp` | Mathematical Mechanism |
|---|---:|---:|---:|---|
| Init basin used during training | `growpro` (L7 clone) | `growpro` (L7 clone) | `spmerge` Mode 2 (`TIES`) | `s1`/`s2` `W_Q,W_K,W_V,W_up` sit near parent Layer 7 (`L_inf <= 0.002523`) |
| `max |W_O|` | `0.002587` | `0.002538` | **`0.000000`** | `spmerge` computed `W_0` via random `oinit` (`grow`), NOT `growpro` L7 clone |
| `max |W_down|` | `0.002579` | `0.002512` | **`0.000000`** | Mismatched `||W_k - W_0^grow||` inflated global TIES threshold `tau_k = 0.5*rms` |
| `max |gf - gf_parent|` | `0.002411` | `0.002300` | **`0.000000`** | `tau_k = 0.022090` (observed `linf_diff(merged, s1/s2)` on `W_Q,W_K,W_V,W_up` = **`0.022089..0.022090`**) |
| Trimming outcome on `(W_O, W_down, delta gf)` | `100%` nonzero | `100%` nonzero | **`100%` pruned to `W_0`** | Every entry had `|d| <= 0.002587 < tau_k = 0.022090`, amputating all outputs while preserving `cos = 0.980..0.994` internal weights! |

### A3. Exhaustive Bit-Exact Identity, Finiteness (`0` `NaN`/`Inf`), and Schedule Impact

| Verification Suite | Scope Checked | `attn_nonfinite` | `ffn_nonfinite` | Hidden Bit Diffs | Logit Bit Diffs | Loss Base / Spec | Verdict |
|---|---|---:|---:|---:|---:|---|---|
| `eval-identity` (`arxiv-model/held.tok`) | `16` windows = `4,096` tokens (`16,777,216` logits) | `0` | `0` | `0` / `1,572,864` | `0` / `16,777,216` | `3.407085` / `3.407085` | **`BIT_EXACT_IDENTITY`** |
| `eval-identity` (`s2_ns_euler_held.tok`) | `16` windows = `4,096` tokens (`16,777,216` logits) | `0` | `0` | `0` / `1,572,864` | `0` / `16,777,216` | `5.381131` / `5.381131` | **`BIT_EXACT_IDENTITY`** |
| `eval-vocab4096` (all vocab IDs `0..4095`) | `4,096` distinct IDs (`1,572,864` A + `6,291,456` FFN vals) | `0` (`max 5.245`) | `0` (`max 15.331`) | `0` / `1,572,864` | `0` / `16,777,216` | N/A (all vocab IDs) | **`EXHAUSTIVE_FINITE_IDENTITY`** |
| `ollm` cross-check (`held.tok`, 1 window) | `256` tokens vs pinned `ollm eval` & `speval` | `0` | `0` | `0` | `0` | `3.284464` == `3284464` unats | **`0` MICRO-NAT PARITY** |
| NC2: `eval-identity` on active `s1_rh_grh.sp` | `256` tokens (`1,048,576` logits) | `0` | `0` | `98,304` (100%) | `1,048,576` (100%) | `3.284464` / `3.323661` (`24` argmax diffs) | **`NON_IDENTITY` (caught)** |

- **Schedule `residual-dce` Impact (cross-checked with `build/tensor_geom plan-schedule`):**
  - `merged_rh_ns_orth.sp`: `dce_eligible=1` (`wo_nnz=0, w2_nnz=0, gf_bit_diffs=0`) -> `S: 17 -> 16` specialists, `L_min(S, P=8, C=3): 49 -> 46` loads (`-3` loads, `6.12%` reduction), `W_shared(F=8, k=2, S): 42 -> 40` layer calls.
  - Negative control `s1_rh_grh.sp`: `dce_eligible=0` (`wo_nnz=147456, w2_nnz=572928, gf_bit_diffs=384`) -> `S_eff=17`, `L_min_eff=49` (refused cleanly).

---

## Step B: Internal Feature Audit Before Zero Projections (`dormant_features.tsv`)

Executed on `80` zero-confound prompts (`20` Boolean equivalence `bool_equiv`, `20` swapped-number boundary comparison `bound_cmp`, `20` RH/NS math sign `math_crit`, `20` arXiv `held.bin` retention `retention`; strict `50/50` `cal`/`held` splits). Exact eigenvalues computed by Pure-OM-2 algebraic Jacobi symmetric eigensolver on the `80 x 80` centered Gram matrix.

### B1. Internal Activation Energy, Sparsity, and Spectral Rank

| Feature Space (Layer 8) | Dim | `mean_l2` | `mean_rel_l2` vs `H_base` | `mean_act_frac` | Ever-Active Dims | Dead Dims | Numerical Rank | Participation Ratio | Spectral Eff. Rank | Top-1 / Top-5 / Top-10 Var |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| `ATTN_PRE_WO` (`A(x)` before `W_O=0`) | 384 | `12.075382` | `0.139260` (`13.9%`) | `1.000000` | `384 / 384` | `0` | `79 / 79` | `7.682176` | **`15.461336`** | `25.8% / 66.2% / 76.8%` |
| `FFN_PRE_WD` (`h(x)` before `W_D=0`) | 1,536 | `13.463167` | `0.153258` (`15.3%`) | `0.063949` (`98.2/1536`) | **`861 / 1,536`** | `675` | `79 / 79` | `5.836492` | **`10.851461`** | `34.4% / 73.8% / 85.3%` |
| Residual Output Delta (`||h_out - H_base||_2`) | 384 | **`0.000000`** | `0.000000` | `0.000000` | `0` | `384` | `0` | `0.000000` | `0.000000` | Exact zero output |

### B2. Linear Separability (Strictly Fit on `cal`, Evaluated on Unseen `held`)

| Task | Parent Base (`cal` / `held`) | Top Single Dormant Neuron `j` (Fisher) | 1-Neuron (`cal` / `held`) | `ATTN_PRE_WO` Probe (`cal` / `held`) | `FFN_PRE_WD` Probe (`cal` / `held`) |
|---|---:|---|---:|---:|---:|
| **Task 0 (`bool_equiv`)** | `80%` / **`40%`** | `j=481` (`F=2.750`) | `90%` / **`70%`** | `100%` / **`100%`** | `100%` / **`100%`** |
| **Task 1 (`bound_cmp`)** | `50%` / `50%` | `j=1530` (`F=1.235`) | `80%` / `70%` | `90%` / `40%` | `90%` / `50%` |
| **Task 2 (`math_crit`)** | `50%` / `50%` | `j=1474` (`F=3.467`) | `90%` / `60%` | `100%` / `70%` | `100%` / `60%` |

### B3. 9-Class Computational Necessity Taxonomy (For `OMPT01` Encoding)

| Class ID | Class Name | Output Effect (`F_B`) | Internal State / Role | Empirical Classification of `merged_rh_ns_orth.sp` |
|---:|---|---|---|---|
| 1 | `CLASS_1_IDENTITY` | `F_B == 0` | Internal features dead or uninformative (`eff_rank < 4` or zero separability) | **NO** (refuted by `mean_l2=13.46`, `eff_rank=10.85`, `861/1536` active, `100%` Task 0 separability) |
| **2** | **`CLASS_2_DORMANT`** | **`F_B == 0`** | **Internal features alive, high-rank, and linearly discriminative, disconnected by `W_O=0, W_D=0`** | **YES (`merged_rh_ns_orth.sp` VERIFIED `CLASS_2_DORMANT`)** |
| 3 | `CLASS_3_SHADOW_REDUNDANT` | `F_B != 0` | Active output replaceable by backup paths with zero held-out loss (`PAT-002`) | N/A |
| 4 | `CLASS_4_NECESSARY_SPECIALIST` | `F_B != 0` | Active output strictly required for target capability with zero collateral on ablation | N/A |
| 5 | `CLASS_5_SHARED_BACKBONE` | `F_B != 0` | Active shared spine causing bidirectional collateral on ablation (`PAT-003`, `PAT-008`) | N/A |
| 6 | `CLASS_6_INHIBITORY_REGULATOR` | `F_B != 0` | Active dampening counterweight preventing overshoot (`PAT-016` Shared `E256`) | N/A |
| 7 | `CLASS_7_CONTEXT_GATED` | `F_B ~ 0` on retention | Sparse context-selective activation on trigger domains (`OMIA01 dim5`) | N/A (approached by wired `W_D = v e_481^T` with `0.000000` retention drift) |
| 8 | `CLASS_8_INTERFERING` | `F_B != 0` | Active output degrading held-out accuracy or retention (`PAT-004`, `OMIA01 dim2`) | N/A |
| 9 | `CLASS_9_SYNTHETIC_MINIMAL` | `F_B != 0` (exact) | Constructive minimal-rank circuit or reversible rank-1 delta (`Phase 3`, `OMRD01`) | Wired `dormant_rank1_task0.omrd01` (`3,136 B`, `384` nonzeros) |

---

## Steps C and D: Reversible Rank-1 Wiring, Negative Controls, Ablations, and Bit-Exact Rollback (`dormant_rank1_eval.tsv`)

Zero gradient updates, zero changes to frozen `ck.bin` (`L=0..7`), starting from untouched `merged_rh_ns_orth.sp`, calibrating neuron selection and scalar gain `alpha` strictly on `cal` (`split == 0`) with `cal_ret_flips == 0`.

### C1. Primary Task 0 (`bool_equiv`, Unseen Masks `311, 623, 709, 941, 1021`)

| Arm | `k` | Neuron `j` | `alpha` | `cal` Acc | `held` Acc | `held_pos` Acc (Margin) | `held_neg` Acc (Margin) | Retention `20/20` (Flips) | Ret Max / Mean Drift | Verdict |
|---|---:|---:|---:|---:|---:|---|---|---|---:|---|
| `baseline_zero_wd` | 0 | 0 | `0.0` | `80%` | `40%` | `40%` (`-0.093593`) | `40%` (`+0.032983`) | `100%` (`0`) | `0.000000` / `0.000000` | Parent fails both polarities |
| **`rank1_single_feat`** | **1** | **481** | **`4.0`** | **`90%`** | **`50%`** | **`60%` (`+0.039336`)** | **`40%` (`+0.032983`)** | **`100%` (`0`)** | **`0.000000` / `0.000000`** | **`+0.132929` causal shift, `0` drift; ReLU 1-polarity ceiling** |
| `ctrl_sign_flip` | 1 | 481 | `-4.0` | `50%` | `30%` | `20%` (`-0.226531`) | `40%` (`+0.032983`) | `100%` (`0`) | `0.000000` / `0.000000` | Symmetric reversal (`-0.132938`) |
| `ctrl_rand_dir_1..10` (`K=10`) | 1 | 481 | `4.0` | `80%` | `40%` | `40%` (`-0.0958..-0.0758`) | `40%` (`+0.032983`) | `100%` (`0`) | `0.000000` / `0.000000` | `10/10` fail (`7.5x` weaker) |
| `ctrl_rand_feat_1..10` (`K=10`) | 1 | rand | `4.0` | `40..80%` | `40..50%` | `8/10` flat; `2/10` collapse `held_neg` to `0%` | `0..40%` | `100%` (`0`) | up to `0.179775` | `10/10` lack class selectivity |
| `ablation_multifeat_k2` | 2 | bidir | `2.0` | `90%` | **`70%`** | `40%` (`-0.171236`) | **`100%` (`-0.500494`)** | **`100%` (`0`)** | **`0.000000` / `0.000000`** | Bidirectional rank-1 (`+30%` held) |
| **`ablation_multifeat_k4`** | **4** | **bidir** | **`4.0`** | **`90%`** | **`70%`** | **`40%` (`+0.061618`)** | **`100%` (`-1.164757`)** | **`100%` (`0`)** | **`0.000000` / `0.000000`** | **Peak gap `+1.226375`, `0.000000` drift!** |
| `ablation_multifeat_k8` | 8 | bidir | `8.0` | `100%` | `70%` | `40%` (`-0.122236`) | `100%` (`-2.676111`) | `100%` (`0`) | `0.022218` / `0.002344` | Mild retention drift starts |
| `ablation_multifeat_k16` | 16 | bidir | `4.0` | `100%` | `70%` | `40%` (`+0.015318`) | `100%` (`-1.438671`) | `100%` (`0`) | `0.023020` / `0.003468` | Same `70%` held plateau |
| `disk_uncached_r1` | 1 | 481 | `4.0` | `90%` | `50%` | `60%` (`+0.039336`) | `40%` (`+0.032983`) | `100%` (`0`) | `0.000000` / `0.000000` | **`0` bit diffs across `81,920` logits** |

### C2. Honest Cross-Task Dose-Response (Tasks 0, 1, and 2)

| Task | Step B `FFN_PRE_WD` Held Sep | `k=1` Rank-1 (`j*`, `alpha`) | `k=1` Result (`held_acc`, margin shift, `ret`) | Best Multi-Feature Rank-1 (`k`, `held_acc`, `ret_flips`) | Disk Uncached Bit Diffs | Bit-Exact Rollback | Honest Classification |
|---|---:|---|---|---|---|---:|---|
| **Task 0 (`bool_equiv`)** | **`100%`** | `j=481`, `alpha=4.0` | `40% -> 50%`, `held_pos +0.133`, `20/20` (`0.000000` drift) | `k=4`: **`70%` (`+1.226` gap, `0` flips, `0.000000` drift)** | `0` | **`1` (`7c2834bb...`)** | **PARTIAL_RANK1_SOLVED_AT_K2_K4** |
| **Task 2 (`math_crit`)** | `60%` | `j=891`, `alpha=64.0` | `50% -> 50%` (`held_neg 0% -> 20%`, `-3.368` shift; `held_pos 100% -> 80%`), `20/20` | `k=8/16`: `60%` (`1-2` ret flips) | `0` | **`1` (`7c2834bb...`)** | **PARTIAL_MARGIN_SHIFT_CEILING** |
| **Task 1 (`bound_cmp`)** | `50%` | `j=282`, `alpha=48.0` | `50% -> 40%` (`held_neg` stays `0%`), `20/20` | `k=8`: `60%` (`1` ret flip) | `0` | **`1` (`7c2834bb...`)** | **HARD_FEATURE_CAPACITY_CEILING** |

### D. Exact Bit-for-Bit Rollback and Read-Only Safety Verification

- Original `/home/drakestapleton/work/omega_principia_1/strands/merged_rh_ns_orth.sp`:
  - Pre-run SHA-256:  `7c2834bb5e83d47bc20ca416b6120fc70e329094cceaad8bd54dbfd4bd6d5341`
  - Post-run SHA-256: `7c2834bb5e83d47bc20ca416b6120fc70e329094cceaad8bd54dbfd4bd6d5341` (100% untouched!)
- Rollback on transient wired `.sp` copies (immediately unlinked after SHA-256 check):
  - Task 0 wired SHA-256: `e1db1ad8e97108cab52eadb83ce05e8975c66439744cba4848b37bf964c63a8f` -> rollback SHA-256: **`7c2834bb5e83d47bc20ca416b6120fc70e329094cceaad8bd54dbfd4bd6d5341`** (`bit_exact_rollback=1`)
  - Task 1 wired SHA-256: `bebbe992dddfac2dd7331e5d0031d8bcb9f8632c0e3ce7fc5bebe9ae80a33425` -> rollback SHA-256: **`7c2834bb5e83d47bc20ca416b6120fc70e329094cceaad8bd54dbfd4bd6d5341`** (`bit_exact_rollback=1`)
  - Task 2 wired SHA-256: `ff7fed9bb2dc317cd7315baeafc455f87c337a7d4a3abe7604c539ab1cf69472` -> rollback SHA-256: **`7c2834bb5e83d47bc20ca416b6120fc70e329094cceaad8bd54dbfd4bd6d5341`** (`bit_exact_rollback=1`)
- Compact disk footprint of `/home/drakestapleton/work/omega-immortal-runs/dormant/`: **`88 KiB`** (`0` transient `.sp` files remaining; `< 25 MiB` cap).

---

## Exact Artifact Checksums and Reproducible Verification Commands

| Artifact | Size | SHA-256 Digest |
|---|---:|---|
| `om/p_dormant_probe.om` | Pure-OM-2 source | `5a1e7af89adc998e311b841400d2d7b4514a9d6e13438f537953a75eee9c230a` |
| `tests/test_dormant.sh` | End-to-end gate (`33/33 PASS`) | `a73f1cfca8d3374eb302543325163a50bc2b4c4711801a53e1bfa6fa53285da6` |
| `build/p_dormant_probe` | Native AArch64 ELF | `d4b31fe91cf3e8af62afa18b7ba460e24403497a6ec896bfd37ffd26cbe9040c` |
| `/home/drakestapleton/work/omega-immortal-runs/dormant/dormant_tensors.tsv` | `8,050 B` | `b8102a0c254aeb83755fd6299144670ff6ca5fb63ae25c3ac19ab40ab8a264ec` |
| `/home/drakestapleton/work/omega-immortal-runs/dormant/dormant_siblings_cmp.tsv` | `2,128 B` | `d501783d6c61d9673f39d7ce5359428e410589f8b8a976fe65f6db56b9522650` |
| `/home/drakestapleton/work/omega-immortal-runs/dormant/dormant_features.tsv` | `12,136 B` | `4536a9c3efe84c006a09ba75ab7ebe4cc8f06f651fa74bf3b569edc40b0cd528` |
| `/home/drakestapleton/work/omega-immortal-runs/dormant/dormant_rank1_eval.tsv` | `13,316 B` | `7eeb898a049338ca86079b1a9f382c5f7dffd40bc98dd8fa6d74c2ed9f19f0c9` |
| `/home/drakestapleton/work/omega-immortal-runs/dormant/dormant_prompts.tsv` | `8,063 B` | `d2db6af4c0c408cdb12c31cb018b5d0e424119e9c4b5c875539b68a64ca38165` |
| `/home/drakestapleton/work/omega-immortal-runs/dormant/dormant_rank1_task0.omrd01` | `3,136 B` | `4822ee9a694e9a15d3adac0e841b1173ef6ddd43e88f5353fd967584593e9b39` |
| `/home/drakestapleton/work/omega_principia_1/strands/merged_rh_ns_orth.sp` (RO) | `14,165,040 B` | `7c2834bb5e83d47bc20ca416b6120fc70e329094cceaad8bd54dbfd4bd6d5341` |
| `/home/drakestapleton/work/arxiv-model/run/gb10/ck.bin` (RO) | `380,003,448 B` | `f9d54a025c6c8bbf80d95060726c781c0d273d049bb533269bd1b3a8f1dada3a` |

### Reproducible Verification Commands

```sh
# 1. Full automated verification suite (33/33 checks: pins, inspector, bit-exact omc, Steps A-D, 6 NCs, rollback, disk cap)
sh /home/drakestapleton/workspace/omega-immortal/tests/test_dormant.sh

# 2. Exhaustive 4,096-token held-out identity & 4,096-vocab-ID finiteness checks
taskset -c 0-5,9-12 /home/drakestapleton/workspace/omega-immortal/build/p_dormant_probe eval-identity \
  /home/drakestapleton/work/arxiv-model/run/gb10/ck.bin \
  /home/drakestapleton/work/omega_principia_1/strands/merged_rh_ns_orth.sp \
  /home/drakestapleton/work/arxiv-model/run/held.tok 16

taskset -c 0-5,9-12 /home/drakestapleton/workspace/omega-immortal/build/p_dormant_probe eval-vocab4096 \
  /home/drakestapleton/work/arxiv-model/run/gb10/ck.bin \
  /home/drakestapleton/work/omega_principia_1/strands/merged_rh_ns_orth.sp

# 3. Receipt lint & Unicode dash check (0 errors, 0 warnings, 0 em/en dashes)
node /home/drakestapleton/workspace/omega-harness/cli/dist/receipt-lint-cli.js all \
  /home/drakestapleton/workspace/omega-immortal/docs/evidence/DORMANT-SUBSTRATE-RECEIPT.md
```
