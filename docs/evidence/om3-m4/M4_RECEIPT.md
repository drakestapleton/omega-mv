# M4 Qualification Receipt: Discrete Exterior Witness Calculus (Case 270 & General 6D Identities)

Date: 2026-12-13
Repository: `omega-mv` (canonical home; frozen `seed/out/omc` C1/C2/C3 preserved byte-identically; Cortex bare repo `b93c91d7` cross-checked strictly read-only)
License: `Apache-2.0 WITH LLVM-exception` (`LICENSE` SHA-256 `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2`)
Effect: `100% (8 of 8 M4 gate checks PASS: all 11 Case 270 numbers reproduced natively in Pure Seeded OM-2, general 6D Boolean identities verified across 8 truth tables and proved universally in Lean 4.36.0 12/12)`

## What This Unlocks

Milestone 4 implements native 6-cube Discrete Exterior Witness Calculus (`dec_witness.om`) in Pure Seeded OM-2 and proves the exact universal 6D Boolean field identities behind Case 270 (`endpoint_P = endpoint_N = 15 * popcount(F)` and `2 * simplified_edge_P = 5 * boundary_edges`). Compiler-selected observer reductions let OM-3 collapse exact-gradient circulation to `0` under `NET`-only observation while preserving all `360` endpoint opposing pairs, `100` simplified-edge opposing pairs, and ordered 240-face lineage whenever higher observers are active, and fail closed (`rc=76`) when non-exact edge measurements introduce genuine nonzero circulation.

**Epistemic Honesty Note:** Zero signed circulation of an exact scalar gradient (`d^2 = 0`) is a topological identity of gradient 1-forms, NOT proof of neural independence or absence of interference. Case 270 has `0` nonzero signed circulations yet carries `360` live endpoint opposing pairs (`142` opposing faces) and `100` live simplified-edge opposing pairs (`100` opposing faces).

## Verification Summary

- **Pinned Compiler & Cortex Read-Only Cross-Check (`MEASURED`):** `seed/out/omc` SHA-256 `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` untouched; `0` forbidden `.c`, `.h`, or `.py` files in `seed/ng/om3/`; Cortex `HEAD:evidence/lattice/rules/case270.tsv` confirmed Case 270 truth-table mask `00aa00aaaaaaaaaa` (`F = i AND NOT (j AND k)`).
- **Static Hazard Scan (`MEASURED`):** `omega-inspector scan --strict --json seed/ng/om3/dec_witness.om`: `rc=0`, `verdict="CLEAN"`, `functions=25`, `edges=37`, `max_regs=16`, `reg_over=0`, `decl_after_fn=0`, `nested_new=0`, `unbounded_while=0`, `call_cycles=0`, `err16_syntax=0`.
- **Pure Seeded OM-2 Execution (`MEASURED`):**
  - `--selftest` (`rc=0`): `DEC_WITNESS_PASS case270=0x00aa00aaaaaaaaaa v=64 e=192 f=240 pos=24 bnd=40 nz_lap=56 nz_circ=0 opp_ep=142 opp_ed=100 ep_p=360 ep_n=360 ed_p=100 ed_n=100 general_6d=8/8 stokes=OK`.
  - Observer reductions: `--reduce signed` (`value=0`), `--reduce endpoint` (`endpoint_p=360 endpoint_n=360`), `--reduce edge` (`edge_p=100 edge_n=100`), `--reduce lineage` (`faces=240 ep_p=360 ed_p=100 lineage_fnv64=0xe708901e49ce26e1`).
  - `OM3C01` certificate: `--emit-cert` (`96` B, `fnv64=0x9cec2009298c4757`), `--verify-cert` (`rc=0`), 1-bit tamper refused (`rc=61`).
  - Negative controls: `--neg-nonexact-flow` (`nonzero_circ_faces=5`, `rc=76`), `--neg-bitflip-case270` (`flipped_ep_p=375 expected=360`, `rc=75`).
- **Lean 4.36.0 Formal Proofs (`PROVED_IDEAL_ALGEBRA`):** `timeout --kill-after=10s 120s lean -DwarningAsError=true proofs/om3_om4/Case270Calculus.lean` exited `0`, `12/12` theorems (`7` core/general/Case 270 theorems + `5` broken-model negative controls), `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Classical.choice, Quot.sound]` (`2/12` zero-axiom, `12/12` `#print axioms` captured in `docs/evidence/om3-m4/lean4_axioms.txt`), `broken_model_controls` refuted (`5/5`): `neg_ctrl_nonexact_edge_flow_nonzero_circulation`, `neg_ctrl_case270_bitflip_breaks_360`, `neg_ctrl_zero_signed_circ_does_not_imply_zero_tension`, `neg_ctrl_wrong_endpoint_coeff_14_refuted`, `neg_ctrl_lineage_observer_forbids_signed_zero_fold`.
- **GPU Silicon Execution (`NOT_RUN`):** `verdict: NOT_RUN` (`CPU_ONLY`, `XID_DELTA=0`). Milestone 4 is strictly CPU-side Pure Seeded OM-2 discrete exterior calculus and Lean 4 formal verification.

## Reproducible Verification Command

```sh
sh tests/om3/gate_m4.sh
```

## Artifact Inventory & SHA-256 Digests

| Artifact | SHA-256 | Role |
| :--- | :--- | :--- |
| `seed/ng/om3/dec_witness.om` | `edc97c321cceb2dadf9832a015210e59c25e2723c62f71427ca916b7ac353222` | Pure Seeded OM-2 6-cube DEC Witness Calculus & Case 270 engine |
| `tests/om3/gate_m4.sh` | `2312796c7f230a40abff0d39b2ec5ea35ffa312deaa3ec0e068bf5ddfa0d3d75` | Executable POSIX sh M4 qualification gate (8 checks) |
| `proofs/om3_om4/Case270Calculus.lean` | `18fef215798345826fd847321cff1319c7ea569442e3d7f432e3bf906bfda025` | Lean 4.36.0 M4 proofs (12 theorems, 5 `neg_ctrl_*`, 0 sorry, 0 native_decide) |
| `docs/evidence/om3-m4/lean4_axioms.txt` | `9b5c6dcb60f9a0dd1ad7d74d9c069c5bf73ae2b12cabe96fb84fbb2140320304` | Captured Lean 4 `#print axioms` output (`12/12`) |
| `docs/evidence/om3-m4/M4_RECEIPT.md` | See `docs/evidence/om3-m4/SHA256SUMS.txt` | This M4 qualification receipt |
