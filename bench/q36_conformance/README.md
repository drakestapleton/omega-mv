<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Q36 inference conformance

Two implementations can both select their highest logit at temperature zero and still choose different tokens. This suite holds the input tokens fixed, evaluates the checkpoint independently and records where the calculations disagree. It also tests whether a given rounding policy can change the decision.

Start with [the registered numerical scope](specs/FIDELITY.md) and [the trace and adapter contract](specs/TRACE.md). The scalar evaluator, instrumentation, importers and comparisons are seeded Omega. Make assembles the units and controls the builds. The CPU reference has no device dependency. Nothing here changes a serving executable or enables an optimization.

## Offline checks with no checkpoint

Use the qualified seeded compiler on AArch64. The Linux harness PIN used in development is `df7fc6588cb997b19993179271e9563af0fbc75ca4e87d600138fd0c57a0e26b`. The Apple Silicon compiler was `31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72`. Record the hash of the compiler actually used. The Mac build selects `a64macos`, signs each executable locally and appends `.mac`. Use Bash, GNU Make 4.3 or later for the schedule guard, GNU coreutils and shasum. Substitute `gmake` on systems where `make` is older.

Run from this directory. Use a new output directory each time. Keep private data outside the checkout.

```sh
set -euo pipefail
umask 077
export OMC="$HOME/.local/bin/omc"
export OUT="$(mktemp -d)"
shasum -a 256 "$OMC"
make -sf check.mk check
make -sf guard.mk check
make -s preflight
```

The first check exercises arithmetic, route permutations and membership changes, missing or duplicate stages, flat and nonfinite rows, incorrect winners, incomplete streams, ID echoes, hidden-state filenames and citation lists. The guard rejects a shortened schedule, a precision override, an added instruction, a changed plan and a different ID list. The Tile preflight emits the host kernel and graph registries and compares them with the [T3 tables](../../docs/evidence/q36-tile-t3-20261217/README.md). None of these commands opens a GPU.

## A proof small enough to inspect

With native Evidentia at revision `61ed15d6327b2b7d549f6ea6c8b55175175ea467`, point `EVROOT` at the checkout and `STORE` and `KERNEL` at its two independently built programs.

```sh
make -sf proof.mk check EVROOT="$EVROOT" STORE="$STORE" KERNEL="$KERNEL"
```

[Margins.evp](specs/Margins.evp) extends the pinned induction and arithmetic sources. The check rebuilds a byte-identical OMEV02 certificate, verifies it with `--no-axioms` and an expected root, then rejects a changed statement, truncated bytes and a wrong root. The root is `9308cc69c57db41112f906485e5a078ac263b6681e77fe626438478f0c2a2734`. The script hashes the executables independently. The Mac kernel can report its own identity as unavailable. The local Mac and Linux kernel hashes used to replay the proof were respectively `c67e9f1498eeacaec47315fc9113022805a9ac28a2b9bdfdbd10fb4446554bdc` and `a660e71cdff2f96a90afdcac826ab643e9eb45d270e970b9facb5808020f60dc`.

Equal score functions yield equal outputs from a common deterministic selector. If the margin on an exact shifted integer grid exceeds the possible combined loss and gain, a strictly positive margin remains. Establishing the actual floating-point bounds, reading weights correctly and preserving the operands are separate obligations. The proof says nothing about factual correctness.

For Q36 Tile state snapshots and the separate final-row rounding experiment, see [the T3 protocol](specs/TILE.md).

## An independent reference on Linux

Use the text-only Qwen3.6-35B-A3B-FP8 checkpoint in the exact layout listed in the [physical manifest](../../docs/evidence/q36-tile-t01-20261217/checkpoint.sha256). Its profile digest is `96c64deb232afa67ca0133ce0fb52a87a408ad967913e84b3596e02619952df0`. Hash every listed file, including configuration, tokenizer and template, before and after a run. `index` parses a single safetensors file and reports its names, offsets, types and shapes. The optional `split` argument copies each payload to a fresh file for independent hashing. The parser targets this layout.

Use one canonical decimal ID per line with a final LF. The full ordered list and the evaluation request must have independently recorded digests. `IDS`, `MODEL` and `OUT` are absolute paths. In this example an operator has registered prompt 1, prefix length 511, direct precision profile 0 and cells of 128 tokens. Supply the registered request as `EXPECT`. For this example its exact bytes are produced by `printf '1\t511\t0\t128\n'`. Obtain both expected hashes from the registration before running. Use private, trusted paths without whitespace in the Make graph.

