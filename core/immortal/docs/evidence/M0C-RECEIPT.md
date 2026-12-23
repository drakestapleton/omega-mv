# Milestone 0C Evidence Receipt: 6-Step Semantic Dependency, Weight-Free Reconstruction, and Explicit Interference Atlas (`OMIA01`)

**What this unlocks:** Instead of treating neural weights as opaque blobs that break whenever edited or replaced, Milestone 0C proves on live DGX Spark silicon that an AI capability can be extracted into a compact, weight-free binary mechanism contract (`OMUM01`), selectively knocked out, rebuilt from scratch into a brand-new previously silent neuron without touching the original weights, composed safely alongside a second independently extracted mechanism using an explicit cumulative interference atlas (`OMIA01`), and transferred onto different training checkpoints (`C3` and `C4`). Just as importantly, this receipt documents every negative result, null ablation, shared-mechanism collateral drop, variable-swap leakage, and early truncation bug honestly.

**Scope and Status:**
- **Steps 1 through 5 (Open Development Suite, 24 tasks):** **VERIFIED** on live DGX Spark ARMv9 silicon using Pure Seeded OM-2 (`omc` pinned `6ac2b1e7...`, `taskset -c 0-5,9-12`).
- **3-Way Meaning vs Outermost-Operator vs Surface-Syntax Factorial Probe:** **VERIFIED** on both C5 (`N1229`) and C3 (`N3612`).
- **Step 6 (Unseen Sealed Generalization Suite):** **`NOT_RUN`** by `cortex-0c` by protocol; `/home/drakestapleton/work/omega-immortal-sealed/` was never opened or inspected and remains under exclusive custody of `@verifier`.

---

## 1. Immutable Parent Checkpoints and Toolchain PINs (Pre- and Post-Run Verified)

Every parent checkpoint inside `/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/` remained strictly read-only and bit-identical before and after all Milestone 0C runs:

| Artifact | Path | Verified SHA-256 (Pre and Post) |
|---|---|---|
| Pinned `omc` compiler | `/home/drakestapleton/omega-mv/seed/out/omc` | `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` |
| Parent `C5` (`frozen/A`) | `/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/wsp-astra-63/frozen/A` | `063aa2377d560295fb59226ab4373ede85e0ab01c269b3e893edd1c8705d6ed1` |
| Transfer Target `C4` | `/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/loop/models/c4/student.omc1` | `20646070ce982f7990e2a1c95943940b37f6a7206cbd6361336814ff32a45656` |
| Transfer Target `C3` | `/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/loop/models/c3/student.omc1` | `43ab0a7994db0d7e1ae50e4bdf2978e1fc47233e916758fc55a2e17905f63a9f` |
| Runner `rsi-raw` | `/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/loop/bin/rsi-raw` | `bfa23dd2b1bcfc550d99a7c44d4fde07a644071b3dc056ccb336d0e4fc747ed9` |
| Tokenizer `merges4096.bin` | `/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/data/merges4096.bin` | `4fd61161e6903eb75b0c0ba427b010ab5de4977e1a920be788366f811446c996` |

---

## 2. Pure Seeded OM-2 Deliverables and Static Audit

Zero C, zero `gcc`, zero Python, and zero shell hot-path logic were used. All 7 Pure Seeded OM-2 programs compile cleanly under pinned `omc` and pass `omega-inspector scan --strict` with `verdict=CLEAN` (`reg_over=0, decl_after_fn=0, unbounded_while=0, call_cycles=0`):

