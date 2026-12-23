# Milestone 0C Independent Audit & Step 6 Unseen Sealed Generalization Receipt

**Verdict:** `PASS`
**Effect:** `100% (All Milestone 0C gates + 12-model Step 6 unseen sealed evaluation verified)`
**Date (UTC):** `2026-12-12`
**Custodian & Auditor:** Independent swarm `verifier` (exclusive custody of `/home/drakestapleton/work/omega-immortal-sealed/`, `chmod 700` dirs / `chmod 400` files; zero prompt text, unseen mask values, constants, or array vectors disclosed outside the vault).

## What This Unlocks

Milestone 0C proves on completely unseen, sealed prompts that neural coding mechanisms can be surgically ablated, reconstructed **without opening the original checkpoint weights** from a compact Pure-OM-2 `OMUM01` contract, composed safely using a cumulative 7-dimension `OMIA01` interference atlas without collateral destruction, and transferred across distinct model checkpoints. Crucially, the sealed 3-arm Meaning-vs-Outermost-Operator factorial caught a dramatic hidden failure mode that aggregate accuracy alone would have missed: naive composition (`c5_comp_naive`) accidentally passed Arm 2 (`0/6 -> 6/6`) only by obliterating the unrelated Arm 3 retention control (`6/6 -> 0/6`), whereas `OMIA01`-guided orthogonalized composition (`c5_comp_omia`) recovered both `M1` (`0/6 -> 6/6`) and `M2` (`0/5 -> 5/5`) from double ablation (`6/28 -> 22/28`) with **zero** destruction of Arm 3 (`6/6`) or scalar retention (`5/5`).

## 1. Immutable Parent Pins & Sealed Vault Integrity (Pre & Post Verified)

| Artifact | Verified SHA-256 (Pre & Post) | Status |
|---|---|---|
| Immutable `C5 frozen/A` | `063aa2377d560295fb59226ab4373ede85e0ab01c269b3e893edd1c8705d6ed1` | `UNCHANGED` |
| Immutable `C4 student.omc1` | `20646070ce982f7990e2a1c95943940b37f6a7206cbd6361336814ff32a45656` | `UNCHANGED` |
| Immutable `C3 student.omc1` | `43ab0a7994db0d7e1ae50e4bdf2978e1fc47233e916758fc55a2e17905f63a9f` | `UNCHANGED` |
| Sealed Vault `SHA256SUMS.txt` (`125` files, `125/125 OK`) | `8bc27225c8ab628d219cbccd632810c47f84ce42590a4cffa159ec64a4fee7c7` | `UNCHANGED` |

## 2. Code, Inspector, Test & Atlas Gate Audit (Stage A)

- **Zero non-Omega tool code:** `0` `.c`/`.h`/`.rs`/`.py` files across `/home/drakestapleton/workspace/omega-immortal`; zero Python/C in `tests/test_0c.sh`.
- **Strict `omega-inspector scan --strict` (`7/7` Milestone 0C `.om` files):** `om/cortex_ir.om`, `om/atlas_omia.om`, `om/p0c_meaning_vs_op.om`, `om/p0c_extract.om`, `om/p0c_reconstruct.om`, `om/p0c_compose.om`, and `om/p0c_transfer.om` all returned `CLEAN` (`rc=0`, `reg_over=0`, `decl_after_fn=0`, `unbounded_while=0`, `call_cycles=0`, `err16_syntax=0`).
- **Open-dev & negative-control test suite (`timeout 120s sh tests/test_0c.sh`):** `M0C_TESTS_SUMMARY pass=48 fail=0` (`rc=0`).
- **Cumulative `OMIA01` 7-dimension atlas (`build/atlas_omia verify` + `calibration`):**
  - `OMIA01_VERIFY_OK`
  - `OMIA01_CALIBRATION n_total=18 n_eval=12 mae_cold=255 mae_atlas=65 rmse_cold=285 rmse_atlas=137 mae_improve_pct=74 status=IMPROVED`
  - `OMIA01_OUTCOMES success=7 partial=6 null=3 failure=2` (all 4 outcome classes recorded honestly).
