# Lean Retirement (`LEAN_SEVERANCE`) Readiness Audit

- **Repository:** `omega-evidentia` (v1.0.0)
- **Date:** 2026-12-13
- **Author:** M. Drake Stapleton (`ORCID 0009-0002-6890-7111`)
- **Overall Ecosystem `LEAN_SEVERANCE` Verdict:** **`SCOPED_PASS_EVIDENTIA_AND_CURE_V2 (NOT_GLOBAL_RETIREMENT)`**
- **Lean 4 Audit Metadata:** `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Quot.sound]`, `broken-model negative controls: 14 refuted` (Evidentia core `OmegaEvidentiaCore.lean` 17/17 theorems) + `7 refuted` (`OmegaBioV2Dual.lean` 15/15 theorems + `--neg-flip-ge-gt` `rc=81`).

## What This Unlocks

Instead of guessing whether Omega can safely operate without Lean 4, this audit tests retirement mechanically and states the exact boundary with zero hype. **Omega Evidentia v1.0.0** now reproduces 100% of its native `OMEV01` deductive proofs, 11 kernel negative controls, 3-axis empirical certificates, append-only soundness re-validation ledger, `OSC1IR` canonicalization, and live 48-SM Blackwell GB10 silicon gates with **zero Lean binary installed or accessible** (`PATH=/usr/bin:/bin`, `command -v lean` absent). At the same time, this audit explicitly inventories the remaining legacy `.lean` proof corpora across other AIEN repositories that have not yet been migrated to `.espec` / `OMEV01`, preventing any premature global removal of Lean before those repositories finish migration.

## 1. No-Lean Release Reproduction Proof (Executed Live)

- **Command Executed:**
  ```sh
  env PATH=/usr/bin:/bin bash scripts/gate_all.sh --no-lean --skip-sums
  ```
- **Environment Proof:** `PASS [no_lean_absent]: command -v lean is ABSENT from PATH (zero Lean installed/accessible)`.
- **Observed Results (Zero Lean Invoked):**
  - `omega-inspector scan --strict --json`: `7/7` Pure-OM-2 source files `CLEAN` (`rc=0`, `call_cycles=0`, `reg_over=0`, `param_over6=0`).
  - `build/omega_proof_kernel_su3` (promoted SU(3) baseline): `PASS` (`rc=0`, 8/8 CIC theorems).
  - `build/evidentia_kernel --selftest`: `PASS` (`rc=0`, SU(3) 8/8 + general strictly-positive inductives + Farkas + default-zero transitive axiom audit + 10/10 internal controls).
  - All 11 CLI kernel negative controls (`--neg-sorry` `rc=71` through `--neg-capacity` `rc=80`, including non-strictly-positive inductive `rc=78` and invalid large-elim `rc=79`): `11/11 PASS`.
  - `build/evidentia_frontend emit specs/core_theorems.espec`: bit-exact `data/core_theorems.omev` (`23,512` bytes) and `proofs/OmegaEvidentiaCore.lean` (`3,552` bytes).
  - `build/evidentia_kernel --verify data/core_theorems.omev`: `PASS` (`17/17` theorems, `used_axioms=NONE`, bit-exact manifest).
  - `build/evidentia_frontend verify-dual ... --no-lean`: `EVIDENTIA_VERIFIED_ONLY defs=2 thms=17 kernel_rc=0 lean_checked=0` (honestly refuses to emit `DUAL_VERIFIED` when Lean is absent).
  - `build/evidentia_frontend --neg-flip-ge-gt specs/core_theorems.espec --no-lean`: `rc=81` (semantic AST drift caught without Lean).
  - `build/evidentia_cert`: `self-test` `PASS` + `6/6` adversarial rejections (`rc=71, 72, 73, 74, 75, 77`).
  - `build/evidentia_reval`: `audit-ledger data/evidentia_ledger.tsv` `PASS` (13 hash-chained rows) + `--neg-history-tamper` `rc=76` + live re-validation `self-test` (`REVALIDATED_PASS` + `REVOKED_INVALID` + `REVOKED_DEPENDENCY`).
  - `build/evidentia_interval_core`: `38/38` checks `PASS` + `--neg-divzero` `rc=64` + `--neg-interval-cross` `rc=65` + `OSC1IR` canonical SHA-256 `1c78e56e1c0c1f2aeb049220fa7882ec3a6532837c92ae04dc0a43700322177e`.
  - Live 48-SM Blackwell GB10 (`MICROKERNEL_SASS_PASS`, `payload_bytes=4194304` + `397312`, `workload_kind=sm121_q28_interval_and_hill_flux_contraction_and_search`, `NVIDIA_MODS=0`, `XID_DELTA=0`, `SMMU_FAULT_DELTA=0`): `393,216/393,216` interval outputs `0`-diff + `--neg-bitflip` `rc=72` + `1,048,576` GPU search witnesses (`3.65B` cands/sec) + `16/16` materialized `OMEV01` files (`48/48` theorems, `0` axioms) verified by `build/evidentia_kernel` + `--neg-poison-gpu` `rc=82`.
  - Final Gate Verdict: `OMEGA_EVIDENTIA_GATE_ALL_PASS (NO_LEAN_REPRO=1)`.

