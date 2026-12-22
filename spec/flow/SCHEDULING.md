<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Flow Credit Scheduling, Backpressure, and Deadlock Protection (`F03`, `F05`, `F09`)

## 1. Five Foundational Scheduling Laws

1. Nothing moves without capacity.
2. Nothing executes without atomic reservation of all required resources.
3. Nothing is duplicated or discarded implicitly.
4. Every feedback loop declares an explicit progress and termination contract.
5. Every stalled computation can explain its exact wait-for dependency chain.

## 2. Machine State Machine and Atomic Reservation

Every machine executes through four states: `WAITING -> READY -> RUNNING -> COMMITTING -> WAITING`.
A machine transitions to `READY` only when all five preconditions hold simultaneously:
1. Required inputs are available with valid ownership.
2. Required output belts hold sufficient slot and byte credits.
3. Execution resource slots are available.
4. Authority and privacy permissions are satisfied (`F07`).
5. Memory budget permits execution (`F03`).

Reservations are atomic all-or-nothing: if any single resource cannot be reserved, all tentative reservations roll back immediately with zero partial holds.

## 3. Credit Conservation and Belt Overflow Policies

For every belt: `free_credits + reserved_slots + occupied_slots == total_capacity`.

| Code | Policy | Behavior | Lossy Authorization Required |
|---:|---|---|---|
| 0 | `wait` | Suspend upstream production until credit returns (default) | No |
| 1 | `overflow` | Redirect item to declared standby/overflow output belt | No |
| 2 | `spill` | Persist eligible item into bounded storage belt | No |
| 3 | `reject` | Return structured admission refusal (`REJECTED`) | No |
| 4 | `latest` | Replace obsolete pending value with explicit accounting | Yes (`allow_drop=1`) |
| 5 | `sample` | Retain declared stride sample with explicit accounting | Yes (`allow_drop=1`) |
| 6 | `drop` | Discard eligible item only with `allow_drop=1` and `DROPPED_AUTHORIZED` counter | Yes (`allow_drop=1`) |
| 7 | `scale` | Request additional pre-authorized execution capacity | No |

## 4. Splitters, Mergers, and Replicators

- **Smart Splitter:** Evaluates `require` hard constraints first (privacy authorization, compatible op/model, hardware capability, available memory, precision contract, session affinity, available credits) and NEVER relaxes a hard constraint to satisfy a `prefer` objective (resident weights, lowest completion time, transfer cost, energy, queue depth, reliability, temperature/human activity). Supports per-branch eligible queues to prevent head-of-line blocking when ordering contracts allow.
- **Mergers (8 modes):** `round_robin`, `fair`, `weighted`, `priority` (with starvation guard), `ordered` (bounded `reorder_capacity` reserving capacity for the earliest missing sequence number so later items cannot deadlock progress, with explicit `timeout`/`missing` recovery), `latest`, `barrier`, and `join`.
- **Replicators (5 modes):** `all` (reserve all mandatory outputs before commit), `quorum k`, `independent`, `best_effort`, and `latest` (observational telemetry taps such as Omega Studio that NEVER stall mandatory production).

## 5. Three-Layer Deadlock Protection (`seed/ng/flow/progress.om`)

1. **Layer 1 (Compile-time prevention):** Iterative SCC analysis rejects unseeded cycles (`initial_tokens == 0` with no external progress entry), full circular-wait cycles (`initial_tokens >= cycle_capacity` on `wait` belts), missing `feedback` termination contracts (`max_iterations == 0` or missing `exhausted` outlet), and unreachable required `sink`s. Graphs outside the statically decidable fixed-rate subset are explicitly classified `CONDITIONALLY_PROVEN` or `RUNTIME_MONITORED`, never silently marked proven safe.
2. **Layer 2 (Runtime prevention):** All-or-nothing atomic reservation eliminates partial-hold deadlocks; distributed reservations carry monotonic leases and generations.
3. **Layer 3 (Runtime detection & explanation):** Wait-for dependency graph inspection (`omega-trace` `OMTR01` cycle and Hall capacity-bottleneck checks) identifies exact stall chains (`Stage X blocked on Belt Y -> Machine Z -> Memory Pool W`) and triggers declared recovery without ever growing memory unboundedly.