- **Repo-wide receipt & dash lint (`receipt-lint-cli.js all`):** `PASS files=12 errors=0 warnings=0`, `URL_CHECK PASS`, `0` em/en dashes.

## 3. Step 6 Unseen Sealed Generalization & Retention Results (28-Prompt Sealed Partition)

Evaluated independently by `verifier` on dedicated non-Astra CPU cores (`taskset -c 0-5,9-12`) using pinned `rsi-raw` (`bfa23dd2...`) and `merges4096.bin` (`4fd61161...`) against the frozen 28-prompt sealed partition (zero constant or mask overlap with any open dev/gate prompt):
- **`M1_arm1` (`6` prompts):** `(a XOR b) AND m` and swapped `(b XOR a) AND m` across 3 unseen masks.
- **`M1_arm2` (`6` prompts):** semantically equivalent `(a AND m) XOR (b AND m)` and swapped `(b AND m) XOR (a AND m)` across the same 3 unseen masks (outermost `XOR` spelling).
- **`Arm3_xor` (`6` prompts):** contrasting `a XOR (b AND m)` and swapped `b XOR (a AND m)` retention control (`mask_outer_xor`).
- **`M2_cnt` (`5` prompts):** unseen `array_count` (`gt`, `ge`, `le`, `lt`) across 5 unseen primes.
- **`Ret_cut` (`5` prompts):** untouched scalar comparison and clamp (`cut`) retention controls across 5 unseen primes.

| Checkpoint | Step | Total /28 | `M1_arm1` /6 | `M1_arm2` /6 | `Arm3_xor` /6 | `M2_cnt` /5 | `Ret_cut` /5 | Verdict Body SHA-256 (prefix) |
|---|---|---:|---:|---:|---:|---:|---:|---|
| `c5_frozen_A` | Baseline | `22/28` | `6/6` | `0/6` | `6/6` | `5/5` | `5/5` | `ca1bc8b338abc008` (54p vault) |
| `c5_dmg_m1` | Step 2 M1 ablate | `14/28` | `0/6` | `0/6` | `4/6` | `5/5` | `5/5` | `df4c1077537b8078` |
| `c5_dmg_m2` | Step 2 M2 ablate | `17/28` | `6/6` | `0/6` | `6/6` | `0/5` | `5/5` | `10f3f246e21eae13` |
| `c5_dmg_both` | Step 2/4 double ablate | `6/28` | `0/6` | `0/6` | `1/6` | `0/5` | `5/5` | `526221233a2581d6` |
| `c5_recon_m1` | Step 3 M1 weight-free rebuild | `22/28` | `6/6` | `0/6` | `6/6` | `5/5` | `5/5` | `0526f3d96aca382e` |
| `c5_recon_m1_negE` | Step 3 M1 sign-flip NC | `10/28` | `0/6` | `0/6` | `0/6` | `5/5` | `5/5` | `6c25605817afc1f1` |
| `c5_recon_m2` | Step 3 M2 weight-free rebuild | `22/28` | `6/6` | `0/6` | `6/6` | `5/5` | `5/5` | `0526f3d96aca382e` |
| `c5_comp_naive` | Step 4 naive composition | `22/28` | `6/6` | `6/6` | `0/6` | `5/5` | `5/5` | `9d81a8a5501b2f3b` |
| `c5_comp_omia` | Step 4 `OMIA01` composition | `22/28` | `6/6` | `0/6` | `6/6` | `5/5` | `5/5` | `0526f3d96aca382e` |
| `c4_dmg_m1` | Step 5 C4 damaged base | `16/28` | `0/6` | `0/6` | `6/6` | `5/5` | `5/5` | `8be1340afe4b46d6` |
| `c4_transfer_m1` | Step 5 C5->C4 M1 transfer | `21/28` | `5/6` | `0/6` | `6/6` | `5/5` | `5/5` | `76333b591b689845` |
| `c3_base` | Step 5 C3 unmodified base | `21/28` | `6/6` | `0/6` | `6/6` | `5/5` | `4/5` | `61e45718f5c0f0da` |
| `c3_transfer_m2` | Step 5 C5->C3 M2 transfer | `21/28` | `6/6` | `0/6` | `6/6` | `5/5` | `4/5` | `61e45718f5c0f0da` |

