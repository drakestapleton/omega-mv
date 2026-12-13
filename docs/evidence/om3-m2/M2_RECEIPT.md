# M2 Qualification Receipt: OM-2 Mathematical Independence (Native Authoring & Zero-Lean Replay)

Date: 2026-12-13
Repository: `omega-mv` (canonical home; frozen `seed/out/omc` C1/C2/C3 preserved byte-identically; unforked `omega-evidentia` at `7a69d1e8` used strictly read-only with `0` edits)
License: `Apache-2.0 WITH LLVM-exception` (`LICENSE` SHA-256 `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2`)
Effect: `100% (9 of 9 M2 gate checks PASS: native Pure-OM-2 authoring of 18 Witness/Observer/Farkas theorems verified with zero Lean in the authoring/checking/replay path, 4/4 Evidentia negative controls refused, and 24/24 Lean 4.36.0 independent comparison oracle)`

## What This Unlocks

Milestone 2 proves that Pure Seeded OM-2 can author, tactic-check, compile into binary `OMEV01` proof terms, and independently verify a nontrivial 18-theorem mathematical suite (4-channel Witness conservation, uncertainty monotonicity and additive enclosure, 8-bit `ObserverMask` separation, and exact Farkas linear obstructions) with **zero Lean in the authoring, checking, or replay path**. At the same time, `docs/OM2_MIGRATION_INVENTORY.md` separates all 9 independence axes honestly so replaying exported Lean objects is never conflated with replacing Lean 4 or Mathlib.

## Verification Summary

- **Pinned Compiler & Isolation (`MEASURED`):** `seed/out/omc` SHA-256 `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` untouched; `0` forbidden `.c`, `.h`, or `.py` files in `seed/ng/om2/`; unforked `/home/drakestapleton/workspace/omega-evidentia` (`7a69d1e8`) invoked strictly read-only (`0` files modified).
- **Static Hazard Scans (`MEASURED`):**
  - `omega-inspector scan --strict --json seed/ng/om2/tactic_core.om`: `rc=0`, `verdict="CLEAN"`, `functions=17`, `edges=26`, `max_regs=9`, `reg_over=0`, `spill_regs=0`, `decl_after_fn=0`, `nested_new=0`, `unbounded_while=0`, `call_cycles=0`, `err16_syntax=0`.
  - `omega-inspector scan --strict --json seed/ng/om2/author_proof.om`: `rc=0`, `verdict="CLEAN"`, `functions=10`, `edges=15`, `max_regs=12`, `reg_over=0`, `spill_regs=0`, `decl_after_fn=0`, `nested_new=0`, `unbounded_while=0`, `call_cycles=0`, `err16_syntax=0`.
- **Native Pure-OM-2 Authoring & Tactic Verification (`MEASURED`, zero Lean in path):**
  - `tactic_core --selftest`: `OM2_TACTIC_CORE_PASS checks=5/5 prop=OK bool=OK farkas=OK neg_broken=OK neg_missing_hyp=OK` (`rc=0`).
  - `author_proof --selftest`: `OM2_AUTHOR_PROOF_PASS defs=5 thms=18 tactics_verified=18/18` (`rc=0`).
  - `author_proof --emit docs/evidence/om3-m2/native_witness_theorems.espec`: `3,577` bytes (`5` defs, `18` theorems, bit-exact reproducible).
- **Unforked Evidentia Zero-Lean Replay & Negative Controls (`MEASURED`, full verbatim log in `docs/evidence/om3-m2/evidentia_native_replay.txt`):**
  - `evidentia_frontend emit`: `EVIDENTIA_FRONTEND_EMIT: PASS defs=5 thms=18 omev_bytes=32600` (`rc=0`, bit-exact with committed `.omev`).
  - `evidentia_kernel --verify`: `EVIDENTIA_KERNEL_VERIFY: PASS thms=18 inds=2 axioms_mask=0x0000000000000000 used_axioms=NONE proof_sha256=02469fb34a768b959c0130527009081bfde9b067c9b64f9e3d60a00c145eec30` (`rc=0`).
  - Air-gapped zero-Lean `env PATH=/usr/bin:/bin evidentia_frontend verify-dual --no-lean`: `EVIDENTIA_VERIFIED_ONLY defs=5 thms=18 kernel_rc=0 lean_checked=0` (`rc=0`); full dual-check `DUAL_VERIFIED defs=5 thms=18 kernel_rc=0 lean_checked=1` (`rc=0`).
  - Negative controls (`4/4` refused): `--neg-broken-thm` (`evidentia_kernel` `rc=76`), `--neg-missing-hyp` (`evidentia_kernel` `rc=76`), 1-bit tampered `.omev` slab (`evidentia_kernel` `rc=74`), `--neg-flip-ge-gt` (`verify-dual` `rc=81`).
  - `evidentia_kernel_v2` (`OMEV02`): `--selftest-univ` (`pos=12, neg=6`), `--selftest-bigint` (`cases=10`), `--selftest` (`36/36` adversarial controls PASS), `--verify-v2` on `id_prop.omev2` (`1/1`) and `nat_add_comm_v4331.omev2` (`52/52`), all `rc=0`.
