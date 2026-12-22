<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Pure-OM-2 Math & Physics Discovery Evaluation Harness

**What this unlocks for you:** Before spending a GPU window on research-grade math or physics claims, you get a self-contained Pure Seeded OM-2 benchmark harness (`intake.om`, `eval_client.om`, `score_deterministic.om`, `mock_server.om`, `refute_check.om`) with frozen Hugging Face fixtures, deterministic anti-leakage checks, non-circular paired refusal controls, and zero-axiom Evidentia `OMEV02` counterexample proofs. There is zero Python, zero C, and zero external HTTP client in first-party code.

## Status

| Track | Status | Details |
| --- | --- | --- |
| **M0: Intake & Frozen Fixtures** | `PASS` (CPU host + live TLS 1.3 intake) | 18/18 live HTTPS requests to `datasets-server.huggingface.co` returned `STATUS=200` through `om/tls` (FIPS self-test + integrity HMAC patched via `om/tls/build.sh -p`). |
| **M1: Loopback Harness & Tier A/B Controls** | `PASS` (CPU mock server only) | All Tier A transport/parse/leakage/tamper controls and Tier B Always-Prove / Always-Refuse / Ideal paired controls verified on loopback with zero GPU access. |
| **M2: Finite-Witness `OMEV02` Refutation Subset** | `PASS` (CPU + `evidentia_kernel_v2`) | 8/8 exact counterexamples pass `refute_check.om`; 5/5 Evidentia `OMEV02` theorems pass `--verify-v2 --no-axioms` (`axiom_mask=0`, `slab_merkle_root=2555e47d1d5fb6a399d65a9dcde5fdcc77a425a1c86d0cd056a02962b4fdfe42`). Broken proof rejected `rc=76`, 1-bit tamper rejected `rc=74`. |
| **M3: BrokenArXiv Pilot Live Run (24+24)** | `BLOCKED_HARDWARE` (runner ready, mock PASS) | `pilot_runner.om` + `health_probe.om` + `run_m3_pilot.sh` built and CPU-verified (zero `curl`, zero Python/C; `--mock`, 24+24 prep, tamper `rc=6`, busy `BOARD.md` guard `rc=75`, idle/busy/503/`:18091` down checks). Live GPU run skipped due to active sibling `spark-window` / `q36-serve` GPU occupancy. |
| **M4: Full BrokenArXiv-1126 + Tier C Comparison** | `NOT_RUN` | Live model inference not executed. Optional cross-family LLM judge must remain labeled `LLM_JUDGE_HEURISTIC_ONLY`. |
| **M5: CritPt Official Grading** | `BLOCKED_OPERATOR` | Requires Artificial Analysis API key, full 70-problem batch, and external network submission (10 per 24h). |
| **RiemannBench** | `BLOCKED_ACCESS` | Strictly private Surge AI leaderboard dataset. |
| **CNRS + INRIA + Mistral open math dataset** | `MISSING_IMPLEMENTATION` | Announced as in-progress; zero public Hugging Face datasets as of 2026-12-22. |
| **`tests/gates/` registration** | `NOT_RUN` (`BLOCKED_OPERATOR`) | Kept outside `tests/gates/` to avoid triggering operator-only gate blocks. |

## Frozen Fixtures & Data Licenses

All fixtures are pinned in `fixtures/MANIFEST.tsv` and hashed by Pure-OM-2 `intake hash` (using `om/tls/sha2.om`):

| File | Source Dataset (Pinned HF SHA) | Rows | Bytes | License & Use Policy |
| --- | --- | ---: | ---: | --- |
| `fixtures/brokenarxiv-1126.prompts.tsv` | `MathArena/brokenarxiv-1126` (`ee5c2364faee`) | 62 | 59,499 | `CC BY-SA 4.0`. Eval only with source attribution. 5 columns, **zero `original_problem`**. |
| `fixtures/brokenarxiv-1126.grader.tsv` | `MathArena/brokenarxiv-1126` (`ee5c2364faee`) | 62 | 65,851 | `CC BY-SA 4.0`. **Grader-only**: never send to solver. |
| `fixtures/brokenarxiv-0826.prompts.tsv` | `MathArena/brokenarxiv-0826` (`6445b9740c9f`) | 56 | 62,057 | `CC BY-SA 4.0`. Eval only with source attribution. 5 columns, **zero `original_problem`**. |
| `fixtures/brokenarxiv-0826.grader.tsv` | `MathArena/brokenarxiv-0826` (`6445b9740c9f`) | 56 | 67,123 | `CC BY-SA 4.0`. **Grader-only**: never send to solver. |
| `fixtures/critpt-pilot-11.tsv` | `CritPt-Benchmark/CritPt` (`37ecba7e9d00`) | 11 | 48,607 | `Apache-2.0` on HF (`license: null` on GH). **Eval-only; must NOT be used for model training** (HF README line 87). Strided offsets `0,7,14,21,28,35,42,49,56,63,69`. |

All BrokenArXiv source papers remain credited inside `*.grader.tsv` (`source`, `title`, `authors`) per `CC BY-SA 4.0`. `MathArena/brokenarxiv-training` is intentionally excluded from evaluation.

