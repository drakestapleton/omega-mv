<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# OM-2 Mathematical Independence: 9-Axis Migration Inventory (M2)

Status: `M2_HONEST_MIGRATION_INVENTORY` (dated 2026-12-13 snapshot; see `docs/evidence/om3-m3..m8/`, `docs/evidence/om4-m5..m9/`, and `docs/evidence/omc-uni-m1..m6-20261218/` for subsequent milestones and live Rung-6 `omc` pin `7b9a7240...`)
Date: 2026-12-13
Canonical Repository: `omega-mv` (read-only integration with unforked `omega-evidentia` at `7a69d1e8a1a80deb6d86009e2df32048809ce78e`)
License: `Apache-2.0 WITH LLVM-exception` (see `LICENSE` and `NOTICE`)

## What This Unlocks

This inventory draws an honest engineering line between what Pure Seeded OM-2 can author, elaborate, check, and independently replay today with zero Lean in the pipeline versus what still relies on Lean 4 / Mathlib or remains planned for future milestones. Separating all nine axes prevents overclaiming and gives a crisp roadmap for shrinking external formal-tool dependencies without weakening soundness.

## Scope Honesty Statement

**Replaying exported Lean objects does NOT claim replacement of Lean 4 or Mathlib.**

Specifically:
- `evidentia_kernel_v2` (`OMEV02`, read-only unforked `omega-evidentia`) independently replays exported Lean 4.32.0 / 4.33.1 dependent-type-theory proof closures (`id_prop`, `nat_add_comm_v4331`, Yang-Mills `SU3FoldedGrid`) with zero Lean installed at replay time. That proves **independent checking and replay**, NOT independent authoring of Mathlib-scale dependent types.
- `seed/ng/om2/tactic_core.om` + `seed/ng/om2/author_proof.om` + unforked `evidentia_frontend` + `evidentia_kernel` (`OMEV01`) demonstrate **true zero-Lean native authoring, tactic checking, binary proof-term generation, and independent zero-axiom kernel replay** for a concrete 18-theorem fragment (propositional CIC, exhaustive Boolean case splits, closed arithmetic, and linear-integer Farkas certificates over 4-channel Witness conservation, uncertainty monotonicity, 8-bit `ObserverMask` separation, and Farkas obstructions).
- General dependent-type elaboration, nonlinear algebraic tactics, custom inductive datatype authoring in native OM-2, and a Mathlib-equivalent reusable library are **NOT** implemented in M2 and are labeled honestly below.

---

## 9-Axis Migration Inventory

