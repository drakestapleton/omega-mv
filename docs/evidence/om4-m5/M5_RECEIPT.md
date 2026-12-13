# M5 Qualification Receipt: OM-4 Capability Language (`omega.profile.4` & `OM4C01`)

Date: 2026-12-13
Repository: `omega-mv` (canonical home; frozen `seed/out/omc` C1/C2/C3 preserved byte-identically)
Registry Reservation: `aien-architecture-mv` commit `4dc697e51875076936544d1df8108b1a5af94b97` (`OM4C01`, 62 rows, HTTP `200` verified)
License: `Apache-2.0 WITH LLVM-exception` (`LICENSE` SHA-256 `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2`)
Effect: `100% (8 of 8 M5 gate checks PASS: 10-object/14-field .om4cap validator, 128-byte OM4C01 capsule emitter/verifier bound to M2 OMEV01 proof digest, checkpoint-independent Pure-OM-2 lowering & replay, 4/4 safety negative controls, and 16/16 Lean 4.36.0 proofs)`

## What This Unlocks

Milestone 5 establishes the OM-4 (`omega.profile.4`) capability language and working Pure Seeded OM-2 vertical slice (`cap_check.om` + `cap_exec.om`). Any capability declared in `.om4cap` is mechanically checked against all 10 core objects, all 14 mandatory fields, epistemic non-promotion (`empirical` never promotes to formal proof), domain non-extension, strict 4-axis individual retention, and receiver non-self-certification, then sealed into a tamper-evident 128-byte `OM4C01` capsule bound to its 32-byte SHA-256 proof digest (`native_witness_theorems.omev`) and lowered into a standalone Pure-OM-2 executable that replays independently without trusting a checkpoint.

## Verification Summary

- **Magic Registry Reservation (`MEASURED`):** `OM4C01` (`OM4C01-CAPABILITY-V1`) reserved in `aien-architecture-mv` (`main` = `4dc697e51875076936544d1df8108b1a5af94b97`, `62` rows, `https://interplane.io/drakestapleton/aien-architecture-mv.git/info/refs?service=git-upload-pack` HTTP `200`).
- **Pinned Compiler & Zero C/Python (`MEASURED`):** `seed/out/omc` SHA-256 `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` untouched; `0` forbidden `.c`, `.h`, or `.py` files in `seed/ng/om4/`.
- **Static Hazard Scans (`MEASURED`):**
  - `omega-inspector scan --strict --json seed/ng/om4/cap_check.om`: `rc=0`, `verdict="CLEAN"`, `functions=19`, `max_regs=9`, `reg_over=0`, `decl_after_fn=0`, `nested_new=0`, `unbounded_while=0`, `call_cycles=0`.
  - `omega-inspector scan --strict --json seed/ng/om4/cap_exec.om`: `rc=0`, `verdict="CLEAN"`, `functions=24`, `max_regs=12`, `reg_over=0`, `decl_after_fn=0`, `nested_new=0`, `unbounded_while=0`, `call_cycles=0`.
- **Pure Seeded OM-2 Vertical Slice & Negative Controls (`MEASURED`):**
  - `cap_check --selftest` (`rc=0`): `OM4_CAP_CHECK_SELFTEST_PASS checks=5/5 schema=10obj_14fld emp_rc=73 dom_rc=74 indiv_rc=73 self_rc=76`.
  - `cap_check --check docs/evidence/om4-m5/sample_w4_add.om4cap` (`rc=0`): `OM4_CAP_VALID objs=10/10 fields=14/14 obs=255 evidence_tier=2 claim_tier=2` (bound to M2 `docs/evidence/om3-m2/native_witness_theorems.omev` SHA-256 `02469fb34a768b959c0130527009081bfde9b067c9b64f9e3d60a00c145eec30`).
  - Negative controls: `--neg-emp-promote` (`rc=73`), `--neg-domain-extend` (`rc=74`), `--neg-indiv-regress` (`rc=73` on `(PASS,FAIL)->(FAIL,PASS)` aggregate `1/2->1/2`), `--neg-self-cert` (`rc=76`).
  - `cap_exec --emit-om4c` (`128` B, `fnv64=0x35e9d757effb27db`), `--verify-om4c` (`rc=0`), 1-bit tamper refused (`rc=61`), `--lower-om2` (`763` B standalone Pure-OM-2 source) compiled via pinned `seed/out/omc` and replayed (`OM4_CAP_REPLAY_PASS cap=w4_add_conservation total_a=17 total_b=17 total_sum=34 net_sum=-1`).