| File | LOC | Inspector `--strict` | SHA-256 |
|---|---:|---|---|
| [om/cortex_ir.om](file:///home/drakestapleton/workspace/omega-immortal/om/cortex_ir.om) | 1,487 | `CLEAN` (`rc=0`) | `e13334f8d2983d1fc3dec89fe8ab81c31e5800ee0839d7ad99a8e357a1da3053` |
| [om/atlas_omia.om](file:///home/drakestapleton/workspace/omega-immortal/om/atlas_omia.om) | 957 | `CLEAN` (`rc=0`) | `257629796f5865c7a9dc3436708f37335eaf48befa33b92db3bc6fe30c77450e` |
| [om/p0c_meaning_vs_op.om](file:///home/drakestapleton/workspace/omega-immortal/om/p0c_meaning_vs_op.om) | 1,152 | `CLEAN` (`rc=0`) | `13a3d1d44bbf82819143caf4a9e8c856acdf2a7e62a7de9f2f6692a6614efd27` |
| [om/p0c_extract.om](file:///home/drakestapleton/workspace/omega-immortal/om/p0c_extract.om) | 1,272 | `CLEAN` (`rc=0`) | `66cd33b3e6380604a6aff65a0de301173343b48c81ca1eecefce27adb8094a41` |
| [om/p0c_reconstruct.om](file:///home/drakestapleton/workspace/omega-immortal/om/p0c_reconstruct.om) | 1,178 | `CLEAN` (`rc=0`) | `3bf93a6b550650cf142c8ec718b500bf84cf7e4b4944f9d3c8b62acf43dd8035` |
| [om/p0c_compose.om](file:///home/drakestapleton/workspace/omega-immortal/om/p0c_compose.om) | 1,255 | `CLEAN` (`rc=0`) | `686d864fc7908d10a3a20e2d4fbc39ebd2ae6c888353d0c0deb0692179dd759e` |
| [om/p0c_transfer.om](file:///home/drakestapleton/workspace/omega-immortal/om/p0c_transfer.om) | 1,108 | `CLEAN` (`rc=0`) | `8d9f82ae7d770a20fd2602e7aac43b2acc39313a44e3e1273b4fa428258f7313` |
| [spec/OMUM01.md](file:///home/drakestapleton/workspace/omega-immortal/spec/OMUM01.md) | 102 | Spec + Lint `PASS` | `6b2b6d3cc5f61c6c2afeecbfd69f2560ffed84fd1dd3ebf68f9abaada982b9e5` |
| [spec/OMIA01.md](file:///home/drakestapleton/workspace/omega-immortal/spec/OMIA01.md) | 74 | Spec + Lint `PASS` | `38dcb0fdfd966db027cedef0b80c40da2425e4162e07965abbf7199136449f2b` |

---

## 3. Critical Negative Finding: 3-Way Meaning vs Outermost-Operator vs Surface-Syntax Probe

Before trusting any single-neuron label as "pure Boolean semantics", `build/p0c_meaning_vs_op` tested Astra's flagship circuits (`C5 N1229` via `Z5P.words` and `C3 N3612` via `Z3P.words`) across a 27-prompt factorial grid: 3 arms x 3 variants (2 surface phrasings + swapped `(b, a)` order) x 3 masks (`{623, 650, 748}`).

- **Arm 1 (`(a XOR b) AND m`):** Target meaning, outermost `AND`.
- **Arm 2 (`(a AND m) XOR (b AND m)`):** Identical Boolean meaning (proved equal by 4-point fingerprint `94318b8e...`), outermost `XOR`.
- **Arm 3 (`a XOR (b AND m)`):** Different Boolean meaning (witness `a=16, b=0, m=623 -> 0 vs 16`), outermost `XOR`.

### Observed Results (Honest Classification: `OUTERMOST_OPERATOR_SPELLING`)

| Checkpoint / Neuron | Arm 1 Mean Act / Delta | Arm 2 Mean Act / Delta | Arm 3 Mean Act / Delta | Residual Cosine d19 (`A1-A2` Meaning vs `A2-A3` Op) | Phrase Shift (`milli`) | Swap Shift (`milli`) | Verdict |
|---|---:|---:|---:|---|---:|---:|---|
| `C5` (`frozen/A`) / `N1229` (`Z5P.words`) | `8.478` / `+7.882` (9/9 AND) | `1.847` / `+2.369` (0/9 AND; flips Arm 2a `-0.844 -> +1.306`) | `0.207` / `+0.287` (`0.000` on 3a/3b; **leaks `0.540..0.684` on swapped 3c**) | `0.681` vs **`0.755`** (`OPERATOR_CLUSTER` at depths 9, 17, 18, 19) | `553` | `920` | **`OUTERMOST_OPERATOR_SPELLING`**, `layer_split=NO` |
| `C3` (`c3/student.omc1`) / `N3612` (`Z3P.words`) | `7.782` / `+9.062` (9/9 AND) | `1.317` / `+1.848` | `1.046` / `+1.507` (**leaks `2.699..3.446` on swapped 3c**, `patch_delta +3.90..+4.98`) | `0.746` vs **`0.841`** (`OPERATOR_CLUSTER` at depths 9, 17, 18, 19) | `3,403` | `772` | **`OUTERMOST_OPERATOR_SPELLING`**, `layer_split=NO` |

**Concrete engineering consequence:** Neither `N1229` nor `N3612` implements phrasing-invariant Boolean equivalence; both track outermost-operator spelling and leak onto swapped `(b, a)` Arm 3c prompts (`"Bitwise and a with M and then xor with b"`). Because of this finding, our `m1.omum01` extraction and reconstruction probes explicitly include swapped `(b, a)` Arm 3c exclusion cues, driving `neg_leak_max` to `0.000` on every Step 3-5 synthesis.

Evidence TSVs:
- `/home/drakestapleton/work/omega-immortal-runs/0c/meaning_vs_op/c5_n1229.tsv` (`a18f87a414d3c629d5dd9fcc3e6dafe42380abf647820eef9718f6cbb3707307`)
- `/home/drakestapleton/work/omega-immortal-runs/0c/meaning_vs_op/c3_n3612.tsv` (`22fa4b5ff1dd8349590bc972163261b4e0bdef74d15fad55af0a5c467bf832ff`)

---

## 4. Steps 1 through 5 End-to-End Live-Silicon Results (Open 24-Task Dev Suite)

Open development suite (`/home/drakestapleton/work/omega-immortal-runs/0c/exp/dev/`): 24 tasks across 6 families (`mask_outer_and` x6 [M1], `array_count` x6 [M2], `mask_outer_xor` x4 [near-neighbor contrast including swapped `(b, a)`], `cut` x4, `scale` x2, `digits` x2), using constants disjoint from `probes_m1.tsv` and `probes_m2.tsv`. All 15 evaluation directories passed `cortex_ir check-verdict` (`15/15 VERDICT_CHECK_OK`).

| Run / Candidate Pack | Step | `mask_outer_and` (M1) | `array_count` (M2) | `mask_outer_xor` | `cut` | `scale` | `digits` | Total | Outcome & Honest Mechanistic Notes |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `C5` (`frozen/A`) | Base | 6/6 | 6/6 | 4/4 | 4/4 | 2/2 | 2/2 | **24/24** | Intact parent baseline |
| `C4` (`c4/student.omc1`) | Base | 6/6 | 6/6 | 4/4 | 4/4 | 2/2 | 2/2 | **24/24** | Intact C4 baseline |
| `C3` (`c3/student.omc1`) | Base | 6/6 | **2/6** | 0/4 | 1/4 | 2/2 | 2/2 | **13/24** | Naturally fails 4/6 `array_count` (`ret xor` on 3, `le` vs `ge` on `d-11`) |
| `c5_ablate_m1` (v1, 48 full-row) | 2 (Null) | 6/6 | 6/6 | 4/4 | 4/4 | 2/2 | 2/2 | **24/24** | **NULL:** high redundancy (`982/1000`); 48 net-dot neurons insufficient |
| `c5_dmg_m1` (v1, 48 contrast) | 2 (Null) | 6/6 | 6/6 | 4/4 | 4/4 | 2/2 | 2/2 | **24/24** | **NULL:** margin drop `-2.9` out of `+10.48`; stopped too early |
| `c5_dmg_m2` (v1, 48 contrast) | 2 (Null) | 6/6 | 6/6 | 4/4 | 4/4 | 2/2 | 2/2 | **24/24** | **NULL:** redundancy `988/1000`; 48 neurons insufficient |
| `c5_dmg_m1.omc1` (v2, 68 locked) | **2 (M1)** | **0/6** | 6/6 | 4/4 | 4/4 | 2/2 | 2/2 | **18/24** | **SUCCESS:** 100% selective M1 knockout (`5` wrong, `1` nocompile), **0/18 collateral**; rollback bit-exact to `C5` |
| `c5_dmg_rand68.omc1` (seed 17329) | **2 (NegCtrl)** | 6/6 | 6/6 | 4/4 | 4/4 | 2/2 | 2/2 | **24/24** | **SUCCESS (Control):** matched 68-neuron random non-locked ablation causes 0 drops |
| `c5_dmg_m2.omc1` (v2, 106 locked) | **2 (M2)** | 6/6 | **0/6** | 4/4 | 4/4 | 2/2 | **0/2** | **16/24** | **PARTIAL (Shared Mech):** 100% M2 knockout, **0/16** drop on non-`ret s` families; **honest collateral `digits 0/2`** because `digits` shares `ret s` vs `ret xor` |
| `c5_dmg_both.omc1` (171 locked) | **2 (Dual)** | **0/6** | **0/6** | **3/4** | 4/4 | 2/2 | **0/2** | **9/24** | **PARTIAL (Cumulative):** both M1 and M2 knocked out; cumulative dual ablation adds 1 collateral drop on `mask_outer_xor` (`d-14`) |
| `c5_recon_m1.omc1` (`N2`, no `frozen/A`) | **3 (M1)** | **6/6** | 6/6 | 4/4 | 4/4 | 2/2 | 2/2 | **24/24** | **SUCCESS:** weight-free recovery `0/6 -> 6/6` (`pos_m0=-4.029 -> +15.190, neg_leak=0.000`), 0 collateral |
| `c5_recon_m1_negE.omc1` (sign-flip) | **3 (NegCtrl)** | **0/6** | 6/6 | **0/4** | 4/4 | 2/2 | 2/2 | **14/24** | **FAILURE (Control):** counterfactual E sign-flip fails M1 (`0/6`) and breaks `mask_outer_xor` (`0/4`) |
| `c5_recon_m2` (v1, 48B trunc bug) | 3 (Fail) | 6/6 | **0/6** | 4/4 | 4/4 | 2/2 | **0/2** | **16/24** | **FAILURE (Caught & Fixed):** 48B `prefix_bytes` truncated 66B M2 loop prefix before `ret`; fixed via 384B probe (`128B` prefix, fail-closed `rc=65`) |
| `c5_recon_m2.omc1` (`N0`, no `frozen/A`) | **3 (M2)** | 6/6 | **6/6** | 4/4 | 4/4 | 2/2 | **2/2** | **24/24** | **SUCCESS:** weight-free recovery `0/6 -> 6/6` (`pos_m0=-6.108 -> +13.217, neg_leak=0.000`) **plus shared-mechanism positive reinforcement `digits 0/2 -> 2/2`** with zero `digits` probes |
| `c5_comp_naive.omc1` (`mode=0`) | **4 (Naive)** | **6/6** | **6/6** | **0/4** | 4/4 | 2/2 | **2/2** | **20/24** | **PARTIAL (Interference):** restores M1+M2+`digits`, **destroys `mask_outer_xor` `3/4 -> 0/4`** (`leak_u1_on_m2=3.886, leak_u2_on_m1=4.151, leak_ctrl=18.343`) |
| `c5_comp_omia.omc1` (`mode=1`, `N2+N15`) | **4 (OMIA01)** | **6/6** | **6/6** | **3/4** | 4/4 | 2/2 | **2/2** | **23/24** | **SUCCESS:** restores M1 (`6/6`), M2 (`6/6`), `digits` (`2/2`) with **0.000 mutual cross-leakage** and **0 new regressions** vs `c5_dmg_both` (`+3` over naive) |
| `c4_dmg_m1.omc1` (63 locked) | 5 (C4 Base) | **0/6** | 6/6 | **3/4** | 4/4 | 2/2 | 2/2 | **17/24** | C4 damaged baseline (1 minor collateral on `d-15`) |
| `c4_transfer_m1.omc1` (`N1`, from C5 `m1`) | **5 (C4)** | **6/6** | 6/6 | **4/4** | 4/4 | 2/2 | 2/2 | **24/24** | **SUCCESS:** weight-free transfer from C5 `m1.omum01` onto C4 (`pos_m0=-4.580 -> +15.300, neg_leak=0.000`); restores M1 `0/6 -> 6/6` and `mask_outer_xor 3/4 -> 4/4` |
| `c3_transfer_m2.omc1` (`N2`, from C5 `m2`) | **5 (C3)** | 6/6 | **5/6** | 0/4 | 1/4 | 2/2 | 2/2 | **16/24** | **SUCCESS (0-Ablation Transfer):** unmodified C3 jumps `array_count 2/6 -> 5/6` (`+3`, 0 regressions, `neg_leak=0.000`); sole remaining miss `d-11` already emits `ret s` and fails upstream on C3's `ge`/`le` comparator |

---

## 5. Cumulative Explicit Interference Atlas (`OMIA01`, Amendment #5) and Predictive Gain Proof

Binary atlas: `/home/drakestapleton/work/omega-immortal-runs/0c/exp/atlas/m0c_atlas.omia01` (`SHA-256 0a920bd0a3d67e4f2922120140c734f8d0d6ed8145896806e2e1ea5869ca21f0`).
Contains **18 chronological real experimental runs** covering all 4 outcome classes (`success=7, partial=6, null=3, failure=2`) and all 7 required interference dimensions (`d1_pos`, `d2_dest`, `d3_sh`, `d4_red`, `d5_ctx`, `d6_dep`, `d7_rec`).

### Strictly Causal Prequential Calibration Improvement (`atlas_omia calibration`)

| Evaluation Split | Held-Out Runs (`n_eval`) | Cold-Start MAE (`milli`) | `OMIA01` Atlas MAE (`milli`) | MAE Reduction | Cold-Start RMSE | `OMIA01` Atlas RMSE | Status |
|---|---:|---:|---:|---:|---:|---:|---|
| `split_k = 6` (runs 7..18) | 12 | `255` | **`65`** | **`74%`** | `285` | **`137`** | **`IMPROVED`** (`rc=0`) |
| `split_k = 8` (runs 9..18) | 10 | `259` | **`70`** | **`72%`** | `284` | **`149`** | **`IMPROVED`** (`rc=0`) |

Notably, prior to Step 4 naive composition (run 14), `OMIA01` warned of severe interference (`pred_atlas=1183`, observed `750`, 3 tasks destroyed), whereas prior to Step 4 `OMIA01`-guided composition (run 15), it predicted `pred_atlas=0` and observed collateral was `0`. Full 18-row 7-dimension dump is archived at `/home/drakestapleton/work/omega-immortal-runs/0c/exp/atlas/m0c_atlas_dump.tsv`.

---

## 6. Verification Suite (`tests/test_0c.sh`) and Handoff Paths for `@verifier` (Step 6)

Reproducible verification command:
```sh
timeout 120s sh /home/drakestapleton/workspace/omega-immortal/tests/test_0c.sh
```

### Exact Candidate Pack, `OMUM01`, and `OMIA01` Paths for `@verifier` Step 6 Sealed Evaluation

| Artifact | Path | SHA-256 |
|---|---|---|
| `m1.omum01` (weight-free M1 contract) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/omum/m1.omum01` | `9b2670a32ee9c561759dfd7c7c76e91aaf873f6f36761b7f36a598e36423e2e4` |
| `m2.omum01` (weight-free M2 contract) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/omum/m2.omum01` | `c26765ed4b25be1466cb64c0fcd1c2c383315a4f4eb365a0e2a0000ac818ebc7` |
| `m1_rebuilt_c5.omum01` (`N2` bound) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/omum/m1_rebuilt_c5.omum01` | `20db1ba9dcf400307988f0a96fb23a6f769927fdeffaa53df3d5261c286fbd7a` |
| `m2_rebuilt_c5.omum01` (`N0` bound) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/omum/m2_rebuilt_c5.omum01` | `5e537c72d289233234dcef22d8e97f5ba279f5663b6b3c59d119f3e3bf7544d8` |
| `composed_c5.omum01` (`N2+N15` bound) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/omum/composed_c5.omum01` | `60099104ab0bbbbc65961a6374f8fbea6626d8ce1872b5da421ea451370c6b0d` |
| `m2_transfer_c3.omum01` (`N2` bound) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/omum/m2_transfer_c3.omum01` | `fdd72eca06bf33296be9573d04c8400fad6fb217b203e4fff2497b0792705956` |
| `m1_transfer_c4.omum01` (`N1` bound) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/omum/m1_transfer_c4.omum01` | `3467846b3866fe4a90f76577a6601ca55461a38903fa5b9fbd383b573917a690` |
| `m0c_atlas.omia01` (18-run `OMIA01` atlas) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/atlas/m0c_atlas.omia01` | `0a920bd0a3d67e4f2922120140c734f8d0d6ed8145896806e2e1ea5869ca21f0` |
| `c5_dmg_m1.omc1` (Step 2 M1 ablated) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/models/c5_dmg_m1.omc1` | `38875d4d6e3940863f830e8f9c4a773be4a6692db7195052a08f74ba340480b8` |
| `c5_dmg_m2.omc1` (Step 2 M2 ablated) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/models/c5_dmg_m2.omc1` | `80dfa8c80d32637b869276f3364419e9d394e6fabdf5a05e079417d2a457cfbc` |
| `c5_dmg_both.omc1` (Step 2 dual ablated) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/models/c5_dmg_both.omc1` | `614162f077b232140c40c53842bad7c89898789b756b45b5c12e97a5bc7b2313` |
| `c5_dmg_rand68.omc1` (Step 2 random ctrl) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/models/c5_dmg_rand68.omc1` | `b18ee6066b7cdf50ebfe6154f336a5de2d9f188e5943ff230b06f8c8e1af7ee3` |
| `c5_recon_m1.omc1` (Step 3 M1 rebuilt) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/models/c5_recon_m1.omc1` | `1a664d60b1b4af91b7189670463a91cc8e0f96852e2baf09b636d14a18e1e962` |
| `c5_recon_m1_negE.omc1` (Step 3 neg ctrl) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/models/c5_recon_m1_negE.omc1` | `9439a8de49fc83d0f7c5705d8d737bdd37821df7212200570b94318b6f6bd225` |
| `c5_recon_m2.omc1` (Step 3 M2 rebuilt) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/models/c5_recon_m2.omc1` | `b73ec3e3a177a35afe909e8842bf6486fd0b542a446d845c26a6762f8aeee7f2` |
| `c5_comp_naive.omc1` (Step 4 naive) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/models/c5_comp_naive.omc1` | `9f7d8f3b4e714a9b5e854185c13f499a271bdcacd7ff32009c730d560ee67943` |
| `c5_comp_omia.omc1` (Step 4 OMIA01) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/models/c5_comp_omia.omc1` | `557f4571ff4a6000c1edef5468ec8c24639ed6ac5296ca16b2b12c9fb5427c44` |
| `c4_dmg_m1.omc1` (Step 5 C4 damaged) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/models/c4_dmg_m1.omc1` | `8dbf834bd1527d1f34526a01da5f5695240a20df5e9ae6e41859a834de302ac5` |
| `c4_transfer_m1.omc1` (Step 5 C4 transfer) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/models/c4_transfer_m1.omc1` | `fc04851bae80d80c89ba59eabcd1dadce311383b0d007facc1d7a33401c5af87` |
| `c3_transfer_m2.omc1` (Step 5 C3 transfer) | `/home/drakestapleton/work/omega-immortal-runs/0c/exp/models/c3_transfer_m2.omc1` | `0641ccf55df56a4ad6da47a228cc884cb7f997ab6e8216734a894200ac4a54f9` |
