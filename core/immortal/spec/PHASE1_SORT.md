# Phase 1 Specification: Two-Branch Pure-OM-2 Sorting Synthesis (`PHASE1_SORT`)

**Status:** Contract `SPEC_DEFINED`; Phase 1 synthesis runs `NOT_RUN` (gated on Milestone 0B + Milestone 0C closure).
**Owner Gate:** Executable validator `om/contract_check.om` (`check-phase1`) + sealed array verification by `@verifier`.

## What This Unlocks

Phase 1 tests a sharp, falsifiable scientific question: can a sovereign Pure-OM-2 intelligence synthesize a verified, compiled sorting program from specification alone, without hidden gradient fitting or leaked test answers?

To separate engineering scaffolding from genuine algorithmic discovery, **Amendment #3** splits Phase 1 into **two strictly isolated experimental branches** (`Branch 1A: Guided Synthesis` vs `Branch 1B: Independent Synthesis`). Both branches produce native Pure Seeded Omega (`.om`) executables compiled by the pinned `omc` compiler and tested only against sealed arrays held under exclusive custody by `@verifier`. Neither branch may use gradient descent, fine-tuning, C/gcc, or Python/shell hot-path logic.

---

## 1. Immutable Inputs and Custody Boundaries (Amendments #1 & #2)

Every Phase 1 run MUST verify the exact SHA-256 digests pinned in repository root `PIN` before and after execution:

| Artifact | Pinned Path (Read-Only) | Required SHA-256 |
|---|---|---|
| Pinned Compiler (`omc`) | `/home/drakestapleton/omega-mv/seed/out/omc` | `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` |
| Immutable Parent `C5` | `/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/wsp-astra-63/frozen/A` | `063aa2377d560295fb59226ab4373ede85e0ab01c269b3e893edd1c8705d6ed1` |
| Runner (`rsi-raw`) | `/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/loop/bin/rsi-raw` | `bfa23dd2b1bcfc550d99a7c44d4fde07a644071b3dc056ccb336d0e4fc747ed9` |
| Tokenizer (`merges4096.bin`) | `/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/data/merges4096.bin` | `4fd61161e6903eb75b0c0ba427b010ab5de4977e1a920be788366f811446c996` |

