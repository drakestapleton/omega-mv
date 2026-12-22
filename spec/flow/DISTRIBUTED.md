<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Flow Distributed Failure Semantics and Human-First Yield (`OMFE01-ENVELOPE-V1`, `F10`, `F13`)

Magic Registry Entry: `OMFE01` / `OMFE01-ENVELOPE-V1` (`RESERVED` in M0; production distributed engine lands in M4).

Law: **A session may outlive any contributor. A contributor's obligation to execute that session ends the instant they reclaim their resources.**

## 1. Repository Boundary (One-Way Dependency)

`open-intelligence` -> `Omega Flow` (`omega-mv`) -> `Omega Tile` (`omega-mv/gpu/tile/`)

- `omega-mv/protocol/flow/` owns transport-agnostic distributed belts, credit grants, sequence/ordering, ownership transfers, lease expiration, generation fencing, handoff, deduplication, and local yield enforcement.
- `open-intelligence` (pinned `de1db19f31088a57f2a6890adf1e7429ce5c0a86`) owns `OMPL01` pool membership, `OMPP01` stage framing, `OMTN01`/ML-KEM-768 encrypted transport, peer discovery, macOS/Linux human activity sensors, battery/thermal policies, KV-cache serialization, and contribution accounting.
- `omega-commons` (pinned `27dad765db099b1abc3b1955fe16505c3a6f7f69`, `OCOI01` bridge landed at `b57b4047`) owns constitutional consent (`OCSH01`) and settlement contracts (`OCEC01`).

## 2. Frozen Distributed Failure Semantics (Pre-M4 Contract)

1. **Network Partition:** When heartbeat or credit lease times out across a partition, the coordinator stops routing new work to the partitioned worker, increments the session generation (`gen = G + 1`), and triggers the declared recovery mode (`hot_standby`, `warm_checkpoint`, `cold_reconstruct`, or `pause`). The partitioned worker retains ownership of its local physical memory and releases buffers once its local device fences finish.
2. **Monotonic Lease Expiration:** Every remote execution grant carries `(session_id, lease_id, generation, expiry_tick)`. Expired leases cannot commit new outputs or renew implicitly without an authenticated coordinator grant.
3. **Duplicate Acknowledgments and Retransmissions:** Every logical work unit carries a stable `durable_commit_id`. Physical computation or network delivery may occur more than once; duplicate acks and retried envelopes are idempotently deduplicated and NEVER produce duplicate committed outputs or duplicate contributor credits (`F10`).
4. **Coordinator Failure:** Requester-owned `FlowSession` descriptors persist committed output positions locally. On coordinator restart, recovery reloads the last committed position and fences any pre-crash workers by advancing `session_generation` before resuming.
5. **Stale Generation Fencing:** After failover promotes Worker B at `generation = G + 1`, any late or reconnected reply from Worker A tagged `generation = G` is rejected fail-closed (`STALE_GENERATION`) without mutating session state or KV continuity.
6. **Interrupted State Migration:** If a contributor disconnects mid-migration or loses authorization (revocation epoch advance) during handoff, the partial transfer is discarded atomically with zero privacy downgrade (never silently overflowing private state to unauthorized public peers); fallback proceeds to authorized reconstruction or clean `CHECKPOINTED_PAUSED`.
7. **Durable Commit Identities:** Authoritative logical effects commit at most once keyed by `(session_id, seq, durable_commit_id)` independent of physical retry generation.

## 3. Seven Workload Classes and Recovery Policies

| Class | Example | Default Handoff Strategy |
|---|---|---|
| Stateless | Image/TSNC block decode | Retry elsewhere |
| Deterministic | Pure matrix multiply / proof check | Recompute |
| Reconstructible | Private LLM KV cache | Cold reconstruction from requester history (default for private inference) |
| Checkpointable | Long-running simulation | Warm restore from authorized checkpoint |
| Replicated | Latency-sensitive inference | Hot standby promotion (when user permits replication) |
| Irreversible | Settlement commit | Consult authoritative commit ledger (`durable_commit_id`) |
| Device-bound | Pin-locked local accelerator op | Clean pause or explicit structured failure |

## 4. Measurable Human-First Yield Targets (`F13`, M4 Qualification)

Local keyboard/mouse activity, battery threshold, thermal pressure (`WattCBF`), foreground workload pressure, or manual pause trigger a local yield request inside `Omega Flow` (`stop admission -> revoke remote credits -> cancel queued work -> quiesce Tile fences -> release safe allocations`). Only the resulting availability state leaves the machine; keystrokes and active app names NEVER leave the device.

| Metric | M4 Engineering Target | Separate Qualification Verdict Required |
|---|---:|---|
| Detect human activity | `<= 10 ms` | Separate verdicts for `injected_activity` vs `physical_hid_sensor` |
| Disable new remote admissions | `<= 20 ms` | `dispatch_inhibition` measured directly |
| Stop issuing new GPU work | `<= 50 ms` | `gpu_dispatch_stop` measured directly |
| Yield bounded preemptible work | `< 100 ms` | `actual_gpu_quiescence` measured separately from CPU yield |
| Promote synchronized hot standby | `<= 1500 ms` | `standby_promotion` measured separately from contributor release |

Voluntary human-first yielding, battery yields, and thermal yields are classified as `NORMAL_YIELD` and NEVER incur misconduct penalties or quarantine; only authenticated incorrect results or proven fraud trigger verification failure or quarantine review.
