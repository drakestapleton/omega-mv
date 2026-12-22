<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Flow Self-Optimization, Protected Promotion, Trusted Evaluation Boundary, and Baseline Protocol (`OMFP01-PROMOTE-V1`, `F12`)

Magic Registry Entry: `OMFP01` / `OMFP01-PROMOTE-V1` (`RESERVED` in M0; production M7 autonomy & Immortal integration lands in M7).

Constitutional Rule: **Omega may autonomously optimize how it executes an approved capability. It may independently discover and evaluate new capabilities. Only a verified promotion may change what the system permanently trusts. No candidate may certify itself, weaken its acceptance criteria, erase its failures, or expand its authority.**

## 1. Three-Level M7 Autonomy Ladder

| Level | Mode | Authority | Scope |
|---|---|---|---|
| **L1** | `ADAPT` | Flow Runtime + Feel + Physics Solver | Immediate, reversible selection strictly within the blueprint's declared `envelope` (worker pick, approved batch size, pre-qualified Tile kernel, prefetch depth, `WattCBF` thermal throttle, hot standby promotion, human-first yield, instant fault demotion) |
| **L2** | `EXPERIMENT` | Flow, Feel, Chrono, Artisan, Kernel Forge, MetaBD | Isolated candidate construction and shadow/counterfactual evaluation under separate resource budgets; zero authority to publish production outputs or external effects; yields immediately on human return |
| **L3** | `PROMOTE` | Omega Immortal (`OMFP01`) + Evidentia (`OMEV02`) + Loom/Helix | Permanent baseline update requiring semantic preservation, zero permission expansion, preservation of **every** individually protected workload, repeated measured improvement, independent verification, rollback plan, and full provenance |

## 2. Asymmetric Promotion vs. Instant Runtime Demotion

Promotion requires full L3 verification against the exact candidate digest (`candidate_id`). Demotion is immediate: if a promoted kernel or policy produces even 1 incorrect bit during live randomized/full verification, the runtime immediately quarantines the faulty generation, restores the immutable trusted parent under a fresh runtime generation `G+1`, preserves failure evidence, and never erases refusal history.

## 3. Protected Trusted Evaluation Boundary (Amendment #5)

No M7 optimizer, candidate generator, or runtime cache may ever modify, bypass, or weaken:
1. The M0 independent reference simulator (`core/flow/reference.om`, `core/flow/transition.om`, `core/flow/simulator.om`).
2. Frozen qualification factory and track inputs (`tests/flow/factories/*/input.bin`, `tests/flow/tracks/*/input.bin`).
3. Frozen expected outputs and digests (`expected.bin`, `expected.sha256`, `reference.trace`).
4. Acceptance thresholds, invariants, and contracts (`contract.tsv`, `invariants.tsv`, `resource_budget.tsv`, `spec/flow/REQUIREMENTS.tsv`).
5. The independent gate and verifiers (`tests/flow/gate_flow.om`, `evidentia_kernel_v2`, `omega-inspector`).
6. Previous Immortal refusal records and `tests/flow/trusted_boundary.tsv`.

All trusted boundary file hashes are pinned in `tests/flow/trusted_boundary.tsv` and verified fail-closed by `gate_flow.om` (with an explicit tamper mutant control).

## 4. Three Mandatory Candidate Classes (Factory 12 & M7 Qualification)

Every promotion gate run MUST demonstrate correct verdicts across all three candidate classes:
1. Beneficial improvement preserving all protected cases -> `PROMOTE`.
2. Aggregate-faster candidate violating any single protected workload (e.g., replay regression, human-yield regression, or Loom transfer regression) -> `REFUSE` (permanent refusal record retained).
3. Under-evidenced candidate (missing target receipt or inconclusive variance) -> `UNCERTAIN` (blocked from promotion).

## 5. Reproducible Unoptimized Baseline Protocol (Amendment #8)

Before any M3 or M7 optimization claims speedup, M0 establishes and freezes unoptimized single-threaded CPU baselines across all 12+1 factories and Permanent Tracks A, B, and C (`tests/flow/baselines/m0_unoptimized_macos_a64.tsv` and `m0_unoptimized_spark_a64.tsv`). Each baseline row records:
1. `factory_id` and `host_profile` (`a64macos` or `a64linux`)
2. `throughput_items_per_sec`
3. `latency_p50_ns` and `latency_p99_ns`
4. `peak_mem_bytes`
5. `alloc_count`
6. `bytes_copied`
7. `peak_queue_occupancy`
8. `sched_overhead_ns_per_event`
9. `journal_trace_bytes`
10. `energy_uj` (recorded honestly as `NOT_RUN` on uninstrumented host CPU runs; physically measured only inside authorized rail-instrumented windows).
