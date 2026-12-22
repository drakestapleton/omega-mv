<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Flow Specification (`FLOW v1`, M0-M7)

Status: M0 Executable Specification (`omega-mv`, pure seeded OM-2).

Omega Flow is a first-class, bounded, ownership-aware computational graph execution model for Omega. A Flow graph composes typed streams ("conveyor belts"), stateful and stateless processing machines, policy-governed splitters, mergers, replicators, cross-domain lifts, batchers, verification gates, and bounded feedback loops under thirteen permanent mathematical laws (`F01..F13`).

## 1. Layered Architecture and Repository Ownership

| Layer | Canonical Owner | Responsibility |
|---|---|---|
| Language & Seeded Compiler | `omega-mv` (`seed/out/omc`) | Frozen 4-strand seed ladder (untouched by Flow) |
| Flow IR & Validators | `omega-mv` (`seed/ng/flow/`) | Canonical `OMFL01` IR, 7-digest identity, ownership/effects/progress checks |
| Flow Reference Oracle & Runtime | `omega-mv` (`core/flow/`) | Independent M0 reference simulator (`simulator.om`) and M1+ production engine |
| Tile Lowering | `omega-mv` (`gpu/tile/`) | Hardware-specific kernel fusion, physical batching, and `OM3C01` resource budgets |
| Distributed Protocol | `omega-mv` (`protocol/flow/`) | Transport-agnostic remote belts, credit leases, generation fencing, and yield |
| Pool & Contributor Layer | `open-intelligence` | `OMPL01` pools, encrypted peer transport, human-first activity/thermal/battery yield |
| Consent & Settlement Bridge | `omega-commons` | `OCSH01` / `OCOI01` consent gates and constitutional rights enforcement |
| Proof Verification | `omega-evidentia` | Independent native `OMEV02` zero-axiom theorem replay |
| Capability Promotion | `omega-immortal` | Immutable parent lineage, protected-case evaluation, and `OMFP01` promotion |
| Blueprint Replication | `bazinga` | `OMZA01` signed versioning, replication, and provenance |
| Visual Workspace | `omega-verdant` (Omega Studio) | Unified `Flow`, `Evolution`, `Loom`, `Mind4D`, `Fleet`, `Artisan`, `Code`, `Evidence` views |

Dependencies run strictly one way: `omega-verdant` and `open-intelligence` depend on `omega-mv` (Flow), which depends on `omega-mv/gpu/tile/` (Tile). Flow executes 100% offline on a single machine with zero network, pool, or Bazinga dependency.

## 2. Frozen M0 Component Vocabulary (19 Components)

| ID | Kind | In Ports | Out Ports | Operational Contract |
|---:|---|---:|---:|---|
| 1 | `source` | 0 | 1 | Introduces authorized logical items into the graph and emits explicit EOS on close |
| 2 | `sink` | 1 | 0 | Consumes items and records terminal disposition (`DELIVERED`) |
| 3 | `belt` | 1 | 1 | Bounded ownership-transferring typed stream governed by slot and byte credits |
| 4 | `machine` | 1..4 | 1..4 | Pure or declared-state transformation executing one admitted operation |
| 5 | `splitter` | 1 | 2..8 | Exclusive 1-of-N distribution with zero implicit duplication |
| 6 | `smart_splitter` | 1 | 2..8 | Policy-directed exclusive distribution (`require` hard constraints before `prefer`) |
| 7 | `merger` | 2..8 | 1 | Combines streams (`round_robin`, `fair`, `weighted`, `priority`, `ordered`, `latest`, `barrier`, `join`) |
| 8 | `join` | 2..4 | 1 | Synchronizes and assembles corresponding items by shared key into a combined output |
| 9 | `replicator` | 1 | 2..8 | Explicit fan-out (`all`, `quorum`, `independent`, `best_effort`, `latest`) via `share` or `clone` |
| 10 | `buffer` | 1 | 1 | Bounded intermediate queue or cache within declared memory budget |
| 11 | `lift` | 1 | 1 | Explicit cross-domain memory transfer following the 7-state `Lift` FSM |
| 12 | `batcher` | 1 | 1 | Collects compatible items into sealed logical batches (`BATCH_SEAL`) with bounded flush |
| 13 | `feedback` | 2 | 2 | Explicit cyclic progress node declaring `initial_tokens`, `capacity`, `max_iterations`, and `exhausted` outlet |
| 14 | `checkpoint` | 1 | 1 | Materializes authorized recoverable state snapshot within its privacy domain |
| 15 | `verifier` | 1 | 2 | Checks executable contract; routes passing items to port 0 and failures to port 1 (`quarantine`/retry) |
| 16 | `gate` | 1 | 2 | Enforces consent, proof, or policy predicates (`OCSH01`/`OMEV02`/privacy); refuses unauthorized paths |
| 17 | `standby` | 1 | 1 | Alternate execution path promoted under monotonic generation fencing on primary yield/fault |
| 18 | `quarantine` | 1 | 0 | Isolates invalid, tampered, or rogue items and records terminal disposition (`QUARANTINED`) |
| 19 | `meter` | 1 | 1 | Non-mutating observer accounting for items, bytes, replicas, and compute credits |

## 3. Terminal Item Dispositions and Conservation (`F01`)

Every logical item admitted by any `source` MUST reach exactly one terminal disposition:

| Code | Disposition | Meaning |
|---:|---|---|
| 1 | `DELIVERED` | Accepted by an authorized `sink` |
| 2 | `REJECTED` | Refused at admission or policy gate with structured refusal code |
| 3 | `QUARANTINED` | Isolated by a `verifier`, `gate`, or `quarantine` sink after validation failure |
| 4 | `DROPPED_AUTHORIZED` | Discarded only on a belt declaring explicit `allow_drop` with accounting increment |
| 5 | `CANCELLED_ACCOUNTED` | Terminated by explicit cancellation or sink disconnect after safe memory release |
| 6 | `CHECKPOINTED_PAUSED` | Persisted at an authorized `checkpoint` boundary during clean pause/yield |

