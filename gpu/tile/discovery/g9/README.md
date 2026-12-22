<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Compile and check a Discovery G9 batch

One invocation of [the unified compiler](../../OMGC.md) specializes two
ordinary OMGS01 PROGRAM strands to a numeric training table. Add
`--sm121` to generate the exact SM121 image as a third output. None of
these programs opens a GPU. The image is an integer scoring kernel.
It has no firmware, boot or device management role.
For the two-kernel path add `--sm121-reuse` in place of `--sm121` and
write the 192,096-byte plan on fd 5. Use the scorer's `--pages` option
with an epoch from 1 to 1023 for page words on stdout, cases on fd 3
and the dictionary on fd 4. Check both images as one file.

## What the GPU reuses

A batch covers 418,752 ordered candidates across four panels. Many
different prefixes reach the same remaining cases and allowance. Once a
case has hit or run out of allowance it contributes no further change.
For the other cases, the panel, the set of operations already tried and
the next operation determine the change in score. The order still
matters to the accumulated score and the tie breakers.

The compiler emits two integer SM121 kernels and an unscored address
plan. Both kernels run again on each submission.

1. The first kernel computes 24,011 distinct changes in score. Each warp
   evaluates the 30 cases with two spare lanes. A separate zero entry
   supplies padding and records the current batch token.
2. The second kernel expands one page number and token into 64 descriptors
   using a read-only dictionary. One thread per candidate gathers five
   terms, including zero padding, and returns the score and tagged
   descriptor. Empty candidates participate.

The dictionary contains 418,752 untagged descriptors. The dynamic page
list is 26,172 bytes instead of 1,675,008 descriptor bytes. The 8,704
case bytes and the full 3,350,016 reply bytes remain in the protocol.
Only the address plan, dictionary and executable code are reusable across
batches. Score values are recomputed every time.

In the matched launcher the host rebuilds the tree while the first
kernel runs. It recomputes the expected scores from the input while the
second kernel runs. It waits for completion, reads back the full reply,
checks the token, restores order with Flow and compares every score and
descriptor before ranking. All eight choices are checked in the run
against an independently generated reference. No score or winner from
the reference is an input to either kernel.

The exact compact launcher passed hardware verification in the isolated
G9 trial at `d8b9753ba`. Its startup-inclusive variant was tested at
`0ed8f7c2c`. Both were built from the same matched parent. Qualification
belongs to the recorded executable bytes and launch configuration.

## Run the public example on Apple Silicon

From the repository root, the following commands use a synthetic table.

```sh
set -eu
make -f gpu/tile/omgc.mk check-g9
cd build
./omgc --pair g9 a64macos --sm121 < g9/training > scorer.omg 3> checker.omg 4> orders.sass
./omc < scorer.omg > scorer
./omc < checker.omg > checker
chmod 700 scorer checker
codesign -fs - scorer
codesign -fs - checker
./scorer --identity > case-id
./checker --check-image < orders.sass | cmp - case-id
./scorer 2 1009 --packets > descriptors 3> cases
./scorer 2 1009 > reply
./checker 2 1009 < reply > decisions 3> canonical
cmp decisions g9/win0
cmp canonical g9/stream0
```

Use `a64linux` or `x86linux` for Linux hosts and skip the Mac signing steps.
Without either image flag, omit fds 4 and 5. The two PROGRAMs then have no bound image
and reject `--check-image`. The program strands can also be compiled with
`omgc --native`. The compiler does its work in process using the composed
Omega sources. Both compiler names accept the same pair command.

Use different writable streams. Collect all compiler outputs in a fresh
directory and consume them only after exit 0. A write failure can leave
an earlier output complete. The ID is SHA-256 of the exact input bytes.
Both programs contain case parameters and must stay as private as the
training table. A digest identifies content. It does not authenticate
the caller, guarantee a particular device ran the image or make a token
safe to reuse.

## Local process interface

