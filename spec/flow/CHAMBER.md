<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# ATEMPORAL_LOOP v1

**Host CPU, shadow only.** The chamber computes a proposed schedule for a frozen, single-execution task graph. It cannot dispatch it or authorize an effect. A success is a statement about the declared model. Search time can grow exponentially.

The architecture registry reserves `OMTL01` for this private profile. Its owner is `omega-mv`. The reservation landed in `aien-architecture-mv` at `50d4a6b7383e4088bc9ae8b9ac7f13b31bf73825` (cherry-picked from `6b78bd50c7dd151bc07867ac6ee73e93b7c92e32`). Preserve the M0 vocabulary, reference code, proof artifacts and [trusted boundary](../../tests/flow/trusted_boundary.tsv).

## Reproduce a result

From this repository on AArch64 Linux, run the following commands with the verified seed compiler. On Apple Silicon, add `OMC="$HOME/.local/bin/omc"` to the make command. Select a fresh private `OUT` for each independent run. The build also needs `omega-inspector` on PATH or an explicit `INSPECTOR` path. [Assembly](../../tests/flow/chamber/assemble.mk) moves top-level declarations before functions, preserves their relative order and strictly inspects every combined OM-2 program. A deliberately misplaced declaration must return 5. Per-fragment inspection alone misses this fault. Keep the adjacent `.inspect` diagnostics, including any register spill or eager-bound warnings.

```sh
make -f tests/flow/chamber/Makefile check
cd build/flow-chamber
./fixture.bin 3 > request
./chamber.bin solve < request > outcome
cat request outcome | ./chamber.bin verify
cat request outcome | ./chamber.bin flight > decisions
cat request outcome decisions | ./chamber.bin audit
```

The fixture argument selects a public synthetic case. Case 1 has a three-wave horizon but only one attempt. Case 2 requires complete coverage under a two-wave horizon. Case 3 produces the first fixed point in the stated order.

| Case | Outcome | Domain | Attempts | Excluded | Charged task visits | Replay result |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| 1 | EXHAUSTED | 243 | 1 | 1 | 15 | No feasibility claim |
| 2 | UNSAT_MODEL | 32 | 32 | 32 | 320 | Every rank has a checked refutation |
| 3 | CONVERGED | 243 | 6 | 5 | 105 | A/B/C, then D, then E |

The first proposal puts A and D on slot 1 in wave 1. B and C use slots 2 and 3. E depends on all four results. The verifier replays from an empty scratch image twice on a successful candidate. The CLI prints zero-based task ordinals. Slots and waves start at one.

For the larger host test use `make -f tests/flow/chamber/Makefile qualify`. Supply `EV` as the native Evidentia binary directory, `NG` and `NGCHECK` as the two verified NG programs, and `ROUTE` and `TRACE` as the sibling repositories from [DEPENDENCIES.tsv](DEPENDENCIES.tsv). The Makefile checks the linked source hashes. Run expensive checks inside a host resource limit. It opens no GPU.

## Flow composition

[factory.om](../../tests/flow/chamber/factory.om) lowers the operator to nine existing components. A source transfers one opaque handle to a checkpoint. Bounded feedback sends the handle to a machine and verifier. A verified counterexample returns to feedback. Exhaustion and refusal have separate quarantine outlets. The gate sends a verified proposal to a shadow sink. [lower.om](../../core/flow/chamber/lower.om) validates this expansion and binds its exact semantic, policy and proof identities before entry. The feedback limit is 4,096 attempts. The graph is classified `CONDITIONALLY_PROVEN`.

The generic offline CLI accepts a supplied frozen model. Its self-consistency check cannot authenticate the producer. The embedding must compare the request to its own graph, grants, resource observations and approved policy. The full 32-byte request digest binds every task, version and budget. The semantic and policy IDs describe the Flow expansion. They do not replace this digest.

## Scheduling semantics

Let task i have an eligible set of k workers. Its digit is (wave minus one) times k plus the zero-based position in the ascending eligible set. Concatenate task digits in row order as a mixed-radix integer, fastest-changing task last. The domain is the Cartesian product of all eligible assignments in all declared waves, including infeasible ones. At most ten tasks with at most 64 choices each fit within 2^60 ranks.

Start at the earliest dependency levels, ties on the first eligible worker. If any level exceeds the horizon, start at rank zero. Visit every other rank in ascending order. The ledger checks the ordinal-to-rank relation separately. It cannot skip or repeat a rank. Every exclusion removes one still-present rank. No group pruning is implemented.

For each logical wave, visit outstanding tasks in predicted wave order, breaking ties by task ordinal. A task may start as soon as all predecessors completed a prior barrier. It must have the selected worker, every exclusive resource, byte capacity, credit capacity and authority. Reserve the full set atomically. Complete all admitted tasks at the barrier and release their resources. A predicted wave is a priority, never an instruction to fabricate an execution time. The actual assignment vector and complete terminal mask must match the proposal.

