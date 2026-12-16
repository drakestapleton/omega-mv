# M6 Qualification Receipt: First Portable OM-4 Capability Across 4 Independent Realizations

Date: 2026-12-13
Repository: `omega-mv` (canonical home; frozen `seed/out/omc` C1/C2/C3 preserved byte-identically)
License: `Apache-2.0 WITH LLVM-exception` (`LICENSE` SHA-256 `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2`)
Effect: `100% (9 of 9 M6 gate checks PASS across all 4 independent realizations: Lean 4 formal proof, Pure Seeded OM-2, Directly Engineered Zero-Gradient ReLU Circuit, and Open Verilog RTL, plus disconnected OM4C01 reconstruction)`

## What This Unlocks

Milestone 6 demonstrates the core promise of OM-4 (`omega.profile.4`): one portable capability (`omega.cap.bool_dist.v1`, `(a XOR b) AND m == (a AND m) XOR (b AND m)`, rejecting `a XOR (b AND m)` at `(1,0,0)`) verified across **four completely independent realizations** (Formal Proof, Pure-OM-2, Directly Engineered Zero-Gradient Threshold Circuit, and Synthesizable Open Verilog RTL) and reconstructed inside an isolated directory from ONLY the 128-byte `OM4C01` capsule with zero neural weights or Cortex present. Finite 1-bit exhaustive verification (`8/8`) is explicitly separated from unseen structural evaluation (`256` 8-bit vectors, `16` nested 3-input distributive trees, and `2` opposing negatives).

## Verification Summary (4 Independent Realizations)

- **Realization 1 (Lean 4.36.0 Formal Proof, `PROVED_IDEAL_ALGEBRA`):** `timeout --kill-after=10s 120s lean -DwarningAsError=true proofs/om3_om4/BoolDistPortable.lean` exited `0`, `15/15` theorems (`10` core/BitVec/neural/nested/packet theorems + `5` broken-model negative controls), `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Quot.sound]` (`9/15` zero-axiom, `0` `Classical.choice`, `15/15` `#print axioms` captured in `docs/evidence/om4-m6/lean4_axioms.txt`), `broken_model_controls` refuted (`5/5`): `neg_ctrl_distinguishing_assoc_error_refuted`, `neg_ctrl_broken_neural_bias_fails`, `neg_ctrl_or_not_xor_dist_confusion`, `neg_ctrl_tampered_om4c01_reconstruct_refused`, `neg_ctrl_finite_check_does_not_prove_unseen_arity`.
- **Realization 2 (Pure Seeded OM-2, `MEASURED`):** `seed/ng/om4/cap_bool_dist.om` (`omega-inspector scan --strict --json` `CLEAN`, `functions=24`, `reg_over=0`, `call_cycles=0`, `decl_after_fn=0`, `unbounded_while=0`, `nested_new=0`) verified `r2_om2_1bit=8/8` and `r2_om2_64bit=256/256`; distinguishing negative `--neg-distinguishing` refused at `(a=1, b=0, m=0)` (`lhs=0`, `neg=1`, `rc=75`).
- **Realization 3 (Directly Engineered Zero-Gradient ReLU/Threshold Circuit, `MEASURED`):** Exact 2-layer analytical integer circuit `h1 = relu(a - b + m - 1)`, `h2 = relu(b - a + m - 1)`, `y = h1 + h2` (zero gradient training) verified `r3_neural_1bit=8/8` and lane-wise `r3_neural_8bit=256/256`, matching Realizations 1 and 2 on every input.
- **Realization 4 (Open Verilog-2001 RTL, `MEASURED`, full log in `docs/evidence/om4-m6/rtl_sim_synth.txt`):**
  - `verilator --lint-only -Wall rtl/bool_dist_cap.v` (`5.020`): `rc=0`, `0` warnings.
  - `iverilog -g2005 -Wall` (`12.0`) + `vvp`: `RTL_BOOL_DIST_PASS finite_1bit=8/8 unseen_8bit=256/256 nested=16/16 neg_rejected=1` (`rc=0`, `0` warnings).
  - `yosys` (`0.33`): `WIDTH=1` `13` cells (`17` wires); `WIDTH=8` `125` cells (`94` wires); Yosys SAT proves `bool_dist_eq=1`, `bool_dist_nested_eq=1`, and `a=1,b=0,m=0` witness for `bool_dist_neg_diff=1`.
