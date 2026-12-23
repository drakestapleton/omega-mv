# Phase 2 Independent Audit & Unseen Sealed Rosetta Evaluation Receipt

**Verdict:** `PASS_WITH_HONEST_SEALED_ASYMMETRY`
**Open-Dev Classification (`PHASE2-RECEIPT.md`):** `BIDIRECTIONAL_PASS` (`6/6` forward repair, `6/6` reverse, `6/6` round-trip)
**Unseen Sealed Classification (Independent Verifier):** `UNIDIRECTIONAL_ONLY` on strict top-1 pass rate (Forward `C5 -> Qwen3.6` **`5/6` PASS** `+3.721` logits; Reverse `Qwen3.6 -> C5` **`0/6`** top-1 despite **`+2.071`** logits causal lift `46.0x` over random / `48.2x` over shuffled; Round-Trip **`1/6`** top-1 despite **`+3.402`** logits causal lift `75.6x` over random / `79.1x` over shuffled). Both architectures confirmed **`OUTERMOST_OPERATOR_SPELLING`** (`Arm2 0/6` across all `52` sealed overlays).
**GPU Scope:** `NOT_RUN` (`BLOCKED_HARDWARE` GR engine stall on PID 198589 disclosed honestly in `#73`/`#74`; all evaluations ran `CPU_ISOLATED` on non-Astra Grace ARMv9 cores `0-5,9-12`).
**Date (UTC):** `2026-12-13`
**Custodian & Auditor:** Independent swarm `verifier` (exclusive custody of `/home/drakestapleton/work/omega-immortal-sealed/`, `chmod 700` dirs / `chmod 400` files; zero sealed prompt text, unseen masks, or constants disclosed).

## What This Unlocks

Independent sealed evaluation across **52 cross-architecture overlays (`27` on Qwen3.6-35B-A3B x `25` unseen prompts; `25` on Omega C5 x `23` unseen prompts)** establishes two major scientific facts without touching raw weights or running gradients:

1. **Forward Cross-Architecture Rosetta Transfer (`C5 -> OMUM01 -> Qwen3.6-35B-A3B`) Generalizes to Unseen Sealed Phrasings and Masks:** Starting from surgically ablated Qwen3.6 (`M1 0/6`, `-2.207`), projecting C5's `OMUM01` contract into Qwen3.6 Layer 39 (`qwen_rosetta_repair_L39`) recovers **`5/6` (`+1.514`, `+3.721` logits)** on completely unseen phrasings and masks with **`0.000` collateral damage** (`Arm3 6/6 +6.728`, `Ret 7/7 +14.516`), outperforming **every single one of 10 magnitude-matched random seeds (`0/6`, `33.2x` gain ratio)** and **10 channel-shuffled seeds (`0/6`, `21.9x` gain ratio)** while corrupted `OMUM01` drives the margin negative (`0/6`, `-5.925`).
2. **Scale-Asymmetric Phrasing Generalization Exposed by Sealed Reverse & Round-Trip Evaluation:** Projecting back into a single Layer-11 neuron of small `C5` (`c5_rosetta_from_qwen` and `c5_roundtrip`) yields **unmistakable causal signal** (`+2.071` logits reverse = `46.0x` over best G2 random / `48.2x` over best G3 shuffled; `+3.402` logits round-trip = `75.6x` G2 / `79.1x` G3; `0.000` collateral; corrupted `OMUM01` reverses to `-3.322`), yet stays **below the `0.000` top-1 sign flip threshold on unseen phrasings (`0/6` reverse `-2.022`, `1/6` round-trip `-0.691`)**. Open-dev evaluation (`6/6` reverse, `6/6` round-trip) masked this narrow-phrasing projection decay, proving why sealed custody is mandatory before claiming full bidirectional top-1 transfer.

## 1. Stage 1 Code, Inspector, Ledger, Atlas, Disk & Pin Audit

- **Zero non-Omega tool code:** `0` `.c`/`.h`/`.rs`/`.py` files in `/home/drakestapleton/workspace/omega-immortal`; zero Python/C in `tests/test_phase2.sh`.
- **Disk hygiene:** `/home/drakestapleton/work/omega-immortal-runs/phase2` = `2.5 MiB` total, `0` `.omc1` copies, `0` `.safetensors` copies.
- **Strict `omega-inspector scan --strict` & pinned `omc` (`6ac2b1e7...`) bit-exact parity:**
  - `om/p2_qwen_probe.om`: `CLEAN` (`rc=0`, `reg_over=0`, `decl_after_fn=0`, `unbounded_while=0`, `call_cycles=0`), recompiled binary byte-identical to `build/p2_qwen_probe`.
  - `om/p2_rosetta.om`: `CLEAN` (`rc=0`, `reg_over=0`, `decl_after_fn=0`, `unbounded_while=0`, `call_cycles=0`), recompiled binary byte-identical to `build/p2_rosetta`.