The independent predicate first checks every declared wave for dependency order, authority, slot collisions, overlapping locks and aggregate budgets. Then it rejects a task that could move into an earlier wave with its worker and dependencies unchanged. For this one-wave model a feasible schedule is fixed precisely when no such move exists. A safe earlier prefix leaves every task due in that prefix ahead of any later proposal. The first discrepancy would have to be an earlier executable task. [oracle.om](../../tests/flow/chamber/oracle.om) separately enumerates the entire worker and wave rectangle on small inputs, discards ineligible workers and tries each single-task advance using a full constraint check.

[decision.om](../../core/flow/chamber/decision.om) contains scalar predicates. The NG check activates their `@pure` and `@exact` markers, verifies the actual assembled CLI and rejects a global-write mutant. The older seed reads the same bodies as ordinary OM-2. The replay driver owns explicit mutable scratch storage. Its fixed transition has no callback into models, memo storage, host devices, the network or filesystem. The adapter owns input and output. The runtime does not load executable code from a record.

SLAB checkpoint 0 contains the sealed request and zeroed task scratch. Six VM registers hold completion, pending completions, occupied slots, locks, bytes and credits. No other pending event queue exists in this static model. Reset restores and checks every byte, every live register and VM bookkeeping. The immutable request is re-encoded and compared between waves. The exclusion ledger and cumulative counters are outside the checkpoint. Rewind means restoration. No function is assumed invertible.

Each wave charges one visit per task, including the confirming replay. Attempt and step limits, witness bytes and the 4 MiB minimum workspace are distinct from per-wave capacity. Each verified rejection costs 117 OTKJ bytes and 32 outcome bytes. The fixed OTKJ header costs 16 bytes. The workspace check is a declared floor. The host must also bound process memory, wall time and cancellation. `tl_tick` yields after at most one wave. The supervisor sets control word 8 for cancellation or word 15 for watchdog exhaustion. A cancellation is terminal only after successful drain and restoration. External stop evidence and the exact charged step must come from the supervisor when using `tw_verify`.

## Supervised replay

A private supervisor can drive the CLI one logical wave at a time. It opens descriptor 3 as a dedicated input, supplies the full 32-byte digest of its own request, then sends one byte at each open boundary. Zero allows the next simulated wave. Value 5 requests cancellation and 3 stops for an external resource limit. It closes the stream immediately at the terminal boundary. Never accept these decisions from a candidate or a graph submitter.

The channel is local process control. No wire types, outcome layouts or public fixtures change. A missing command, unknown byte, different request, premature EOF or trailing data refuses output with exit 68. A failed drain cannot acknowledge cancellation. An internal budget hit that closed the run before the next callback cannot acknowledge a later watchdog event. Each control read occurs outside the effect-free wave transition.

Use a preopened finite file or a supervised pipe with an external deadline. Reads can block. The parent bounds wall time, process memory and pipe lifetime and treats timeout, loss of the child or a missing result as a pause. The parent must keep a separate immutable record of its decisions. Digest matching alone cannot authenticate that record. Replaying a supplied stream never grants permission to execute.

The `supervised` target builds the test channel generator alongside the CLI. Run this example in the resulting output directory. Case 1 stops after four waves, with one exclusion. Case 2 stops during the confirming replay. Case 0 preserves the original successful outcome byte for byte.

```sh
./supervision.bin 1 > controls
./chamber.bin watch 3<controls < frozen3.req > stopped
cat frozen3.req stopped | ./chamber.bin watch-verify 3<controls
cat frozen3.req stopped | ./chamber.bin watch-flight 3<controls > stopped.journal
cat frozen3.req stopped stopped.journal | ./chamber.bin watch-audit 3<controls
```

The supervisor supplies the same decisions to each independent check. Plain verification cannot authenticate an external interruption. `tf_audit_at` also clears the proposed verdict and completion mask on any journal refusal. A subsequent attempt requires a fresh check. [Supervision tests](../../tests/flow/chamber/supervision.om) interrupt every open wave of the public three-wave example and check the restored checkpoint, registers, empty reservations, stop identity, visit count, suppressed candidate and journal.

## Canonical OMTL01

All integers are unsigned little-endian. Offsets below start at zero. Each record begins with six ASCII bytes `OMTL01`, version byte 1, kind byte and a u64 byte count excluding the 16-byte header. Reject unknown kinds, noncanonical lengths, extra bytes and nonzero padding. SHA-256 preimages start with the indicated literal ASCII tag without NUL, followed by the exact record bytes excluding its last 32 bytes. Nested candidates and exclusions exist only within an outcome. The outcome digest covers them.

### Request, kind 1, exactly 848 bytes

| Offset | Bytes | Fields |
| ---: | ---: | --- |
| 0 | 16 | Header |
| 16 | 128 | Sixteen u64 words, in order below |
| 144 | 192 | Six nonzero 32-byte values in order for Flow semantics, Flow policy, opaque input-set identity, resource snapshot, ordered observations and pinned OMEV02 root |
| 336 | 480 | Ten 48-byte task rows. Unused rows must be entirely zero |
| 816 | 32 | Digest with tag `OMTL01/v1/request` |