```sh
set -euo pipefail
umask 077
export MODEL IDS OUT OMC EXPECT EXPECT_SHA IDS_SHA
: "${MODEL:?}" "${IDS:?}" "${OUT:?}" "${OMC:?}" "${EXPECT:?}" "${EXPECT_SHA:?}" "${IDS_SHA:?}"
src=$PWD
export MANIFEST="$(cd ../.. && pwd)/docs/evidence/q36-tile-t01-20261217/checkpoint.sha256"
export TOOLS="$OUT"
make -s "$OUT/plan" "$OUT/slice" "$OUT/select" "$OUT/seal" "$OUT/compare" \
  "$OUT/rank" "$OUT/routes" "$OUT/witness" "$OUT/modecheck" "$OUT/headcheck"
run=$(mktemp -d)
cd "$run"
printf '%s  %s\n' "$EXPECT_SHA" "$EXPECT" "$IDS_SHA" "$IDS" |sha256sum --strict -c -
printf '1\t511\t0\t128\n' |cmp - "$EXPECT"
"$OUT/plan" <"$EXPECT" >schedule.mk
make -j1 -f "$src/forward.mk"
sha256sum --strict -c .q36-run/complete
sha256sum --quiet --strict -c .q36-run/products
printf '1\t511\t36\t4\n' >ref.plan
"$OUT/seal" "$IDS" "$MANIFEST" ref.plan q511.qcf >ref.qcf
printf '0\t0\t0\n' |"$OUT/compare" ref.qcf ref.qcf >self.tsv
printf '0\n' |"$OUT/routes" ref.qcf >routes.tsv
printf '0\t46\t15\t20\t28\t232\n' |"$OUT/witness" "$IDS" ref.qcf >fixed-pairs.tsv
```

The two fixed pairs are diagnostic examples, independent of the actual top two. Record the raw captures, full stdout and stderr, source and executable hashes, return codes, inputs, timing, schedule and all sidecars. The job graph starts by regenerating its own graph from the pinned request. The completion file binds the generated plan, effective settings, take set, raw output digests, cells, events and both manifest checks. The operator must also verify the compiler, tools, configuration, input identities and expected job lists independently of the run directory. Make is trusted orchestration. It provides no protection from a hostile operator or an untrusted build environment.

The cell size only subdivides work. `slice` restores the state and preserves the order of the scalar operations. Cells have a default timeout of 115 seconds. Use authorized resource limits and preserve any timed-out attempt. A long CPU run can require substantial memory, disk space and time. Never resume a partial directory. For a small direct control, build `$OUT/reference` in the source directory and pipe `printf '1\t2\t0\n'` to `"$OUT/reference" "$IDS" "$MODEL"` under the same input and checkpoint checks. Its raw output should equal the corresponding direct two-token take.

### What the three profiles mean

* **0, wire 36.** Decode E4M3FN values and multiply by the supplied inverse scales for each 128 by 128 block. Use scalar FP64 accumulation, explicit convolution and gated delta recurrence, causal attention across the entire prefix, all router logits, eight routed experts, the shared expert and all 248,320 BF16 head rows. This approximates the real-valued equations of the stored parameters. Elementary functions and reductions have finite error.
* **1, wire 37.** Model FP32 boundaries and state, BF16 scaled weights, projection inputs and attention operands, and preweighted expert activations rounded before down projection. Retain the scalar summation order.
* **2, wire 38.** Model dynamic E4M3FN activations in groups of 128 using the maximum absolute value divided by 448, nearest representable values, BF16 boundaries and FP32 state. This profile has its own weight and expert policies. A producer's actual scales, rounding and reduction tree must be checked independently.

Profiles 64 through 127 exercise subsets of the changes from 0 to 1. Their wire modes are 1000 through 1063. For each intervention require both controls 64 and 127 to match the corresponding parent payloads at the same prefix. `modecheck` takes one line of prompt, length, left mode and right mode, tab separated, and two raw scalar files. It inspects complete frame sets, finite data and winners. It compares payloads with distinct mode tags. Bind input provenance and run `routes` and a full self-comparison independently.

| Bit value | Change | Add to 0 | Remove from 1 |
|---:|---|---:|---:|
| 1 | FP32 stage boundaries | 65 | 126 |
| 2 | FP32 state and coefficients | 66 | 125 |
| 4 | Round scaled weights to BF16 | 68 | 123 |
| 8 | BF16 projection operands, including GDN | 72 | 119 |
| 16 | BF16 rotated query, keys and values | 80 | 111 |
| 32 | Change preweighting and BF16 rounding together, including the shared expert | 96 | 95 |

Adding a change to one context and removing it from another answer different questions. Keep all winners, ranks, margins and counterexamples. These interventions can expose sensitivity without identifying a faulty GPU instruction.

## Comparing producers

See [TRACE.md](specs/TRACE.md) for forced IDs, response types, capture roles, scopes and rejection rules. The fixtures contain invented records and examples of schedules. They contain no checkpoint, source prompt, private response, cache state, service credentials or device receipt.

Record four separate results for each eligible producer. Report numerical fidelity to each declared reference, repeatability of the same observables, extraction and grounding quality, and measured energy per qualified answer when it exists. A correct head with the wrong hidden state can choose a different token. A correct arithmetic path can still cite the wrong record. Do not turn a missing tensor, failed health check or missing energy measurement into a zero.
