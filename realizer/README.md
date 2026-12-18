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
| **Rung 1** | `omega-helix` CPU training + `.sp2` loop wired directly into `PROPOSE -> ADMIT -> SEAL` | `NOT_RUN` |
| **Rung 2** | `omega-turbo` + `@ng` racing lowerers gated by `ADMIT` equivalence | `NOT_RUN` |
| **Rung 3** | `omega-engine` universal model loader (35B, 27B, 180B, Inkling-2) + thin outer doorway | `NOT_RUN` |
| **Rung 4** | Open language-strand front-end fusion (two custom DSLs compiled with zero FFI) | `NOT_RUN` |

## Build & Verify (Rung 0)

```sh
sh realizer/build.sh
./realizer/build/omega-realizer self-test
```

*Note:* The optional Spark `:18081` Rust/ONNX embedding encoder (`cortex-encoder-rs`) is **not** embedded in `omega-realizer`; Rung 0 runs pure-OM-2 lexical FTS + semantic/witness/hash/`CXNEUR01` recall.
