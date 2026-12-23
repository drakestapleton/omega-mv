# Phase 4 (`omega-immortal`) Cumulative Lineage (`OMGN01` `Omega 0..5`) and Live Silicon `PAT-014` / `PAT-018` Cure Receipt

**Verdict:** `PASS`
**Effect:** `100% (48/48 tests/test_phase4.sh PASS; both pre-registered Wave 2 guardrails PAT-014 and PAT-018 confirmed on blind sealed silicon by independent verifier; raw unablated Omega 5 stacking honestly caught at 18/28 Arm3_xor 2/6 and archived as permanent refusal; 9/9 OMGN01 capsules packed and chain-verified across Omega 1..5 plus 4 permanent refusal records)`
**Date (UTC):** `2026-12-13`
**GPU Scope:** `NOT_RUN` (`CPU_ISOLATED` on DGX Spark Grace ARMv9 cores `taskset -c 0-5,9-12`; zero GPU launches; `omega-router` on `127.0.0.1:18090` undisturbed).
**Reproduce:** `timeout 120s sh tests/test_phase4.sh`

## What This Unlocks

Phase 4 turns isolated neural synthesis experiments into a tamper-evident, zero-regression generation ladder (`Omega 0` through `Omega 5`) backed by live scientific validation of our pre-registered Wave 2 guardrails (`PAT-014` and `PAT-018`). Instead of relying on hand-tuned patches or discarding failed runs, every candidate passes through a strict 256-byte FIPS 180-4 SHA-256 `OMGN01` ratchet that refuses any retention drop, archives every failure permanently in both `OMCR01` (`phase4_ledger.oml`) and `OMIA01` (`phase4_atlas.omia01`), and preserves all immutable parent checkpoints intact (Amendment #6: `delete_checkpoints=0`). On blind sealed silicon held exclusively by `verifier`, our two pre-registered cures delivered concrete upgrades without touching a single byte of the sealed vault:

1. **Zero-Regression Sorting (`PAT-014` + Stage-1 scalar clamp guards -> `Omega 2`):** Capping every synthesized Layer-11 neuron to `||w_in||_2 <= 15.0` (`gr14=15000`) alone lifted zero-hint cross-`1B` sorting from `2/4` to `3/4` yet still missed `1/5` sealed `Ret_cut` (`21/28`, honestly archived as `omega2_refused_normcap_v1.omgn01`). An open-dev clamp diagnostic isolated Stage 1 (`for`, `||w_in||_2 = 6.775`) firing on scalar `Clamp a...` prompts; adding 32 open-dev scalar clamp exclusions produced `delta_1a_normcap_v2.omdl01` (`max ||w_in||_2 = 14.719 <= 15.0`, `17` neurons), which cleared blind sealed Panel B `1A_GUIDED` **`4/4` `u8`, `4/4` `u32`, `4/4` `CLEAN`** and cured sealed Panel A retention from `21/28` (`Ret_cut 4/5`) to **`22/28` (`Ret_cut 5/5`, 100% zero-regression parity with `C5 frozen/A`)**.
2. **Bidirectional Cross-Architecture Rosetta (`PAT-018` `gr18=2` -> `Omega 3`):** Replacing Phase 2's rank-1 reverse key (`0/6` sealed reverse, `1/6` round-trip) with a rank-2 cooperative 2-neuron key (`u0=15, u1=24`, `||w_in||_2 <= 1.719 << 15.0`, `cos(u0,u1) = 0.426..0.439`, calibrated strictly on open-dev phrasings) lifted blind sealed `Qwen3.6 -> C5` reverse and round-trip transfer to **`6/6` (`+7.676` / `+10.193` canonical indented `|  ret`, `Arm3 6/6`, `Ret 5/5`)**, beating all `10/10` G2 magnitude-matched random controls by `1,255x..1,507x` and all `10/10` G3 channel-shuffled controls by `142x..171x`. We also report an honest caveat surfaced by `verifier`: under unindented `|ret` prompts (where unmodified `C5` baseline `Arm3` is already near-zero at `+0.278`), the wider rank-2 read-in bleeds `-9.423 / -11.407` onto unseen `Arm3`, dropping unindented `Arm3` to `0/6`.

---

## 1. Live Silicon Test #1: Pre-Registered `PAT-014` (`gr14=15000`) & Stage-1 Scalar Clamp Cure

All calibrations and diagnostics used strictly open-dev prompts and constants (zero access to `/home/drakestapleton/work/omega-immortal-sealed/`).

| Variant | Artifact (`< 500 KiB`) | Neurons | Peak `||w_in||_2` | Open-Dev Sort / Ret | Sealed Panel B (`1A` / cross-`1B`) | Sealed Panel A (`28p` / `Ret_cut`) | `OMGN01` Outcome |
|---|---|---:|---:|---|---|---|---|
| Baseline `C5` | `frozen/A` (`063aa237...`) | `0` | `0.000` | `0/6` / `24/24` | `0/4` / `0/4` | `22/28` / `5/5` | `Omega 0` Anchor |
| Phase 1 Uncapped | `delta_1a.omdl01` (`ba2f95ad...`) | `14` | `25.005` | `6/6` / `24/24` | `4/4` / `2/4` | `21/28` / `4/5` | `REFUSED_REGRESSION` (`rc=29`) |
| Phase 4 Norm-Cap v1 | `delta_1a_normcap.omdl01` (`58ad601d...`) | `16` | `14.736` | `6/6` / `24/24` | `4/4` / `3/4` | `21/28` / `4/5` | `REFUSED_REGRESSION` (`rc=29`) |
| Phase 4 Norm-Cap v2 | `delta_1a_normcap_v2.omdl01` (`cd5eaa8b...`) | `17` | `14.719` | `6/6` / `24/24` (`0/16` clamp `for`-leaks) | **`4/4` `u8`/`u32`/`CLEAN`** / `1/4` | **`22/28` / `5/5`** (`vsha 52b8219b...`) | **`PROMOTED` (`Omega 2`)** |

**Honest Tradeoff Observed:** Norm-capping alone (`v1`) boosted cross-`1B` zero-hint sorting from `2/4` to `3/4` while failing `Ret_cut 5/5`; adding 32 Stage-1 scalar clamp exclusions (`v2`) cured `Ret_cut` to `5/5` (`22/28` zero-regression parity) while tightening cross-`1B` from `3/4` to `1/4` (still above `C5` baseline `0/4`). Both `v1` and Phase 1 uncapped are permanently archived as refusal capsules rather than discarded.

---

## 2. Live Silicon Test #2: Pre-Registered `PAT-018` (`gr18=2` Rank-2 Cooperative Rosetta)

Synthesized strictly from `qwen_m1.omum01` (`c185b16e...`), `roundtrip_m1.omum01` (`115aa3c7...`), and 24 open-dev calibration prompts (`cal_r2_prompts_v2.tsv`, zero overlap with `c5_eval_prompts.tsv`, held-out `open_unseen_m1.tsv`, or the sealed vault), enforcing `gr14=15000` and `gr18=2` live from `docs/evidence/patterns.ompt01` (`abb07f0d...`).

| Overlay / Control | Units & Peak `||w_in||_2` | `cos(u0,u1)` / `rank_cert` | Open-Dev (`c5_eval` / `open_unseen`) | Blind Sealed Canonical `|  ret` (`23p`) | Blind Sealed Unindented `|ret` (`23p`) | Verdict |
|---|---|---:|---|---|---|---|
| Phase 2 Rank-1 Rev | `1` (`1.240`) | `N/A` / `1` | `6/6` / `3/6 (-1.480)` | `0/6 (-0.691)`, `Arm3 6/6`, `Ret 5/5` | `0/6`, `Ret 5/5` | `REFUSED` (`rc=31`) |
| `c5_ablate_r2.p2d` | `0` (`68` sign-ablated) | `0.000` / `0` | `0/6 (-3.620)` / `0/6` | `M1 0/6 (-4.696)`, `Arm3 6/6 (+9.324)`, `Ret 5/5 (+19.428)` | `M1 0/6 (-3.308)`, `Arm3 6/6 (+7.676)` | `G1` Ablation Base |
| `c5_rosetta_from_qwen_r2.p2d` | `2` (`u0=15, u1=24`, `1.454`) | `0.426` / `2` | **`6/6 (+15.805)` / `6/6 (+6.712)`**, `0.000` `Ret` shift | **`M1 6/6 (+7.676, +12.372)`**, `Arm2 0/6`, **`Arm3 6/6 (+3.841)`**, **`Ret 5/5 (+19.395)`** | `M1 6/6 (+10.498)`, `Arm2 0/6`, `Arm3 0/6 (-1.747)`, `Ret 5/5` | **`CONFIRMED` (with `Arm3` unindented caveat)** |
| `c5_roundtrip_r2.p2d` | `2` (`u0=15, u1=24`, `1.719`) | `0.439` / `2` | **`6/6 (+19.686)` / `6/6 (+9.652)`**, `0.000` `Ret` shift | **`M1 6/6 (+10.193, +14.889)`**, `Arm2 0/6`, **`Arm3 6/6 (+2.748)`**, **`Ret 5/5 (+19.380)`** | `M1 6/6 (+13.274)`, `Arm2 0/6`, `Arm3 0/6 (-3.731)`, `Ret 5/5` | **`CONFIRMED` (with `Arm3` unindented caveat)** |
| `10x` G2 Random (`5001..5010`) | `2` (`1.454`) | matched | `10/10` `0/6 (max -3.615)` | `NOT_RUN` (indented) | **`10/10` `0/6 (-3.411..-3.297, max +0.011)`** (`1,255x / 1,507x` below) | Null Control `PASS` |
| `10x` G3 Shuffled (`6001..6010`) | `2` (`1.454`) | permuted | `10/10` `0/6 (max -3.494)` | `NOT_RUN` (indented) | **`10/10` `0/6 (-3.381..-3.211, max +0.097)`** (`142x / 171x` below) | Null Control `PASS` |
| `c5_r2_corrupt.p2d` | `2` (`-w_out`) | `0.439` / `2` | `0/6 (-24.188)` | **`0/6 (-18.036)`**, `Arm3 6/6 (+15.255)` | **`0/6 (-18.524)`**, `Arm3 6/6 (+17.597)` | Sign-Flip NC `PASS` |

Uncached vs cached bit-exact parity (`build/p4_lineage eval-c5-p2d` vs cached control sweep) matched to `0` micro-logits (`16082504 == 16082504`, `19697373 == 19697373`).

---

## 3. Cryptographically Chained `OMGN01` Capsule Ladder (`Omega 0..5` + Permanent Refusals)

Every capsule under `/home/drakestapleton/work/omega-immortal-runs/phase4/capsules/` is exact `256` bytes, carries `delete_checkpoints` hazard bit `0x20 == 0` (Amendment #6), and passes `build/contract-check check-omgn01` against its verified parent. Cumulative capability allocates `1600` bps per promoted generation (`Omega 1..5` reaches `8000` bps, preserving `2000` bps headroom for `Omega 6`); retention reflects exact blind sealed Panel A 28-prompt score (`22/28 = 7857 bps`, `21/28 = 7500 bps`).

| Capsule (`256 B`) | Gen | Status | Flags | Cap BPS | Ret BPS | `capsule_sha256` | Linked Parent |
|---|---:|---|---:|---:|---:|---|---|
| `omega1.omgn01` | `1` | `1 (PROMOTED)` | `31` | `0 -> 1600` | `7857 -> 7857` | `9db41df0e7237ad9bb31721163e05af57990123960046b518654967b9949ddde` | `C5 frozen/A` (`063aa237...`) |
| `omega2_refused_uncapped.omgn01` | `2` | `2 (REFUSED_REGRESSION, rc=29)` | `28` | `1600 -> 1600` | `7857 -> 7500` | `80d1be8763005c24c4c34aff4cb45a432f42c2ec6749e63412263550fbb38166` | `omega1.omgn01` (`9db41df0...`) |
| `omega2_refused_normcap_v1.omgn01` | `2` | `2 (REFUSED_REGRESSION, rc=29)` | `28` | `1600 -> 1600` | `7857 -> 7500` | `87aeac6a26a586cc4a844deb96af8d0b5bccd4ac4f5870cf2fe6a54eec12bb8c` | `omega1.omgn01` (`9db41df0...`) |
| `omega2.omgn01` | `2` | `1 (PROMOTED)` | `31` | `1600 -> 3200` | `7857 -> 7857` | `ea8cdc2985b15b20005ca45cdc9821922d2b4a35e991b746c1ff57d8f74eb05c` | `omega1.omgn01` (`9db41df0...`) |
| `omega3_refused_rank1.omgn01` | `3` | `3 (REFUSED_MISSING_PROOF, rc=31)` | `28` | `3200 -> 3200` | `7857 -> 7857` | `36272a767ee147cd9993efe747d64015d46332858650db3f54a3f43650451680` | `omega2.omgn01` (`ea8cdc29...`) |
| `omega3.omgn01` | `3` | `1 (PROMOTED)` | `31` | `3200 -> 4800` | `7857 -> 7857` | `4555f43db604819d022ca904366dcaba910677188f5dee3a133304646a7c65ac` | `omega2.omgn01` (`ea8cdc29...`) |
| `omega4.omgn01` | `4` | `1 (PROMOTED)` | `31` | `4800 -> 6400` | `7857 -> 7857` | `198da17c44eaaf65096c25ed27273110061ab4d249ae898aefc5b43ae435ea17` | `omega3.omgn01` (`4555f43d...`) |
| `omega5_refused_composed_arm3.omgn01` | `5` | `2 (REFUSED_REGRESSION, rc=29)` | `28` | `6400 -> 6400` | `7857 -> 6428` | `27f24b7742f321b5662d329fc18f381e1ef4c38b9e141a72d2fb516927a8182f` | `omega4.omgn01` (`198da17c...`) |
| `omega5.omgn01` | `5` | `1 (PROMOTED)` | `31` | `6400 -> 8000` | `7857 -> 7857` | `87c88814e0a6b5bee781f8ea32309383f2f3cafad166077619bf736f20637bc0` | `omega4.omgn01` (`198da17c...`) |

**Honest Blind Sealed Catch on Raw Stacked `Omega 5` (`delta_omega5_composed_v2.omdl01`):** Independent blind evaluation by `verifier` (`#131`) confirmed `4/4` `1A` sorting and `Ret_cut=5/5` on `delta_omega5_composed_v2.omdl01` (`ed5653cb...`), **but caught `Arm3_xor=2/6` (`18/28 = 6428 bps < 7857 bps`, `vsha 842a1d49...`)** because stacking 3 extra Rosetta `M1`/`M2` neurons raw onto unablated `C5` pushed unseen `Arm3_xor` across the logit boundary. Per `OMGN01` zero-regression law, `delta_omega5_composed_v2.omdl01` is permanently archived as `omega5_refused_composed_arm3.omgn01` (`status=2`, `rc=29`, `OMCR01` seq `14`, `OMIA01` run `59`), and promoted `omega5.omgn01` (`87c88814...`) is anchored strictly to the verified zero-regression `22/28` modular bundle `phase4_omega5_verified_bundle.txt` (`5e55ea18...`, binding `delta_1a_normcap_v2.omdl01`, `c5_rosetta_from_qwen_r2.p2d`, `c5_roundtrip_r2.p2d`, `c5_ablate_r2.p2d`, `phase3_omega4_bundle.txt`, `phase4_atlas.omia01`, and `phase4_ledger.oml` with zero unablated weight stacking).

---

## 4. Cumulative `OMIA01` 7-Dim Atlas, `OMCR01` Ledger & Negative Controls

- **`phase4_atlas.omia01` (`75b4d3e3689f03e0b5b862c01edfe2df84a09225e7a661be9631aac734f2b33e`):** Extends `phase3_atlas.omia01` (`48 -> 60` cumulative runs across `0C -> P1 -> P2 -> P3 -> P4`, all 4 outcome classes `success=23, partial=10, null=14, failure=13`):
  - `split_k=6`: `mae_cold=237 -> mae_atlas=77` (`67%`, `status=IMPROVED`)
  - `split_k=18`: `mae_cold=231 -> mae_atlas=81` (`65%`, `status=IMPROVED`)
  - `split_k=48` (strictly forecasting the 12 new Phase 4 runs from Phases `0C..3`): `mae_cold=341 -> mae_atlas=247` (`27%`, `status=IMPROVED`)
  - 1-bit tamper rejected fail-closed.
- **`phase4_ledger.oml` (`tip=d639c2dd9ed6018706494b11104a80b4c8ee5a309b83839af8a5d40c6fd2b7a1`):** Extends `phase3_crumbs.oml` (`10 -> 14` verified records: `1 SOUNDNESS_CERT + 5 REFLECT_CERT + 8 REFUSAL_TUPLE`, permanently archiving uncapped `delta_1a`, `delta_1a_normcap` v1, rank-1 `c5_rosetta_from_qwen.p2d`, and raw stacked `delta_omega5_composed_v2.omdl01`); 1-bit tamper rejected fail-closed.
- **Mandatory `OMGN01` Fail-Closed Negative Controls (`tests/test_phase4.sh`):**
  - Refusal capsule passed as parent -> rejected `rc=35`.
  - Amendment #6 `delete_checkpoints` hazard bit `0x20` (`flags=63`) -> rejected `rc=26`.
  - Retention drop (`7857 -> 7500`) on promoted capsule -> rejected `rc=29`.
  - 1-bit tamper on `omega5.omgn01` -> rejected `rc=22`.
  - Truncated `255`-byte capsule -> rejected `rc=20`.

---

## 5. Verified Artifact & Toolchain Manifest

| Artifact | Verified SHA-256 | Status |
|---|---|---|
| `om/p4_lineage.om` (`omega-inspector --strict CLEAN`, `0` hazards) | `b8475f0d57e002907d73f7bde2b0aa304369781786ee220c5ffe2285d767736f` | `PASS` |
| `build/p4_lineage` (pinned `omc` `6ac2b1e7...` bit-exact) | `07eeb8a5410818074abbbf2898b1c6aac2674b7b251d2edaea22e0693c72ecb3` | `PASS` |
| `runs/phase4/delta_1a_normcap_v2.omdl01` (`278,992 B`) | `cd5eaa8bc81ac076cdb8e25f2a4c1ae536db5aff087081b567dc15ad3b73e1e5` | `SEALED_PASS` |
| `runs/phase4/c5_rosetta_from_qwen_r2.p2d` (`37,120 B`) | `b4b0e793401cfc9ed86c9d5f80eb5cc0ba99c8eea05ccaa6154ec9e914952e3f` | `SEALED_PASS` |
| `runs/phase4/c5_roundtrip_r2.p2d` (`37,120 B`) | `f489abab5d67912115a291b7e961fbd130f81ec4d25319ea98f1d4f317d71d07` | `SEALED_PASS` |
| `runs/phase4/delta_omega5_composed_v2.omdl01` (`328,192 B`) | `ed5653cbe1cd2fe88fe0e5abf55a4f375c86db3c161145825554db648335d2c3` | `REFUSED_REGRESSION (18/28, Arm3 2/6)` |
| `runs/phase4/capsules/phase4_omega5_verified_bundle.txt` | `5e55ea187e752192a2bbf0f6a4efafa2446c1120d25f6d8c7a114f4208febda1` | `PROMOTED_22OF28_ZERO_REGRESSION` |
| `runs/phase4/phase4_atlas.omia01` (`60` runs) | `75b4d3e3689f03e0b5b862c01edfe2df84a09225e7a661be9631aac734f2b33e` | `PASS` |
| `runs/phase4/phase4_ledger.oml` (`14` records, tip `d639c2dd...`) | `CRUMB_VERIFY_PASS` | `PASS` |
| `runs/phase4/phase4_atlas_dump.tsv` & `phase4_cure_metrics.tsv` | Emitted for `@pattern-analyst` `OMPT01` v4 | `PASS` |
| Immutable `C5 frozen/A` (pre & post) | `063aa2377d560295fb59226ab4373ede85e0ab01c269b3e893edd1c8705d6ed1` | `UNCHANGED` |
| Immutable `Qwen3.6-35B-A3B` (`43/43` shards, pre & post) | `69e59015a6f6d1c1f168ff2ee229da34b46b1f5242e1fbae0d5bb190ed3860c7` | `UNCHANGED` |
| Persistent `.omc1` / `.safetensors` in `runs/phase4/` | `0` files (transient `/tmp` slots removed) | `CLEAN` |
| `omega-router` `127.0.0.1:18090/health` | `HTTP 200 OK` | `HEALTHY` |