- **Disconnected `OM4C01` Reconstruction (`MEASURED`):** Inside an isolated `mktemp -d` containing ONLY the 128-byte `bool_dist.om4c` capsule (`fnv64=0x5dd53373e45d0323`, zero neural weights, zero Cortex), `--reconstruct` emitted a standalone `1,773`-byte Pure-OM-2 program compiled via pinned `seed/out/omc` (`6ac2b1e7...`), printing `OM4_RECONSTRUCTED_PASS finite_1bit=8/8 unseen_8bit=256/256 unseen_nested_3in=16/16 opposing_neg_rejected=2/2`; 1-bit capsule tamper refused (`rc=61`).
- **GPU Silicon Execution (`NOT_RUN`):** `verdict: NOT_RUN` (`CPU_ONLY`, `XID_DELTA=0`). Milestone 6 is strictly CPU-side Pure Seeded OM-2, Lean 4 formal verification, and open RTL simulation/synthesis.

## Reproducible Verification Command

```sh
sh tests/om4/gate_m6.sh
```

## Artifact Inventory & SHA-256 Digests

| Artifact | SHA-256 | Role |
| :--- | :--- | :--- |
| `docs/evidence/om4-m6/bool_dist.om4cap` | `1d167fb92d11d81f1e38ef6a81070a445e946e0d9b0e2fd40b234011ccdfce23` | Portable `.om4cap` spec bound to `BoolDistPortable.lean` |
| `seed/ng/om4/cap_bool_dist.om` | `bbfe5d2f32d1bd102117e7fa561e9452e2aa247b094c65104b97c97ea45dcef4` | Pure Seeded OM-2 Realizations 2 & 3 + disconnected reconstructor |
| `tests/om4/gate_m6.sh` | `e2cab8163865299deb5288e79c56e8ca33c2b5ac5c4a9c681349e7ea857776ad` | Executable POSIX sh M6 qualification gate (9 checks, 4 realizations) |
| `proofs/om3_om4/BoolDistPortable.lean` | `7b8cefffa76f4a58b65e1a22b19920913c4962a9593a0029bbb99bf33a466f20` | Realization 1: Lean 4.36.0 proofs (15 theorems, 5 `neg_ctrl_*`) |
| `docs/evidence/om4-m6/lean4_axioms.txt` | `7f06b583e277e30c1a6ff2e6983dcfecfc17948ae40480d6d81f6a08b7e9c9f0` | Captured Lean 4 `#print axioms` output (`15/15`) |
| `rtl/bool_dist_cap.v` | `68f090cd14ffae0abc117d4c832a5438949ad2c44204d607e8626e2a75d61739` | Realization 4: Synthesizable Verilog-2001 DUT |
| `rtl/tb_bool_dist_cap.v` | `a58eb18d3645dda6ab2278890d4d42c285dd4179374a55188f2e3ca58ceaa0e0` | Realization 4: Verilog-2001 exhaustive + unseen testbench |
| `docs/evidence/om4-m6/rtl_sim_synth.txt` | `fa2d03c86d982ff9e56474d77ae0bb6cca370f4d5eb55282078c246b68f5d52e` | Icarus Verilog, Verilator, and Yosys synthesis + SAT log |
| `docs/evidence/om4-m6/M6_RECEIPT.md` | See `docs/evidence/om4-m6/SHA256SUMS.txt` | This M6 qualification receipt |
