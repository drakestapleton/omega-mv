<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# From OMK01 records to Omega LLM

Run `make semantic-memory-check` on Linux AArch64. It builds [Omega LLM](../../train/omega-llm/README.md) with its CPU pool, Linux I/O and the upstream `nogpu` and `noserve` stubs. The [training check](test/train.sh) uses only the two public fixtures in this directory. No model download, private archive, service or GPU is needed.

## Keep the dictionary with the data

OMKC assigns IDs 0 through 255 to bytes. Its first pair has ID 256. Each pair contains two earlier IDs. [Omega LLM's tokenizer](../../train/omega-llm/native/bpe.om) can expand the same ordered pairs. The [codec](codec.om) checks the complete OMK01 file, then translates the table using the [OLLMBPE1 contract](../../train/omega-llm/docs/CONTRACT-V1.md).

| Command | Output on stdout |
|---|---|
| `codec vocab TRAIN.omk` | Decimal 256 plus the number of motifs, followed by LF |
| `codec merges TRAIN.omk` | Eight magic bytes, little-endian u64 vocabulary size, little-endian u64 FNV-1a of the pair bytes, then the ordered pairs of little-endian u16 children |
| `codec tokens TRAIN.omk FILE.omk` | Little-endian u16 IDs after verifying both files use the identical ordered table |
| `vault tokens ID TRAIN.omk` | One [verified record](VAULT.md), folded with the supplied table, as little-endian u16 IDs |

The two table commands require 1 to 512 pairs. For a file with no pairs, use decoded bytes and the trainer's V = 256 raw mode. The 10-bit OMK01 storage stream must first be decoded or exported. The length of a vocabulary alone cannot establish its identity. Preserve the exact table and compare decoded bytes against the intended source before accepting IDs. FNV-1a is a format checksum. It cannot authenticate a dictionary.

The example learns 18 pairs from session A alone. Its mock storage archive uses a separate dictionary mined over A and B together. The reader first verifies the archive record and then folds its bytes under A's dictionary. The test passes each ID stream through a Forge raw section, decodes both the exported stream and the original shard IDs with `ollm bpedec`, and compares both results with the corresponding fixture. Re-Pair, suffix folding and Omega LLM's own BPE encoder can segment the same bytes differently. This test requires byte agreement.

## Reproduce the CPU run

The check prints its fresh directory. To repeat the training step in Bash, set `run` to that absolute directory. Run from the checkout root. The following uses only the already verified synthetic streams.

```sh
(
  set -eu
  umask 077
  tools=$PWD/build/semantic-memory
  cd "$run/sessions"
  v=$("$tools/codec" vocab ../fit.checked)
  out=$(mktemp -d replay.XXXXXXXX)
  "$tools/ollm" init "$out/model.ck" "$v" 4 16 2 32 1 1 20261221 2 1000 1
  "$tools/ollm" train "$out/model.ck" fit.checked 2 1
  "$tools/ollm" eval "$out/model.ck" held.checked 8 fit.merges
  cmp "$out/model.ck" direct.ck
)
```

| Observation | Expected result |
|---|---|
| Vocabulary, context and parameter count | 274 IDs, 4 tokens, 6,544 parameters |
| Fit and held-out records | 10 tokens for 128 bytes and 55 tokens for 64 bytes |
| Steps 1 and 2, loss in millionths of a nat per target | 5,642,518 and 5,678,252 |
| Evaluation of eight consecutive windows, 32 target tokens | 5,619,101 millionths of a nat per target and 6,826,651 millionths of a bit per decoded target byte |

The test checks that training changes the checkpoint. A restart after step one must reproduce both the uninterrupted training log and every checkpoint byte. Evaluation must leave the checkpoint unchanged. A missing or corrupt table, odd token length and an ID outside the vocabulary must fail in their respective checks.

This is a compatibility and replay test. Two optimization steps on one synthetic record cannot demonstrate quality, faster convergence or savings on another population. The [Turing comparison](README.md#read-the-result) scores two independent outcome predictors. It does not use the neural loss. The [canonical program experiment](../../docs/evidence/forge-omg-compare/RECEIPT.md) used a different vocabulary and population. Its results cannot be assigned to transcript compression.

Keep generated checkpoints local. The native Omega LLM sources retain their AGPL-3.0-only notices. A private archive needs separate authorization, screening, session grouping and a reviewed split before training.