* Pass an expected schedule and token from a trusted caller. Order 0 is
  sequential, 1 is reversed and 2 uses `(17 * p + 271) % 6543`. A token
  is an unsigned ten-bit integer. One response contains 6,543 pages of
  64 little-endian score and descriptor pairs. Each pair is eight bytes.
  The expected input length is 3,350,016 bytes.
* `scorer ORDER TOKEN` evaluates each candidate directly on the CPU.
  `--packets` switches to the 1,675,008 descriptor bytes on stdout and the
  8,704 case bytes on fd 3. Neither command dispatches a kernel.
* `checker ORDER TOKEN` reads a response from stdin. It writes the
  canonical score and tag stream with the token removed to fd 3 and
  eight decision rows to stdout. With `--stdio` both use stdout, binary
  stream first. This works with Omega `execprog`, which closes fd 3.
* Either binary accepts `--series 0 7 1 508 2 1009` for a concatenated
  stream. Give one order and token per batch, at most 1,024 batches.
  Tokens must increase strictly within one process. This is a caller
  contract across processes. `scorer --packet-series` emits descriptors
  and cases instead. Each batch is committed independently. Previously
  accepted batches remain visible if a later one fails.
* With an image, either binary accepts `--check-image` on stdin and returns
  the training ID only after exact length and byte comparison. Use this
  before accepting a device artifact. `--identity` reports the ID directly.
* A bad schedule, plan or response returns 65. A host write failure returns
  3. The compiler uses 2 for bad command syntax. Ranking waits for the
  complete Flow drain and all comparisons. No decision is released on a
  bad page, mismatched token or unfinished batch.

## Where independence comes from

The input has 30 groups of 129 TSV rows, nine canonical decimal fields per
row, LF termination and at most 524,288 bytes. Fields are case ordinal,
corpus ID, protection flag, operation, allowance, charge, status, grade
and level. See [input.om](input.om) for the checks, including distinct
increasing IDs and operations, consistent case metadata, panels, bounds
and menu selection. The four menu sizes must be 5, 9, 7 and 15. A hit
must cost at least one. At exact exhaustion a free terminal hit could
make the direct and subset interpretations disagree. The compiler
refuses that input. Zero-cost misses remain legal.

1. The compiler builds the menus and input matrix. It enumerates
   1,940 nonempty subsets of size at most four, removing the highest
   set bit for each parent. It emits this unscored plan only into the
   checker. The direct CPU evaluator decodes an ordinal by subtree sizes
   and charges the selected operations in order. The integer warp uses
   32 lanes and a five-stage shuffle reduction.
2. The checker reconstructs the subset links by extending smaller sets,
   then builds the candidate tree by depth-first traversal. An active case
   has encountered only misses. Its remaining allowance depends on the
   set of previous actions. A terminal action or exhausted allowance leaves
   no live state. The work already charged, terminal bonus and protection
   outcome remain on the ordered parent. Only the next change is shared.
3. Every batch refreshes the live case lists and **all 24,011 marginal
   calculations**, then derives **all 418,752 expected scores**. There
   is no subset sampling or reuse of answers. Only the static plan, case
   parameters and traversal survive between submissions.
4. The compiler draws the actual reorder functions from
   [Flow](../../../../core/flow/transition.om). The checker restores page
   order and accumulates differences using bitwise OR of per-field XORs.
   Two wrong words cannot cancel. It ranks both policies in a single pass
   over verified scores. Ties use work, depth, then the smaller operation
   code. The ordinary policy prioritizes exact hits and fewer errors.
   The protected policy orders protected hits, fewer errors and exact hits.
   Empty candidates participate.
5. The compiler, input specialization and target backend are shared.
   The private differential test checks every generated case, scope size
   and menu entry against the historical parser, compares all bytes with
   an independent exhaustive enumeration and replays received device
   bytes. An independently decoded warp model checks the encoded SASS.

