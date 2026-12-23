# Milestone 1A: Frozen `OMEV02` Canonical Spec & Pure-OM-2 Storage Primitives Receipt

- **Repository:** `omega-evidentia` (`main`, post-M0 `2b4737d`)
- **Date:** 2026-12-12
- **Author:** M. Drake Stapleton (`ORCID 0009-0002-6890-7111`)
- **Execution Scope:** `CPU_ONLY` (zero GPU touch; storage/codec/Merkle validation only, **not** logical CIC proof acceptance)
- **Trust Boundary Statement:** `build/evidentia_store` validates binary integrity, DAG acyclicity, canonical encoding, profile/feature masks, and domain-separated SHA-256 Merkle identities (`OMEV02_STORAGE_VALID`). It never claims mathematical proof acceptance. M0 `build/evidentia_kernel` (`0e664d3d...`) rejects `OMEV02` files fail-closed (`rc=74`) until M1B/M1C implement full CIC verification.

## What This Unlocks

`OMEV01` was capped at 65,536 expressions per file and had no content-addressed Merkle identity or multi-logic profile tags. **M1A** freezes the normative `OMEV02` binary slab specification ([OMEV02_MERKLE_DAG_SPEC.md](../../specs/OMEV02_MERKLE_DAG_SPEC.md)) and ships a standalone, zero-recursion Pure Seeded `OM-2` storage engine (`src/evidentia_store.om` -> `build/evidentia_store`) using dynamic `global T *` / `enlarge` arenas and bounded `mapnew`/`mapdrop` + `pread` I/O. It removes the 65K cap (verified live at 100,000 expressions), reclaims mapping slots cleanly past `omc`'s 128-slot `maptab` ceiling (verified live across 200 sequential cycles), and rejects malformed, cyclic, non-canonical, or unsupported slabs fail-closed.

## 1. Compiler, Inspector & Binary Pin

| Artifact | Verification |
|---|---|
| Pinned `omc` | `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` |
| `omega-inspector scan src/evidentia_store.om --strict --json` | `CLEAN`, `rc=0`, `functions=104`, `edges=240`, `call_cycles=0`, `reg_over=0`, `param_over6=0`, `unbounded_while=0` |
| `build/evidentia_store` SHA-256 | `f209d9c747f43122d2755ed6412912874b97248a49c2fbf2272626e6f65af03d` |
| `src/evidentia_kernel.om` (M0) | Unchanged (`build/evidentia_kernel` SHA-256 `0e664d3d3f6fd46e84827787ae446e7ca0c2f436aebf121c8f967574a6057cc8`); rejects `id_prop.omev2` with `rc=74` |

## 2. Golden Byte-Level Fixtures (`data/omev02_fixtures/`)

All 4 fixtures pass bit-exact `emit-fixture`, `inspect` (`mapnew`), `inspect --force-pread` (`pread`), and `roundtrip` diff:

| Fixture | Bytes | File SHA-256 | Canonical `slab_merkle_root` |
|---|---:|---|---|
| `data/omev02_fixtures/id_prop.omev2` | `520` | `035246f198046682ec6072bc1e30cf8a790f678c198845af6e4efb375caf1f14` | `9c796cfa770b88495e4c3455f64e8eb125c8345f86a46a777f19de091b1b4e21` |
| `data/omev02_fixtures/poly_const.omev2` | `808` | `94ee768a055f2d3a8fd10eb8c4bb25b995b739c3319fa5d4444229d491ecdf02` | `d366079023e8e0eb6b32214cf14bb2b54a59b0212a84017fe7b0a80855c18e60` |
| `data/omev02_fixtures/nat_bigint.omev2` | `784` | `74a5312d3e2c036a031e6daf4b8f85b19f1ff278031a2ff868e3b884930b9b75` | `4a3799fddf53552ea6583e320add2ef8176c581137b16175ea843d043a40c28b` |
| `data/omev02_fixtures/import_chain.omev2` | `664` | `df8fbc32aaed0ecb3b1d10c6e0586270c90125297c2213cc566973abbb7dc267` | `47966a02730d6a9f2f44a6f5b1e1b43abb5d5a30523de7ff87e170a00c7bcd6f` |

## 3. Scaling, Mapping-Slot Reclamation & Adversarial Negative Controls

- **Stage 1 (`selftest`):** `4/4` golden fixtures round-trip identically via both `mapnew` and `--force-pread`.
- **Stage 2 (`100,000`-expression dynamic arena):** `PASS bytes=2400304` (encodes, decodes, and verifies all 100,000 Merkle hashes + `payload_sha256` + `slab_merkle_root` using `global T *` / `enlarge`, surpassing `OMEV01`'s 65,536 limit).
- **Stage 3 (`200` sequential `mapnew`/`mapread`/`mapdrop` cycles):** `PASS mapnew_ok=200 pread_fallback=0` (proves `mapdrop` cleanly reclaims slots past `omc`'s 128-slot `maptab` ceiling, with `--force-pread` fallback independently verified).
- **Stage 4 (11/11 adversarial CLI negative controls):**
  - `--neg-corrupt-magic`: `rc=74` (`MALFORMED_INPUT`)
  - `--neg-truncated`: `rc=74` (`MALFORMED_INPUT`)
  - `--neg-bad-sha256`: `rc=74` (`MALFORMED_INPUT`)
  - `--neg-bad-merkle`: `rc=74` (`MALFORMED_INPUT`)
  - `--neg-expr-cycle`: `rc=74` (`MALFORMED_INPUT`)
  - `--neg-oob-ref`: `rc=74` (`MALFORMED_INPUT`)
  - `--neg-noncanon-nat`: `rc=74` (`MALFORMED_INPUT`)
  - `--neg-nonzero-pad`: `rc=74` (`MALFORMED_INPUT`)
  - `--neg-overflow-len`: `rc=74` (`MALFORMED_INPUT`)
  - `--neg-unsupported-profile`: `rc=85` (`REJECT_UNSUPPORTED`)
  - `--neg-unsupported-feature`: `rc=85` (`REJECT_UNSUPPORTED`)

## 4. Reproducible Verification Commands

```sh
# 1. Zero-Lean standalone verification (command -v lean absent from PATH)
env PATH=/usr/bin:/bin bash scripts/gate_all.sh --no-lean --skip-gpu

# 2. Full CPU + Lean dual-check + M1A OMEV02 storage + receipt linter + SHA256SUMS
bash scripts/gate_all.sh --skip-gpu
```