- **Test suite:** `timeout 120s sh tests/test_phase2.sh` -> **`PHASE2_TEST_SUMMARY pass=39 fail=0`** (`rc=0`).
- **Cumulative `OMIA01` atlas (`phase2_atlas.omia01`):** `OMIA01_VERIFY_OK` (`n_total=40`, `success=15`, `partial=8`, `null=12`, `failure=5`); `calibration 6`: MAE `244 -> 31` (`87%` reduction, `IMPROVED`); `calibration 18`: MAE `238 -> 12` (`94%` reduction, `IMPROVED`).
- **Signed `OMCR01` crumb ledger (`phase2_ledger.oml`):** `CRUMB_VERIFY_PASS records=7 theorems=0 soundness=1 reflects=2 mechanisms=0 refusals=4 tip=e0ebb80c60ba78402b61d1333d3dc58c36650052a6e87cca049961809c01bd2a`.
- **Receipt lint & dash hygiene (`docs/evidence/PHASE2-RECEIPT.md` post-#95 fix):** `receipt-lint-cli.js all` -> `PASS files=1 errors=0 warnings=0`, `0` em/en dashes (`SHA-256 8e06b73b1be473927e06712458eefbe9533d22bfb3967d1a449b34480b5f3bd8`).
- **Immutable PINs, live router & sealed vault (verified pre & post):**
  - `C5 frozen/A`: `063aa2377d560295fb59226ab4373ede85e0ab01c269b3e893edd1c8705d6ed1` (`UNCHANGED`).
  - Qwen3.6 LFS manifest (`43/43` shards): `69e59015a6f6d1c1f168ff2ee229da34b46b1f5242e1fbae0d5bb190ed3860c7` (`UNCHANGED`).
  - Sealed vault `SHA256SUMS.txt` (`125/125 OK`): `8bc27225c8ab628d219cbccd632810c47f84ce42590a4cffa159ec64a4fee7c7` (`UNCHANGED`).
  - Live `omega-router` (`http://127.0.0.1:18090/health`): HTTP `200` `{"status":"ok","engine":"omega-router","mode":"b8-mux","gpu_phase":"idle"}`.

## 2. Stage 2 Forward Unseen Sealed Results (`C5 -> OMUM01 -> Qwen3.6-35B-A3B`)

Evaluated across `25` unseen sealed prompts (`6` Arm 1 across 3 unseen masks x `(a,b)`/`(b,a)`; `6` Arm 2 distributive equivalent; `6` Arm 3 `mask_outer_xor` retention; `7` untouched retention = `5` `cut`/`cmp` + `2` `M2 array_count`). Output TSV SHA-256 verified bit-reproducible across two independent runs: `79a23ada7dc304518790a9fdb6998ea36ea088478116a4122576476f717ea9d6`.

| Overlay (`27` evaluated) | Gate | Layer | `M1_arm1` /6 | `M1` Margin | `M1` Delta vs Ablate | `Arm2` /6 | `Arm3` /6 (`Margin`) | `Ret` /7 (`Margin`) |
|---|---|---:|---:|---:|---:|---:|---|---|
| `qwen_baseline` | Base | `39` | `6/6` | `+4.053` | `+6.260` | `0/6` | `6/6` (`+6.737`) | `7/7` (`+14.640`) |
| `qwen_ablate` | `G1` | `39` | **`0/6`** | `-2.207` | `0.000` | `0/6` | `6/6` (`+6.728`) | `7/7` (`+14.516`) |
| `qwen_ablate_exp_only` | `G1` | `39` | `6/6` | `+4.034` | `+6.241` | `0/6` | `6/6` (`+6.728`) | `7/7` (`+14.951`) |
| `qwen_rosetta_from_c5_L39` | Fwd | `39` | **`6/6`** | `+7.566` | `+9.773` | `0/6` | `6/6` (`+6.737`) | `7/7` (`+14.640`) |
| **`qwen_rosetta_repair_L39`** | **Fwd Repair** | `39` | **`5/6`** | **`+1.514`** | **`+3.721`** | `0/6` | **`6/6` (`+6.728`)** | **`7/7` (`+14.516`)** |
| `qwen_rosetta_from_c5_L35` | Deep L35 | `35` | `6/6` | `+4.073` | `+6.280` | `0/6` | `6/6` (`+6.737`) | `7/7` (`+14.644`) |
| `qwen_rand_0..9` (`10` seeds) | `G2` NC | `39` | **`0/6` (`10/10`)** | `-2.267..-2.095` | `-0.060..+0.112` | `0/6` | `6/6` (`+6.611..+6.777`) | `7/7` (`+14.508..+14.573`) |
| `qwen_shuf_0..9` (`10` seeds) | `G3` NC | `39` | **`0/6` (`10/10`)** | `-2.291..-2.037` | `-0.084..+0.170` | `0/6` | `6/6` (`+6.512..+6.757`) | `7/7` (`+14.489..+14.564`) |
| `qwen_corrupt` | Corrupt NC | `39` | **`0/6`** | **`-5.925`** | **`-3.718`** | `0/6` | `6/6` (`+6.728`) | `7/7` (`+14.516`) |

- **Forward Sealed Ratios:** `qwen_rosetta_repair_L39` recovery gain (`+3.721`) beats the best `G2` magnitude-matched random seed (`+0.112`) by **`33.2x`** and the best `G3` channel-shuffled seed (`+0.170`) by **`21.9x`**, with **`0.000`** collateral shift on `Arm3` (`6/6`) and `Ret` (`7/7`).

## 3. Stage 2 Reverse & Round-Trip Unseen Sealed Results (`Qwen3.6 -> OMUM01 -> C5` & `C5 -> Qwen3.6 -> C5'`)

Evaluated across `23` unseen sealed prompts (`6` Arm 1; `6` Arm 2; `6` Arm 3 retention; `5` `cut`/`cmp` retention) on all `25` C5 overlays via uncached `p2_rosetta eval-c5-delta`.

| Overlay (`25` evaluated) | Gate | Layer | `M1_arm1` /6 | `M1` Margin | `M1` Delta vs Ablate | `Arm2` /6 | `Arm3` /6 (`Margin`) | `Ret` /5 (`Margin`) |
|---|---|---:|---:|---:|---:|---:|---|---|
| `c5_baseline` | Base | `11` | `6/6` | `+4.498` | `+8.591` | `0/6` | `6/6` (`+2.381`) | `5/5` (`+18.110`) |
| `c5_ablate` | `G1` | `11` | **`0/6`** | `-4.093` | `0.000` | `0/6` | `6/6` (`+8.808`) | `5/5` (`+19.428`) |
| **`c5_rosetta_from_qwen`** | **Rev Repair** | `11` | **`0/6`** | **`-2.022`** | **`+2.071`** | `0/6` | **`6/6` (`+8.808`)** | **`5/5` (`+19.428`)** |
| **`c5_roundtrip`** | **`G4` RT** | `11` | **`1/6`** | **`-0.691`** | **`+3.402`** | `0/6` | **`6/6` (`+8.808`)** | **`5/5` (`+19.428`)** |
| `c5_rand_0..9` (`10` seeds) | `G2` NC | `11` | **`0/6` (`10/10`)** | `-4.093..-4.048` | `0.000..+0.045` | `0/6` | `6/6` (`+8.766..+8.808`) | `5/5` (`+19.415..+19.454`) |
| `c5_shuf_0..9` (`10` seeds) | `G3` NC | `11` | **`0/6` (`10/10`)** | `-4.095..-4.050` | `-0.002..+0.043` | `0/6` | `6/6` (`+8.770..+8.812`) | `5/5` (`+19.291..+19.460`) |
| `c5_corrupt` | Corrupt NC | `11` | **`0/6`** | **`-7.415`** | **`-3.322`** | `0/6` | `6/6` (`+8.808`) | `5/5` (`+19.428`) |

- **Reverse & Round-Trip Sealed Ratios:** `c5_rosetta_from_qwen` (`+2.071`) beats the best `G2` random seed (`+0.045`) by **`46.0x`** and the best `G3` shuffled seed (`+0.043`) by **`48.2x`**. `c5_roundtrip` (`+3.402`) beats the best `G2` random seed by **`75.6x`** and the best `G3` shuffled seed by **`79.1x`**. Both show **`0.000`** collateral shift on `Arm3` (`6/6`) and `Ret` (`5/5`), and `c5_corrupt` drives the margin cleanly opposite (`-3.322`). However, because neither crosses the `0.000` sign threshold on most unseen phrasing prompts (`0/6` reverse, `1/6` round-trip), strict sealed top-1 parity is **NOT** claimed for the reverse or round-trip direction.

## 4. Honest Scientific Conclusions & Wave 2 Guardrails

1. **Exact Sealed Verdict (`spec/PHASE2_ROSETTA.md` Section 5):** **`UNIDIRECTIONAL_ONLY` (strict sealed top-1)** with **asymmetric bidirectional continuous causal margin** (`+3.721` forward `5/6` PASS; `+2.071` reverse `0/6` / `+3.402` round-trip `1/6`, all `22x..79x` above 40 matched random/shuffled controls with `0.000` collateral).
2. **Cross-Architecture `OUTERMOST_OPERATOR_SPELLING` Confirmed:** Across all `52` sealed overlays (`27` Qwen3.6 + `25` C5), `Arm2` remained `0/6` in every single run, confirming that neither `C5` nor `Qwen3.6-35B-A3B` represents distributive algebraic equivalence across outermost-operator rewrites.
3. **Actionable Finding for `@pattern-analyst` & Phase 3:** Single-neuron Layer-11 read-in projection on small `C5` captures only ~25% of open-dev margin gain on novel phrasing (`+2.071` vs `+11.872` dev), whereas 35B `Qwen3.6-35B-A3B` retains ~35% (`+3.721` vs `+10.690` dev) and clears top-1 (`5/6`). Future cross-architecture reverse transfers into small models require multi-phrasing subspace calibration (or multi-neuron rank `> 1`) before expecting unseen-phrasing top-1 sign flips.