The original single-kernel SM121 path calls the shared Tile encoder, its stall checker and its
address lifetime checker. It requires 126 instructions, highest explicit
register R37, 2,048 bytes with padding and the historical image SHA-256
`44731cea157492af5d2d8ff76930d2e143d51004d57fc1b182cf9a5dbaf7157e`.
The [emitter](../orders.om), [decoder](../decode.om) and [warp model](../warp.om)
extend the original Discovery implementation with the two-kernel path.
The prior device measurement was at `a12724a45672526f8245032def475c71e66bebdd`.
No old hardware qualification transfers to a new build.

## Evidence and limits

[The Evidentia source](../../../../proofs/g9/residual.evp) extends the
native natural-number arithmetic library. It proves composition and
permutation of clipped miss charges, absorption of zero, telescoping of
quotient decreases under explicit premises, and the scaled quotient
identity. The zero-axiom kernel replays the checked bytes. The decoded
instructions separately satisfy the division rule for every remaining
allowance from 0 through 15,255. A broken theorem and a changed multiplier
must both fail. The proof does not establish compiler equivalence,
physical execution or any floating-point training claim.

Run these local targets from the repository root. Set `ARM64_KERNEL` only
to a local uncompressed Linux arm64 test Image. The guest has no disks,
network adapter, host directory mounts or device pass-through.

```sh
make -f gpu/tile/omgc.mk check-g9-targets check-g9-inspect check-g9-proof check-g9-warp check-g9-reuse
make -f gpu/tile/omgc.mk check-g9-guest ARM64_KERNEL="$image"
```

The following optional checks require the private local G9 archive.
They validate [the pinned manifests](../../../../tests/discovery/g9/archive.sha256)
before compiling its source. They create new owner-only directories
under `$archive/verify`, leaving the inputs untouched.

```sh
make -f gpu/tile/omgc.mk check-g9-archive G9_DATA="$archive"
make -f gpu/tile/omgc.mk check-g9-variants G9_DATA="$archive"
make -f gpu/tile/omgc.mk check-g9-archive-guest G9_DATA="$archive" ARM64_KERNEL="$image"
```

### Reading the timings

The original 57 records include a warm-up triple and 18 measured triples.
Keeping all other historical costs fixed, the allowable independent
verification time is strictly below
`(sum(cpu_total) + sum(gb10_verify) - sum(gb10_total)) / 18`.
The exact numerator is 71,131,107 ns. At an integer number of nanoseconds
the maximum is 3,951,728 ns. The comparison applies to recomputation alone.
A Mac measurement cannot establish the new end-to-end time on Spark.

`statistics.tsv` reports 54 observations per series after three warm-ups
per order. The paired runner alternates the order of the original and
new algorithms, poisons the output array before each timer starts and
checks each full reply and decision. Both use the historical host's
assertion routine. The emitted standalone checker inlines its own checks.
`--measure` reads once, checks the same reply 21 times from scratch and
commits once. It is a diagnostic mode only.

| Series | Meaning |
|---|---|
| 0 to 4 | Original host in the paired test |
| 5 to 9 | Generated algorithm in the paired test |
| 10 to 14 | Standalone checker |
| Within each group | Recompute, restore and compare, rank, restore through rank, recompute through rank |

`--time-series` reads one new response per order and token. Each stderr
row gives index, order, token, preparation, input, recomputation, Flow and
comparison, ranking, output, total and marginal count. All durations are
nanoseconds. Input includes waiting for the producer. Output includes
the receiving pipe. Total includes timer overhead. In `series.tsv`, rows
0 through 4 are preparation, input, output, total and total minus input.
Rows 10 through 14 retain the standalone meanings above. The CPU scorer
regenerates replies for this schedule. Only the separate three-order
archive comparison consumes the recorded physical responses.

The summary floors the mean and median to integer nanoseconds and uses
the nearest-rank 95th percentile. Paired wins apply only to rows 5 through
9 of `statistics.tsv`. The exact numerator is used for all threshold
counts. No outliers are removed. These commands measure local CPU work
and do not set a hardware verdict.
