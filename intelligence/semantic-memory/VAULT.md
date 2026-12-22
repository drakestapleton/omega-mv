<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Building and verifying a local OMK01 vault

## Create a new snapshot

Run `make semantic-memory-tools` in the repository on Linux AArch64. [The collector](collect.om) takes an explicit list on standard input. It never enumerates the home directory or interprets file contents. Choose stable, ordinary files and a trusted private parent directory outside Git.

The example below archives only the two synthetic fixtures. It creates a fresh destination, reopens the catalog, audits all groups and checks the first record against its source.

```sh
(
  set -eu
  umask 077
  tools=$PWD/build/semantic-memory
  fixtures=$PWD/intelligence/semantic-memory/test
  work=$(mktemp -d "${TMPDIR:-/tmp}/omega-records.XXXXXXXX")
  printf 'example\t%s\n' "$fixtures/fit.tsv" "$fixtures/held.tsv" >"$work/sources.tsv"
  "$tools/collect" "$work/vault" <"$work/sources.tsv" >"$work/expected"
  cd "$work/vault"
  "$tools/vault" inventory >../actual
  cmp ../expected ../actual
  "$tools/vault" audit 1 1
  "$tools/codec" trace 1 >../first
  cmp "$fixtures/fit.tsv" ../first
  pwd
)
```

For each source, supply a group, a tab, an absolute path and LF. Group names use 1 to 24 lowercase ASCII letters, digits or hyphens. Paths may contain spaces. Each is limited to 4,095 bytes and cannot contain ASCII control characters. Use trusted parent paths. Final symlinks, directories and pipes are refused. The destination must be an absolute path that does not exist. Directories use mode 0700 and files use 0600, subject to the caller's umask.

Keep each group's files together. The first occurrence of a payload owns the bytes. Later copies retain their source paths and reuse that first location, even if the requested group is different. Only a new payload opens a group. A new payload cannot reopen a closed group. Each group starts with a fresh dictionary mined from its first 786,432 bytes or fewer. Subsequent pages use that same dictionary. A file may span multiple pages and an empty file needs no payload. The reader's limits below apply, including ten decimal digits each for the starting offset and record length. Split larger collections into more groups or independent snapshots.

The writer hashes each input, reads unique data again from the same descriptor, and compares its identity, size and modification metadata. It then reopens both indices, decodes the shards and checks the payload hashes before renaming `catalog.pending` to `catalog.tsv` without replacement. Exit 2 indicates usage, 61 indicates rejected input, layout or replay, and 70 indicates a filesystem or input stability problem. Treat **any** nonzero exit as a failed capture. A failure may leave private partial files. Keep the originals and retry in a new directory. This is a file-by-file capture without a system-wide freeze or a guarantee against power loss.

Both hashes are equal for new records because the collector preserves input bytes exactly, including any preexisting compression. It creates the three native inputs below. External database exports, optional SQLite indexes and checksums for the original snapshot remain separate. Paths, IDs, tables, shards and decoded data are sensitive. Compression provides no confidentiality. A successful replay gives no permission to train on private data.

## Read the format

`make semantic-memory-tools` builds `build/semantic-memory/vault` on Linux AArch64. The [semantic memory test](test/vault.sh) uses a synthetic three-group fixture. No private data or database engine is required to build or test this tool.

The verifier opens the files below in the current directory. Use a trusted, read-only snapshot and run it as an ordinary user. Keep all output outside the repository. The tool never executes archived content. It does not check symlinks, establish ownership or attest the original collection.

* `catalog.tsv` has no header. A one-based line number identifies each record. Six tab-separated fields hold group, byte offset, byte count, lowercase SHA-256 of the decoded payload, lowercase SHA-256 of the original input and an opaque source label. The original digest can differ after decompression or export. Only the decoded digest can be verified from this archive. Labels and original digests are checked for syntax.
* `locations` has one matching fixed-width row per catalog line. Each row is a 24-byte group, padded on the right with spaces, two ten-digit decimal fields for offset and byte count, and LF. Group names contain only lowercase ASCII letters, digits and hyphens.
* `omk/GROUP/00000.omk` and subsequent five-digit files hold contiguous 786,432-byte decoded ranges. The last shard must match the group's remaining length exactly. Each shard carries the same ordered dictionary as the first shard in that group. Another group may use a different dictionary.

