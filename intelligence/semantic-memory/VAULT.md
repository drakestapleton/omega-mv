# Verifying a local OMK01 vault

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

## Recover tokens for one record

`vault tokens ID TRAIN.omk` writes little-endian 16-bit IDs to stdout. Supply a previously checked basis mined only from the intended training split. Treat the basis, exported IDs and their lineage as sensitive material.

The first pass verifies the selected payload and its source dictionary without emitting bytes. The second pass folds only the record's own bytes with the supplied table and verifies the digest again. Folding restarts at a physical shard boundary. This can change the token count without changing the decoded content. The symbol stream is not a slice of a shared archive stream. For example, a motif covering the last byte of one conversation and first byte of another must not be borrowed from storage.

Save to a new private file with `umask 077`. Require exit zero and discard the whole output on failure, including a late I/O error. Bind each output to its exact training basis, original catalog ID, payload digest, session and split. Do not use a mixed archive's incidental first shard as a training basis. Keep aliases and all linked versions of a session on one side of the split. No model training, redaction or split assignment occurs in this command.

The [Omega LLM example](TRAINING.md) shows how to decode these IDs under the same ordered table and verify them before training. It uses synthetic sessions throughout.
