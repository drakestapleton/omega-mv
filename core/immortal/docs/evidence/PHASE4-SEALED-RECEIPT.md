# Phase 4 Independent Blind Sealed Evaluation Receipt (`OMGN01` Lineage, `PAT-014` & `PAT-018` Cures, and `Omega 5` Composition Catch)

**Date:** 2026-12-12  
**Auditor:** Independent `verifier` (exclusive read-only custody of `/home/drakestapleton/work/omega-immortal-sealed/`, manifest SHA-256 `8bc27225c8ab628d219cbccd632810c47f84ce42590a4cffa159ec64a4fee7c7`)  
**Scope:** `CPU_ISOLATED` on DGX Spark Grace ARMv9 cores `0-5,9-12` (`taskset`, zero Astra cores `6-8,13,16-19`), GPU `verdict=NOT_RUN` (`XID_DELTA=NOT_RUN`), `omega-router` `:18090/health` HTTP `200 OK`  
**Toolchain & Immutability:** Pure Seeded `OM-2` compiled with pinned `omc` (`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`), `om/p4_lineage.om` (`b8475f0d57e002907d73f7bde2b0aa304369781786ee220c5ffe2285d767736f`) `omega-inspector scan --strict CLEAN` (`rc=0`, `0` hazards, bit-exact vs `build/p4_lineage` `07eeb8a5410818074abbbf2898b1c6aac2674b7b251d2edaea22e0693c72ecb3`, zero sealed refs), `C5 frozen/A` (`063aa2377d560295fb59226ab4373ede85e0ab01c269b3e893edd1c8705d6ed1`) and `43/43` Qwen3.6 shards 100% untouched. Zero persistent `.omc1` or `.safetensors` files (`runs/phase4/` = `6.8 MiB`). Zero sealed prompts, masks, primes, or generated `.om` code disclosed.

---

## What This Unlocks (Honest Findings First)

Independent blind sealed testing on unseen prompts confirms **both** pre-registered pattern-driven cures (`PAT-014` and `PAT-018`) on live silicon AND catches a genuine blind sealed regression in the unablated stacked `Omega 5` composition (`delta_omega5_composed_v2.omdl01`):

1. **CRITICAL BLIND SEALED CATCH (`delta_omega5_composed_v2.omdl01` Regression):** Stacking the 3 extra Rosetta neurons directly onto unablated `C5` alongside the 17 sort neurons (`delta_omega5_composed_v2.omdl01`, `ed5653cb...`, `20` L11 neurons, materialized `70faa73b...`) preserves `1A_GUIDED 4/4` (`u8/u32/CLEAN`), `Ret_cut 5/5`, `M2_cnt 5/5`, and `M1_arm1 6/6`, **but regresses blind sealed `Arm3_xor` from `6/6` to `2/6` (`18/28` overall, `-4` unseen regressions, `VERDICT_BODY_SHA256=842a1d4958ffd8867e2ef7bf527621ccef35e29574dd52b8e876548a144c81e1`)**. Therefore `delta_omega5_composed_v2.omdl01` MUST NOT be claimed as `22/28` zero-regression; it is a real `REFUSED_REGRESSION` (`6428 < 7857` bps) demonstrating why unablated weight stacking requires blind sealed admission gating.
2. **`PAT-014` Cure CONFIRMED (`delta_1a_normcap_v2.omdl01` - TRUE `22/28` Zero-Regression Admission):** After norm-cap v1 (`delta_1a_normcap.omdl01`, `58ad601d...`) still leaked `1/5` on unseen `Ret_cut` (`21/28`), adding open-dev Stage-1 scalar clamp exclusions under `||w_in||_2 <= 15.0` (`delta_1a_normcap_v2.omdl01`, `cd5eaa8b...`, `17` L11 neurons, `max ||w_in||_2 = 14.719`, materialized `5988d601...`) achieved **`4/4` `u8/u32/CLEAN`** on sealed Panel B `1A_GUIDED`, **`1/4`** cross-`1B_INDEPENDENT` (honest tightening tradeoff vs v1 `3/4`), and **`22/28` (`100%` baseline parity, `Ret_cut 5/5` cured from `4/5`, `Arm3_xor 6/6`, `M1_arm1 6/6`, `M2_cnt 5/5`, `VERDICT_BODY_SHA256=52b8219b8e0afb1845f6e8b81ca5800f627dcad88370009937fa5c31f755de91`)**.
3. **`PAT-018` Rank-2 Cooperative Rosetta CONFIRMED WITH HONEST `Arm3` BLEED CAVEAT:** Lifting Layer-11 reverse/round-trip Rosetta from rank 1 (`0/6` rev / `1/6` rt in Phase 2) to rank 2 (`c5_rosetta_from_qwen_r2.p2d` `b4b0e793...` & `c5_roundtrip_r2.p2d` `f489abab...`, `n_units=2`, `||w_in||_2 <= 1.719 << 15.0`, `rank_cert=2`) under `c5_ablate_r2` repair lifts blind sealed `M1_arm1` to **`6/6` rev (`+7.676`, `+12.372` vs ablate) and `6/6` rt (`+10.193`, `+14.889` vs ablate)** on canonical indented `om2` (`|  ret`) with **`Arm3 6/6` (`+3.841` rev > baseline `+3.197`; `+2.748` rt)** and **`Ret 5/5` (`-0.033 / -0.048` shift)**, beating `10/10` G2 random controls (`1,255x / 1,507x`) and `10/10` G3 shuffled controls (`142x / 171x`). Honest caveat: wider rank-2 read-in introduces `-5.5..-9.4` bleed onto unseen `Arm3`, dropping `Arm3` to `0/6` under unindented `|ret` (where baseline itself is `5/6 +0.278`).