The first occurrence of a digest owns a contiguous range in its group. Every later occurrence must name the identical group, offset, length and full digest. The verifier uses a bounded lookup table and compares all 32 digest bytes on a candidate hit. It rejects malformed records, gaps, overlaps, inconsistent aliases and trailing index bytes. It accepts empty payloads with the SHA-256 of the empty string. Up to 131,072 catalog rows, 1,024 groups and 8,192 bytes per line excluding LF are supported. A lookup that cannot resolve in 4,096 probes fails.

## Check a snapshot

From the checkout root, set `VAULT` to the absolute path of a trusted private archive. Keep the shell in the repository by using a subshell.

```sh
tool=$PWD/build/semantic-memory/vault
(
  cd "$VAULT" || exit 1
  "$tool" inventory &&
  "$tool" audit 1 1
)
```

`inventory` checks the correspondence between the two metadata files. It prints group, entry, distinct payload, logical byte and distinct byte counts. It does not read the shards.

`audit FIRST COUNT` also verifies the requested group range. Groups are numbered from one in order of first appearance. Each requested group starts with a fresh basis check. The tool decodes shards in order and hashes every distinct payload across the appropriate shard boundaries. A complete replay covers every group once. Use small disjoint ranges for large archives. The sums of the entry, unique and byte columns must equal the inventory. The remaining columns give the shard, stored byte and 10-bit symbol totals. The verifier prints the aggregate only after the entire requested range passes. It never prints names, paths, digests or content.

Verify independent file manifests such as `CORE.sha256` and `SHARDS.sha256` against a trusted copy before using the vault. Compare the listed shards with the actual directory inventory. The native reader follows catalog ranges only. It cannot detect an unrelated extra file or a coordinated replacement of the archive and its local hashes.

## Test a shared dictionary

`vault density FIRST COUNT BASIS.omk` runs the same audit and reports the number of record-local IDs under one frozen vocabulary. It writes no decoded text, IDs, paths or hashes. Select the basis and evaluation groups before comparing results. Do not mine the basis from a mixture of training and evaluation records. Keep related sessions and copies on one side of the split. A group number describes storage ownership, which alone cannot guarantee an independent population.

Use the fresh directory printed by `make semantic-memory-check` as `run` for this example. Its test learns the table from A alone. The storage dictionary is different.

```sh
tool=$PWD/build/semantic-memory/vault
(
  cd "$run/sessions" || exit 1
  "$tool" density 1 1 ../fit.checked
)
```

The two synthetic sessions contain 192 bytes. With vocabulary 274 the command counts 65 IDs, ten in A and 55 in B. Use `vault tokens` for a single session. The aggregate includes A here to check the two exports together. It is not a held-out score.

| Pair of columns | Population |
|---|---|
| `logical_bytes`, `logical_ids` | All paths, with each repeated path contributing its owner's ID count |
| `unique_bytes`, `unique_ids` | Each distinct payload once, including zero-length files |

For a nonempty population the reduction from byte tokens is `1 - unique_ids / unique_bytes`. Add counts before dividing when combining disjoint ranges. The little-endian training export takes two bytes per ID. Use `audit` for actual stored shard bytes and packed tokens. Storage motifs can span several records, while the exporter resets at record and page boundaries. A 256-entry table counts one ID per byte. Matching vocabulary sizes do not imply matching IDs or equal density.

The [test](test/vault.sh) compares the counts against individual binary exports, including an alias, a cross-page file, an empty file and two different dictionaries of equal size. The command validates the basis and every selected group before printing any result. It measures representation size only. It does not train a model, measure quality or assign a Turing gain.

## Recover tokens for one record

`vault tokens ID TRAIN.omk` writes little-endian 16-bit IDs to stdout. Supply a previously checked basis mined only from the intended training split. Treat the basis, exported IDs and their lineage as sensitive material.

The first pass verifies the selected payload and its source dictionary without emitting bytes. The second pass folds only the record's own bytes with the supplied table and verifies the digest again. Folding restarts at a physical shard boundary. This can change the token count without changing the decoded content. The symbol stream is not a slice of a shared archive stream. For example, a motif covering the last byte of one conversation and first byte of another must not be borrowed from storage.

Save to a new private file with `umask 077`. Require exit zero and discard the whole output on failure, including a late I/O error. Bind each output to its exact training basis, original catalog ID, payload digest, session and split. Do not use a mixed archive's incidental first shard as a training basis. Keep aliases and all linked versions of a session on one side of the split. No model training, redaction or split assignment occurs in this command.

The [Omega LLM example](TRAINING.md) shows how to decode these IDs under the same ordered table and verify them before training. It uses synthetic sessions throughout.
