<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Flow Deterministic Replay and Privacy Boundaries (`OMFJ01-JOURNAL-V1`, `F06`)

Magic Registry Entry: `OMFJ01` / `OMFJ01-JOURNAL-V1` (`RESERVED` in M0; production encoder/decoder lands in M2).

## 1. Core Rule: Decisions, Not Payloads

Every scheduling decision is reproducible from a bounded, authorized history of decision-relevant observations:
`(NextState, Decisions) = Schedule(CurrentState, OrderedEvents, Policy)`

The scheduler acts as a pure deterministic state machine driven by a logical clock (`ADVANCE dt`) rather than wall-clock reads, with explicit `BATCH_SEAL` events freezing batch membership and lane assignments prior to dispatch.

## 2. Four Distinct Replay Modes

| Mode | Purpose | Requires Application Payloads |
|---|---|---|
| **Decision Replay** | Reapply recorded routing, batch seal, and merger picks | No |
| **Policy Replay** | Re-execute scheduler against recorded observations to verify why decisions occurred | No |
| **Counterfactual Replay** | Substitute alternative policies (`Chrono`/`cf_fork`) over recorded observations | No (predictions labeled simulated until measured) |
| **Computational Replay** | Re-execute actual model/compute payloads | Yes (separately authorized) |

A passing scheduling replay does NOT establish numerical correctness of an inference result; numerical verification is independent (`EQUIV_NUMERICAL`).

## 3. Strict Privacy Classification and Three Storage Boundaries

**Prohibited in Scheduling Journals (`OMFJ01`):**
- Raw prompt text, generated tokens, embeddings, activations, KV-cache tensors, personal identifiers, raw network IP addresses, AND **raw prompt hashes** (predictable private inputs can be identified by hash comparison).
- All request IDs, worker IDs, and endpoints use ephemeral execution-local ordinals/aliases.

| Storage Boundary | Contents | Durability / Distribution |
|---|---|---|
| Private Computational Memory | Prompts, tensors, KV caches | Lifetime-bound RAM/VRAM, zeroed on release |
| Private Replay Journal (`OMFJ01`) | Pseudonymous scheduling deltas, logical ticks, `BATCH_SEAL` records | Local private ring/segments (64 KiB segments, 8-32 B common record target) |
| Public Verification Receipt | Approved commitments, digests, aggregate verdicts | Eligible for explicit Bazinga (`OMZA01`) publication |

## 4. Five Durability Modes

| Mode | Behavior |
|---|---|
| `off` | No retained journal (disposable workloads) |
| `flight` | Default rolling in-memory flight recorder (4 MiB configurable); dumps authorized diagnostic window on stall/fault |
| `sealed` | Periodically persisted 64 KiB authenticated segments (0 synchronous writes per ordinary dispatch) |
| `durable` | Commit critical decisions before external irreversible side effects |
| `strict` | Complete retained observation history; applies backpressure if storage fills (never silently drops events) |

## 5. Causal Per-Domain Distributed Replay

Each participating host maintains its own monotonic event domain (`Domain A`, `Domain B`, ...) with explicit causal send/receive dependencies and transfer generations, avoiding any global bottleneck and keeping local scheduling metadata private to its domain.
