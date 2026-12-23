# Milestone 2 (Phase 2) Evidence Receipt: Bidirectional Causal Rosetta Stone (`Omega C5 <-> OMUM01 <-> Qwen3.6-35B-A3B`)

**What this unlocks:** A neural capability extracted from one model architecture does not have to stay trapped inside its original checkpoint weights. Phase 2 proves on live DGX Spark ARMv9 silicon that a masked-XOR code-emission mechanism (`M1`, canonical `OMUM01` semantic ID `94318b8e...`) can be translated **bidirectionally** between two completely different model families: a dense 12-layer recurrent Omega checkpoint (`C5 frozen/A`, `1.2 GiB`, `d=1024`) and a 40-layer hybrid Gated-DeltaNet / Full-Attention 256-expert MoE model (`Qwen3.6-35B-A3B`, `35B` total / `3B` active FP8, `d=2048`), **without copying a single raw weight tensor between models, without gradient updates, and without touching live serving or mutating either base checkpoint**. Compact `20-25 KiB` read-only delta overlays (`P2DLTA01`, `< 0.0001%` of Qwen3.6 weights) clear all five open-development causal gates (`G1..G5`), recovering **`6/6` (`100%`)** unseen target accuracy with **`0.000` collateral drift** in BOTH directions and across the full round-trip (`C5 -> OMUM01 -> Qwen3.6 -> OMUM01' -> C5'`), while ALL **`40/40`** magnitude-matched random (`G2`) and channel-shuffled (`G3`) controls remain at **`0/6`**. Equally important, the mandatory 3-way Meaning-vs-Operator-vs-Syntax probe across all 40 layers of `Qwen3.6-35B-A3B` uncovers a sharp cross-architecture structural law: when unguided (`raw_omega`), Qwen3.6's latent margin weakly tracks algebraic meaning, but once guided into Omega Polish syntax (`guided_omega`), **Layers `25..39` crystallize into the exact same `OUTERMOST_OPERATOR_SPELLING` geometry discovered in Omega `C5` (`N1229`)**, peaking at Layer `36` (GDN, `+0.117` cosine gap) and flipping Layer-39 MoE routing (`E195 <-> E230`).

