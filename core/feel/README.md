<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# omega-feel

The Omega decision core replays kernel timings and reports which implementation it would choose for
each class of work. During replay, a candidate must match the reference on every required shadow
comparison before entering a timed trial. One observed mismatch bans it. After admission the core
relies on the caller to supply implementations that produce bit-identical results by construction.

The gate compares these decisions with Wolfram's results on the same traces. The optional round40 CPU experiment connects the core to the running engine’s final logits projection.
Its measured decisions and single-bit negative control are in evidence/round40-cpu. See
tests/round40/README.md to reproduce the run. GPU integration and performance remain open.
See `SPEC.md` sections 2.1, 3 and 6 for the caller contract, decision rules and experiment limits.

```
sh tests/run.sh OMC     # OMC: the Omega compiler named in PIN. Ends with GATE PASS or GATE FAIL
sh tests/seal.sh        # after evaluating a tests/*.wl script and writing its result: record the hashes
```

## Before a review

What earlier reviews of this repository found, and what to check before asking for another. A word list
cannot recognise every false sentence, so these are questions for the author and the reviewer, and the
reviewer's verdict answers each of them; the mechanical ones are in the gate.

1. A sentence with *never*, *always*, *exact*, *stricter*, *all* or a rate: name the gate case, the
   Wolfram result or the probe that shows it, next to the sentence, or state its scope. (Found: "never
   runs one whose results differ", "error rates are exact", "stricter on the adopt side".)
2. Every entry point the documents name for a caller is tested through that entry point, with the wrong
   argument and the wrong order of calls, and the program refuses before it changes anything. A reader
   that happens to validate its own input does not test the entry. (Gate: `tests/api-main.om`.)
3. Every table has no fixed size, or the limit is a width of the machine or the host's memory and says
   so, with a test that alarms past a threshold. (Gate: the alarm and memory-refused cases.)
4. A number in prose is read from a generated result file, not retyped; a result file is the output of
   its script and is sealed with it. (Gate: `tests/wolfram.sha256`; SPEC constants against `feel.om`.)
5. A word that decides an outcome (here: "equal outputs") is defined where it is first used.
6. Every result that needs a deterministic rate is a rate with its bound, not a bare 0.