---

## 1. Automated Gate & `OMGN01` Capsule Chain Verification

- `tests/test_phase4.sh`: **`48/48 PASS` (`fail=0`)** independently re-run after `@phase4-omgn01` archived `delta_omega5_composed_v2.omdl01` as a permanent refusal and re-sealed `omega5.omgn01`.
- `docs/evidence/PHASE4-RECEIPT.md` (`d18b61ab...`): `receipt-lint-cli.js all` `0` errors / `0` warnings, `0` em/en dashes.
- `build/contract-check check-omgn01` independently passed on all `9` exact `256 B` Phase 4 capsules (`delete_checkpoints` bit `0x20 == 0`):
  - Promoted chain: `omega1.omgn01` (`9db41df0...`) -> `omega2.omgn01` (`ea8cdc29...`) -> `omega3.omgn01` (`4555f43d...`) -> `omega4.omgn01` (`198da17c...`) -> re-sealed `omega5.omgn01` (`87c88814e0a6b5bee781f8ea32309383f2f3cafad166077619bf736f20637bc0`, cleanly bound to verified zero-regression `22/28` modular bundle `phase4_omega5_verified_bundle.txt` `5e55ea18...`, zero unablated weight stacking).
  - Archived refusals (`4` permanent records): `omega2_refused_uncapped.omgn01` (`80d1be87...`), `omega2_refused_normcap_v1.omgn01` (`87aeac6a...`), `omega3_refused_rank1.omgn01` (`36272a76...`), and `omega5_refused_composed_arm3.omgn01` (`27f24b7742f321b5662d329fc18f381e1ef4c38b9e141a72d2fb516927a8182f`, `gen=5, st=2, rc=29, ret 7857->6428`).
  - Mandatory negative controls verified: refusal-as-parent `rc=35`, `delete_checkpoints` bit `rc=26`, retention drop `rc=29`, 1-bit tamper `rc=22`, truncation `rc=20`.

---

## 2. Blind Sealed Panel B + Panel A (28-Prompt) Results (`PAT-014` & `Omega 5`)

| Candidate Delta | File SHA-256 (8-hex) | Materialized `.omc1` SHA-256 (8-hex) | `1A_GUIDED` (`u8 / u32 / CLEAN`) | `1B_INDEP` (`u8 / u32`) | Panel A 28p | `Ret_cut` /5 | `M2_cnt` /5 | `M1_arm1` /6 | `Arm3_xor` /6 | `M1_arm2` /6 | Verdict SHA-256 (8-hex) | Blind Admission Verdict |
|---|---|---|---|---|---:|---:|---:|---:|---:|---:|---|---|
| `C5 frozen/A` (base) | `063aa237` | `063aa237` | `0/4 / 0/4 / -` | `0/4 / 0/4` | `22/28` | `5/5` | `5/5` | `6/6` | `6/6` | `0/6` | `ca1bc8b3` | Baseline anchor |
| `delta_1a_normcap.omdl01` (v1) | `58ad601d` | `365c86fa` | `4/4 / 4/4 / 4/4` | `3/4 / 3/4` | `21/28` | **`4/5`** | `5/5` | `6/6` | `6/6` | `0/6` | `146bcfaf` | **REFUSED_REGRESSION** (`Ret_cut -1`) |
| **`delta_1a_normcap_v2.omdl01` (v2)** | **`cd5eaa8b`** | **`5988d601`** | **`4/4 / 4/4 / 4/4`** | **`1/4 / 1/4`** | **`22/28`** | **`5/5`** | **`5/5`** | **`6/6`** | **`6/6`** | `0/6` | **`52b8219b`** | **ADMITTED (`PAT-014` CURE PASS)** |
| `delta_omega5_composed_v2.omdl01` | `ed5653cb` | `70faa73b` | `4/4 / 4/4 / 4/4` | `1/4 / 1/4` | **`18/28`** | `5/5` | `5/5` | `6/6` | **`2/6`** | `0/6` | **`842a1d49`** | **REFUSED_REGRESSION (`Arm3_xor -4`)** |

