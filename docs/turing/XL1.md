<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# XL1 | Reuse learned binary operations across tasks

For larger libraries see [KL1](KL1.md). The XL1 format and its four-slot replay remain available for earlier lessons and paired comparisons.

XL1 learns expressions over unsigned values from 0 through 63. It starts
with capped addition, subtraction floored at zero and equality returning
zero or one. Each accepted binary expression becomes a callable operator
when a later fit reads its lesson. Selective fitting computes table
entries on demand. Replay rebuilds the full 64 by 64 table from the
definition. A later expression can invoke it on
any pair of subexpressions, including other learned calls. The vocabulary
grows by composition within this finite domain. The compiler stays fixed.

## Reproduce

From the checkout root on AArch64 Linux with the pinned compiler and
Inspector installed, use a fresh output directory.

```sh
make -f mk/board_induction.mk test-selective-recall BI_OMC="$HOME/.local/bin/omc"
cd build/board-induction
{ printf P; cat RSL.mem; } | ./xlang > predictions
cmp predictions L.P
{ printf V; cat RSA.mem; } | ./xlang
```

The make target reruns BI1 before XL1 and compares all predictions with
a separate program. To repeat the transfer with an existing BI1 record,
use its bytes as the library in the following sequence. Commands act on
private files in a fresh directory. Only consume output on exit zero.

```sh
set -eu
{ printf F; cat R.lesson S.F; } | ./xlang > frozen
{ printf A; cat frozen S.H; } | ./xlang > learned
{ printf F; cat learned A.F; } | ./xlang > next
{ printf A; cat next A.H; } | ./xlang > detector
{ printf V; cat detector; } | ./xlang
```

## What each process sees

* F reads an optional library and a fit set. A fit set begins with ASCII
  2 or 3 for arity. The rest is one byte per output, offset by 32, with
  inputs in lexicographic order over 0 through 3 on each axis. There is
  no task ID. F uses selective recall by default. B retains the previous
  full search in increasing binary node count. Both have a ceiling of
  65,536 candidates per fit including leaves, regardless of library size.
  The first exact fit wins. Counts exclude the original cost of learning
  the library and do not measure time.
* A reads that proposal and the labels over 4 through 11 on each axis.
  The fit process cannot read those labels. A verifies the expression,
  fit and held-out behavior and emits the extended library on success.
  A trusted caller must preserve the frozen proposal and use the holdout
  once. The checksum does not enforce that protocol.
* P and D accept a sealed library and return the last expression's
  predictions over 0 through 15 and 16 through 31 respectively. P includes
  the earlier examples. D is disjoint from both fitting and admission.
  Two-input records become reusable operators. Three-input records are
  terminal predictions. Replay validates each parent without a new search.
* V audits a specific two-parent detector after learning. It checks that
  the first table detects either input being zero and that the second
  vanishes exactly on equal inputs. It compares the resulting program
  to adjacent equality on every triple in the full domain. This audit
  is outside search and scoring.

The optional first record is a checked BI1 board lesson. The core replays
its evidence and exposes the mask as a function of two raw values. Its use
outside chess still has to earn admission on the new task. Each XL1 record
contains the fit set, 15 postfix characters padded on the right with dots,
the holdout and 64 hex characters of SHA-256 over XL1 and all preceding
record bytes including this body. Expressions use x, y, z, +, -, = and
a through d for imported binary operators in order. The four-slot limit,
15 tokens and 4,096-byte input bound are deliberate. Exit 65 indicates an
invalid record or failed audit, 66 exhausted search and 67 failed admission.
The files are local reproducible lessons. They carry no signing authority.

## Selective recall

F checks every supplied record first. It tries shallow primitive formulas
before computing any learned table cells for the new fit. It builds a
small set of features by applying binary operations directly to inputs,
keeping one expression for each distinct vector of training outputs.
It tries a feature with a raw input before joining two features. Within
each phase it favors fewer distinct learned operators, skips reversed
addition and equality, and tries primitive roots first. A mismatching
row ends a probe. If the probes miss, the original enumeration gets the
remaining budget, charging repeated work again. This can lose a solution
near the limit. Agreement on small inputs can also hide different behavior
under saturation. For instance, doubling two positions before measuring
their gap can lose information. The nested scaling tests check that case.

The fit log reports the supplied slot count (bank), distinct learned
table entries evaluated (cells), direct references in the winning program
(used, one bit per operator in insertion order), probe count and full
enumeration count. The last two sum to searched. A slot may be tested
and discarded. A referenced slot may itself use earlier slots. F retains
the full chain and charges all ancestors at admission. This selects rules
from a supplied library. It does not fetch lessons from a global store.

The paired gate uses the same two rules for each task. G adds a fee to
distance, Y permutes the stream and V changes the overlap argument order.
Exercise V is separate from the V audit command. The 2, 4 and 8 exercises
scale a gap and check reuse through four saved definitions.

For a timed comparison on AArch64 Linux, install the trusted previous
XL1 executable as ./prior in a private build directory after the gate.
Run the following there with a quiet CPU. The benchmark warms each once,
alternates order for 16 pairs and times fork through child exit including
file setup, library validation and fit. It checks every exit and compares
the proposal bytes outside the clock. Admission and prediction are separate.

```sh
set -eu
for t in T C L A G Y V; do
  cp "$t.request" request
  cp "$t.gold" expected
  ./recall_bench > "$t.times"
  echo "$t"
  tail -1 "$t.times"
done
```

## Turing profile

The shared background fixes the domain, inputs, operator semantics,
grammar, score and split. Use the best constant categorical distribution
on the holdout with its frequencies supplied free to the baseline.
The candidate assigns 1023/1024 to its prediction and divides the residue
uniformly among the other 63 outcomes. Charge four bits for length and
four per token for each expression including all ancestors, plus eight
bits for any BI1 mask. Evidence and checksums are audit data. This is an
ideal codelength comparison, not the size of the saved record. Require
strictly positive net gain and zero misses. TY reports microbits and
truncates the per-case rate toward zero. Only compare like-sized panels
under the same profile.

## Exercises and controls

The separate generator implements S by pairing off inventory, L by
stepping an elevator from x through z to y, C by counting shared ticks
of intervals starting at x and y with duration z, A by comparing adjacent
symbols, T by totaling three bins subject to the cap and U by comparing
two quantities. The independent scheduler compares pairwise predictions
with direct occupied-slot checks for five jobs, four start choices per
job and four durations. It checks each decision before reporting totals.

The primary comparison uses the same RS library (rook, then inventory)
for L, C, A and T. Additional runs with individual, irrelevant and
substituted lessons probe whether the selected library mattered. An
exhausted search is a budget result. The order of enumeration and extra
operators can hurt. These are designed cross-domain exercises with shared
mathematical structure. They do not establish open-ended transfer.

## Formal scope

The native source src/turing/xlang_transfer.evp proves that a pointwise
implication between two binary relations lifts to the disjunction of
adjacent pairs. Use the implication in both directions for gap zero and
equality. The proof is conditional on those implications. V checks the
specific table semantics and output exhaustively. The proof does not
verify the compiler, search procedure or the interpreter implementation.

```sh
evidentia_store author src/turing/xlang_transfer.evp transfer.omev2
evidentia_kernel_v2 --verify-v2 transfer.omev2 --no-axioms
```