- **Lean 4.36.0 Formal Proofs (`PROVED_IDEAL_ALGEBRA`):** `timeout --kill-after=10s 120s lean -DwarningAsError=true proofs/om3_om4/Om4CapabilityLaw.lean` exited `0`, `16/16` theorems (`10` core OM-4 laws + `6` broken-model negative controls), `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Classical.choice, Quot.sound]` (`2/16` zero-axiom, `16/16` `#print axioms` captured in `docs/evidence/om4-m5/lean4_axioms.txt`), `broken_model_controls` refuted (`6/6`): `neg_ctrl_empirical_promoted_to_proof`, `neg_ctrl_domain_extension_beyond_tested`, `neg_ctrl_aggregate_tie_hides_individual_loss`, `neg_ctrl_missing_mandatory_field`, `neg_ctrl_self_certified_proposal_rejected`, `neg_ctrl_tampered_om4c01_checksum_rejected`.
- **GPU Silicon Execution (`NOT_RUN`):** `verdict: NOT_RUN` (`CPU_ONLY`, `XID_DELTA=0`). Milestone 5 is strictly CPU-side OM-4 schema validation, `OM4C01` capsule sealing, Pure-OM-2 lowering/replay, and Lean 4 formal verification.

## Reproducible Verification Command

```sh
sh tests/om4/gate_m5.sh
```

## Artifact Inventory & SHA-256 Digests

| Artifact | SHA-256 | Role |
| :--- | :--- | :--- |
| `spec/omegese-om4.md` | `ff073fdb15c50464128803af9402254f1d61cfce30480635ed1c15ff2b6c62d8` | Normative OM-4 (`omega.profile.4`) & `OM4C01` specification |
| `seed/ng/om4/cap_check.om` | `fbd271c19c60fd82a5bffc2202e3c90c3dbe5066c309af929a30da2c14169ee1` | Pure Seeded OM-2 `.om4cap` validator & safety-law enforcer |
| `seed/ng/om4/cap_exec.om` | `21033293151d83c31acfcc131e26c625bd421d698567e415fb6afdbc967ea183` | Pure Seeded OM-2 `OM4C01` codec & Pure-OM-2 capability lowerer |
| `docs/evidence/om4-m5/sample_w4_add.om4cap` | `9b60bf253dee86a808cf1f4dcae21435e6145cd4a8cf0079a6713c29bfdb3e06` | Canonical `.om4cap` fixture bound to M2 `native_witness_theorems.omev` |
| `tests/om4/gate_m5.sh` | `6cde09b5be3f542881bcb186b145f3b3cb6c17bddabfcefb1e7b551552055c19` | Executable POSIX sh M5 qualification gate (8 checks) |
| `proofs/om3_om4/Om4CapabilityLaw.lean` | `de77247dc59cad7c249e540140eea8b9b068ca80fb77dc26f1dd55b1f0568b92` | Lean 4.36.0 M5 proofs (16 theorems, 6 `neg_ctrl_*`, 0 sorry, 0 native_decide) |
| `docs/evidence/om4-m5/lean4_axioms.txt` | `3b50bba934dd76af954212612dd404475878f6ca7c0bb9cea1060a57acb669ae` | Captured Lean 4 `#print axioms` output (`16/16`) |
| `docs/evidence/om4-m5/M5_RECEIPT.md` | See `docs/evidence/om4-m5/SHA256SUMS.txt` | This M5 qualification receipt |
