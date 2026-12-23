# When can Cortex skip a specialist?

The ninth layer of `merged_rh_ns_orth.sp` has 737,280 positive-zero
output weights. Its internal computations can be active while its visible
output equals the parent. Changing a single row opens a path back into
the residual. A role is a claim about an intervention, a population and
an observable. It belongs to that combination. A model or a neuron can
therefore occur in several records.

**Decision.** Permit the skip only under the conditions below. Preserve
the original. Reject the one-row edit as a general coding capability.
The evaluations here measure the next token. The new measurement overlay
does not write to a live knowledge store and does not grant reuse authority.

## Reproduce the audit

Run at the repository root on AArch64 Linux with the compiler in `PIN`.
`NECESSITY_OMC` may point to another copy with that exact SHA-256. The
test uses host utilities for orchestration and independent checks. Both
programs that interpret evidence use pure seeded Omega.

```sh
sha256sum --quiet -c docs/evidence/necessity/SHA256SUMS
NECESSITY_LEAN="$HOME/.elan/bin/lean" sh tests/test_necessity.sh
```

The default without `NECESSITY_LEAN` runs only the executable tests.
Use Lean 4.36.0 for the recorded proof output. To inspect the records
directly, start with a new temporary directory.

```sh
d=docs/evidence/necessity
p=$(mktemp -d)
c=$(sed -n 's/^OMC_PATH=//p' PIN)
"$c" <om/necessity_measure.om >"$p/measure"
"$c" <om/necessity.om >"$p/roles"
chmod +x "$p/measure" "$p/roles"
"$p/measure" tally "$d/sites.tsv" "$d/samples.txt" "$d/schedules.txt"
"$p/roles" pack "$d/facts.tsv" >"$p/roles.ompt01"
"$p/roles" attest "$d/facts.tsv" "$p/roles.ompt01"
"$p/roles" show "$d/facts.tsv" "$p/roles.ompt01"
"$p/roles" keys "$d/facts.tsv" "$p/roles.ompt01"
"$p/roles" edges "$d/facts.tsv" "$p/roles.ompt01"
```

The portable test recomputes counts from released observations, checks
the four paired output digests, reassembles the capsule, verifies its
seal with an independent SHA-256 implementation, and exercises adverse
inputs. Regenerating observations requires the pinned model and experiment
files. See the [evidence notes](evidence/necessity/README.md). No full
weights or reserved prompts are part of this release.

## How to interpret the nine local rows

The subject is Helix S with an eight-layer, width-384 parent, one
1,536-unit suffix and a 4,096-token vocabulary. D is the diagnostic
panel. S is the selection panel. Neither qualifies a final claim.
A is a single-row intervention at FFN index 1120. In the incomplete
function, a or b is already present. Direct cases ask for the other
argument, repeat cases for the given one. Every pair reverses the
given argument. An unrelated prose window checks next-token retention.

| Row | Role | Evidence and limit |
|---|---|---|
| 1 | Essential | Removing A loses 64 of 64 correct D direct decisions, covering 32 pairs. This applies to A in this circuit. Other solutions may exist. |
| 2 | Redundant | With three prompt slots and one resident specialist, supplying the parent result for slot 14 reduced 49 loads to 46. All 17 result slots remain. |
| 3 | Identity | Each of four paired output hashes matched across 8,256 positions with 33,816,576 logits and 3,170,304 residual components. |
| 4 | Dormant | 1,072,908 of 12,681,216 rectified activations were live. Both output projections remained zero. |
| 5 | Conditional | On 64 D prose inputs, A changed all 18 active logit vectors and none of the 46 inactive vectors. The audit tests co-occurrence at each site. |
| 6 | Cooperative | A answered both members of 32 direct D pairs. The common component alone and the contrast component alone each solved zero pairs. |
| 7 | Interfering | A different candidate, B151, lost 9 and gained 2 on S prose. The count fell from 24 to 17 of 80. |
| 8 | Reconstructible | The one-row evaluator of A reproduced all 819,200 dense S logit words. This is implementation equivalence on S. It does not show transfer to another parent. |
| 9 | Unknown | A won 76 of 80 direct S cases but zero of 40 repeats. Intent remains unresolved. |

A also lost four previously correct predictions and gained one on D
prose. On S prose, A preserved 24 correct decisions but changed 18 logit
vectors. Correctness, token equality and exact equality have separate
denominators. The higher direct score cannot overrule a failed contrast.

## Structural rule and negative cases

For this frozen suffix the two returned increments are a matrix product
through `W_O` and a matrix product through `W_D`. Each product starts
at positive zero. The inspected residual adds have no scale or bias.
The final gain equals the parent word by word. The two scalar paths are
`x' = x + A(x) W_O` and `x'' = x' + F(x') W_D` using row vectors.
The skip requires the same parent, layout, head, normalization and
arithmetic contracts. Require all input residual words finite and
different from negative zero, both feature arrays finite, both
projections bitwise positive zero, and ordinary signed-zero arithmetic.
Reject different rounding or flushing modes. No consumer may observe
the skipped private states, including a later cache, auxiliary exit,
loop feedback or telemetry consumer. Retain the full path if uncertain.

`proofs/SilentLayer.lean` models dot products and the two residuals
under those explicit arithmetic hypotheses. It includes an offset
theorem and a counterexample for negative zero. A one-ULP change in
gain, a nonzero output word, an independent bias, infinity or NaN
invalidates the guard. The test at one ULP changed 598 of 65,536
logit words without changing a winner. Silent paths require a bitwise
test even when greedy output happens to agree. The proof abstracts
arithmetic and memory. Neither file proves an executable correct.

`proofs/NecessityLaw.lean` proves restricted equivalence composes and
that an observation outside the tested domain can disagree. It also
checks the load-count difference given the scheduling equation, the
retention balance and the capsule layout. It does not prove the
scheduler's lower bound from first principles.

Across the two proof files, Lean checked 18 declarations. The per-name
audit records are in [the evidence directory](evidence/necessity/README.md).

- sorry_count: 0
- native_decide_count: 0
- axioms: [propext, Classical.choice, Quot.sound]
- broken_model_controls: 6/6 refuted

## Wire scope

`om/necessity.om` uses the [OMPT01 v1 framing](../spec/OMPT01.md)
in a separate local namespace. The manifest and these facts must
travel with the capsule. Do not merge its numeric IDs into the main
PAT table. The six semantic names are hashed under the literal
`omega.mechanism/v1/` domain. `keys.tsv` carries full SHA-256 values
for meaning and observation. The 64-bit little-endian key is an index.
Resolve using the full digest. The observation hash includes the entire
canonical facts line including LF and the experiment manifest reference.
The first 128 bits enter the record. The 5 constraints use edge kind 4.
Identity permits a redundancy test, dormant features motivate a necessity
test, conditional activation requires an interference check, cooperation
requires an intent contrast, and reconstruction requires a removal test.
These edges express dependencies in the audit, without fitted strengths.

Mask and atlas fields are unset. No predictions or guardrails are
activated. Generic readers render a zero prediction verdict with the
unobserved sentinel as `PRE_REGISTERED`. There is no prospective
prediction in this overlay. Use the local viewer for role names.
`check` recomputes the record from supplied facts, while `attest` also
pins the exact released facts hash. A different panel can be internally
consistent and still fail that pin. No SHA-256 alone authenticates an
author or establishes the truth of a measurement.
