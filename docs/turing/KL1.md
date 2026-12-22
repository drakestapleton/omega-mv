<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# KL1 | An indexed library for XL1

Use [RM1](RM1.md) to retain a verified KL1 library across interactive requests and refresh changed dependencies in place.

The same xlang executable accepts the original XL1 streams and a new
versioned snapshot. KL1 keeps up to 32 binary rules, including an
optional BI1 board lesson. It accepts anonymous tables with the same
input grids as [XL1](XL1.md). Learning still needs examples. A separate
process supplies held-out labels after the fit is frozen. No model,
daemon, network service or task name participates in the learner.

## Build and use

In a fresh AArch64 Linux checkout with the pinned compiler and Inspector,
run the following. Only retain new snapshot bytes on exit zero. Use a
private directory and keep older snapshots for rollback.

```sh
set -eu
timeout 75 make -f mk/board_induction.mk test-knowledge-library BI_OMC="$HOME/.local/bin/omc"
cd build/board-induction
printf K | ./xlang > start.kl
{ printf F; cat start.kl S.F; } | ./xlang > frozen
{ printf A; cat frozen S.H; } | ./xlang > gap.kl
{ printf I; cat gap.kl; } | ./xlang
{ printf F; cat gap.kl L.F; } | ./xlang > travel
{ printf D; cat travel L.H; } | ./xlang > travel.out
cmp travel.out L.D
{ printf A; cat travel L.H; } | ./xlang > used.kl
{ printf I; cat used.kl; } | ./xlang
```

* K initializes an empty snapshot or consumes one checked 132-byte BI1
  lesson. The gate builds a new library by teaching examples to this
  process. Previous XL1 files retain their original interface.
* F reads a snapshot then one fit panel. It returns that snapshot, panel
  and a frozen 15-byte postfix program. Only the panel labels and arity
  are available during search. A trusted caller keeps that proposal fixed.
* A receives the proposal and holdout. It checks the saved evidence and
  new fit, requires zero holdout errors and a strictly positive Turing
  gain, then returns a successor snapshot. New binary definitions enter
  automatically. Replaying an identical lesson raises its usage count.
  Three-input solutions can promote operators without occupying slots.
  P and D take the same input as A and instead return predictions on
  0..15 and 16..31. The second grid is disjoint from fit and admission.
* I reads a snapshot and prints its ranked directory. Each entry is
  symbol/uses/bucket. Fit logs use one-based hit IDs, zero on a miss.
  refs is a bitmask of directly used definitions with bit zero for a.
* Q takes one snapshot and up to 128 concatenated fit panels within the
  8,192-byte input limit. It returns 15 bytes per fit, in order, only if
  all succeed. Reconstruct each proposal by concatenating the unchanged
  snapshot, corresponding panel and its 15 bytes. All proposals refer to
  the same parent. To carry a change forward, use A and fit against the
  returned state. Q shares validation and computed cells within a call.
  It never trains on earlier answers in the batch.
* Exit 65 indicates invalid data, 66 exhausted search, 67 failed
  admission and 68 capacity. A full library can keep using existing
  rules. It refuses another definition without evicting an older one.
  Snapshots are portable files. The host owns atomic file replacement,
  custody and serialization of concurrent writes. No shared state service
  is changed.

## Index and reorganization

The header is K, an ASCII board flag and an offset-32 count. An optional
board record precedes the binary records in birth order. Each binary
record holds arity, 16 fit labels, 15 program bytes and 64 holdout labels.
The directory stores one offset-32 triple per ID in descending usage order
with ties broken by birth ID. Its fields are ID, bucket and use count.
A 64-character SHA-256 over KL1 and all prior snapshot bytes detects
accidental changes. It provides no signing authority. Every load also
replays all examples and checks the directory permutation, sort order
and keys. A validated directory supplies the bucket chains and expansion
order. Counters record successful direct use once per admission. Before a
counter would exceed 63 all are halved, rounding down. No ID is renamed.

The key folds the 16 binary outputs by multiplying by 37, adding each
output and reducing modulo 64. Exact recall checks all rows of a candidate.
For an additive transfer, setting one input to zero yields a candidate
binary signature. The retrieved operation plus the removed input must
match all 64 training rows. A bucket collision cannot select a mismatching
formula. Equal small panels can still conceal differing behavior elsewhere.

General search starts with primitives and expands the ranked vocabulary
incrementally. It keeps one representative per training vector. In each
phase it tests short expressions before pairs of features. On a miss it
tries larger trees with all available IDs under the remaining budget.
The ceiling of 65,536 counts candidate fits, including repeated attempts,
and excludes replay, key construction and ranking. Budget and order can
prevent discovery. All 32 IDs can be referenced. The first 23 are a
through w, followed by A through I, reserving x, y and z for inputs.

## Accounting and limits

The new conditional Turing profile preserves XL1's held-out probability
model and baseline. It charges a six-bit dependency count and each
transitively referenced definition once, with five ID bits, one kind bit
and the body cost. A BI1 mask costs eight body bits. An expression costs
four length bits and six bits per token. For a complete expression u
repeated as both children of the root, a reserved duplicate-top token
stands for its second occurrence. The exact definition is replayed for a
direct indexed hit, avoiding a second alias charge. Expanded bytes remain
in the evidence. This ideal profile excludes storage, validation and
indexing costs. Gains are not directly comparable with XL1's four-bit
alphabet and full ancestor accounting. Compare predictions and measured
fit times separately.

The Make target first reruns XL1. The KL1 exercises include 16-rule
growth, indexed replay and collisions, changed priority on another task,
unseen grid checks, batch isolation, 32-slot saturation and counter aging.
The generators live in xlang_cases.om. Cases k and l charge for one and
two journeys. Case m weights the middle shipment three times. Case r
combines a matched contribution, deposit and fee. These synthetic tasks
share compositional structure. They do not establish unrestricted reasoning.

For the previous executable comparison, install the trusted earlier
selective-recall binary as build/board-induction/prior before running
compare-knowledge-library. The timing tool takes no arguments for the
original shared input, one argument for separate request.new and
expected.new, and two for the seven old single fits versus one Q batch.
The batch uses baseT, baseC, baseL, baseA, baseG, baseY and baseV request
and gold pairs. Every child's output and status are checked.

## Proof boundary

```sh
evidentia_store author src/turing/xlang_library.evp kl.omev2
evidentia_kernel_v2 --verify-v2 kl.omev2 --no-axioms
```

KL.reindex transports a predicate on a fixed definition table across two
IDs, conditional on both ranking lookups resolving to the same stable key.
The checker verifies that implication. Native replay tests the actual
directory and lookup behavior. The theorem does not verify the executable,
the search heuristic or the compiler.
