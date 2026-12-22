<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Oracle run, 2026-11-16

Where it ran: the Wolfram kernel behind the Wolfram MCP (`WolframLanguageEvaluator`).
Each call began with `oracle/oracle.wl` exactly as committed, with its pinned
`PacletInstall[{"Wolfram/QuantumFramework", "2.1.3"}]` and the version check. Each call then
evaluated `qOracle` on the circuits named below. Calls that held more than one deep or wide
circuit timed out at the gateway (HTTP 504), so the circuits were split across calls.

Each call returned:

- `$Version`: `15.0.1 for Linux x86 (64-bit) (July 2, 2026)`
- `qPaclet["Version"]`: `2.1.3`
- `qPaclet["Location"]` (provenance call): `/tmp/UserTemporaryFiles/…/Wolfram__QuantumFramework-2.1.3`

The result expressions were wrapped in `Quiet`, so these calls did not show kernel messages. The
review of 55ad7fac re-ran negzero without `Quiet` and saw messages while QuantumFramework loaded:
`LibraryFunction::noopen` for `libcotengrust.so` (Cotengra), `BinaryDeserialize::invsys1` naming
``Wolfram`TensorN…`` and `General::messages`. So QuantumFramework ran without that library. The
values were not affected as far as the check reaches: `qOracle` refuses any
case where QuantumFramework and the independent KroneckerProduct product differ by more than
1e-40.

For every case: the sha256 of the input text, the sha256 of `qOracle`'s text, and d, the largest
difference between QuantumFramework and the KroneckerProduct product at 60 digits.
`0``p` is the Wolfram form of a zero known to p digits.

| case | input sha256 | output sha256 | d |
|---|---|---|---|
| bell | 7bb16f442f3a067c4fe6421db294340ee2c76da01ddd083346e3d9cdb84a2015 | bf33741efbb6da577babcc2bef620f4f36408d2ceda6ecf61f6c8cc8b90ddffa | 0``59.85 |
| ghz4 | c0ca278b09dbbcd3b4a46a8ed873b6de31ea358fd29b8b709c94e35d8ec2759d | 687f6f7317e169e17241f2085397cd465b0c0bea94234a5cdde5615376de5ca4 | 0``59.85 |
| phases | d1ae45889b18ef1134cf1f04cd0bd076db4b840d2ffc4dc2e4c0189079cd1360 | 2ff8631c336217269ff672597a829555f92c0dc342082c9bd69ca9a682b99389 | 0``59.85 |
| singles | aeada20258d56e42830d8a8b694d20023e9067beb9e4c5171ef08c7ef8af4ae4 | 87c11ca52627091610283cd4c1370cc441ffd0d31ae238e170beec55fff45948 | 0``60.15 |
| twoq | ab119c0398a12fc483493c9158302d84cec3fb502d6f11303dc93d621cf33ab6 | e62717d7805e041d24f5e8883fe0e2a3cb3e65619f48195c71fc0d2813e9e561 | 0``60. |
| toffoli | 2f5b1c244bf676b3997cbe5a72d65a18b6d762617bb8c7026b61311de212b23e | 8fa023dec76d99d7e179080b48ad4a25c9e3e2c54f9bb4af5b865f7c9fe5533b | 0``60.15 |
| layout | 8bd7b928215d42af45d27bf3e3c02b00bd6a4cf545204845114e98ed1f03a2ef | d762a0f3ee94ee3393d508423eb74aa23c83342a2f1b61cff7674f2b9699223e | 0``59.85 |
| negzero | 0f2cd26b027d9eec321769b95dc037727c244a5348d51017ba0d571c6b8614a5 | f9ce4bbafe24d06cb2fd99a77f6394171c7b173d870c2664cbe35164cbc0f47a | 0``59.70 |
| rand1 = qRandom[1, 3, 30] | 834970c676ccee815af8b3b4308834d7d51d887951318ca82ec448a53fcf9718 | 0d8484c3d02708756cc9fd99d1eada7817f4685c7d340c0a56403b67919cc0c0 | 0``59.85 |
| rand2 = qRandom[2, 4, 30] | be37f9e8b07355ef9aacc945446f7734466f8d43be1fa3d099a3f84c666fe1ca | 314a578de774e0c839bff67e5d49f2fa219d452df3faf99a27adece66abc4f1d | 0``60.03 |
| rand3 = qRandom[3, 5, 24] | f8317770c8443d7b95f8b16428a01a8b4a5b39aed1f5686cddaaf85fafdd7274 | d3a6ef2e90f99e1697cc03127eeb153323153241929cebbbaae45490e3813a47 | 0``60. |
| rand4 = qRandom[4, 6, 20] | 280939b3c6b8a59af3f8aea2badcf4e260ba68c12c8d819de91a86c634d1169d | cd87182096c70aaa029a710c99fae126dfb2dff1e127bb8b19ae317a17925360 | 0``60.60 |

The hand-written cases went into the call as Wolfram string literals; `layout`'s CR and tab bytes
were written as `\r` and `\t`, and its input sha256 above is computed in the kernel from those
bytes. Every row equals `tests/oracle.sha256`.

## Deep case

`deep580` (580 gates on 2 qubits; it came from the review's differential fuzzer) did not finish
through QuantumFramework before the gateway's limit (HTTP 504). Its expected text comes from the
KroneckerProduct reference of `oracle.wl` alone: the same gate matrices, each `N[…, 80]`, folded
over the circuit from `N[UnitVector[4, 1], 80]`, then formatted by the same rule as `qNum`.

| case | input sha256 | output sha256 | gates | precision left | Norm - 1 |
|---|---|---|---|---|---|
| deep580 | 6b417d524f38734b02807d9a1fff0d599337fec92b28ca8bddfba34480be7d63 | 0d6058b74d1b4178d2406f21871e58cacd5b1646123e541c199934936d3e26ab | 580 | 52.6 digits | 0``53.5 |

The last part's value to 20 digits was -0.51310679320049756336; exact rounding gives
-0.513106793200, and qsim prints -0.513106793201 (README "Accuracy").

## Tie cases

`tie2854` and `tie2879` came from the differential search of the review of e2816872 (its
`dr2854.qc` and `dr2879.qc`). In each one, before the fix, qsim's formatter rounded twice and printed one
part one unit off its own f64 value's correct rounding. Their expected text is the KroneckerProduct
reference of `oracle.wl` alone: the same gate matrices, each `N[…, 80]` and held as a `SparseArray`,
folded over the circuit from `N[UnitVector[2^n, 1], 80]`, then formatted with `qFmt`. QuantumFramework
was not run on them; deep cases time out through the MCP (HTTP 504). The kernel was
`15.0.1 for Linux x86 (64-bit) (July 2, 2026)`.

| case | input sha256 | output sha256 | gates | precision left | Norm - 1 |
|---|---|---|---|---|---|
| tie2854 | 82af505de639a3a95e6445fe92dc38af4f51deefe4ad0316b28dbc937053fe3a | b5cde8025d4c8d1aec8be8a640c2608812d5169f890ffcd1fd0bf8da5d323ab3 | 599 | 55.7 digits | 0``56.6 |
| tie2879 | 0ab11fc43cfe926a44881f0c07cf746d0237e0eead28f8f8c9a810c96c542b76 | c83f807cbd47a9be65a0e25d1b14ea1d740fcd83f13d080ed3c8b14cb5d6a3f3 | 1395 | 21.8 digits | 0``22.4 |

Both output hashes equal the review's own exact Q(√2)[i] reference (its `e.2854` and `e.2879`).

## Committed code for the deep, tie and formatter cases

`oracle/exact.wl` holds the code: `qExact80` for `tests/deep` and `tests/tie`, `pfixExpect` for
`tests/pfix/expect`. On 2026-11-16 (kernel `15.0.1 for Linux x86 (64-bit) (July 2, 2026)`), with the
`ToExpression` block of `oracle.wl` then `exact.wl` evaluated, `qExact80` reproduced the output
sha256, precision left and Norm - 1 of all three rows above (deep580, tie2854, tie2879), and
`pfixExpect` reproduced the text below. The kernel's answers are in `oracle/exact-run.txt`.

## Formatter cases

`tests/pfix/expect` is the exact rounding of the doubles that `tests/pfix/main.om` builds, given by
`pfixExpect[]`. It emulates each IEEE operation on exact rationals (`rnd[q]`: the nearest double, ties
to even), follows `main.om`'s steps, multiplies each double by 10^12 exactly and rounds half away
from zero. Wolfram's machine `==` has a tolerance, so it is not used. The text has sha256
48fa2e3ed3dfd552f17b1f63e714be9ef3d9fa6d69f1fc6014a20c9a562be1c5. The exact products were:
137438953471.50000830, 549755813887.50005551, 3.5000000000000004345, 511.50000000000004313,
122070312.5 (2^-13, an exact tie of v) and 360291854589.49997134 (tie of x, below it).

## Long-circuit accuracy (README "Accuracy")

qsim at 55ad7fac (qsim sha256 bdd1c05f…) was run on `qubits 1` followed by `H 1`, `T 1` repeated
1e5 and 1e6 times (2×10^5 and 2×10^6 gates). The reference was
`MatrixPower[N[T.H, 80], k] . {1, 0}`, with 69.7 and 67.5 digits of precision left. The error in
units of the 12th decimal, for Re/Im of basis 0 and Re/Im of basis 1, was {8, 2, 0, 3} at 2×10^5
gates and {19, 45, 25, 69} at 2×10^6 gates. An exact `MatrixPower` over the algebraic matrices did
not finish before the gateway's time limit (HTTP 504).