| # | Axis | Honest Status | Concrete Evidence Today | Explicit Limitations & Next Target |
|---:|---|---|---|---|
| **1** | **Proof checking** | `INDEPENDENTLY_REPLAYED` | Unforked Pure-OM-2 `evidentia_kernel` (`OMEV01`, `used_axioms=NONE`) verifies 18/18 newly authored native Witness theorems (`rc=0`) and refuses broken theorems (`rc=76`), missing hypotheses (`rc=76`), and 1-bit slab tampers (`rc=74`). Unforked `evidentia_kernel_v2` (`OMEV02`) passes `36/36` adversarial controls and verifies `id_prop` (`1/1`) and `nat_add_comm_v4331` (`52/52`). | `OMEV01` covers propositional CIC, Bool, Nat/Int closed equality, and linear Int Farkas; `OMEV02` checks exported DTT closures up to Lean 4.33.1 format. |
| **2** | **Proof-term generation** | `EXERCISED` | Pure-OM-2 `seed/ng/om2/author_proof.om` + unforked `evidentia_frontend emit` compile 5 definitions and 18 newly authored Witness theorems directly into a 32,600-byte `OMEV01` binary proof artifact (`docs/evidence/om3-m2/native_witness_theorems.omev`) with zero Lean invoked. | Direct Pure-OM-2 emission of full `OMEV02` Merkle-DAG slabs for arbitrary custom inductives and nonlinear algebra is `NOT_RUN` (planned for M3/M4). |
| **3** | **Mathematical authoring** | `EXERCISED` (fragment) / `PROPOSED_DOCTRINE` (general DTT) | `seed/ng/om2/author_proof.om` authors 18 nontrivial 4-channel Witness, uncertainty enclosure, 8-bit `ObserverMask`, and Farkas obstruction theorems 100% natively in Pure OM-2 (`docs/evidence/om3-m2/native_witness_theorems.espec`). | Authoring nonlinear multiplication, custom inductives (`W4`, `Orient`), and real/analytic theorems natively without Lean remains `PROPOSED_DOCTRINE`. |
| **4** | **Elaborators** | `IMPLEMENTED` (linear/Bool/Prop `.espec`) / `PROPOSED_DOCTRINE` (full DTT) | Unforked Pure-OM-2 `evidentia_frontend` parses `.espec`, unfolds pure `def` bodies, normalizes strict operators (`>=` vs `>`, `<=` vs `<`), and lowers to `OMEV01` terms without Lean. | Implicit argument synthesis, typeclass resolution, and dependent pattern-matching elaboration remain `PROPOSED_DOCTRINE`. |
| **5** | **Tactics** | `IMPLEMENTED` (core fragment) / `PROPOSED_DOCTRINE` (general) | Pure-OM-2 `seed/ng/om2/tactic_core.om` verifies propositional schemas (`cic_id`, `cic_comp`, `and_intro`), exhaustive Boolean case splits (`bool_cases`), and exact linear Farkas multiplier certificates (positive + broken-theorem and missing-hypothesis negative controls). | Nonlinear `ring`/`nlinarith`, induction automation, and congruence closure tactics remain `PROPOSED_DOCTRINE`. |
| **6** | **Definitions** | `EXERCISED` (first-order pure `def`) / `PROPOSED_DOCTRINE` (inductives) | `author_proof.om` authors 5 reusable pure first-order definitions (`w4Total`, `w4Exact`, `w4Live`, `w4Net`, `obs8SignSafe`) unfolded identically into `OMEV01`. | Recursive/inductive native definitions (beyond built-in `Bool`/`Nat`/`Int`) are `NOT_RUN` in native `.espec`. |
| **7** | **Reusable mathematical libraries** | `PROPOSED_DOCTRINE` (`NOT_RUN` for Mathlib parity) | Small self-contained Witness/Observer/Farkas library fragment (`5` defs, `18` theorems) in `docs/evidence/om3-m2/native_witness_theorems.espec`. | No Mathlib-scale reusable library exists in Pure OM-2 today; Lean 4.36.0 remains the independent comparison oracle (`proofs/om3_om4/Om2NativeIndependence.lean`). |
| **8** | **Independent replay** | `INDEPENDENTLY_REPLAYED` | Both `evidentia_kernel --verify` (`OMEV01`, `used_axioms=NONE`) and `evidentia_kernel_v2 --verify-v2` (`OMEV02`) replay proof artifacts in standalone Pure-OM-2 static ELF binaries with zero Lean installed. | Replaying Lean 4.36.0 files through `lean4export` v3.1.0 (which targets Lean 4.33.1) is `NOT_RUN` until exporter version alignment. |
| **9** | **Full toolchain reproduction** | `IMPLEMENTED` (frozen OM-1/OM-2 seed) / `NOT_RUN` (full OM-3/OM-4 stack) | Frozen `seed/out/omc` (`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`) deterministically compiles `tactic_core.om`, `author_proof.om`, `witness.om`, `rns_bigint.om`, and `m0_falsify.om` on Linux AArch64; `tests/om3/gate_m2.sh` reproduces the entire M2 chain end-to-end. | End-to-end self-hosted OM-3 compiler and OM-4 capability reconstruction reproduction is `NOT_RUN` (M3..M9 targets). |

---

## Independent Oracle & Hardware Scope Note

- **Lean 4.36.0 Comparison Oracle (`EXERCISED`):** `proofs/om3_om4/Om2NativeIndependence.lean` proves `24/24` theorems (`18` verbatim mirrors of `Om2NativeWitness` + `6` `broken_model_controls` refuted: `neg_ctrl_live_le_exact_missing_ra_nonneg`, `neg_ctrl_enclosure_width_missing_r_nonneg`, `neg_ctrl_obs8_or_gate_leaks_uncert`, `neg_ctrl_obs8_obsB_not_certified_pos`, `neg_ctrl_farkas_feasible_rns_not_infeas`, `neg_ctrl_pack32_max_valid_not_infeas`; `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Quot.sound]`, `4/24` zero-axiom; exact capture in `docs/evidence/om3-m2/lean4_axioms.txt`). Lean is strictly a comparison oracle, NOT part of the native OM-2 authoring or `evidentia_kernel` checking path.
- **GPU Silicon Execution (`NOT_RUN`):** `verdict: NOT_RUN` (`CPU_ONLY`, `XID_DELTA=0`). Milestone 2 is strictly CPU-side Pure Seeded OM-2 proof authoring, tactic verification, and kernel replay.