Conservation equation (checked at every transition step in M0):
`admitted == in_flight + delivered + rejected + quarantined + dropped_authorized + cancelled_accounted + checkpointed_paused`

Physical replicas generated by a `replicator` carry the parent `logical_item_id` plus a distinct `replica_idx` so replica fan-out never distorts logical item conservation (`F04`).

## 4. First-Class Cancellation, Closure, and Shutdown Semantics

1. **Source closure (`EOS`):** A closed `source` emits an ordered `EOS` sentinel. Downstream `belt`s drain remaining occupied items before propagating `EOS`. A `merger` closes its output only after all connected upstream inputs have propagated `EOS`.
2. **Downstream `sink` disconnect:** Disconnect transitions the sink to `CLOSED_UPSTREAM_CANCEL` and propagates reverse cancellation upstream. Every upstream item that cannot commit to an alternate overflow/checkpoint outlet transitions to `CANCELLED_ACCOUNTED` only after any in-flight `lift` or device fence completes (`F08`). Silent erasure on a `wait` belt is forbidden.
3. **Machine failure holding reserved credits:** If a `machine` fails during `RUNNING` or `COMMITTING`, all reserved output credits return atomically to `free` (`free += reserved`, `reserved = 0`), preserving `free + reserved + occupied == capacity` (`F03`), and the input item transitions to `QUARANTINED` or an authorized retry/standby path.
4. **Partial `batcher` completion on close/cancel:** On upstream `EOS`, a partially filled `batcher` seals (`BATCH_SEAL`, trigger `UPSTREAM_CLOSED`) and dispatches active lanes only; padded lanes are masked and cannot produce outputs or credits. On individual lane cancellation after `BATCH_SEAL`, only the cancelled lane transitions to `CANCELLED_ACCOUNTED` while sibling lanes complete unaffected.
5. **Feedback loop cancellation:** A cancellation signal on a `feedback` node stops admitting new loop iterations immediately, drains any in-flight active item to its `exhausted` / `CANCELLED_ACCOUNTED` terminal disposition, and releases reserved cycle credits without leaving dangling allocations.
6. **Contributor disappearance during replacement:** Active generation `G` drains or fails over via monotonic generation `G+1`; any late result tagged with retired generation `G` is rejected without mutating committed outputs (`F10`, `F11`).

## 5. Six Independent Execution Equivalence Relations

Concurrent production runtimes (M1-M7) may legitimately complete independent parallel items in different wall-clock orders than the single-threaded M0 reference simulator. Flow defines six independent equivalence relations and never conflates them:

| Mode | Identifier | Comparison Contract |
|---|---|---|
| 1 | `EQUIV_SEMANTIC` | Multiset/keyed observable sink outputs and terminal accounting match permitted graph semantics regardless of independent worker completion order |
| 2 | `EQUIV_DETERMINISTIC` | Ordered sequence of scheduling decisions, batch seals, route choices, and logical clock advances matches event-for-event |
| 3 | `EQUIV_NUMERICAL` | Output payload bytes match within the declared arithmetic contract (`EXACT_0ULP` or declared bounded tolerance) |
| 4 | `EQUIV_RESOURCE` | Peak occupancy, byte budgets, pins, transfers, and spill counts stay strictly within admitted limits |
| 5 | `EQUIV_AUTHORITY` | Effective runtime permissions and destination domains are identical to or strictly narrower than the declared policy |
| 6 | `EQUIV_PHYSICAL` | Independent target-specific execution evidence on the named hardware profile (host simulation never satisfies physical silicon) |

## 6. Continuity with `spec/workflow-fusion.md` (`OMEGA_WORKFLOW_FUSION`)

Legacy `spec/workflow-fusion.md` defines `MetaSkill` workflow fusion (`candidate -> verification -> measurement -> canary -> generation barrier -> Skill Net publication`, refusing unpublished candidates). Omega Flow preserves these semantics directly in pure seeded OM-2:
- Candidate multi-node subgraphs become `ExecutionRegion` proposals (`M3`) or shadow candidates (`M5`/`M7`).
- Every candidate MUST pass verification, paired baseline measurement, shadow/canary comparison, and monotonic generation-barrier promotion before any active factory may dispatch it.
- Unpublished or refused candidates are rejected fail-closed and counted explicitly in audit telemetry.

## 7. Declarative M0 Blueprint DSL (`.om` / `.flow`)

M0 blueprints use a strict line-oriented declarative format compatible with `omega-inspector scan --strict --json` (`CLEAN`, `rc=0`):
- `note ...` comments (ignored by `SEMANTIC_ID`, captured by `SOURCE_ID`)
- `flow <name> <version> <numeric_contract> <privacy_domain> <schedule_mode>`
- `component <id> <kind> <op_name> <in_type> <out_type> <domain> <param0> <param1>`
- `belt <id> <type> <capacity> <byte_budget> <max_transfers> <max_pins> <max_res_ticks> <overflow_policy> <allow_drop>`
- `connect <src_comp> <src_port> <belt_id> <dst_comp> <dst_port> <own_op> <cap_type> <edge_kind>`
- `feedback <comp_id> <initial_tokens> <cycle_cap> <max_iterations> <exhausted_policy>`
- `policy <key> <value>`
- `lifecycle <event> <action>`
- `proof <law_id> <evp_path> <slab_merkle_root>`
- `layout_pos <comp_id> <x> <y> <group>`
- `end`