## 2. Criterion-by-Criterion `LEAN_SEVERANCE` Audit Across the Live Stack

| Scope / Repository | Current `.lean` Files | Native `OMEV01` / `.espec` Status | Dual-Check Parity Status | No-Lean Reproduction Status | Honest Retirement Status |
|---|---:|---|---|---|---|
| **`omega-evidentia` Core** (`specs/core_theorems.espec`) | `1` (mechanically generated `OmegaEvidentiaCore.lean`) | `17/17` theorems checked by `build/evidentia_kernel` (`used_axioms=NONE`) | `DUAL_VERIFIED` (`lean_checked=1`, `0 sorry`, `0 native_decide`, `17/17` `#print axioms`) | **`PASS`** (`PATH=/usr/bin:/bin`, `command -v lean` absent) | **`READY_NO_LEAN_STANDALONE`** (Lean optional dual-check only) |
| **Promoted SU(3) Proof Kernel Baseline** (`src/omega_proof_kernel_su3.om` -> `evidentia_kernel` Stage 0) | `0` required | `8/8` SU(3) CIC theorems checked natively in `OMEV01` (`used_axioms=NONE`) | Provenance preserved from `omega-principia` `a786cd49` | **`PASS`** (`PATH=/usr/bin:/bin`) | **`READY_NO_LEAN_STANDALONE`** |
| **Accelerated Cure v2 Core Contracts** (`omega-bio/specs/accelerated_cure_v2.espec`) | `1` (mechanically generated `OmegaBioV2Dual.lean`) | `15/15` theorems checked by `build/evidentia_kernel` (`used_axioms=NONE`) | `DUAL_VERIFIED` (`lean_checked=1`, `0 sorry`, `0 native_decide`, `15/15` `#print axioms`, `--neg-flip-ge-gt` `rc=81`) | **`PASS`** (`verify-dual --no-lean` -> `EVIDENTIA_VERIFIED_ONLY`) | **`READY_NO_LEAN_STANDALONE`** (Lean optional dual-check only) |
| **Accelerated Cure v1 Escape Proof** (`omega-bio/proofs/OmegaBioEscape.lean`) | `1` (hand-authored v1 Lean 4 file, `17` theorems) | Not yet ported to `.espec` / `OMEV01` | v1 Lean-only (`0 sorry`, `0 native_decide`, `17/17` `#print axioms`) | `NOT_RUN` (still checked by Lean in `omega-bio` Gate 4) | **`RETAIN_LEAN_UNTIL_MIGRATED`** |
| **`omega-whole-stack-proofs`** | `15` `.lean` files | Not yet ported to `.espec` / `OMEV01` | Lean 4 only | `NOT_RUN` | **`RETAIN_LEAN_UNTIL_MIGRATED`** |
| **`yang-gb10`** | `38` `.lean` files (Mathlib-linked mass-gap proofs) | Not yet ported to `.espec` / `OMEV01` (requires Mathlib-grade real/measure library) | Lean 4 + Mathlib only | `NOT_RUN` | **`RETAIN_LEAN_UNTIL_MIGRATED`** |
| **`omega-principia`** | `960` `.lean` files + `discovery-fulfill` Zenodo Stage 5 gate | `omega-evidentia` pinned as versioned external checker (zero kernel fork); legacy papers remain Lean-checked | Lean 4 required by current Zenodo collider pipeline | `NOT_RUN` | **`RETAIN_LEAN_UNTIL_MIGRATED`** |

## 3. Honest Governance Policy (Post-v1.0.0)

1. **Inside `omega-evidentia` and `accelerated-cure` v2:** Lean 4 is **no longer a mandatory build or runtime dependency**. Every theorem in `core_theorems.espec` (17 theorems), SU(3) Stage 0 (8 theorems), `accelerated_cure_v2.espec` (15 theorems), and GB10 search output (`48` theorems across 16 `OMEV01` proofs) is independently verifiable in Pure Seeded OM-2 with zero Lean installed. Lean 4 remains an **optional secondary cross-checker** that unlocks the `DUAL_VERIFIED` axis tag when live Lean checking (`lean_checked=1`) and 3-way semantic AST parity both pass.
2. **Across the wider AIEN ecosystem (`omega-principia`, `yang-gb10`, `omega-whole-stack-proofs`, `omega-bio` v1):** Do **NOT** uninstall `~/.elan/bin/lean` or claim global Lean retirement until those 1,014 remaining `.lean` files (especially Mathlib-backed lattice gauge theory proofs in `yang-gb10` and Principia's 960 paper proofs) have verified `.espec` / `OMEV01` replacements passing dual-check parity.
