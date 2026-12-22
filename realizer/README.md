<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Realizer (`omega-mv/realizer/`)

**What this unlocks:** Instead of gluing a model, a compiler, an inspector, a proof checker, a physics solver, a memory server, and a separate read-only Astra store together with Markdown skills and JSON-RPC MCP pipes, **Omega Realizer** fuses them into **one pure seeded OM-2 binary, one content-addressed strand medium (`OMRZ01`), one unified Cortex store, and one 5-beat loop (`RECALL -> PROPOSE -> RACE -> ADMIT -> SEAL`).**

Zero Python. Zero C. Zero `gcc`. Zero JSON-RPC or subprocess `execve` between internal organs.

## Architecture: The 5-Beat Loop

1. **`RECALL` (Unified Cortex):** Reads live strands, Spark lessons/sources/atlas/conductor records, and Astra semantic IDs, distinguishing witnesses, proof hashes, and `CXNEUR01` neuron bindings from **one** CRC32C append-only store (`cortex.rzl`). Superseded entries stay auditable but disappear from default recall.
2. **`PROPOSE` (Rung 1+):** Neural `.sp2` strands / models and tiny language strands propose candidate `OMRZ01` strands.
3. **`RACE` (Rung 2+):** Multiple specialized pure-OM-2 lowerers (`scalar`, `@ng` NEON, 0-B-RAM PE JIT) compete per function on real silicon.
4. **`ADMIT` (Single In-Process Gate, Rung 0):** One shared-memory gate checks all five real organs without `execve` or JSON-RPC:
   - Gate 1: **Form & Machine** (`seed/omc/omc.om`)
   - Gate 2: **Safety & Causality** (`omega-inspector` static hazard scan + 672-byte `OMSC01` capsule)
   - Gate 3: **Physics** (`core/physis` 7-base SI units, affine Kelvin guard, valuation barrier, `(W4_passive, W4_active)` witness)
   - Gate 4: **Reality** (`OM4D02` isolated positive + negative-control mutant replay)
   - Gate 5: **Proof** (`evidentia_kernel_v2` `.omev2` replay, `axiom_mask == 0`, root binding)
5. **`SEAL` (Lineage + Learning):** Admitted strands enter immutable `omega-immortal` lineage (`parent_id` + `supersedes_id`) inside the Unified Cortex. Rejected candidates are recorded as `COUNTEREX` records (op `11`) to feed Rung 1 CPU RLVR training.

## Rung Status

| Rung | Scope | Status |
| :--- | :--- | :--- |
| **Rung 0** | Seed Core + Unified Cortex (Spark + Astra merged) + 5-organ in-process `ADMIT` + `SEAL` + `:18080` HTTP parity | **PASS** (live on Spark `:18080`) |
| **Rung 1** | `omega-helix` CPU training + `.sp2` loop (`realizer/rung1/r1_pipeline.om`, `build.sh`, `README.md`) | Implemented (`realizer/rung1/`; see subdir README for verification) |
| **Rung 2** | `omega-turbo` + `@ng` split-class racing lowerers (`realizer/race/`, `build.sh`, `README.md`) | Implemented (`realizer/race/`; see subdir README for verification) |
| **Rung 3** | `omega-engine` universal model loader (35B, 27B, 180B, Inkling-2) + thin outer doorway (`realizer/embed_worker/` provides Tier 2 CPU BERT/BGE encoder refusing with `503`/`MISSING_WEIGHTS` until real weights are supplied) | Partial (`realizer/embed_worker/`; full loader `NOT_RUN`) |
| **Rung 4** | Open language-strand front-end fusion (`realizer/dsl/`, `build.sh`, `README.md`, `realizer/spec/LANG-STRAND.md`) | Implemented (`realizer/dsl/`; see `LANG-STRAND.md` for scope gaps) |

## Build & Verify (Rung 0)

```sh
sh realizer/build.sh
./realizer/build/omega-realizer self-test
```

*Note:* The optional Spark `:18081` Rust/ONNX embedding encoder (`cortex-encoder-rs`) is **not** embedded in `omega-realizer`; Rung 0 runs pure-OM-2 lexical FTS + semantic/witness/hash/`CXNEUR01` recall.