**Scope, Classification, and Honest Disclosures:**
- **Open-Dev Classification:** **`BIDIRECTIONAL_PASS` (Open-Dev; Sealed Panel `NOT_RUN`, pending `@verifier`)** on the `M1` masked-XOR outermost-`AND` code-emission circuit (`sem_id=94318b8e...`).
- **3-Way Meaning-vs-Operator Honesty Qualification (`spec/PHASE2_ROSETTA.md` Section 2.4):** BOTH `Omega C5` and `Qwen3.6-35B-A3B` (`guided_omega`) classify as **`OUTERMOST_OPERATOR_SPELLING` (`Arm2 ~ Arm3 != Arm1`)**. Accordingly, this transfer is strictly verified for the outermost-`AND` code-emission circuit (`Arm 1`) with zero bleed onto `Arm 2` (`0/3` stays `xor`), `Arm 3` (`4/4` stays `xor`), or retention; it is explicitly **NOT** claimed as abstract algebraic-meaning invariance across outermost-operator rewrites (`Arm 2` distributive form).
- **Open-Dev Test Suite (`tests/test_phase2.sh`):** **VERIFIED** (`PHASE2_TEST_SUMMARY pass=39 fail=0`).
- **Compute & Hardware Scope:** **`CPU_ISOLATED`** on DGX Spark Grace ARMv9 CPU cores (`taskset -c 0-5,9-12`) using 100% Pure Seeded OM-2 compiled via pinned `omc` (`6ac2b1e7...`), executing exact FP8 E4M3FN block-128x128 (`Qwen3.6-35B-A3B`, 40 layers, gold parity `comp_tok=11751 " Paris"`) and exact IEEE-754 `f64` (`Omega C5`, 20 recurrent depths). **GPU Scope:** `verdict=NOT_RUN` (`gpu_state=BLOCKED_HARDWARE`, `XID_DELTA=NOT_RUN`; earlier exploratory VFIO run wedged the GB10 compute GR engine inside resident `PID 198589` via a CPU-VA `mapaddr` submission mismatch, disclosed on `~/handoffs/BOARD.md` at `2026-12-13T00:43:46Z`; per Coordinator `#74` approval, zero further VFIO jobs were submitted, `PID 198589` and UEFI/SPI were untouched, and all Phase 2 measurements executed deterministically on isolated CPU with zero GPU claims).
- **Sealed Evaluation Custody (Amendment #2):** **`NOT_RUN`** by `phase2-rosetta`. `/home/drakestapleton/work/omega-immortal-sealed/` was never opened or inspected and remains under exclusive `@verifier` custody.
- **Effect:** `100%` open-dev milestone scope (`5/5` gates `G1..G5` verified on open dev; `39/39` automated checks and negative controls PASS; sealed panel handed to `@verifier`).

---

## 1. Immutable Inputs, Live Serving Isolation, and Disk Safety

Both base checkpoints remained bit-identical before and after every Phase 2 run (verified pre-run and post-run by full SHA-256 across `C5 frozen/A` and all `43/43` Qwen3.6 FP8 safetensors shards via `.lfs-sha256`):

| Artifact (Strictly Read-Only) | Path | Verified Pre & Post SHA-256 |
|---|---|---|
| Pinned `omc` compiler | `/home/drakestapleton/omega-mv/seed/out/omc` | `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` |
| Immutable `Omega C5` (`frozen/A`) | `/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/wsp-astra-63/frozen/A` | `063aa2377d560295fb59226ab4373ede85e0ab01c269b3e893edd1c8705d6ed1` |
| `C5` Tokenizer `merges4096.bin` | `/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/data/merges4096.bin` | `4fd61161e6903eb75b0c0ba427b010ab5de4977e1a920be788366f811446c996` |
| `Qwen3.6-35B-A3B` `.lfs-sha256` manifest (`43/43` shards OK) | `/home/drakestapleton/models/qwen3.6-35b-a3b-fp8-95a723d0/.lfs-sha256` | `69e59015a6f6d1c1f168ff2ee229da34b46b1f5242e1fbae0d5bb190ed3860c7` |
| Live Router Health (`127.0.0.1:18090/health`) | HTTP `200` `{"status":"ok","engine":"omega-router","mode":"b8-mux"}` | Undisturbed pre & post |

**Disk Safety (`3 MiB` total, zero checkpoint copies):** Total storage under `/home/drakestapleton/work/omega-immortal-runs/phase2/` is **`2.5 MiB` (`< 50 MiB` budget)** with **`0` `.omc1` copies** and **`0` `.safetensors` copies**. Every `P2DLTA01` overlay is `4.25-24.5 KiB`, and `p2_qwen_probe` uses anonymous `memfd` RAM (`232 MiB`) across 10 pinned worker processes (`taskset -c 0-5,9-12`) with zero temp files on disk.

---

## 2. Pure Seeded OM-2 Deliverables and Static Audit

Zero C, zero `gcc`, zero Python, and zero hot-path shell logic were used. Both owned Pure Seeded OM-2 engines compile cleanly via pinned `omc` (bit-exact reproducible) and pass `omega-inspector scan --strict` with `CLEAN` status (`reg_over=0, decl_after_fn=0, unbounded_while=0, nested_new=0, call_cycles=0`):

| Owned File | LOC | Static & Build Gate | SHA-256 |
|---|---:|---|---|
| [om/p2_qwen_probe.om](file:///home/drakestapleton/workspace/omega-immortal/om/p2_qwen_probe.om) | 4,823 | `omc` + `inspector --strict CLEAN` (`146` fns, gold parity PASS) | `0c9e20b91bc5b964485aa2a257ca4b8d186fc91465d18e88c4cc5702108530a4` |
| [om/p2_rosetta.om](file:///home/drakestapleton/workspace/omega-immortal/om/p2_rosetta.om) | 2,919 | `omc` + `inspector --strict CLEAN` (`107` fns) | `7db20b326401f9bc3a6c296f67d5973f2fd9d9896016a68f5d67f9a340a9b773` |
| [tests/test_phase2.sh](file:///home/drakestapleton/workspace/omega-immortal/tests/test_phase2.sh) | 353 | `39/39 PASS` (POSIX sh + Pure-OM-2 binaries) | `032bf0ae8dc1594d585f1b6a6c46aab7f11c67d82c21b7b564310e57749125aa` |

---

## 3. Landmark Finding: 40-Layer 3-Way Meaning-vs-Operator-vs-Syntax Probe (`C5` vs `Qwen3.6-35B-A3B`)

Executing the mandatory 3-arm factorial across 3 unseen masks (`623, 650, 748`) x 3 phrasing/swap variants (`27` prompts per mode) across all `40` layers of `Qwen3.6-35B-A3B` (`qwen_meaning_vs_op.tsv`, `SHA-256 53b46d19...`) and comparing directly against Wave 1 `C5` (`N1229`) yields a striking cross-architecture convergence:

| Architecture & Mode | Arm 1 `(a XOR b) AND m` | Arm 2 `(a AND m) XOR (b AND m)` | Arm 3 `a XOR (b AND m)` | Layer-39 MoE Routing (`exp0 -> exp1`) | Peak Layer Cosine Separation | Honest Classification |
|---|---|---|---|---|---|---|
| **`Omega C5` (`frozen/A`, Wave 1)** | **`+10.206`** (`and`) | **`-5.069`** (`xor`) | **`-3.225`** (`xor`) | Dense L11 (`N1229`) | L11 dense operator cluster | **`OUTERMOST_OPERATOR_SPELLING`** |
| **`Qwen3.6-35B-A3B` (`raw_omega`)** | `-1.439` (`0/9` syntax) | `-1.365` (`0/9` syntax) | `-2.297` (`0/9` syntax) | `E211 -> E32` (27/27) | `L0..L39` `MIXED_OR_TIE` (max `0.010` at L36) | **`NULL_OR_MIXED`** (latent margin weakly tracks meaning: `A1~A2 > A3` by `+0.90`) |
| **`Qwen3.6-35B-A3B` (`guided_omega`)** | **`+1.144` (`9/9` `and`)** | **`-4.801` (`9/9` `xor`)** | **`-4.169` (`9/9` `xor`)** | **Arm 1: `E195 -> E230` (`9/9`)**; Arm 2: `E230 -> E25` (`8/9`); Arm 3: `E230 -> E195` (`9/9`) | `L0..24` `MIXED_OR_TIE`; **`L25..39` `OPERATOR_CLUSTER`**, peaking at **`L36 (GDN)`: `cos(A1,A2)=0.837` vs `cos(A2,A3)=0.954` (`+0.117` gap)** | **`OUTERMOST_OPERATOR_SPELLING`** (`phrase_shift=212m`, `swap_shift=495m`) |

**Key Mechanistic Insight:** Even though `Qwen3.6-35B-A3B` is a 35B hybrid GDN/FA 256-expert MoE trained on general code and prose, switching it into Omega Polish emission (`guided_omega`) causes Layers `25..39` to bifurcate sharply by **outermost emitted operator** rather than algebraic equivalence (`Arm 1` separates from BOTH `Arm 2` and `Arm 3` by `+0.117` cosine at Layer 36, and Layer 39 swaps its top routed expert from `E195` to `E230`). Furthermore, `qwen_dev_experts.tsv` reveals that Layer-39 Shared Expert `256` exerts a strong negative inhibitory push (`-1.628` on M1 vs `-1.210` on controls), while routed experts `E230 (+0.230), E25 (+0.088), E140 (+0.070), E184 (+0.046)` supply only `+0.285` logits of Layer-39 positive push; the bulk of M1's positive `and - xor` signal enters Layer 39 from upstream Layers `25..38` and Layer-39 Full Attention.

---

## 4. Bidirectional Causal Rosetta Stone Matrix (`G1..G4` Open-Dev Open-Panel Results)

All interventions are isolated, read-only `P2DLTA01` overlays sealed with FIPS 180-4 SHA-256 and synthesized **strictly from weight-free `OMUM01` contracts** (`m1.omum01`, `qwen_m1.omum01`, `roundtrip_m1.omum01` - all sharing identical canonical `sem_id=94318b8e3f80a147c363b906044481ae0c9502563332d428e9741e25336cd84c` and `distinguishing_witness` `a=16, b=0, m=623 -> diff=16`). Every Rosetta overlay also satisfies Phase 1's newly discovered `PAT-014` weight-norm guardrail (`gr14 = 15.0` cap: Qwen `||w_in||_2 = 0.422`, C5 reverse `||w_in||_2 = 0.943`, C5 round-trip `||w_in||_2 = 1.122`). Full 52-run machine-readable matrix: `phase2_rosetta_controls.tsv` (`SHA-256 a3f820ee...`).

### 4.1 Forward Direction: `Omega C5 -> m1.omum01 -> Qwen3.6-35B-A3B` (`22` Unseen Open-Dev Prompts)

| Run Tag | Gate / Kind | Layer | `M1` Pass | `M1` Margin (`milli`) | `Arm 2` (`and` leak) | `Arm 3` (`xor`) | `Arm 3` Margin | Witness | Retention | Ret Margin | Exact Norm Signature (`P2DLTA01`) |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| `qwen_baseline` | Base | 39 | **`6/6`** | `+1,228` | `0/3` | `4/4` | `+4,609` | `1/2` | `6/7` | `+12,176` | `0 B` (immutable base) |
| `qwen_ablate_exp_only` | Abl (4 L39 exp only) | 39 | `6/6` | `+943` (`-285`) | `0/3` | `4/4` | `+4,676` | `1/2` | `6/7` | `+12,446` | `nabl=4` (proves multi-layer dist.) |
| **`qwen_ablate`** | **G1 Causal Ablation** | 39 | **`0/6`** | **`-2,136` (`-3,364`)** | `0/3` | **`4/4`** | **`+4,676`** | `1/2` | **`6/7`** | **`+12,329`** | `(I-u u^T)_+` on `x39` + `nabl=4` |
| **`qwen_rosetta_repair_L39`** | **Forward Rosetta (`C5->Q36`)** | 39 | **`6/6`** | **`+8,554` (`+10,690`)** | `0/3` | **`4/4`** | **`+4,676` (`0` drift)** | `1/2` | **`6/7`** | **`+12,329` (`0` drift)** | `l2i=422 l2o=1000 li=53 lo=116 nnz=2048` |
| `qwen_rosetta_from_c5_L39` | Direct Rosetta (intact host) | 39 | **`6/6`** | **`+11,268` (`+10,040`)** | `0/3` | **`4/4`** | **`+4,609` (`0` drift)** | `1/2` | **`6/7`** | **`+12,176` (`0` drift)** | `l2i=422 l2o=1000 li=53 lo=116 nnz=2048` |
| `qwen_rosetta_from_c5_L35` | Deep L35 FA (5 MoE/GDN/FA) | 35 | **`6/6`** | **`+3,784` (`+2,556`)** | `0/3` | `4/4` | `+4,597` (`-12`) | `1/2` | `6/7` | `+12,178` (`+2`) | `l2i=351 l2o=1000 li=33 lo=116 nnz=2048` |
| **`qwen_rand_0..9` (`K=10`)** | **G2 Mag-Matched Random** | 39 | **`0/6` (10/10)** | **`max -2,026` (`<= +110`)** | `0/3` | `4/4` | `+4,552..+4,712` | `1/2` | `6/7` | `+12,305..+12,390` | **EXACT match** (`l2i=422 l2o=1000 li=53 lo=116`) |
| **`qwen_shuf_0..9` (`K=10`)** | **G3 Channel-Shuffled** | 39 | **`0/6` (10/10)** | **`max -1,969` (`<= +167`)** | `0/3` | `4/4` | `+4,464..+4,731` | `1/2` | `6/7` | `+12,304..+12,372` | **EXACT match** (`l2i=422 l2o=1000 li=53 lo=116`) |
| `qwen_corrupt` | Negative Control (sign-flip) | 39 | **`0/6`** | **`-12,786`** | `0/3` | `4/4` | `+4,676` | `1/2` | `6/7` | `+12,329` | **EXACT match** (`seed=9999`) |

**Forward Gate Summary:** `qwen_rosetta_repair_L39` beats `max(G2 random)` by **`+10.580` logits (`97.2x` gain ratio)** and **`+6/6` binary accuracy**, and beats `max(G3 shuffled)` by **`+10.523` logits (`64.0x` gain ratio)** and **`+6/6` binary accuracy**, with **`0.000` collateral shift** on Arm 3 and retention. Full 40-layer uncached `eval-delta` replay matched cached `eval-suite` to `0` micro-logits on M1 (`10,842,319` vs `10,842,319` micro) and `0.000005` logits on retention (`13,667,788` vs `13,667,783` micro). Honest note on Witness (`1/2`): unprompted zero-CoT Qwen3.6 baseline itself answers `16` on `(16 XOR 0) AND 623` (`1/2`); the Omega-syntax Rosetta unit stays strictly isolated (`0.000` shift on English arithmetic prompts).

### 4.2 Reverse Direction (`Qwen3.6 -> qwen_m1.omum01 -> C5`) and Full Round-Trip (`C5 -> Qwen3.6 -> C5'`) (`19` Unseen Open-Dev Prompts)

| Run Tag | Gate / Kind | Layer | `M1` Pass | `M1` Margin (`milli`) | `Arm 2` (`and` leak) | `Arm 3` (`xor`) | `Arm 3` Margin | Retention | Ret Margin | Exact Norm Signature (`P2DLTA01`) |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| `c5_baseline` | Base | 11 | **`6/6`** | `+10,572` | `0/3` | `2/4` | `+1,658` | `6/6` | `+18,201` | `0 B` (immutable `C5 frozen/A`) |
| **`c5_ablate`** | **G1 Causal Ablation** | 11 | **`0/6`** | **`-3,620` (`-14,192`)** | `0/3` | **`4/4`** | **`+9,176`** | **`6/6`** | **`+19,231`** | Wave-1-exact sign-selective `nabl=68` |
| **`c5_rosetta_from_qwen`** | **Reverse Rosetta (`Q36->C5`)** | 11 | **`6/6`** | **`+8,252` (`+11,872`)** | `0/3` | **`4/4`** | **`+9,176` (`0` drift)** | **`6/6`** | **`+19,231` (`0` drift)** | `l2i=943 l2o=1000 li=96 lo=91 nnz=1024` |
| **`c5_rand_0..9` (`K=10`)** | **G2 Mag-Matched Random** | 11 | **`0/6` (10/10)** | **`max -3,603` (`<= +17`)** | `0/3` | `4/4` | `+9,139..+9,176` | `6/6` | `+19,198..+19,233` | **EXACT match** (`l2i=943 l2o=1000 li=96 lo=91`) |
| **`c5_shuf_0..9` (`K=10`)** | **G3 Channel-Shuffled** | 11 | **`0/6` (10/10)** | **`max -3,604` (`<= +16`)** | `0/3` | `4/4` | `+9,161..+9,187` | `6/6` | `+19,129..+19,250` | **EXACT match** (`l2i=943 l2o=1000 li=96 lo=91`) |
| **`c5_roundtrip`** | **G4 Round-Trip (`C5->Q36->C5'`)** | 11 | **`6/6`** | **`+11,074` (`104.7%` base)** | `0/3` | **`4/4`** | **`+9,176` (`0` drift)** | **`6/6`** | **`+19,231` (`0` drift)** | `l2i=1122 l2o=1000 li=115 lo=91 nnz=1024` |
| **`c5_roundtrip_corrupt`** | **G4 Corrupted RT NegCtrl** | 11 | **`0/6`** | **`-17,128` (`-28,202`)** | `0/3` | `4/4` | `+9,176` | `6/6` | `+19,231` | **EXACT match** (`seed=9999`) |

**Reverse & Round-Trip Gate Summary:** `c5_rosetta_from_qwen` beats `max(G2 random)` by **`+11.855` logits (`698x`)** and `max(G3 shuffled)` by **`+11.856` logits (`742x`)** with **`+6/6` binary accuracy** and **`0.000` collateral drift**. Full round-trip `c5_roundtrip` recovers `6/6` (`+11.074`, within `epsilon_rt = 0.502` logits of baseline `+10.572`), while BOTH the behavioral negative control (`c5_roundtrip_corrupt`: `0/6`, `-17.128`) and the cryptographic 1-bit-tampered contract (`roundtrip_m1_corrupt.omum01`: rejected fail-closed `rc=65`) fail cleanly. Full 20-depth uncached `eval-c5-delta` replay matched cached `run-c5-suite` bit-for-bit (`8,135,034` vs `8,135,034` micro-logits on M1).

---

## 5. Gate G5: `RNS17` Exact Margin Certification, `OMCR01` Ledger, and `OMIA01` 7-Dimension Atlas

1. **Exact Margin Reflection (Amendment #4):** `rns17_reflector.bc` (`1,328 B`, `SHA-256 aae24363...`, `M17 = 0x05d17d4aa6b2f448_0b644b272ec8d1f3 > 2^122`) was certified via a signed `SOUNDNESS_CERT` in `phase2_ledger.oml` (`seq=1`) and executed inside `om_kernel REFLECT_STATIC_VM` on BOTH `large_safe` (`K=4096`, `exact_margin=409884133900`, `f64_err=0`, `seq=2`) and `near_tie_cancel` (`K=1024`, IEEE `f64` swallows `+7` to `0`, RNS exact `+7`, `seq=3`), with fail-closed rejection confirmed on `overflow_range` and `unsafe_ieee_claim`.
2. **Signed `OMCR01` Crumb Ledger (`phase2_ledger.oml`, `SHA-256 e5fd259b...`):** `CRUMB_VERIFY_PASS records=7 theorems=0 soundness=1 reflects=2 mechanisms=0 refusals=4 tip=e0ebb80c...`, permanently sealing 4 signed `REFUSAL_TUPLE` records (`qwen_corrupt.p2d`, `c5_corrupt.p2d`, 1-bit-tampered `roundtrip_m1_corrupt.omum01`, and exploratory v1 `p2_qwen_abl_v1_moe` where Layer-39 MoE projection cancelled Shared Expert `256`).
3. **Cumulative `OMIA01` 7-Dimension Interference Atlas (`phase2_atlas.omia01`, `SHA-256 057a12d9...` -> `phase2_atlas_dump.tsv`):** Extends Wave 1 (`runs 1..18`) chronologically with ALL `22` Phase 2 interventions (`runs 19..40`, total `40` runs across all 4 outcome classes: `success=15, partial=8, null=12, failure=5`, zero post-eval label leakage, explicitly logging exploratory failures `p2_qwen_abl_v1_moe` and `p2_c5_abl_v1_full` plus all `G2`/`G3` nulls and corrupted controls):

| Calibration Split (`atlas_omia calibration`) | Held-Out Runs | Cold MAE (`milli`) | `OMIA01` MAE (`milli`) | MAE Reduction | Cold RMSE | `OMIA01` RMSE | Status |
|---|---:|---:|---:|---:|---:|---:|---|
| `split_k = 6` (runs `7..40`, 0C + Phase 2) | 34 | `244` | **`31`** | **`87%`** | `298` | **`86`** | **`IMPROVED`** (`rc=0`) |
| `split_k = 18` (runs `19..40`, Phase 2 only) | 22 | `238` | **`12`** | **`94%`** | `304` | **`33`** | **`IMPROVED`** (`rc=0`) |

---

## 6. Reproducible Verification and Exact `@verifier` Sealed Handoff Commands

Reproducible Phase 2 verification suite (`39/39 PASS` in `18s`, zero modifications to immutable weights):
```sh
timeout 120s sh /home/drakestapleton/workspace/omega-immortal/tests/test_phase2.sh
```

Standalone read-only sealed-panel evaluation commands for `@verifier` (zero checkpoint copies on disk; applies each `20-25 KiB` `P2DLTA01` strictly in-memory):
```sh
# 1. Qwen3.6-35B-A3B isolated exact-FP8 40-layer sealed evaluation (supports eval-suite or single eval-delta):
timeout 900s taskset -c 0-5,9-12 /home/drakestapleton/workspace/omega-immortal/build/p2_qwen_probe eval-suite \
  /home/drakestapleton/models/qwen3.6-35b-a3b-fp8-95a723d0 \
  <sealed_qwen_prompts.tsv> \
  /home/drakestapleton/work/omega-immortal-runs/phase2/qwen_delta_list.tsv \
  <out_sealed_qwen.tsv>

# 2. Omega C5 isolated in-memory 20-depth sealed evaluation (single overlay or full suite):
timeout 120s taskset -c 5 /home/drakestapleton/workspace/omega-immortal/build/p2_rosetta eval-c5-delta \
  /home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/wsp-astra-63/frozen/A \
  /home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/data/merges4096.bin \
  /home/drakestapleton/work/omega-immortal-runs/phase2/<c5_delta.p2d|NONE> \
  <sealed_c5_prompts.tsv>
```

### Exact Handoff Artifact Inventory (`/home/drakestapleton/work/omega-immortal-runs/phase2/`)

| Artifact | Purpose | SHA-256 |
|---|---|---|
| `qwen_m1.omum01` | Extracted Qwen3.6 `OMUM01` contract (`sem_id=94318b8e...`) | `c185b16e6e352909a55c3606593a564030714ba71aa77f48c5256b90a2a799c1` |
| `roundtrip_m1.omum01` | Re-extracted round-trip `OMUM01'` from `Qwen3.6 + Delta_Q` | `115aa3c795169022584e672ff365cd85c1ddaa567a53db31a34192d15f5797e1` |
| `roundtrip_m1_corrupt.omum01` | 1-bit tampered `OMUM01'` negative control (fails closed `rc=65`) | `f50b6887748b3bbde08e0393ec06a839be31c1361d5fd13a7c1de7871436b31d` |
| `qwen_ablate.p2d` | Qwen3.6 G1 selective ablation (`(I-u u^T)_+` + 4 L39 experts) | `947cf1b1590494d15000bd86a7a6ee5313d54b0f7a071b585d07d13e9dd3c945` |
| `qwen_rosetta_repair_L39.p2d` | Forward Rosetta `C5 -> Qwen3.6` on ablated host (`25,088 B`) | `66f014b9506179cf5886582fea38040f4a3a8004af371d020210b696ad4168a0` |
| `qwen_rosetta_from_c5_L39.p2d` | Forward Rosetta `C5 -> Qwen3.6` direct L39 (`25,088 B`) | `ca8802a63825137b774f8c0863e29d3431c4d5165a36023daefd52546d055d3f` |
| `qwen_rosetta_from_c5_L35.p2d` | Forward Rosetta deep L35 FA -> 5 MoE/GDN/FA layers (`25,088 B`) | `fdd991c1c8ca72f7111d1650820f8b8a65d990907720f1267c6ee9eb0fb80cd3` |
| `qwen_corrupt.p2d` | Qwen3.6 corrupted sign-flip negative control (`25,088 B`) | `47e4da90f79a54152514054797d07732937b708080562a5104d0b4c4bfcf8a8b` |
| `c5_ablate.p2d` | `C5` G1 selective ablation (Wave-1-exact 68 L11 neurons, `4,352 B`) | `06a547ff35f72d6277009d7e6fb52c42c7a81146caf1010dbf00ae593f03699c` |
| `c5_rosetta_from_qwen.p2d` | Reverse Rosetta `Qwen3.6 -> C5` (`20,736 B`) | `d1ea7047785eefab112054ad28317e360c5e5eae93896aaf7efa95d87c955b24` |
| `c5_roundtrip.p2d` | Round-trip `C5 -> Qwen3.6 -> C5'` (`20,736 B`) | `11eef102f677c6d60f84bdf5f4cee763b0269ef20d0bc6ab74b2217dccd4abfd` |
| `c5_corrupt.p2d` | Corrupted round-trip negative control (`20,736 B`) | `c564eaad5f5418b16ebd439e6c13b65a2c9d742e04331dabfb0fc1b55c2a62d7` |
| `qwen_meaning_vs_op.tsv` | 40-layer Qwen3.6 3-way Meaning-vs-Op TSV (`raw` + `guided`) | `53b46d196c7f97da63176942832d0a42d5f5b21d2830a930565d07c1f9a69e6d` |
| `phase2_rosetta_controls.tsv` | Unified 52-run G1-G4 control matrix (`27` Qwen + `25` C5) | `a3f820ee28c4c17af58660645538c50d5e9f5f7115d16fb675577bcf9f0846f5` |
| `phase2_atlas.omia01` / `phase2_atlas_dump.tsv` | 40-run cumulative 7-dim `OMIA01` atlas (`87%/94%` MAE red.) | `057a12d9b56a0429ae5341651399a81fb22e4e63aedfbf5e3ddb19523aaa62ce` |
| `phase2_ledger.oml` / `rns17_reflector.bc` | Signed `OMCR01` ledger (`7` recs, `4` refusals) + RNS17 VM | `e5fd259bea077b69728e72d9c81dca4b58ec2cda097691a61da848d548b5c49d` |
