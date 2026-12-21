# Omega capabilities

[Semantic memory](intelligence/semantic-memory/README.md) runs on Linux AArch64 with `make intelligence-check`. Search with `make capabilities CAP=omkc`.

| ID | Implementation | Guide | Scope | Test | Use |
|---|---|---|---|---|---|
| semantic-memory | [Verified semantic memory and Turing comparison](intelligence/semantic-memory/measure.om) | [Guide](intelligence/semantic-memory/README.md) | host PASS | [Check](intelligence/semantic-memory/test/check.sh) | Compare Arboris outcomes per program and per verified function with frozen tables and protected cases. |
| memc | [MEMC exact finite memory through OMGC](train/forge/memc/main.om) | [Guide](train/forge/memc/README.md) | host PASS | [Check](intelligence/semantic-memory/test/check.sh) | Reconstruct all synthetic training rows through an OMGS01 native program and reject invalid IDs. |
| omkc | [Helix OMK01 motifs and Forge trace export](intelligence/semantic-memory/codec.om) | [Guide](intelligence/semantic-memory/README.md) | host PASS | [Check](intelligence/semantic-memory/test/check.sh) | Pack byte shards, freeze a fit dictionary, verify Forge strands and recover exact records. |