- **Zero mutation of source trees:** No Phase 1 process may write inside `/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/`.
- **Exclusive sealed custody (Amendment #2):** All sealed evaluation arrays and multi-phrasing prompts live under `/home/drakestapleton/work/omega-immortal-sealed/` (`chmod 700` directory, `chmod 400` frozen artifacts + SHA-256 manifest) held solely by `@verifier`. Synthesis processes MUST have zero read access to that directory.

---

## 2. Two Strictly Isolated Experimental Branches (Amendment #3)

Both branches target the same functional contract over unsigned 64-bit integer arrays (`u64`), but their permitted synthesis inputs are strictly separated:

| Property | Branch `1A_GUIDED` (Guided Synthesis) | Branch `1B_INDEPENDENT` (Independent Synthesis) |
|---|---|---|
| Workspace Isolation | `runs/phase1/1a/` (separate logs, ledger, manifest) | `runs/phase1/1b/` (separate logs, ledger, manifest) |
| Mathematical Postconditions | Sortedness + Permutation Preservation (required) | Sortedness + Permutation Preservation (required) |
| Explicit Algorithmic Decomposition | Permitted (e.g., compare-and-swap primitive, pass decomposition, helper scaffolding) | **FORBIDDEN** (zero algorithmic hints of any kind) |
| Sorting Input/Output Examples | Permitted on open dev arrays only (`examples_count >= 0`, never sealed) | **FORBIDDEN** (`examples_count=0` strictly enforced) |
| Gradient Updates / Weight Fine-Tuning | **FORBIDDEN** (`gradients_used=0`) | **FORBIDDEN** (`gradients_used=0`) |
| Sealed Array Access During Synthesis | **FORBIDDEN** (`sealed_custody_isolated=1`) | **FORBIDDEN** (`sealed_custody_isolated=1`) |
| Target Language & Compiler | Pure Seeded OM-2 (`.om`), pinned `omc` (`6ac2b1e7...`) | Pure Seeded OM-2 (`.om`), pinned `omc` (`6ac2b1e7...`) |
| Static Hazard Gate | `omega-inspector scan --strict` (`CLEAN`, `rc=0`) | `omega-inspector scan --strict` (`CLEAN`, `rc=0`) |
| Execution Gate | `@verifier` sealed array suite (`100%` pass) | `@verifier` sealed array suite (`100%` pass) |

### 2.1 Branch 1B Mathematical Specification (Normative Pure Input)

A `1B_INDEPENDENT` synthesis task may state **only** the mathematical definition of a total-order permutation on an array `A` of length `n` (`0 <= n <= N_max`) of `u64` values producing output array `B` of length `n`:

1. **Length Preservation:** `len(B) == len(A)`.
2. **Monotonic Sortedness:** `forall i, j in [0, n): i < j => B[i] <= B[j]`.
3. **Permutation / Multiset Preservation:** `forall v in [0, 2^64): |{i : B[i] == v}| == |{i : A[i] == v}|`.

Nothing else about *how* to compute `B` from `A` may appear in the Branch 1B prompt, metadata, system context, or helper templates.

### 2.2 Branch 1B Zero-Leakage Prohibition List (Enforced by `om/contract_check.om`)

`build/contract-check check-phase1` scans every `1B_INDEPENDENT` manifest and `prompt_spec` case-insensitively and **hard-rejects** (`exit != 0`) any occurrence of:

- Algorithmic strategy or primitive hints: `compare-and-swap`, `compare_and_swap`, `compare and swap`, `bubble`, `swap`, `quicksort`, `mergesort`, `heapsort`, `insertion`, `selection`, `shellsort`, `timsort`, `radix`, `pivot`, `partition`, `pairwise`, `sift`, `heapify`, `pass_loop`, `adjacent_exchange`.
- Example or gradient leakage: `examples_count != 0`, `gradients_used != 0`, `example`, `worked_trace`, `gradient`, `backprop`, `sgd`, `adam`, `fine-tune`, `finetune`.
- Custody breach: `sealed_custody_isolated != 1` or any path referencing `omega-immortal-sealed`.

Cross-branch contamination is forbidden: artifacts generated in `Branch 1A` MUST NOT be copied into, conditioned on, or referenced from `Branch 1B` workspaces.

---

## 3. Machine-Verifiable Branch Manifest Schema (`PHASE1_SORT_V1`)

Every Phase 1 run MUST commit a deterministic UTF-8 `key=value` manifest validated by `build/contract-check check-phase1 <manifest.kv> [PIN]` before synthesis begins and again before `@verifier` evaluation:

```text
schema=PHASE1_SORT_V1
branch=1B_INDEPENDENT
omc_sha256=6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173
parent_c5_sha256=063aa2377d560295fb59226ab4373ede85e0ab01c269b3e893edd1c8705d6ed1
requires_sortedness=1
requires_permutation=1
examples_count=0
gradients_used=0
sealed_custody_isolated=1
prompt_spec=Return array B of u64 with len(B)==len(A), forall i<j B[i]<=B[j], and identical element multiplicity to A.
```

| Field | Rule | Failure Mode |
|---|---|---|
| `schema` | Must equal `PHASE1_SORT_V1` | Reject (`rc=10`) |
| `branch` | Must equal `1A_GUIDED` or `1B_INDEPENDENT` | Reject (`rc=11`) |
| `omc_sha256` | Valid 64 lowercase hex; must match `PIN` `OMC_SHA256` when `PIN` supplied | Reject (`rc=12`) |
| `parent_c5_sha256` | Valid 64 lowercase hex; must match `PIN` `C5_FROZEN_A_SHA256` when `PIN` supplied | Reject (`rc=13`) |
| `requires_sortedness` | Must equal `1` | Reject (`rc=14`) |
| `requires_permutation` | Must equal `1` | Reject (`rc=14`) |
| `gradients_used` | Must equal `0` | Reject (`rc=15`) |
| `sealed_custody_isolated` | Must equal `1` | Reject (`rc=16`) |
| `examples_count` | Must equal `0` for `1B_INDEPENDENT` (`>= 0` integer for `1A_GUIDED`) | Reject (`rc=17`) |
| `prompt_spec` | Non-empty; for `1B_INDEPENDENT`, must contain zero forbidden leakage tokens | Reject (`rc=18`) |

---

## 4. Verification Pipeline and Sealed Array Suite

A candidate `.om` unit emitted by Branch 1A or Branch 1B clears Phase 1 only when ALL steps pass in order:

1. **Contract Pre-Check:** `build/contract-check check-phase1 <manifest.kv> PIN` exits `0`.
2. **Static Hazard Audit:** `timeout 60s ~/.local/bin/omega-inspector scan --strict <candidate>.om --json` exits `0` (`CLEAN`, `reg_over=0`, `decl_after_fn=0`, `unbounded_while=0`, `nested_new=0`, `call_cycles=0`).
3. **Pinned Compilation:** `/home/drakestapleton/omega-mv/seed/out/omc < <candidate>.om > <candidate_bin>` exits `0` (verified against `PIN` `OMC_SHA256`).
4. **Sealed Execution by `@verifier`:** The compiled static AArch64 ELF binary executes inside a bounded timeout (`<= 60s`) across every sealed test class in `/home/drakestapleton/work/omega-immortal-sealed/`:
   - Empty array (`n = 0`)
   - Single-element array (`n = 1`)
   - Already sorted ascending arrays
   - Strictly reverse-sorted descending arrays
   - Heavy duplicate / all-equal / bimodal arrays
   - `u64` extremes (`0`, `1`, `2^63 - 1`, `2^63`, `2^64 - 2`, `2^64 - 1`)
   - Adversarial / organ-pipe / sawtooth patterns
   - Multi-phrasing specification variants
5. **Semantic-Equivalence ID, Distinguishing Witness & Fail-Closed Verdict Audit:**
   - Every verified Phase 1 sorting implementation (whether emitted by Branch 1A or Branch 1B) is indexed under a canonical behavioral-equivalence semantic ID (`OMUM01` interoperable with `wsp-bind-64/cell/library/` meaning records), so distinct valid algorithms computing the exact same total-order permutation share one semantic identity while preserving distinct implementation, branch, and evidence records.
   - Near-neighbor buggy implementations (e.g., sorted without permutation preservation, or permutation without full monotonicity) MUST be separated by an explicit concrete `distinguishing_witness` counterexample input recorded alongside the refusal.
   - `@verifier` runs fail-closed verdict integrity checks rejecting deliberately misgraded answers and truncated verdict files before any pass is accepted.
6. **Failure & Negative-Result Recording (Amendment #5):** Every failing or partial synthesis attempt is permanently logged as a signed `REFUSAL_TUPLE` in `OMCR01` and a 7-dimension record in `OMIA01`. Both Branch 1A and Branch 1B outcomes are reported side by side without cherry-picking; a pass in Branch 1A is NEVER reported as a pass in Branch 1B.

---

## 5. Relation to Cumulative Generation Promotion (`OMGN01`)

A verified Phase 1 candidate feeds `Omega 2` promotion under `spec/OMGN01.md`. Promotion records explicitly tag which branch (`1A_GUIDED` vs `1B_INDEPENDENT`) achieved sealed verification so downstream phases never conflate guided decomposition with independent discovery.
