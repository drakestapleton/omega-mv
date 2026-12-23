<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega semantic memory

The question is whether two implementations of the same function should share what the system learns about their execution. Repeated bytes, a verified function and a good prediction are three different observations. This host experiment measures each separately.

## Run on Linux AArch64

From the root of a full Omega checkout, run the following commands.

```sh
make semantic-memory-check
make capabilities CAP=semantic-memory
make intelligence-check
```

The first command needs the checked-in seed and three pinned native tools. The [host check](test/check.sh) verifies their SHA-256 digests before use. It runs on the CPU, offline, and writes synthetic files in a new directory under `build/semantic-memory/`. It never reads the user’s history. The last command also checks every catalog link and regenerates the guide in scratch for comparison.

| Default executable | Override with an absolute path |
|---|---|
| `~/.local/bin/omega-inspector` | `OMEGA_INSPECTOR` |
| `~/.local/bin/evidentia_store` | `EVIDENTIA_STORE` |
| `~/.local/bin/evidentia_kernel_v2` | `EVIDENTIA_KERNEL_V2` |

## Follow one example

1. [Fit rows](test/fit.tsv) use eight bytes per observation. The first four bytes identify a typed program, then a tab, session A, a binary outcome and LF. The [evaluation session](test/held.tsv) uses B. The labels are synthetic observations about execution. They are independent of the arithmetic return value. Unknown tags, invalid labels, wrong sessions and wrong lengths fail.
2. [OMKC](../../omega-helix/tools/omkc/omkc.om) mines a dictionary from A. The [codec](codec.om) freezes it for B. The test checks the stock packer byte for byte and has the stock decoder verify both sessions. [Forge](../../train/forge/gb10_runner.om) wraps each OMK01 payload as a raw section of an OMGS01 strand, verifies its digest and recovers the payload. A damaged strand must fail. The verified files are exported as separate little-endian uint16 token streams under the same dictionary.
3. [MEMC](../../train/forge/memc/README.md) turns the decoded A rows into an exact finite function. [OMGC](../../gpu/tile/OMGC.md) packages the emitted Omega source with `--pack-native` and compiles it with `--native`. The test queries every row, repeats a nonsequential lookup and checks rejection of invalid IDs. Recalled rows feed the learner. Only the synthetic table is compiled.
4. The [Graph of Meaning](../../spec/program-identity.md) builds distinct program and body nodes for unsigned eight-bit `x*2`, `x+x` and `x+1`. It certifies a common FUNCTION_ID for the first two and records a counterexample for the third. The learner queries the [reloaded graph](VERIFICATION.md), checks its receipts and derives the sharing map from its function edges. Evidentia checks a related arithmetic theorem. Free text has no such equivalence claim.
5. [Arboris](../../om/arboris_online.om) counts binary outcomes per program and per verified function. [The scorer](measure.om) freezes both predictors before reading B. It uses [Turing Yield](../../src/turing/ty_core_lib.om) for KT probabilities, Q16 log loss, description length and signed gain. Neither predictor updates on B.

The same sessions also exercise a [CPU training path](TRAINING.md). The [vault reader](VAULT.md) recovers A and B independently from one mixed shard, then emits IDs using only A's vocabulary. Forge verifies those streams and Omega LLM decodes each back to the original bytes, trains on A, resumes from a checkpoint and evaluates B. The weights do not enter the graph or the Turing score.

The fixed inputs give ten fit tokens and a 101-byte OMK01 file for 128 input bytes. The 64-byte held session grows to 157 bytes because every shard includes its table. Token count and stored bytes answer different questions.

## Read the result

Both predictors receive the same graph, decoder and code as shared background. Each row has two 32-bit packed edges. The exact predictor pays 192 bits for three rows. The sharing predictor pays 128 bits for two rows plus 24 bits for the three-entry map. Every bit of the difference is accounted for below.

| Frozen predictor | Model bits | Outcome loss in bits | Total bits |
|---|---:|---:|---:|
| Separate programs | 192 | 2.641616 | 194.641616 |
| Verified sharing | 152 | 8.000000 | 160.000000 |

