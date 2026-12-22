<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# omega-quantum

`qsim.om` is a qubit state-vector simulator written in Omega. It reimplements the core of
Wolfram Research's QuantumFramework: what
`QuantumCircuitOperator[{gates}][QuantumState["Register"[n]]]["StateVector"]` computes for the
gates listed below. It is a separate implementation; no QuantumFramework code is copied into it.

The upstream QuantumFramework (MIT, Copyright Wolfram Research) is mirrored read-only at
`~/git/wolfram-quantumframework.git`; its `main` at f6ca77541b4cb895e662b9ceb94933bbca1f08b2
declares version 2.1.3 in `QuantumFramework/PacletInfo.wl`. The oracle ran against the paclet server's
`Wolfram/QuantumFramework` 2.1.3, which `oracle/oracle.wl` pins; that the server build and that
commit are the same code is not shown. `oracle/RUN.md` records the run.

## Use

    omc < qsim.om > qsim && chmod +x qsim
    printf 'qubits 2\nH 1\nCNOT 1 2\n' | ./qsim

    00 0.707106781187 0.000000000000
    01 0.000000000000 0.000000000000
    10 0.000000000000 0.000000000000
    11 0.707106781187 0.000000000000

### Input

The first statement is `qubits N` (1 to 63), and the state starts as |0…0⟩. Each following
line is one gate: `I X Y Z H S T SDG TDG` on one qubit, `CNOT c t`, `CZ a b`, `SWAP a b`, or
`TOFFOLI c1 c2 t`. Qubits are numbered from 1. Qubit 1 is the most significant bit of a basis
index, which is QuantumFramework's order. Blank lines, `#` comment lines, tabs and CRLF line
ends are accepted. A CR anywhere is read as a blank, so a lone CR does not end a line.

### Output

The output has one line per basis state: its bits (qubit 1 first), then the real part, then the
imaginary part. Each part is qsim's f64 value rounded once to 12 decimals, half away from zero, and
a value that rounds to zero has no sign. The product v·10^12 is itself rounded in f64, and can land
exactly on a half-point that v is not on; qsim then takes the exact residual from `fma` and rounds
by the side v is really on.

### Accuracy

The state is held in f64, so its rounding error grows with the number of gates, and there is no
fixed bound. Any difference from exact rounding comes from that error, not from the formatting. For
the shallow oracle cases the text equals exact rounding byte for byte. After
hundreds of gates a part that lies within about 1e-14 of a rounding half-point can print one unit
off in the 12th decimal: in `tests/deep/deep580.qc` (580 gates) the exact value of the last part is
-0.51310679320049756…, which rounds to -0.513106793200, and qsim prints -0.513106793201. Longer
circuits drift further. The circuit `H 1`, `T 1` repeated on one qubit, measured against
`MatrixPower` of the exact matrices at 80 digits in Wolfram:

| gates | largest error, units of the 12th decimal |
|---|---|
| 2×10^5 | 8 |
| 2×10^6 | 69 |

The gate holds `deep580` to one unit; it does not bound longer circuits.

### Exit status

- 0: the run succeeded.
- 2: the input was refused. stderr gets `qsim: line L: reason`.
- 3: the host refused. stderr gets `qsim: line L: state does not fit in memory` for the state of
  the `qubits` line, or `qsim: read failed`, `qsim: write failed` or
  `qsim: input does not fit in memory`, which belong to no input line.

There are no fixed sizes. The input and the state grow with `enlarge`, and the state needs
2^(N+4) bytes. N stops at 63 because a basis index is one 64-bit word. Exit 3 covers the host
refusing memory. A host that overcommits memory (Linux `vm.overcommit_memory=0`) can grant a state
it cannot back; the kernel then ends the process, and there is no exit 3.

## Gate

    OMC=<omega-mv>/seed/out/omc ./gate.sh

`gate.sh` builds qsim and runs these checks:

1. **Oracle cases.** For each case in `tests/cases/`, it checks that the circuit and the expected
   text are byte for byte what the Wolfram oracle hashed (`tests/oracle.sha256`). It then checks
   that qsim prints exactly that text. `negzero` has a part whose f64 value is a tiny negative
   residue, so it checks that a part rounding to zero prints without a sign.
2. **Deep cases.** For each case in `tests/deep/` (`tests/deep.sha256`, same columns), qsim must
   match the exact reference's labels and every part within one unit of the 12th decimal.
3. **Rounding ties.** For each case in `tests/tie/` (`tests/tie.sha256`, same columns), qsim must
   print the exact reference's text byte for byte. In each one, a part's v·10^12 rounds in f64 onto a
   half-point that v is not on.
4. **Formatter cases.** `tests/pfix/main.om` replaces qsim's `fn main` and calls qsim's own `pfix`
   on doubles where x + 0.5 crosses a power of two, on 2^-13 (whose v·10^12 is exactly a half-point)
   and on a tie of x·10^12 for a negative part; it must print `tests/pfix/expect`, the exact rounding
   of those doubles (`tests/pfix.sha256`).
5. **Host failures.** Writing to `/dev/full` and reading a directory must exit 3 with the messages
   above.
6. **Refusals.** For each line of `tests/refuse.txt`, it checks the exit status and the exact
   stderr line.
7. **Growth.** It runs an input longer than 64 KiB and a 20-qubit state with 2^20 lines.
8. **Negative controls.** A changed expected text must fail; a deep text two units off must fail
   the deep check; a mutant whose T matrix is S's must fail at least one case; a mutant that
   signs zero by the unrounded value must fail `negzero`; and four formatter mutants (residual
   ignored, residual not turned for negative parts, fraction misread, an exact tie rounded down)
   must each fail the tie or formatter cases.

## Oracle

`oracle/oracle.wl` holds the reference. It ran in the Wolfram kernel behind the Wolfram MCP, with
the paclet `Wolfram/QuantumFramework` 2.1.3 installed and checked. For each circuit, `qOracle`
computes the state vector twice:

- with QuantumFramework;
- with an independent product of explicit KroneckerProduct matrices.

It fails unless the two agree to within 1e-40 at 60 digits. It then formats the vector exactly
as qsim does and returns the text with its SHA256.

For the deep case, QuantumFramework over the MCP did not answer before the gateway's time limit
(HTTP 504), so its expected text is the same KroneckerProduct reference alone, at 80 digits. The
tie cases have the same provenance. `oracle/exact.wl` holds that code (`qExact80`) and the code of
the formatter cases' expected text (`pfixExpect`); `oracle/RUN.md` records the runs.

The random circuits came from:

| Circuit | Call |
|---|---|
| rand1 | `qRandom[1, 3, 30]` |
| rand2 | `qRandom[2, 4, 30]` |
| rand3 | `qRandom[3, 5, 24]` |
| rand4 | `qRandom[4, 6, 20]` |

## License

No license has been chosen for this repository. Choosing one is the owner's decision.
