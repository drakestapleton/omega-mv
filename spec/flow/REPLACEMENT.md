<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Flow Blueprints, Bazinga Replication, Omega Studio, and Live Replacement (`OMBP01-BLUEPRINT-V1`, `F11`)

Magic Registry Entry: `OMBP01` / `OMBP01-BLUEPRINT-V1` (`RESERVED` in M0; production blueprint & replacement engine lands in M5).

## 1. Portable `.omflow` Blueprint Package

One semantic source of truth spans handwritten `.om` code, Flow IR (`OMFL01`), Evidentia (`OMEV02`), Bazinga (`OMZA01`), and Omega Studio (`omega-verdant`):

```text
<name>.omflow/
  blueprint.om         # Canonical authored Omega Flow source (SOURCE_ID)
  manifest.tsv         # Signed release manifest binding 7 digests (OMBP01)
  components/          # Pure-OM-2 component units
  graph/               # canonical.ir (OMFL01) + interfaces.tsv
  studio/              # layout.tsv + annotations.tsv (LAYOUT_ID only)
  proofs/              # *.evp + *.omev2 + *.goals + evid.manifest (PROOF_ID)
  tests/               # fixtures/ + controls/
  receipts/            # qualification.tsv
  SHA256SUMS.txt       # Repo/package-root verified digests
```

**Public Blueprint Purity Rule:** A published `.omflow` package MUST NEVER include live runtime state, prompts, activations, KV caches, credentials, personal routing history, device identifiers, or session checkpoints. Any private payload detected during export is rejected fail-closed.

## 2. Lossless `.om` <-> Omega Studio Round-Trip

Omega Studio (`omega-verdant`) hosts the unified visual workspaces (`Home`, `Flow`, `Evolution`, `Loom`, `Mind4D`, `Fleet`, `Artisan`, `Code`, `Evidence`, `Cortex`) and NEVER duplicates Flow's compiler, ownership, or validation rules:
- Dragging a node updates `LAYOUT_ID` only (`SEMANTIC_ID` and `PROOF_ID` stay bit-identical; running factory continues uninterrupted).
- Graph edits emit minimal valid `.om` source diffs preserving comments, formatting, function bodies, and unrelated declarations via a lossless concrete syntax tree (`M5`).
- Complex arbitrary `.om` functions render as opaque typed-port boxes with one-click source jump.
- Live telemetry streams into Omega Studio via an explicit shared-memory event ring (`apps/omega-metabd/profile_ring.om` pattern, replacing forked-child stale globals) using observational `latest` replication so slow or disconnected UI clients NEVER backpressure production belts.

## 3. Bazinga (`OMZA01`) Replication and Compositional Evidentia Proofs

- Bazinga distributes versioned component atoms, verified `OMEV02` proof slabs (preserving the independent pre-admission and post-projection verification boundary of `omega-evidentia/specs/BAZINGA_OMZA01_BRIDGE_SPEC.md`), graph declarations, independently mergeable Studio layouts, and signed blueprint releases.
- Evidentia proofs compose at three levels:
  1. **Level 1 (Component proofs):** Individual splitter, belt, replicator, merger, lift contracts.
  2. **Level 2 (Composition proofs):** Port typing, budget consistency, privacy propagation, reachability, cycle progress.
  3. **Level 3 (Replacement proofs):** External contract preservation and verified state migration across component cutover.

## 4. Eleven-Step Generation-Fenced Live Replacement Lifecycle (`F11`)

`DISCOVER -> VALIDATE -> COMPILE -> VERIFY -> RESERVE -> SHADOW_TEST -> QUIESCE -> MIGRATE_STATE -> ATOMIC_CUTOVER -> OBSERVE -> RETIRE_OLD`

- Every running component carries a monotonic generation (`Generation G -> DRAINING`, `Generation G+1 -> PREPARED -> ACTIVE`).
- A strict commit barrier partitions work (`Item <= N` finishes on `G`; `Item > N` enters `G+1`).
- Any late result from retired generation `G` is rejected fail-closed.
- If validation, shadow testing, or state migration fails before `ATOMIC_CUTOVER`, `Generation G` remains authoritative with zero lost or duplicated items; post-cutover rollback allocates a fresh `Generation G+2` to fence `G+1`.
- Semantic model-weight changes NEVER silently inherit a prior model's KV cache.