The [expected report](test/expected.tsv) uses integer microbits. Net gain is 34.641616 T over eight observations, or 4.330202 T per observation. Sharing saves 40 model bits and predicts six outcomes worse. The decision is **HOLD**. A nonpositive gain or any protected regression prevents review. Even a positive result without regressions only requests review. No model, service or shared graph is updated.

This is conditional ideal codelength on a small development fixture. It cannot establish realized bitstream gain, energy savings, generalization or better reasoning. The [four-arm Forge run](../../docs/evidence/forge-omg-compare/RECEIPT.md) measured a different representation, learned over canonical program structure. It recorded 5.60x density and 39/40 compilations with zero exact arithmetic witnesses. Its [.omk-1024 grammar](../../docs/evidence/forge-omk-mask-rlvr/RECEIPT.md) does not apply to arbitrary transcript bytes.

## Private archive interface
Use the [vault tools](VAULT.md) to build a new snapshot from an explicit file list, verify the catalog, replay each payload by SHA-256 and export with a selected dictionary. The single-shard commands below handle trusted raw files.


`make semantic-memory-tools` builds `build/semantic-memory/codec`. The commands below write binary output to stdout. Use a trusted local directory and private, fresh output names. Discard partial output on any failure. Verify restored payloads against the original SHA-256 catalog before use. Neither compression nor a digest provides confidentiality.

```sh
umask 077
codec=$PWD/build/semantic-memory/codec
"$codec" pack fit.raw >basis.omk
"$codec" encode basis.omk held.raw >held.omk
"$codec" unpack held.omk >restored.raw
cmp held.raw restored.raw
"$codec" tokens basis.omk held.omk >held.u16
```

Inputs to pack and encode are nonempty regular files of at most 786,432 bytes. Each independent OMK01 file has a 16-byte header, at most 512 ordered pairs, and 10-bit symbols. Each reference must point backward and each expansion is bounded by 1,024 bytes. The reader enforces the exact stream length, padding and output limit. A frozen encoder folds matching suffixes, so it may segment a file differently from mining it again. Export checks every dictionary entry before writing an ID. Keep the exact basis, split, content hashes and record boundaries with exported IDs. Never train across unrelated local symbol IDs.

For an existing private vault run `"$codec" trace 1 >recovered.raw` from the vault directory. A one-based ID selects a 45-byte row of `locations`. It contains a 24-byte space-padded lowercase group name, a ten-digit decimal offset, a ten-digit length and LF. Shards are named `omk/GROUP/00000.omk` onwards. Intermediate shards must span the full 786,432 bytes. Only use this reader with trusted local directories. Group validation cannot protect against untrusted symlinks. Never execute a restored transcript. Keep catalogs, handoffs, token streams, private lookup programs and raw data outside Git. Use reviewed, deduplicated sessions and a train-only basis for any future modeling.

## Provenance and further checks

[Helix OMKC](../../omega-helix/tools/omkc/omkc.om) comes from Omega Helix at `1e1f30018e1070f1d5fc3b8a31bcffb43e96a9ee`. It is licensed under the repository [LICENSE](../../LICENSE) and [NOTICE](../../NOTICE) (prior revisions retain their original license). The integration uses the [shared I/O routines](../lab/common/io.om) and the experiment design from the Unified Intelligence II work at `38fcbbdc84a6344f90e8bec15f501ffd68d75f42`. Source hashes are checked before the build. The existing Arboris unit is licensed under LicenseRef-SRCL-1.3. Generated executables stay local.

The larger historical experiment rejected adoption. On 384 tasks, sharing solved 292, separate credit solved 293 and the fixed policy solved 298. This first host example is independent of that study and of the [TY-2 receipt](../../evidence/TURING_YIELD/ty2_heldout_receipt.txt). Each has a different evaluation population.

The [arithmetic proof](../lab/crystal/compose/arithmetic.evp) is the original source from the same Unified Intelligence II revision. The [verification guide](VERIFICATION.md) separates that proof from the finite graph checks.

Run `make PHYSICS_DIR=/nonexistent PHYSICS_LOCK_CHECK=0 test-turing-yield` to check arithmetic and fixture scores. Use `bash om/meaning/test/run.sh "$PWD/seed/out/omc"` to replay the graph vectors and mutation tests.
