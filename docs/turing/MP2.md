<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# MP2 | Synthesizing rule retention

Use J in place of [MP1](MP1.md) M, or lowercase j to disable proposal
reuse. The archive stays on descriptor 3. JO opens an archive, F takes a
fit panel, A takes the separate holdout, and X closes the session.
Only successful admissions with exactly one referenced ID on a use
record teach MP2. An F alone cannot change the policy. Holdouts still
check proposals, including cached ones. W1 through W8 force a manual
MP1 lane. W0 returns to automatic routing. Old archives open with MP1
as the fallback. M and N remain available for comparison.

## What Omega can invent

For each arity, MP2 collects 32 qualifying uses. A candidate can keep
them together or learn a binary decision tree with one threshold.
No caller labels the examples. The features are maximum, floor mean,
second cell and fifth cell of the decoded fit panel. The diagnostic
predicate is zero without a split. Otherwise subtract one, divide by
64 for the zero-based feature number and take the remainder for the
cutoff. Values above the cutoff route right.

The learner tries observed cutoffs with at least six uses on each side.
It ranks splits by total frequency-predictor hits and keeps the first
best. It fits one ranking expression to each side and one to the
unsplit trace. The split must save more than its additional 15 bits on
this training proxy. These per-leaf simulations only nominate a tree.
Neither their sum nor their training score can promote it.

Higher scores keep a rule. Ties favor its last use. Code 0 uses MP1
frequency with aging, and 1 uses recency. Codes 2 through 7 denote
the six terminals in order, last-use index, frequency, last reuse gap,
and their negatives in the same order. All indices and gaps count
confirmed uses in that leaf. A first gap is zero. For codes 8 through
115 let k be the code minus 8. The operator is addition, multiplication
or minimum according to floor(k / 36). The operands have zero-based
indices floor(k / 6) modulo 6 and k modulo 6. Only one ordering of
each commutative pair is tried. Earlier codes win ties. The search
space is bounded and has no external model or executable code input.

## Acceptance and replay

Freeze the split and programs for the next 32 uses. Give each competing
tree one eight-ID dictionary across both leaves. Include the pinned
board and transitive dependencies. Score the ID before updating any
predictor. State such as counts can evolve from past uses. The MP1
reference continues learning in parallel. Its forecast is the selected
shadow dictionary from MP1. The live tree, if present, is a second
reference. The more accurate reference sets the threshold.

An idealized hit costs four bits, a miss nine. Charge a one-bit reset
versus tree tag, one split flag and seven bits per program. A split
also needs an eight-bit predicate. A cutoff of 63 cannot split a
six-bit feature. This costs 9 bits for a leaf or 24 for a split. Use
ty_dl and ty_gain. Require strictly positive net gain. If the challenger
fails and MP1 beats the live tree after one reset bit, revert to MP1.
An active value of zero means MP1. Other values identify the first
lane in the active pair. The diagnostic gives idealized micro-Turings
and their mean per validation use. This models the confirmed ID given
the panel and shared history. It is not a compressed archive size.

The tree ranks the actual resident rules on indexed binary hits.
Demand and its parents come first. Known roots from the selected
group precede the sibling group, then unknown IDs. Other fits can use
the predicted roots before the shared fallback. The physical dictionary
also serves unconfirmed requests and other arities. Its reads can
differ from forecast misses. A read requests a page from the archive,
which may already be in the filesystem cache.

Byte 182 keeps the original MP1 lane. Byte 183 records automatic
arity lane 1 or 2, and bytes 184 through 187 store the features.
Zero at 183 skips synthesis. The page digest covers the metadata.
Use a trusted private single-writer archive as in HK1. Opening it
recomputes decisions from history, including incomplete trials.
This costs CPU time as history grows. No generated code is loaded.

## Check it

In a fresh build directory compile MP1 at a589f8e70 as
build/board-induction/prior. Run make -f mk/board_induction.mk
compare-synthesis with BI_OMC set to the pinned Linux compiler.
Run time-synthesis separately on a quiet CPU. It uses the same ten
read-only workloads as time-memory-policy, with MP1 and MP2 as peers.
The changed dictionaries can assign different local program tokens.
For the adaptive traces, compare both near and far prediction tables
to the independent case generator. The original benchmark compares
proposal bytes directly.

The native xlang_synthesis.evp checks the exact savings at and below
the two promotion thresholds for any common bit cost. It assumes
five bits per extra hit. It does not verify the search, the archive
reader, the implementation of integer arithmetic or optimality.
