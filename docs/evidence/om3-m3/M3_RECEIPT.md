# M3 Qualification Receipt: OM-3 Observation-Directed Compiler, 12-Stage Mobius/Zeta Bounds & OM3C01

Date: 2026-12-13
Repository: `omega-mv` (canonical home; frozen `seed/out/omc` C1/C2/C3 preserved byte-identically; `spec/omegese-om3.md` Sections 0 through 2 untouched)
Registry Reservation: `aien-architecture-mv` commit `bba051393dfceabea20ba5c35e6ade61aeab3f1d` (`OM3C01`, 61 rows, HTTP `200` verified)
License: `Apache-2.0 WITH LLVM-exception` (`LICENSE` SHA-256 `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2`)
Effect: `100% (9 of 9 M3 gate checks PASS: 8-bit backward ObserverMask propagation, exact 365/365/729 unit bounds, 730/728 double-unit overflow trap rc=75, zero-preflight standalone eliminated binary + OM3C01 cert, 3.09x measured Grace AArch64 speedup, and 19/19 Lean 4.36.0 proofs)`

## What This Unlocks

Milestone 3 ships a working Pure Seeded OM-2 observation-directed compiler (`om3c.om`) that proves statically when a 12-stage lifted Mobius/Zeta inverse pair fits packed 32-bit `(9/9/11/3)` bounds (`P <= 365`, `N <= 365`, `R_alg <= 729`) and eliminates all 12 stages with zero runtime preflight whenever the backward-propagated `ObserverMask` observes only `NET` (`0x01`). On live Grace AArch64 silicon across `20,000` unknown runtime inputs (`1,280,000` coordinates), elimination shrinks the standalone executable `2.70x` (`1,716` B to `636` B), cuts memory traffic `48.25x` (`49,408` to `1,024` B/call), and speeds up execution `3.09x` (`1,642` ns/call to `530` ns/call) with exact bit-for-bit output parity, while refusing elimination whenever extra observers are active (`rc=76`) or double-unit inputs overflow `511` (`P=730, N=728`, `rc=75`).

## Verification Summary

- **Magic Registry Reservation (`MEASURED`):** `OM3C01` (`OM3C01-REWRITE-V1`) reserved in `aien-architecture-mv` (`main` = `bba051393dfceabea20ba5c35e6ade61aeab3f1d`, `61` rows, `https://interplane.io/drakestapleton/aien-architecture-mv.git/info/refs?service=git-upload-pack` HTTP `200`).
- **Pinned Compiler & Zero C/Python (`MEASURED`):** `seed/out/omc` SHA-256 `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` untouched; `0` forbidden `.c`, `.h`, or `.py` files in `seed/ng/om3/`.
- **Static Hazard Scans (`MEASURED`):**
  - `omega-inspector scan --strict --json seed/ng/om3/obs_mask.om`: `rc=0`, `verdict="CLEAN"`, `functions=17`, `max_regs=6`, `reg_over=0`, `decl_after_fn=0`, `nested_new=0`, `unbounded_while=0`, `call_cycles=0`.
  - `omega-inspector scan --strict --json seed/ng/om3/bounds.om`: `rc=0`, `verdict="CLEAN"`, `functions=15`, `max_regs=15`, `reg_over=0`, `decl_after_fn=0`, `nested_new=0`, `unbounded_while=0`, `call_cycles=0`.
  - `omega-inspector scan --strict --json seed/ng/om3/om3c.om`: `rc=0`, `verdict="CLEAN"`, `functions=31`, `max_regs=22`, `reg_over=0`, `decl_after_fn=0`, `nested_new=0`, `unbounded_while=0`, `call_cycles=0`.
- **Pure Seeded OM-2 Execution & Negative Controls (`MEASURED`):**
  - `obs_mask --selftest` (`rc=0`): `OM3_OBS_MASK_PASS checks=4/4 net_only=OK sign_prop=OK history_prop=OK safety_nonbypass=OK`; `--neg-unsafe-elim` refused `rc=76` (`mask=0xb1`).
  - `bounds --selftest` (`rc=0`): `OM3_BOUNDS_PASS unit_max_p=365 unit_max_n=365 unit_max_ralg=729 double_p=730 double_n=728 pack32_guard=OK`; `--neg-double-unit` trapped `rc=75` (`full_p=730 full_n=728`).
  - `om3c --selftest` (`rc=0`): `OM3C_SELFTEST_PASS checks=6/6 unit_cert=OK elim_parity=256/256 om3c01=OK tamper_rc=61 obs_rc=76 dom_rc=75`.
  - Standalone emitted binaries compiled with pinned `seed/out/omc`: `orig_bin` (`1,716` B) vs `elim_bin` (`636` B, zero preflight) match byte-for-byte on unknown 64-byte runtime stdin input; double-unit stdin traps `orig_bin` with `rc=75`; `OM3C01` 96-byte cert verifies `rc=0` and 1-bit tamper fails closed `rc=61`.