- **Lean 4.36.0 Independent Comparison Oracle (`PROVED_IDEAL_ALGEBRA`):** `timeout --kill-after=10s 120s lean -DwarningAsError=true proofs/om3_om4/Om2NativeIndependence.lean` exited `0`, `24/24` theorems (`18` verbatim mirrors of `Om2NativeWitness` + `6` broken-model negative controls), `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Quot.sound]` (`4/24` zero-axiom, `0` `Classical.choice`, `24/24` `#print axioms` captured in `docs/evidence/om3-m2/lean4_axioms.txt`), `broken_model_controls` refuted (`6/6`): `neg_ctrl_live_le_exact_missing_ra_nonneg`, `neg_ctrl_enclosure_width_missing_r_nonneg`, `neg_ctrl_obs8_or_gate_leaks_uncert`, `neg_ctrl_obs8_obsB_not_certified_pos`, `neg_ctrl_farkas_feasible_rns_not_infeas`, `neg_ctrl_pack32_max_valid_not_infeas`.
- **GPU Silicon Execution (`NOT_RUN`):** `verdict: NOT_RUN` (`CPU_ONLY`, `XID_DELTA=0`). Milestone 2 is strictly CPU-side proof authoring, tactic verification, and kernel replay.

## Reproducible Verification Command

```sh
sh tests/om3/gate_m2.sh
```

## Artifact Inventory & SHA-256 Digests

| Artifact | SHA-256 | Role |
| :--- | :--- | :--- |
| `docs/OM2_MIGRATION_INVENTORY.md` | `67e8527514ef805d3d4ba4e1d259c7d42c1ea70c291d00ac83910f47f4b8550e` | Honest 9-axis OM-2 mathematical independence inventory |
| `seed/ng/om2/tactic_core.om` | `26846adbc26923ae531988bb4fc7e3f655b55c709bbd4eb94da95c18a2e80f06` | Pure Seeded OM-2 proof-tactic & Farkas verifier + negative emitters |
| `seed/ng/om2/author_proof.om` | `b82eb91e009508164c9913130bbabe2402c09085fdfcf11776ddac27f54338d0` | Pure Seeded OM-2 native 18-theorem suite author |
| `tests/om3/gate_m2.sh` | `1045251ae2e2e26e433996fddd590457b8c4fc73ced084001f088cacbbb76626` | Executable POSIX sh M2 qualification gate (9 checks) |
| `proofs/om3_om4/Om2NativeIndependence.lean` | `270e79c808ffa34a9654ed734f4a35f3b62ceabc84fb3ac155cb0aae159df4c4` | Lean 4.36.0 comparison oracle (18 mirrors + 6 `neg_ctrl_*`) |
| `docs/evidence/om3-m2/native_witness_theorems.espec` | `67ce2910981cc361804182fbca0f9d44a492f26fc99b9a06904a79195197f765` | Natively authored `.espec` suite (`5` defs, `18` theorems) |
| `docs/evidence/om3-m2/native_witness_theorems.omev` | `02469fb34a768b959c0130527009081bfde9b067c9b64f9e3d60a00c145eec30` | Compiled `OMEV01` binary proof (`32,600` bytes, `used_axioms=NONE`) |
| `docs/evidence/om3-m2/lean4_axioms.txt` | `7d1dd869744c8a0cf819d1f794e4fe41a0abd907bfed25a0fa3d4ca6269c6dd4` | Captured Lean 4 `#print axioms` output (`24/24`) |
| `docs/evidence/om3-m2/evidentia_native_replay.txt` | `d7f328f59e0e81dea7bbe4cc80bbfe2ef57fb5298dd784dca334d911bffcec75` | Read-only unforked Evidentia replay & negative-control log |
| `docs/evidence/om3-m2/M2_RECEIPT.md` | See `docs/evidence/om3-m2/SHA256SUMS.txt` | This M2 qualification receipt |
