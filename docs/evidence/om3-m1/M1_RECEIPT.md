# M1 Qualification Receipt: Unified Native Witness Arithmetic (OMWN01 / OMWD01 & RNS17+256-Bit Escalation)

Date: 2026-12-13
Repository: `omega-mv` (canonical home; frozen `seed/out/omc` C1/C2/C3 preserved byte-identically)
Registry Reservation: `aien-architecture-mv` commit `33b9ff964a25af47395a61e2154f2df8bb196b0b` (`OMWN01`, `OMWD01`, 60 rows, HTTP `200` verified)
License: `Apache-2.0 WITH LLVM-exception` (`LICENSE` SHA-256 `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2`)
Effect: `100% (8 of 8 M1 gate checks PASS across Pure Seeded OM-2 witness.om, rns_bigint.om, OMWN01/OMWD01 binary parity, and 27/27 Lean 4.36.0 proofs)`

## What This Unlocks

Milestone 1 turns Arithmetic Doctrine v1.3 into runnable, proof-backed Pure Seeded OM-2 arithmetic primitives and a single canonical wire format (`OMWN01` / `OMWD01`) shared across `omega-mv` and `omega-loom`. Four-channel Witness numbers, 8-bit `ObserverMask` sign guards, packed 32-bit `(9/9/11/3)` overflow adapters (`75` native/Cortex, `66` Loom), Cayley-Dickson Sedenion zero-divisor recovery, outward-rounded interval non-associativity guards (`rc=78`), and 17-prime RNS with pre-operation magnitude certification plus exact 256-bit multi-limb escalation all compile under the frozen pinned `omc` and fail closed on every boundary violation.

## Verification Summary

- **Magic Registry Reservation (`MEASURED`):** `OMWN01` (`OMWN01-WITNESS-V1`) and `OMWD01` (`OMWD01-DESC-V1`) reserved in `aien-architecture-mv` (`main` = `33b9ff964a25af47395a61e2154f2df8bb196b0b`, `60` rows, `https://interplane.io/drakestapleton/aien-architecture-mv.git/info/refs?service=git-upload-pack` HTTP `200`).
- **Pinned Compiler & Zero C/Python (`MEASURED`):** `seed/out/omc` SHA-256 `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` untouched; `0` forbidden `.c`, `.h`, or `.py` files in `seed/ng/om3/`.
- **Static Hazard Scans (`MEASURED`):**
  - `omega-inspector scan --strict --json seed/ng/om3/witness.om`: `rc=0`, `verdict="CLEAN"`, `functions=47`, `edges=80`, `max_regs=12`, `reg_over=0`, `spill_regs=0`, `param_over6=0`, `decl_after_fn=0`, `nested_new=0`, `eager_bounds=0`, `unbounded_while=0`, `call_cycles=0`, `err16_syntax=0`.
  - `omega-inspector scan --strict --json seed/ng/om3/rns_bigint.om`: `rc=0`, `verdict="CLEAN"`, `functions=31`, `edges=49`, `max_regs=15`, `reg_over=0`, `spill_regs=0`, `param_over6=0`, `decl_after_fn=0`, `nested_new=0`, `eager_bounds=0`, `unbounded_while=0`, `call_cycles=0`, `err16_syntax=0`.
- **Pure Seeded OM-2 `witness.om` Execution (`MEASURED`):**
  - `--selftest` (`rc=0`): `OM3_WITNESS_PASS checks=7/7 w4=OK obs8=OK w6_pack32=OK sed_zd=OK rat=OK interval=OK omwn01=OK`
  - `--emit-omwn` (`rc=0`): `OMWN01_EMIT_OK bytes=144 fnv64=0xf4f8dbc2edde2c28`
  - `--verify-omwn` (`rc=0`): `OMWN01_VERIFY_OK bytes=144 p=7 n=3 ralg=2 rtrunc=5`
  - 1-byte file tamper `--verify-omwn` (`rc=61`): `OMWN01_VERIFY_FAIL rc=61`
  - Negative controls: `--neg-overflow` (`rc=75`), `--neg-overflow --adapter-loom` (`rc=66`), `--neg-observer` (`rc=76`), `--neg-tamper` (`rc=61`), `--neg-reassoc` (`rc=78`).