## 4. Honest Scientific Findings & Negative Controls

1. **Unseen Generalization Confirmed on Steps 2, 3, 4, and 5 (`C4`):**
   - Selective ablation drops targeted unseen capabilities cleanly (`M1_arm1: 6/6 -> 0/6`, `M2_cnt: 5/5 -> 0/5`) while preserving `Ret_cut` (`5/5`) and the non-targeted mechanism (`M2 5/5` under `c5_dmg_m1`, `M1 6/6` under `c5_dmg_m2`).
   - Weight-free reconstruction recovers **100%** of both mechanisms on unseen masks, swapped `(b,a)`, and unseen primes (`c5_recon_m1`: `22/28`, `M1_arm1 0/6 -> 6/6` and heals `Arm3_xor 4/6 -> 6/6`; `c5_recon_m2`: `22/28`, `M2_cnt 0/5 -> 5/5`).
   - Counterfactual sign-flip negative control (`c5_recon_m1_negE`) collapses `M1_arm1` to `0/6` and `Arm3_xor` to `0/6` while leaving `M2_cnt` (`5/5`) and `Ret_cut` (`5/5`) untouched.
2. **Independent Corroboration of `OUTERMOST_OPERATOR_SPELLING` & Naive Composition Collision:**
   - Immutable `C5 frozen/A`, `c5_recon_m1`, `c5_comp_omia`, `c4_transfer_m1`, and `c3_base` all score `0/6` on `M1_arm2` (`(a AND m) XOR (b AND m)`), independently confirming `@cortex-0c`'s mechanistic finding that the circuit tracks outermost-operator spelling rather than distributive Boolean equivalence.
   - Naive composition (`c5_comp_naive`) exposes the exact failure mode: it causes indiscriminate `and` over-firing on outermost-`XOR` prompts, lifting `M1_arm2` (`0/6 -> 6/6`) strictly by destroying `Arm3_xor` (`6/6 -> 0/6`). `OMIA01`-guided orthogonalized composition (`c5_comp_omia`) eliminates this collision completely (`6/28 -> 22/28`, `Arm3_xor 6/6` preserved, `0` regressions).
3. **Honest Step 5 Transfer Limits Observed on Sealed Set:**
   - `c4_transfer_m1` generalized strongly (`M1_arm1: 0/6 -> 5/6`, `0` collateral regressions across `Arm3_xor 6/6`, `M2_cnt 5/5`, `Ret_cut 5/5`), with `1` honest unseen miss (`5/6` rather than `6/6`).
   - On `C3`, unmodified `c3_base` already solved `5/5` of the sealed `view ulong 8` count phrasings (unlike the shorter open-dev phrasing where `C3` scored `2/6`), so `c3_transfer_m2` verified **zero regression** (`21/28`, `M2_cnt 5/5`) rather than an additional sealed count jump on this phrasing style.
4. **Sealed Grader Fail-Closed Negative Controls:**
   - Full 54-prompt grader (`grade_m0c.sh --verify-verdict`) rejects truncated verdict files (`rc=62`) and deliberately misgraded summary lines (`rc=65`, both tampered and rehashed).
   - Sealed 28-prompt run confirmed truncated verdict rejection (`rc=62`) and post-run deletion of all temporary working copies outside `/home/drakestapleton/work/omega-immortal-sealed/`.
