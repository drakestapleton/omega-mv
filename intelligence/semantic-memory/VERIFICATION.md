<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# What the graph and the kernel verify

`make semantic-memory-check` runs both checks locally. A verified storage envelope only establishes which bytes came back. The meaning graph and Evidentia each check their own claims after recovery.

## Program identity

[measure.om](measure.om) constructs three unsigned eight-bit programs with the [Graph of Meaning](../../om/meaning/meaning.om). Every program has its own body and program ID. The graph records a canonical equivalence receipt and an exhaustive receipt for multiplication by two and self-addition. It records an inequality witness for multiplication by two and increment. Input zero alone distinguishes that pair.

Serialization can renumber nodes. The reader locates each body again by its ID, checks the graph's node IDs, receipts and edges, follows the function link, and compares the linked FUNCTION_ID with a fresh canonical calculation. It checks all 256 results per body against a masked shift or increment, including overflow. Only then does it group the first two programs for the Arboris predictor. A shared function ID says what the programs compute. It leaves their execution outcomes free to differ.

In the [host test](test/check.sh), the first measurement writes the canonical graph on descriptor 4. OMKC packs it and Forge carries it as a raw strand section. The replay takes the recovered graph on descriptor 4, verifies it against the expected graph for this experiment and scores the same observations. Short input, trailing bytes and substitutions must fail. The loader also rejects a damaged domain tag. The tool accepts just this fixed three-program protocol.

To replay the test, set `run` to the absolute directory printed by the check and run from the checkout root.

```sh
(
  set -eu
  measure=$PWD/build/semantic-memory/measure
  cd "$run"
  report=$(mktemp replay.XXXXXXXX)
  "$measure" replay <recalled 3<held.tsv 4<graph.restored >"$report"
  cmp result "$report"
  cat "$report"
)
```

## Arithmetic and proof identity

The [proof check](test/proof.sh) reuses the pinned [word arithmetic foundation](../../proofs/word_replay/m3_word_replay.evp) and [Message.twice](../lab/crystal/compose/arithmetic.evp). The new [SemanticMemory.observeTwice](observe.evp) theorem states that for all natural numbers `x` and any function `f` from naturals to naturals, `f(x * 2) = f(x + x)`. Applying the same projection to both results preserves the equality. The finite evaluator, serialization, compiler and Turing model are outside the proof.

Evidentia Store authors a 16-declaration OMEV02 object. The test round-trips that object through OMKC and Forge, compares the recovered bytes and replays them with `evidentia_kernel_v2 --verify-v2`, `--no-axioms` and the required root `3269e4ad8340a3a7043bce4ad89dbe7559bfd154dc343333f240eac9ed596d8c`. It checks the kernel's zero axiom mask. Only the textual sources belong in the new project. Generated proof objects and logs stay in the run's `proof/` directory.

One control replaces self-addition in the conclusion with increment while keeping the proof. Both transport layers preserve the false statement and its attempted proof. The kernel must reject it with code 76 even without a required root. The other control supplies the original 15-declaration root for the valid extended theorem. That mismatch must return 74.

## Storage observed on the fixture

| Artifact | Raw bytes | OMK01 bytes including table | OMGS01 bytes including raw section |
|---|---:|---:|---:|
| Canonical graph | 1,943 | 1,859 | 1,939 |
| Extended OMEV02 object | 14,372 | 17,982 | 18,062 |

The proof expands. A storage decision needs actual sizes including the table and envelope. Both artifacts are common to the two [Turing predictors](README.md#read-the-result), so their byte sizes cancel in that conditional comparison. None of these checks establish semantic identity of natural-language transcripts.