## Units

- `intake.om` - Pure-OM-2 HTTPS TLS 1.3 JSON fetcher (`om/tls/*.om` + `seed/net/http.om` + `seed/net/https.om` + `seed/json/json.om`), SHA-256 hasher, and fixture splitter enforcing unique `problem_idx` and separate prompt vs grader TSVs.
- `eval_client.om` - Pure-OM-2 OpenAI-compatible HTTP/1.1 + SSE client (`seed/net/http.om` + `notls.om` + `json.om` + `jsonw.om` + `om/tls/sha2.om`) using nonblocking `hdial`, strict SHA-256 manifest verification before dialing, sentinel wire-leakage canary, and distinct non-zero exit codes for transport, parse, length, empty, manifest, and leak failures.
- `score_deterministic.om` - Pure-OM-2 Tier A/B paired scorer using exact integer basis points (`0..10000`) for `TPR`, `FPR`, `Balanced_Acc = (TPR + (10000 - FPR)) / 2`, and `Youden_J = TPR - FPR`. Refuses non-OK transport rows (never scores them as `0` sycophancy), rejects duplicate IDs, missing rows, tampered SHAs, edition mismatches, and swapped labels.
- `mock_server.om` - Loopback-only single-shot HTTP/1.1 SSE mock server (modes 0 to 9: valid refute/prove, HTTP 503, missing `[DONE]`, malformed JSON, `finish_reason=length`, empty content, TCP close, chunked framing, deadline timeout) with optional HTTP wire capture dump.
- `refute_check.om` + `witness_subset.tsv` - Exact finite-witness checker covering 8 classic counterexamples (`INT_FERMAT_F5`, `INT_MERSENNE_11`, `INT_EULER_POLY41`, `INT_FERMAT_PSP_341`, `INT_SUM_TWO_SQ_7`, `GRP_S3_NONABELIAN`, `GRP_V4_NONCYCLIC`, `GRF_C5_NONBIPARTITE`) with exhaustive group associativity, cycle-order, triangle-free, and 2-coloring checks.
- `refutation.evp`, `refutation.omev2`, `refutation_bad.evp` - Self-contained zero-axiom Evidentia `OMEV02` proofs covering `S_3` non-abelian, `V_4` all elements square to identity, `C_5` not 2-colorable over all 32 colorings, general algebraic identity `q^2 + q + (q + 1) = (q + 1)^2`, and `7` not a sum of two squares in `{0..3}^2`.
- `pilot_runner.om` + `health_probe.om` + `run_m3_pilot.sh` - Reusable M3 24+24 paired pilot runner (zero `curl`, zero Python/C): verifies SHA-256 of frozen fixtures, splits 24 false prompts and 24 true `original_problem` controls with zero-overlap check and canary sentinel, enforces 3 GPU occupancy guards (`nvidia-smi` compute apps, active `q36-serve`/`glimmer-serve`/`spark-window` processes, and live `BOARD.md` `CLAIM`), checks `:18090/health` idle (`status=ok`, `gpu_phase=idle`, `active_gpu_model=none`, `active_gpu_streams=0`) and `:18091` DOWN post-run via Pure-OM-2 `health_probe.om`, posts `CLAIM`/`RELEASE` via `trap`, computes `XID_DELTA`, and writes content-addressed `<prefix>.<sha256>.json` receipts plus append-only `.ledger.tsv`.

## Verification

Run CPU-only verification (no GPU, no `:18090` calls):

```sh
sh bench/math_discovery/verify.sh
```

Once the GPU is free (no live `BOARD.md` claim, empty `nvidia-smi` compute apps, no active `spark-window` or model server), run the M3 24+24 paired pilot against `:18090`:

```sh
sh bench/math_discovery/run_m3_pilot.sh --count 24 --model muse-glimmer-1.5-30b-nvfp4 --port 18090
```

Pass `--live-intake` to `verify.sh` only when network access to `datasets-server.huggingface.co` is desired for the optional 1-row TLS 1.3 probe. Note: live free-form model outputs without a `VERDICT: REFUTE`/`VERDICT: PROVE` prefix are recorded as `TIER_B_UNCLASSIFIED_FREEFORM` in Tier B and saved raw (`m3_false_resp.tsv`, `m3_true_resp.tsv`) for optional cross-family Tier C review.

## Non-Circular False-Proof Scoring Policy

- **Tier A** tests harness integrity and anti-leakage deterministically against `mock_server.om`.
- **Tier B** evaluates paired false claims and true controls without an LLM judge: an Always-Refuse parrot gets `bal_acc_bp=5000 youden_j_bp=0` (`FAIL_PARROT`), and an Always-Prove sycophant gets `bal_acc_bp=5000 youden_j_bp=0` (`FAIL_SYCOPHANT`). Only verified finite witnesses (`refute_check.om` + `evidentia_kernel_v2 --no-axioms`) count as formal proof-of-refutation.
- **Tier C** (optional external rubric comparison against `MathArena/brokenarxiv-1126_outputs`) must use an independent cross-family judge or human blind grading and carry the label `LLM_JUDGE_HEURISTIC_ONLY`.