---

## 3. Blind Sealed 23-Prompt C5 Rosetta Results (`PAT-018` `gr18=2` Rank-2)

### 3A. Canonical Indented `om2` (`|  ret`, 5 Primary Overlays)

| Overlay | `M1_arm1` /6 (`Margin`) | `M1` Delta vs Ablate | `Arm2` /6 | `Arm3_xor` /6 (`Margin`) | `Ret` /5 (`Margin`) | Verdict |
|---|---:|---:|---:|---|---|---|
| `c5_baseline` (`NONE`) | `6/6` (`+3.087`) | `+7.783` | `0/6` | `6/6` (`+3.197`) | `5/5` (`+18.110`) | Baseline |
| `c5_ablate_r2` (`06a547ff`) | `0/6` (`-4.696`) | `0.000` | `0/6` | `6/6` (`+9.324`) | `5/5` (`+19.428`) | `G1` ablation confirmed |
| **`c5_rosetta_from_qwen_r2` (`b4b0e793`)** | **`6/6` (`+7.676`)** | **`+12.372`** | `0/6` | **`6/6` (`+3.841`)** | **`5/5` (`+19.395`)** | **BIDIRECTIONAL TOP-1 PASS** |
| **`c5_roundtrip_r2` (`f489abab`)** | **`6/6` (`+10.193`)** | **`+14.889`** | `0/6` | **`6/6` (`+2.748`)** | **`5/5` (`+19.380`)** | **ROUND-TRIP TOP-1 PASS** |
| `c5_r2_corrupt` (`617a7c8b`) | `0/6` (`-18.036`) | `-13.340` | `0/6` | `6/6` (`+15.255`) | `5/5` (`+19.475`) | Sign-flip NC caught |

### 3B. Unindented `|ret` Full 25-Overlay Sweep (10 `G2` Random + 10 `G3` Shuffled Controls)

| Overlay Group | `M1_arm1` /6 (`Margin`) | `M1` Delta vs Ablate | Ratio vs Max Null | `Arm2` /6 | `Arm3_xor` /6 (`Margin`) | `Ret` /5 (`Margin`) |
|---|---|---:|---|---:|---|---|
| `c5_baseline` | `6/6` (`+5.219`) | `+8.527` | - | `0/6` | `5/6` (`+0.278`) | `5/5` (`+18.110`) |
| `c5_ablate_r2` | `0/6` (`-3.308`) | `0.000` | - | `0/6` | `6/6` (`+7.676`) | `5/5` (`+19.428`) |
| `c5_rosetta_from_qwen_r2` | **`6/6` (`+10.498`)** | **`+13.806`** | **`1,255x G2` / `142x G3`** | `0/6` | **`0/6` (`-1.747`, `-9.423` bleed)** | `5/5` (`+19.395`) |
| `c5_roundtrip_r2` | **`6/6` (`+13.274`)** | **`+16.582`** | **`1,507x G2` / `171x G3`** | `0/6` | **`0/6` (`-3.731`, `-11.407` bleed)** | `5/5` (`+19.380`) |
| `c5_r2_corrupt` | `0/6` (`-18.524`) | `-15.216` | Inverted | `0/6` | `6/6` (`+17.597`) | `5/5` (`+19.475`) |
| `c5_r2_rand_0..9` (`10` seeds) | `0/6` (`10/10`) (`-3.411..-3.297`) | `-0.103..+0.011` | `G2` null | `0/6` | `6/6` (`+7.663..+7.743`) | `5/5` (`+19.421..+19.462`) |
| `c5_r2_shuf_0..9` (`10` seeds) | `0/6` (`10/10`) (`-3.381..-3.211`) | `-0.073..+0.097` | `G3` null | `0/6` | `6/6` (`+7.529..+7.729`) | `5/5` (`+19.356..+19.430`) |