- **Pure Seeded OM-2 `rns_bigint.om` Execution (`MEASURED`):**
  - `--selftest` (`rc=0`): `OM3_RNS_BIGINT_PASS checks=6/6 m17=OK crt_unsigned=OK crt_signed=OK precert=OK limb256=OK exhaust_guard=OK`
  - Negative controls: `--rns17-only` (`rc=77`), `--neg-rns17-wrap` (`rc=77`), `--neg-limb-exhaust` (`rc=77`).
- **Lean 4.36.0 Formal Proofs (`PROVED_IDEAL_ALGEBRA` / `PROVED_BOUNDED_IMPLEMENTATION`):** `timeout --kill-after=10s 120s lean -DwarningAsError=true proofs/om3_om4/WitnessV13.lean` exited `0`, `27/27` theorems (`21` core/soundness/CRT/adapter + `6` broken-model negative controls), `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Quot.sound]` (`9/27` zero-axiom, `0` `Classical.choice`, `27/27` `#print axioms` captured in `docs/evidence/om3-m1/lean4_axioms.txt`), `broken_model_controls` refuted (`6/6`): `neg_ctrl_overflow_bypass`, `neg_ctrl_observer_conflation`, `neg_ctrl_interval_reassociation`, `neg_ctrl_rns17_wraparound`, `neg_ctrl_zero_divisor_cancellation_confusion`, `neg_ctrl_adapter_collision`.
- **GPU Silicon Execution (`NOT_RUN`):** `verdict: NOT_RUN` (`CPU_ONLY`, `XID_DELTA=0`). M1 is strictly CPU-side Pure Seeded OM-2 arithmetic, binary wire codec, and Lean 4 formal verification.

## Reproducible Verification Command

```sh
sh tests/om3/gate_m1.sh
```

## Artifact Inventory & SHA-256 Digests

| Artifact | SHA-256 | Role |
| :--- | :--- | :--- |
| `spec/OMWN01_WITNESS.md` | `897f0adc1e998dd816d9a5c202a017e95575952ee49742bcfa58baa79621cb5e` | Normative OMWN01/OMWD01 wire spec & exit-code adapters |
| `seed/ng/om3/witness.om` | `20677ccd9cfeeb1c7c3f25c19d9e03781b4813bda4c6bfe59211a3c3b300334f` | Pure Seeded OM-2 unified Witness arithmetic & OMWN01/OMWD01 engine |
| `seed/ng/om3/rns_bigint.om` | `e66c52e61bac4cedc60408341f27a2878b7c66d91061061d4ce5ce911a76d324` | Pure Seeded OM-2 17-prime RNS CRT + 256-bit multi-limb escalation |
| `proofs/om3_om4/WitnessV13.lean` | `4ba704a382682f73009bb56cb72927a6882797549704179896942b484b7159b6` | Lean 4.36.0 M1 proofs (27 theorems, 6 `neg_ctrl_*`, 0 sorry, 0 native_decide) |
| `tests/om3/gate_m1.sh` | `3bf0919ad1b87ef8333c365a1674539ebd57ab1dbd908bedfd917b3d07b5ebb4` | Executable POSIX sh M1 qualification gate |
| `docs/evidence/om3-m1/lean4_axioms.txt` | `03344f22d543bb5594001f55716c6fbbf60db6068d9b67738df2399a6b8f64f0` | Exact captured `lean -DwarningAsError=true` `#print axioms` output |
| `docs/evidence/om3-m1/M1_RECEIPT.md` | See `docs/evidence/om3-m1/SHA256SUMS.txt` | This M1 qualification receipt |
