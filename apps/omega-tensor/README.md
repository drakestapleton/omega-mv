<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# omega-tensor

`tnc.om` contracts a tensor network, written in Omega. It reimplements the core of Wolfram
Research's TensorNetworks paclet: what
`TensorNetworkContract[TensorNetwork[{tensors}, {labels} -> {out}]]` computes, for tensors whose
entries are Gaussian integers. It is a separate implementation; no TensorNetworks code is copied
into it.

The upstream TensorNetworks is mirrored read-only at `~/git/wolfram-tensornetworks.git`; its `master`
at 3d1a72d declares in `TensorNetworks/PacletInfo.wl` `"Creator" -> "Wolfram Research, Quantum
Computation Framework team"`, `"License" -> "MIT"` and version 1.2.0. The mirror has no LICENSE
file of its own. The oracle ran against the paclet server's `Wolfram/TensorNetworks` 1.3.0; that the
server build and that commit are the same code is not shown. `oracle/RUN.md` records the run.

## Use

    omc < tnc.om > tnc && chmod +x tnc
    printf 'tensor 1:2 2:2\n1 0 2 0\n3 0 4 0\ntensor 2:2 3:2\n5 0 6 0\n7 0 8 0\nout 3 1\n' | ./tnc

    1 1 19 0
    1 2 43 0
    2 1 22 0
    2 2 50 0

That is the transpose of the matrix product, because `out` names label 3 before label 1.

### Input

- `tensor L:D L:D …` starts a tensor. Each leg carries a label `L` (a number from 1) of dimension
  `D` (a number from 1). The entries follow in row-major order, last leg fastest, each as two integers:
  the real part, then the imaginary part. They may run across any number of lines. A tensor with no
  legs has one entry.
- `out L L …` names the labels of the result, in order, each at most once, all on the `out` line. With
  no labels the result is a scalar. There is exactly one `out`, anywhere in the input.
- A word starting with `#` begins a comment that runs to the end of its line.

Every label has one dimension wherever it appears, and every `out` label is on some tensor.

### Meaning

The result at each value of the `out` labels is the sum, over every value of every other label, of
the product of all the tensors' entries (einsum). So a label on two tensors is a bond, on three or more
a hyperedge, twice on one tensor a diagonal, and on one tensor and not in `out` a sum over that leg.

The order of work is tnc's own greedy rule. Of the pairs of live tensors that share a label, the pair
whose result has the fewest entries is contracted next (the first pair on a tie). Only when no live pair
shares a label is an outer product taken, by the same rule. Each step keeps the labels that are in `out` or
on another live tensor; the last tensor is then summed and put in `out`'s order. This is not the order
`GreedyContractionPath` picks: its Rust `optimize_greedy` scores a pair by the size of the result less the
sizes of the two inputs. Every order gives the same value when no refusal happens; whether a refusal
happens can depend on the order (see "Range").

Finding the next pair scores only the pairs of live tensors that share a label, found through each
label's list of live holders; the outer product, when no pair shares a label, is picked in one pass from
each tensor's out size. A step therefore costs one pass over every label read and every tensor slot,
plus, for each label, the square of the number of live tensors holding it; the pair costs are scored
again at every step. A chain is quadratic in its length overall, and a hyperedge on h tensors is cubic
in h. Parsing looks each label up in a list, so it is quadratic in the number of distinct labels. No
timing is given here: the runs so far were taken on a loaded machine, so they do not count as timings.
Retired tensors are dropped, and the live ones moved down, whenever the retired
tensors or their entries outnumber the live ones, so storage stays within about twice what is live plus
the input text.

### Repeated labels

A label that is twice on one tensor and also in `out` takes the diagonal in tnc:
`tensor 1:3 1:3 … out 1` gives the diagonal of the matrix, as einsum `ii->i` does. TensorNetworks 1.3.0
gives the row sums instead (`TensorNetwork[{A}, {{1, 1}} -> {1}]` is `Total[A, {2}]` for every
`Method`). That contradicts the comment in the source's `Contraction.wl` ("repeated -> diagonal") and
the paclet's own test oracle `fzpOracle` in `Tests/external_validation/paclet_fuzz`. The same paclet
takes the diagonal when the repeated label is not in `out` (a trace, or a label shared with another
tensor), and there tnc and the paclet agree. The oracle accepts a disagreement only for this shape,
and the gate checks that every case recorded as `differs` has it. The paclet's answer is recorded as a
sha256 (`oracle/oracle.wl`, `tests/oracle.sha256`). For the simple shape that answer is the row sum
described above; for `rand6`, where two out labels are repeated on several tensors, no rule that
explains the paclet's answer has been found (`oracle/RUN.md`).

