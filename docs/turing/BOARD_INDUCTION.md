<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# BI1 board induction

Run `make -f mk/board_induction.mk test-board-induction` on Linux with
the pinned compiler and Inspector on PATH. Set BI_OMC to the compiler
path if needed. Reuse a lesson in a new process from build/board-induction
with `./board_induce < Q.lesson` or `./board_induce < R.lesson`.

The oracle produces a 64-byte binary-label table in ASCII. Each position
8x+y represents absolute row and column separations x,y in 0 through 7.
Index zero is unused and must contain ASCII zero. The learner has no
piece name or reference answer. It tries the 256 subsets of eight
comparisons in low bit first order.

    x=0   y=0   x=y   x=1   y=1   x=2y   y=2x   x+y=3

A selected comparison firing means conflict. With x,y below 4, fit all
15 non-origin observations. Minimize selected terms and break ties by
numeric mask. Freeze that byte. Score once on the other 48 observations
with the TY library. Give the constant Bernoulli baseline its optimal
held-out frequency free. Charge the entire eight-bit mask and ideal
log loss with match probability 1023/1024. Report signed microbits and
truncated microbits per test observation. Reject any error or nonpositive
gain. The language, confidence, split and solver are shared background.
The data is synthetic and the language was chosen for geometry. This
is a within-family test. The labels are logically related.

A lesson is the 64 observations, BI1, one mask byte and 64 lowercase
hex characters of SHA-256 over the preceding 68 bytes. Keep each file
private. This detects damage, provides no authentication and is not
a canonical Bazinga admission. The learner emits a lesson to stdout
on acceptance. The build target stores it after independent comparison.
A fresh process verifies the digest, fit and score without repeating
search. It derives column exclusions from the mask and counts all
placements with one piece per row on 9 and 10 square boards. The separate
checker propagates occupied columns and diagonal bitsets independently.
The search has a 30 million iteration bound. Other tables may exhaust
it. Consume results only on success. No learned rule can run arbitrary
code. No service, model, GPU or external teacher is required.
