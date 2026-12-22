<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# RM1 | A resident KL1 session

For a larger archive with an automatically selected working set, see [HK1](HK1.md).

RM1 adds an interactive mode to the native xlang executable. It keeps
one verified [KL1](KL1.md) snapshot, the ranked index, dependency masks
and computed table entries in a process owned by its caller. It has no
socket, background launcher, model, external storage service or timer.
The existing KL1 and XL1 file interfaces remain available.

## Protocol

Write R once to stdin, then send commands on the same stream. Read the
response before sending the next command. Drain stderr separately or
redirect it to a private file. Requests take effect in order. The first
command loads a library. Send X to finish. EOF without X, truncated
input, a bad seal or an illegal transition exits 65. Search exhaustion,
failed Turing admission and capacity exhaustion retain codes 66, 67
and 68. Failures close the process without a success response for the
failing command. Discard any incomplete response. Earlier successful
responses remain valid. A session accepts at most 1,048,576 commands.

| Command | Additional bytes | Success response |
|---|---|---|
| L | Exact KL1 snapshot | L after full initial verification or incremental refresh |
| C | Exact KL1 snapshot | C after unconditional full replay |
| F | Arity and fit panel | 15-byte frozen expression |
| A | Holdout for the last F | A after validation and in-memory update |
| P | None | Predictions on 0..15 after successful A |
| D | None | Predictions on 16..31 after successful A |
| S | None | Current sealed KL1 snapshot |
| X | None | Clean exit |

The snapshot starts with K, board flag 0 or 1 in ASCII and a slot
count biased by 32. Its byte count is 67 + 99 times the slot count
+ 36 times the board flag. F receives ASCII 2 or 3 followed by 16
or 64 label bytes. A consumes 64 or 512 label bytes. Each prediction
panel is 256 or 4,096 bytes. KL1 defines the grids and label encoding.

A new F supersedes any pending fit. A consumes it exactly once. L and C
cancel it even if the snapshot is unchanged. The caller must associate
each holdout with its own fit. Prediction is available until the next
fit or load. S does not cancel the pending fit. Save an S response to a
new file for restart and keep the previous snapshot until the write
succeeds. No command writes a user's files or installs a persistent
service. Ending the process loses any changes since the last export.

## Which checks run

* First load and C check the envelope, every lesson, the directory keys,
  permutation and sort order. Nothing on disk grants a validation bypass.
* A byte-identical L reuses the resident state. Other loads verify the
  complete envelope and directory. Scan records in stable birth order.
  A changed binary record or changed earlier dependency invalidates
  the record and its computed cells. Validate the affected records in
  order before acknowledging. A change of board layout forces full
  replay. A ranking-only change keeps the rule evaluations.
* A table cell is usable only if its generation matches its owner. A
  generation change invalidates that slot's cells without a table walk.
  A 32-bit generation cannot wrap within the session command bound.
* F and Q share the same fit routine. F keeps the program inside the
  process for A. A reuses an identical verified binary record or the
  most recently verified three-input record only on a full byte match
  with valid dependencies. Other admissions run Turing over the new
  evidence. The process updates the rank, directory and snapshot seal.
  The existing capacity of 32 binary operators is unchanged.
* The resident log reports actual rule checks, including the board
  lesson. The affected mask includes changed definitions and dropped
  slots. A new terminal admission can have one check and no changed
  definitions. Cell counts measure live memoized values. Reuse assumes
  process memory and the executable are trusted. A snapshot seal is
  an integrity check and confers no authority or freshness guarantee.

## Reproduce on AArch64 Linux

Build with the pinned omc and Omega Inspector. Put the previous trusted
KL1 xlang executable at build/board-induction/prior before compare-resident.
The test-resident target also works independently of that prior binary.

```sh
set -eu
timeout 75 make -f mk/board_induction.mk compare-resident BI_OMC="$HOME/.local/bin/omc"
timeout 75 quiet-measure taskset -c 16 make -f mk/board_induction.mk time-resident
cd build/board-induction
{ printf RL; cat state.kl; printf F; cat route.F; printf A; cat route.H; printf DSX; } | ./xlang > result 2> session.log
{ printf L; tail -c 15 route.p0; printf A; cat route.D route.kl; } > expected-session
cmp result expected-session
```

The host commands above supply a deterministic transcript. The native
resident_bench process exercises live request and response over pipes.
It alternates order for 192 paired trials after one warmup per side.
For fits, the previous xlang receives Q plus the library and all panels
in a fresh process. RM1 receives each F only after the preceding answer.
The timer includes pipe and process setup and exit on the old side.
Resident startup and initial verification are measured separately.
The new side includes per-request pipe round trips. Both emit exactly
the same program bytes and are checked outside the timer.

For the update comparisons the same resident executable restores the
same starting snapshot before each timed operation. C and L receive the
same successor. Timing includes the acknowledgment. S is compared with
the successor bytes outside timing. Report medians per workload, with
no startup amortization assumed. The benchmark runs trusted executables
in a private directory, uses fixed filenames and discards child diagnostics.

## Proof scope

```sh
evidentia_store author src/turing/xlang_resident.evp resident.omev2
evidentia_kernel_v2 --verify-v2 resident.omev2 --no-axioms
```

RM.reuse transports a validation result when the complete evidence and
resolved dependency semantics are unchanged. It assumes both equalities.
The proof does not certify the loader or establish that its bitmasks
compute these equalities. The native tests check that bridge with changed
parents, stale descendants under a fresh seal, partial input, ranking-only
updates, snapshot growth, shrinkage, slot reuse and the old executable.