### Output

One line per entry of the result, in row-major order: the `out` indices from 1, then the real part,
then the imaginary part, as decimal integers.

### Range

Every part, every product and every partial sum that tnc computes must lie in -(2^63 - 1) … 2^63 - 1;
otherwise the run is refused with `tnc: a value does not fit in 64 bits`. -2^63 is excluded so that
negating any value stays in range. The `out` tensor must have fewer than 2^60 entries: at 16 bytes an
entry, 2^60 entries would pass the 64-bit address space. A larger one is refused at once, before any work,
with `tnc: tensor does not fit in memory` (exit 3). Which products are
computed depends on the contraction order, and so on the order of the input: three scalars 2^62, 2 and 0
are refused (2^62 · 2 is formed first), while 0, 2^62 and 2 give `0 0`. Floating-point entries are not
supported yet; they are the next slice.

### Exit status

- 0: the run succeeded.
- 2: the input was refused. stderr gets `tnc: line L: reason`, or `tnc: a value does not fit in 64 bits`.
- 3: the host refused. stderr gets `tnc: tensor does not fit in memory`, `tnc: read failed`,
  `tnc: write failed` or `tnc: input does not fit in memory`.

There are no fixed sizes: the input and every table grow with `enlarge`. A host that overcommits
memory (Linux `vm.overcommit_memory=0`) can grant a tensor it cannot back; the kernel then ends the
process, and there is no exit 3.

## Gate

    OMC=<omega-mv>/seed/out/omc ./gate.sh

`gate.sh` builds tnc and runs these checks, and prints how many of each it ran:

1. **Oracle cases.** For each case in `tests/cases/`, the input and the expected text must be byte for
   byte what the Wolfram oracle hashed (`tests/oracle.sha256`), and tnc must print exactly that text.
   Some cases are written by hand (matrix product, hyperedge, trace, kept diagonal, outer product,
   scalars, elementwise product, products near 2^63, a diagonal shared with a vector); the `rand` cases
   are random networks from `tnRandom`. A case recorded as `differs` must have a label repeated on
   one tensor and kept in `out`; matmul and trace must fail that check.
2. **Host failures.** Writing to `/dev/full` exits 3 with `tnc: write failed`; reading a directory exits
   3 with `tnc: read failed`; a tensor of 2^60 entries under a 4 GB address-space limit (`ulimit -v`)
   exits 3 with `tnc: tensor does not fit in memory`, through a refused `enlarge`.
3. **Refusals.** Each line of `tests/refuse.txt` gives an input, the exit status and the exact stderr,
   and nothing may reach stdout: every parse refusal, sums and products past the range, and tensors too
   large for memory by the size arithmetic alone.
4. **Growth and storage.** An input past the first 64 KiB of the input pool; a chain of 4000 tensors over
   4001 labels, which must finish within 60 s (an alarm on the pair search, not a limit of tnc); an `out`
   tensor of 2^60 entries, which must be refused before the two scalars ahead of it overflow; and 16
   vectors of 2^18 entries on one label, whose peak resident size must stay at or under 128000 KB (an
   alarm on storage; the gate prints the peak, and needs GNU time at `/usr/bin/time` to measure it).
5. **Negative controls.** A changed expected text must be caught, and one-line mutants of `tnc.om` must
   each fail some oracle case or refusal: dropping a label held by one other tensor, `i·i = 1`, both
   halves of the tie rule, a larger outer product first, no row-major stride, and no range check on
   products. tnc without compaction must set off the storage alarm. The refusals at the end of
   `tests/refuse.txt` are the ones that pin the order.

## Oracle

`oracle/oracle.wl` holds `tnOracle`, which contracts an input twice: by an independent sum over every
label value, and with the TensorNetworks paclet. It writes the sum as tnc does and returns its text and
sha256 with the paclet's verdict. `tnRandom` makes the random inputs. `oracle/RUN.md` gives the kernel,
the paclet versions, the calls and their results. The gate depends on Wolfram only through the committed
files in `tests/`.

## License

No license has been chosen for this repository. Choosing one is the owner's decision. TensorNetworks,
whose behaviour tnc reproduces without copying its code, declares the MIT license (Wolfram Research).
