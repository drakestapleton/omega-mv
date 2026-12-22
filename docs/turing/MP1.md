<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# MP1 | Learning what to keep

For automatic threshold discovery and synthesized ranking programs, see [MP2](MP2.md). M and N retain MP1 behavior.

MP1 is the adaptive session for [HK1](HK1.md) archives. It can change
which rule bodies occupy the eight active slots. Turing also continues
to check proposed programs against their held-out answers.

## Using a session

Use M in place of H. The L, O, F, A, P, D, S and X commands and private
file contract stay the same. N runs the same selection and search with
proposal caching disabled. H retains the original global retention policy.
Use a consistent mode with each private working copy. Older readers treat
the new use records as global feedback.

By default binary and ternary requests learn separately in groups 1 and
2. To split workloads of the same shape, send W and an ASCII digit 1 to
8. The reply is the digit. W0 restores automatic grouping. W cancels any
pending admission or prediction. It does not learn from an abandoned fit.
Grouping by arity is a simple default, not semantic classification.

Only a successful use record with one referenced ID teaches the selector.
Archive byte 182 within that 256-byte page holds the group and is covered
by the page digest. Zero preserves the old meaning. Newly defined rules
and uses with multiple references still update the shared fallback.
The selector reconstructs preferences from committed records on open.
The archive contract requires a trusted single writer. There is no
authenticated history, automatic compaction or retained trust across
processes. S exports the active KL1 dictionary only.

## What Turing measures

Two predictors keep ID lists per group. Both account for the pinned board
and all transitive parents inside the eight slots. They consider only the
previously retained roots plus the next confirmed use. Policy 0 ranks by
frequency with counts halved before saturation, then recency. Policy 1
ranks by recency. For a new request the matching rule and its dependencies
take priority. The selected list fills free slots before the shared
fallback. Forecasts count membership before the request. They exclude
opportunistic fallback hits, so measure archive reads separately.

Each independent group starts with policy 0. Every 32 qualifying events
form a chronological trial. The first 16 nominate the predictor with more
hits, keeping the incumbent on ties. Freeze the nomination. Score each of
the next 16 before updating either list. The predictors can adapt to past
uses, but cannot see the next ID. Each ID costs one flag bit plus three
bits for a hit slot or eight for a miss. Thus h hits cost 144 minus 5h
bits per validation block. Charge one additional bit for a policy change.
The native ty_dl and ty_gain functions compare these description lengths.
Only a strictly positive gain permits a change. A tie retains the current
policy. The diagnostic reports idealized micro-Turings and micro-Turings
per use. This is a model of ID encoding, not measured energy, serialized
archive compression, program correctness or elapsed time.

## Search and correctness

The fallback order is sorted on shared preference changes. The search
visits valid pair ranges directly, skips already tried and symmetric
pairs and checks an unequal-input example before the remaining rows.
The original order and 65,536-candidate cap are preserved. The joins
counter measures candidates surviving the early check. A different
probe order can require additional memoized arithmetic cells.

M also stores up to 16 proposals in a circular buffer. Reuse requires
all panel bytes, group, arity and ordered active IDs to match. IDs are
immutable within a session. Every admission clears the proposal cache.
The cached value is a proposed program only. A still requires the holdout.
The MP.proposal certificate is conditional on equality of the effective
search key and validity for this holdout. It does not prove the code
establishes those conditions or that the selector is optimal.

## Reproduction

Use a fresh private OUT_DIR. Place the original HK1 executable from
7c1aa0d2 in OUT_DIR/board-induction/prior. Run compare-memory-policy
with mk/board_induction.mk before time-memory-policy. The latter requires
a quiet Spark CPU. Both sides use the same frozen archive, receive the
same panels in order and must return the same program bytes. For each
row there is one warmup followed by 192 pairs with alternating order.
Search disables proposal reuse. Reuse enables it. Both can retain
computed cells. Opening is measured separately. The workload shift uses
a different request order after a restart. The two-request switch
forces replacements. The sequences are controlled synthetic tests.