- **Measured Grace AArch64 Benchmark (`MEASURED`, full table in `docs/evidence/om3-m3/M3_BENCHMARK.tsv`):**
  - `20,000` unknown xorshift64 64-coordinate inputs (`1,280,000` coordinates total, exact parity FNV-64 `0xb179d99a69f8cb43`):
    - Original checked 12-stage: `1,642` ns/call (`32.85` ms total), `1,716` B ELF, `49,408` B/call memory traffic, `2.76` ms compile.
    - OM-3 eliminated zero-preflight: `530` ns/call (`10.60` ms total, `3.09x` speedup), `636` B ELF (`2.70x` smaller), `1,024` B/call memory traffic (`48.25x` lower), `1.89` ms compile.
    - `OM3C01` 96-byte verification overhead: `105` ns/verify.
- **Lean 4.36.0 Formal Proofs (`PROVED_IDEAL_ALGEBRA` / `PROVED_BOUNDED_IMPLEMENTATION`):** `timeout --kill-after=10s 120s lean -DwarningAsError=true proofs/om3_om4/MobiusZetaBounds.lean` exited `0`, `19/19` theorems (`13` core recurrence/tightness/inverse/observer/cert theorems + `6` broken-model negative controls), `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Classical.choice, Quot.sound]` (`5/19` zero-axiom, `19/19` `#print axioms` captured in `docs/evidence/om3-m3/lean4_axioms.txt`), `broken_model_controls` refuted (`6/6`): `neg_ctrl_double_unit_overflows_511`, `neg_ctrl_history_observer_blocks_elim`, `neg_ctrl_uncertainty_observer_blocks_elim`, `neg_ctrl_nonzero_rtrunc_blocks_unit_cert`, `neg_ctrl_broken_mobius_sign_breaks_inverse`, `neg_ctrl_tampered_om3c01_rejected`.
- **GPU Silicon Execution (`NOT_RUN`):** `verdict: NOT_RUN` (`CPU_ONLY`, `XID_DELTA=0`). Milestone 3 is strictly Grace AArch64 CPU compilation, static bound certification, and formal verification.

## Reproducible Verification Command

```sh
sh tests/om3/gate_m3.sh
```

## Artifact Inventory & SHA-256 Digests

| Artifact | SHA-256 | Role |
| :--- | :--- | :--- |
| `spec/omegese-om3.md` | `6eecc8731759f1e5cc481eaf63cc9f781acd6b7077a4b24eca35b524fc78b31f` | Normative OM-3 spec (Sections 0..2 preserved + Section 3 OM3C01) |
| `seed/ng/om3/obs_mask.om` | `3885c5ef873fdebcf2fd90dbda469e136a0d69bd1e5fb77bf03904ff290526cf` | Pure Seeded OM-2 8-bit ObserverMask backward DAG propagator |
| `seed/ng/om3/bounds.om` | `23922263871846ca89773d4ce89eda23255c7424aac181ba201668268f262839` | Pure Seeded OM-2 12-stage Mobius/Zeta static prover & packed executor |
| `seed/ng/om3/om3c.om` | `fe46e6fd34f03b2913e2d122e93da268de1661d135a0ef1a47733cd81f04602d` | Pure Seeded OM-2 OM-3 compiler, OM3C01 codec, and benchmark harness |
| `tests/om3/gate_m3.sh` | `effa21fe2531294189f2849d8746415c620dd5906032241f99ea6daaedd00c92` | Executable POSIX sh M3 qualification gate (9 checks) |
| `proofs/om3_om4/MobiusZetaBounds.lean` | `d44df4770ad456984c2a485dd5521ee6afc0e74857be6c6288b2482e9faf67f1` | Lean 4.36.0 M3 proofs (19 theorems, 6 `neg_ctrl_*`, 0 sorry, 0 native_decide) |
| `docs/evidence/om3-m3/lean4_axioms.txt` | `0ed60cbef0cdbb065287a22a08be54739fa79ff8b276990344565865682379bb` | Captured Lean 4 `#print axioms` output (`19/19`) |
| `docs/evidence/om3-m3/M3_BENCHMARK.tsv` | `d2e0d090cc98406543ed9a9e9de5bb025ccbb07d5d587f53042c981a5c05a87e` | Real measured Grace AArch64 benchmark table (20,000 iterations) |
| `docs/evidence/om3-m3/M3_RECEIPT.md` | See `docs/evidence/om3-m3/SHA256SUMS.txt` | This M3 qualification receipt |
