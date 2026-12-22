<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Flow Ownership, Capabilities, and Memory Budgets (`F02`, `F04`, `F08`)

Principle: **Move ownership whenever possible. Share immutable data when useful. Copy only when necessary. Account for every byte and every item.**

## 1. Four Fundamental Memory Operations

| Code | Operation | Meaning | Memory Cost |
|---:|---|---|---|
| 0 | `move` | Transfer exclusive ownership from producer to belt to consumer | Zero-copy descriptor transfer on local domain |
| 1 | `borrow` | Scoped temporary access (`view` or `edit`) returning to owner | Zero-copy |
| 2 | `share` | Freeze payload into immutable shared reference with pin accounting | Pin count increment (`pins += N`) |
| 3 | `clone` | Allocate independent mutable copy within destination budget | Full byte copy charged to budget |

## 2. Five Ownership Capability Types

| Code | Type | Permission |
|---:|---|---|
| 0 | `owned T` | Exclusive ownership and mutation; single authoritative owner at every instant |
| 1 | `view T` | Temporary read-only borrow; compatible with OM-2 `view` |
| 2 | `edit T` | Temporary exclusive mutable borrow; compatible with OM-2 `edit` |
| 3 | `shared T` | Persistent immutable sharing across `replicator` readers; mutation forbidden without `clone` |
| 4 | `ticket T` | Asynchronous pending transfer or hardware completion handle; source buffer pinned until completion fence |

## 3. Logical `FlowItem` Envelope

Every item in Flow carries a logical envelope (unused fields may be elided by M3+ compilers when provably unobservable):
`item_id`, `parent_logical_id`, `replica_idx`, `type_id`, `payload_handle`, `byte_length`, `memory_domain`, `ownership_mode`, `generation`, `sequence`, `provenance`, `permissions`, `deadline`, `completion_state`.

## 4. Seven-State `Lift` Memory-Domain Transfer FSM (`F02`, `F08`)

Cross-domain transfers (`cpu <-> device`, `cpu <-> shared_mem`, `device <-> device`, `machine <-> machine`, `ram <-> storage`) MUST traverse an explicit `lift` component obeying this monotonic state machine:

`0=OWNED -> 1=RESERVED -> 2=IN_FLIGHT -> 3=COMPLETED -> 4=VERIFIED -> 5=OWNERSHIP_TRANSFERRED -> 6=SOURCE_RELEASABLE`

**Hard Retention Law (`F08`):** `source_reclaimable(state)` is true **exclusively** in state `6=SOURCE_RELEASABLE`. Cancellation arriving in `RESERVED` aborts cleanly to `OWNED` or `SOURCE_RELEASABLE`; cancellation arriving in `IN_FLIGHT` marks the transfer `CANCEL_PENDING` and MUST retain the source allocation until hardware/transport completion arrives (extending the proven ribbon pattern in `core/sovereign-core/om/ribbon/pipeline.om`).

## 5. Multi-Axis Belt Resource Budgets (`F03`)

Every belt enforces five explicit limits:
1. `capacity`: maximum concurrent item slots (`free + reserved + occupied == capacity`).
2. `byte_budget`: maximum total allocated payload bytes across reserved and occupied items.
3. `max_transfers`: maximum concurrent `IN_FLIGHT` cross-domain transfers.
4. `max_pins`: maximum concurrent immutable `shared` reader pins.
5. `max_residence_ticks`: maximum logical ticks an item may dwell before timeout/recovery triggers.

## 6. Compile-Time Ownership Refusal Rules (`seed/ng/flow/ownership.om`)

| Refusal Code | Condition |
|---:|---|
| `70` (`FO_ERR_DOUBLE_CONSUMER`) | Two exclusive `owned` consumers attached to one non-splitter/non-replicator output |
| `71` (`FO_ERR_MUTATE_SHARED`) | Downstream `owned` or `edit` capability connected to an immutable `share` edge without `clone` |
| `72` (`FO_ERR_USE_AFTER_MOVE`) | Producer continues reading/mutating an item port after `move` transfer |
| `73` (`FO_ERR_REPLICATE_FORBIDDEN`) | `replicator` fan-out applied to an item/port carrying `NO_REPLICATE` or unapproved private restriction |
| `74` (`FO_ERR_UNLIFTED_DOMAIN`) | Edge crosses memory domains (`cpu -> device`, `cpu -> remote`) without an explicit `lift` |
| `75` (`FO_ERR_INFLIGHT_FREE`) | Invalid `lift` state transition attempting source reclamation before `SOURCE_RELEASABLE` |
