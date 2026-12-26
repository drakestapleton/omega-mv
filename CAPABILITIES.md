<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega capabilities

[Semantic memory](intelligence/semantic-memory/README.md) runs on Linux AArch64 with `make intelligence-check`. Search with `make capabilities CAP=omkc`.

| ID | Implementation | Guide | Scope | Test | Use |
|---|---|---|---|---|---|
| semantic-memory | [Verified semantic memory and Turing comparison](intelligence/semantic-memory/measure.om) | [Guide](intelligence/semantic-memory/README.md) | host PASS | [Check](intelligence/semantic-memory/test/check.sh) | Compare Arboris outcomes per program and per verified function with frozen tables and protected cases. |
| semantic-replay | [Evidentia and Graph of Meaning replay](intelligence/semantic-memory/observe.evp) | [Guide](intelligence/semantic-memory/VERIFICATION.md) | host PASS | [Check](intelligence/semantic-memory/test/proof.sh) | Recover a zero-axiom OMEV02 theorem and a finite graph through OMK01 and Forge and refuse a false statement or substituted artifact. |
| memc | [MEMC exact finite memory through OMGC](train/forge/memc/main.om) | [Guide](train/forge/memc/README.md) | host PASS | [Check](intelligence/semantic-memory/test/check.sh) | Reconstruct all synthetic training rows through an OMGS01 native program and reject invalid IDs. |
| omkc-ollm | [Omega LLM training from OMK01 record IDs](intelligence/semantic-memory/codec.om) | [Guide](intelligence/semantic-memory/TRAINING.md) | host PASS | [Check](intelligence/semantic-memory/test/train.sh) | Check exact decoding, train and resume a tiny CPU model on synthetic records and score a separate session. |
| omkc | [Helix OMK01 motifs and Forge trace export](intelligence/semantic-memory/codec.om) | [Guide](intelligence/semantic-memory/README.md) | host PASS | [Check](intelligence/semantic-memory/test/check.sh) | Pack byte shards, freeze a fit dictionary, verify Forge strands and recover exact records. |
| trace-vault | [OMK01 archive verification and record export](intelligence/semantic-memory/vault.om) | [Guide](intelligence/semantic-memory/VAULT.md) | host PASS | [Check](intelligence/semantic-memory/test/vault.sh) | Check indexed aliases and decoded SHA-256 across shard boundaries before exporting record-local IDs with a frozen dictionary. |
| trace-collect | [OMK01 snapshot creation from selected files](intelligence/semantic-memory/collect.om) | [Guide](intelligence/semantic-memory/VAULT.md) | host PASS | [Check](intelligence/semantic-memory/test/collect.sh) | Deduplicate by payload, retain source paths and replay the new shards before publishing the catalog. |
| trace-density | [Record density under a frozen motif vocabulary](intelligence/semantic-memory/vault.om) | [Guide](intelligence/semantic-memory/VAULT.md) | host PASS | [Check](intelligence/semantic-memory/test/vault.sh) | Compare byte and token counts with and without aliases after checking each selected payload. |
| license | [First-party MIT license and notice](si/harness/om/law_gate.om) | [Guide](NOTICE) | host PASS | [Check](si/harness/tools/test_stage3.sh) | Check the canonical license text and identifier and keep third-party terms separate. |
| release-hardware | [Native release requirements](si/release/release_gate.om) | [Guide](si/release/README.md) | publication NOT_RUN | [Check](si/release/test_release_gate.sh) | Check that Linux ARM64, Apple Silicon macOS, Linux x86-64 and NVIDIA GPU all passed on the same build and pipeline. |