The header words in order are task count (1 to 10), worker count (1 to 8), horizon (1 to 8), attempts (1 to 4,096), positive step limit, witness byte limit (0 to 610,304), bytes per wave, credits per wave, permission mask, positive generation, positive lease expiry tick, revocation epoch, model variant 0, declared workspace bytes, scheduler version 1 and verifier version 1.

Task words in order are predecessor mask, nonempty eligible worker mask, lock mask, memory bytes, positive belt credits and required permission mask. Task memory and credits fit u32. Bit zero names the first task or slot. The graph must be acyclic, without self references or references to nonexistent tasks or slots. Required permissions must be a subset of the supplied mask. Unsupported task generation, variable duration and incomplete or ambiguous inputs pause the graph.

### Outcome, kind 4, exactly 224 + 32 times the exclusion count

| Offset | Bytes | Fields |
| ---: | ---: | --- |
| 0 | 16 | Header |
| 16 | 32 | Full request digest |
| 48 | 64 | Eight u64 words for outcome, attempts, exclusions, domain, steps, OTKJ bytes including header, completed task mask and matching replay count |
| 112 | 32 | Final OTKJ chain value, zero for an empty journal |
| 144 | 48 | Candidate or all zeros |
| 192 | 32 each | One witness per rejected rank in chronological order |
| Last 32 | 32 | Digest with tag `OMTL01/v1/outcome` |

The nested candidate has kind 2, a u64 rank at offset 16, ten byte pairs (wave, slot) at 24 and four zero bytes at 44. Unused pairs are zero. Kind 3 contains rank and reason as u64 words at 16 and 24. The low three reason bytes are code, one-based task and wave. Codes 1 through 7 mean dependency order, occupied worker, exclusive lock, excess memory, excess credits, avoidable idle and missing capability. Unavailable authority is normally rejected at request validation.

The private OTKJ `CHECK` payload is four u64 words for ordinal, rank, reason and the first request-digest word. This word is a local correlation hint only. The verifier compares the full enclosing request digest, verifies journal sequence, operation, lengths and hash chain, independently checks every exclusion and checks canonical replay byte for byte.

| Value | Meaning | Action |
| ---: | --- | --- |
| 1 | CONVERGED | Submit only to separate live admission |
| 2 | UNSAT_MODEL | Refuse only after independent full coverage |
| 3 | EXHAUSTED | Pause at a declared bound |
| 4 | INCONCLUSIVE | Pause for investigation |
| 5 | CANCELLED | Account for cancellation and release reservations |

CLI exit zero means successful serialization or verification. Inspect the outcome value. Exit 64 indicates usage, 65 malformed input, 66 a wrong request proof root, 67 failed verification, 68 failed supervisor input, 70 encoding failure and 74 an output error. No exit value confers authority.

For the next boundary see [distributed session recovery](DISTRIBUTED.md) and [protected replacement](REPLACEMENT.md). These host checks cannot switch on dispatch.

## Evidence, privacy and limits

The [flight journal](../../core/flow/chamber/journal.om) uses the reserved `OMFJ01` private flight profile. Each of at most two segments uses the same 16-byte framing with version and profile 1. Eight u64s from offset 16 hold segment index, total exclusions, this segment's count, verdict, attempts, visits, winner rank and terminal mask. At offsets 80 and 112 are the full request digest and prior segment digest (zero at entry). From 144 come at most 2,048 pairs of u64 rank and reason. The final 32 bytes use tag `OMFJ01/v1/chamber-flight` and SHA-256. An empty ledger still has one segment. Audit regenerates the canonical stream from a freshly verified request and outcome. A journal cannot authorize a replay by itself.

All identities must be ephemeral, nonpersonal aliases. Never supply prompt hashes, raw prompts, model tokens, credentials, personal names, IP addresses or tensor data. Keep request, outcome and flight journal private. Diagnostic scratch never enters Cortex. Only approved lessons or a verified outcome may cross that boundary.

The Trace adapter accepts one fully observed bucket, at most 64 records, 32 Hall jobs and eight slots. It verifies the frame first, requires complete A/B pairs, validates the reported wait cycle or Hall subset and never excludes on an exit code or holonomy alone. The Physis adapter checks typed byte intervals using their lower bound. The external OMPS01 breaker remains separate. The splitter uses the pinned integer omega-route solver, a live credit mask and deterministic tie breaking. These are host integration points, without a live distributed lease service.

[roots.tsv](../../tests/flow/chamber/roots.tsv) gives unit, parent and required root. The four successor slabs extend frozen conservation through authority, progress, replication and chamber. The theorems prove conditional laws for sets, equality, strict removal, finite coverage, authority, terminal accounting and repeatable fixed points. Their premises include a sound task predicate, complete rank mapping and faithful execution. The executable tests check those links on the exercised inputs. The kernel does not certify the compiler, the entire runtime, a physical prediction or full system safety.

An opted-in graph needs a separately verified policy, matching task and effect grant, current input and resource identities, unexpired lease, unchanged generation, completed recovery and owner activation. Any stale or missing evidence pauses it. Do not infer eligibility from a memo hit, a quorum vote, a test approval or a signed build. New promotions require a separate protected comparison and owner decision.
