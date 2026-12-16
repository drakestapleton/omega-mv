# M7 Qualification Receipt: Engineered Intelligence, Conditional Idempotence & Neuralese Receiver Benchmark

Date: 2026-12-13
Repository: `omega-mv` (canonical home; frozen `seed/out/omc` C1/C2/C3 preserved byte-identically; frozen strand `merged_rh_ns_orth.sp` and sibling `omega-immortal` read-only with `0` edits)
License: `Apache-2.0 WITH LLVM-exception` (`LICENSE` SHA-256 `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2`)
Effect: `100% (8 of 8 M7 gate checks PASS: zero-gradient conditional idempotence 64/64 + OM4C01 capsule, honest Neuralese 5-layer receiver benchmark preserving 1-byte negative control, EVAL_9LEVEL individual retention + sealed-eval isolation, and 10/10 Lean 4.36.0 proofs)`

## What This Unlocks

Milestone 7 demonstrates zero-gradient mechanism extraction with proven conditional idempotence (`C_ij = w_i^T v_j <= 0` and `0 < r <= min_i(-C_ii)` implies `T(T(x)) == T(x)` bit-exact across all states), binds the read-only frozen strand `merged_rh_ns_orth.sp` (`OLLMSP01`) into a canonical 128-byte `OM4C01` capsule, and benchmarks receiver-owned validation across `ctrl_1b` (`1` B), `NL4`/`NLE1` (`78` B), and `OM4C01` (`128` B) while strictly separating all five layers (native neural representations, OM-4 semantic capabilities, Pure-OM-2 executable realizations, binary wire formats, and independent verification evidence) and enforcing `EVAL_9LEVEL` individual retention and sealed-eval isolation.

**Honest Negative-Result Preservation:** On raw wire compactness alone, the 1-byte symbolic control (`1` B, `1` ns/call) beats both `NL4`/`NLE1` (`78` B, `3` ns/call) and `OM4C01` (`128` B, `89` ns/call). `OM4C01` trades wire bytes for tamper-evident semantic identity, 32-byte SHA-256 proof binding, 4-axis retention, and disconnected reconstruction (`transfer_ok=1`, `refusal_ok=1`, `disconnected_recon=1`). Zero gradient training or checkpoint modification was performed.

## Verification Summary

- **Read-Only Frozen Strand & Pinned Compiler (`MEASURED`):**
  - `seed/out/omc` SHA-256 `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` untouched; `0` forbidden `.c`, `.h`, or `.py` files in `seed/ng/om4/`.
  - `/home/drakestapleton/work/omega_principia_1/strands/merged_rh_ns_orth.sp` verified read-only (`OLLMSP01` header, SHA-256 `7c2834bb5e83d47bc20ca416b6120fc70e329094cceaad8bd54dbfd4bd6d5341`, untouched).
- **Static Hazard Scans (`MEASURED`):**
  - `omega-inspector scan --strict --json seed/ng/om4/cortex_extract.om`: `rc=0`, `verdict="CLEAN"`, `functions=20`, `max_regs=10`, `reg_over=0`, `decl_after_fn=0`, `nested_new=0`, `unbounded_while=0`, `call_cycles=0`.
  - `omega-inspector scan --strict --json seed/ng/om4/neuralese_bench.om`: `rc=0`, `verdict="CLEAN"`, `functions=15`, `max_regs=12`, `reg_over=0`, `decl_after_fn=0`, `nested_new=0`, `unbounded_while=0`, `call_cycles=0`.
- **Pure Seeded OM-2 Execution & Negative Controls (`MEASURED`):**
  - `cortex_extract --selftest` (`rc=0`): `OM4_CORTEX_EXTRACT_PASS strand_ro=OLLMSP01 coupling_nonpos=4/4 radius_ok=4/4 idemp_states=64/64 coalition_min=1 om4c01=128B`; emitted `OM4C01` verified by `cap_exec --verify-om4c` (`rc=0`, 1-bit tamper `rc=61`).
  - Idempotence negative controls: `--neg-pos-cii` (`c00=4`, `t1_0=8 != t2_0=16`, `rc=75`), `--neg-oversized-r` (`r=8 > 4`, `t1_0=4 != t2_0=2`, `rc=75`).
  - `neuralese_bench --selftest` (`rc=0`): `OM4_NEURALESE_BENCH_PASS checks=6/6 ctrl1b=OK nl4_78b=OK om4c01_128b=OK eval9_indiv=OK sealed_iso=OK neg_preserved=1`.
  - Receiver/Eval negative controls: `--neg-unverified-proposal` (`rc=76`), `--neg-sealed-peek` (`rc=72`), `--neg-indiv-regress` (`agg 10==10`, `task0 7->5`, `NEGATIVE_RESULT_PRESERVED=1`, `rc=73`).
  - Measured benchmark table (`docs/evidence/om4-m7/M7_NEURALESE_BENCH.tsv`, `10,000` iterations each): `ctrl_1b` `1` B / `1` ns; `nl4_nle1_78b` `78` B / `3` ns; `om4c01_128b` `128` B / `89` ns.
- **Lean 4.36.0 Formal Proofs (`PROVED_IDEAL_ALGEBRA`):** `timeout --kill-after=10s 120s lean -DwarningAsError=true proofs/om3_om4/EngineeredIntelM7.lean` exited `0`, `10/10` theorems (`5` core conditional-idempotence / receiver-authority / `EVAL_9LEVEL` theorems + `5` broken-model negative controls), `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Classical.choice, Quot.sound]` (`4/10` zero-axiom, `10/10` `#print axioms` captured in `docs/evidence/om4-m7/lean4_axioms.txt`), `broken_model_controls` refuted (`5/5`): `neg_ctrl_positive_cii_breaks_idempotence`, `neg_ctrl_oversized_radius_breaks_idempotence`, `neg_ctrl_unverified_neuralese_refused`, `neg_ctrl_sealed_eval_leak_refused`, `neg_ctrl_eval9_aggregate_hides_individual_drop`.
- **GPU Silicon Execution (`NOT_RUN`):** `verdict: NOT_RUN` (`CPU_ONLY`, `XID_DELTA=0`). Milestone 7 is strictly CPU-side Pure Seeded OM-2 mechanism extraction, receiver benchmarking, and Lean 4 formal verification.

## Reproducible Verification Command

```sh
sh tests/om4/gate_m7.sh
```

## Artifact Inventory & SHA-256 Digests

| Artifact | SHA-256 | Role |
| :--- | :--- | :--- |
| `seed/ng/om4/cortex_extract.om` | `b46745919af10d1d815aa78c3120398bd2a41ebe8f63fee16a7264e5b31e3e21` | Pure Seeded OM-2 zero-gradient idempotent mechanism extractor |
| `seed/ng/om4/neuralese_bench.om` | `9a94b63022d525e8f9c8660ae642b3ef5fe7552e29c58c3a3300e25a22c409db` | Pure Seeded OM-2 5-layer Neuralese vs OM4C01 bench & EVAL_9LEVEL guard |
| `docs/evidence/om4-m7/M7_NEURALESE_BENCH.tsv` | `c73c5cdc90ccd76580440991bff3474ea97f009379c31fc9d5085b1fb12797f7` | Measured Grace AArch64 receiver validation benchmark table |
| `tests/om4/gate_m7.sh` | `146bae984c574425db5cfbd4f8119a6d75b19dbea1df05e22d981dc2f82b9019` | Executable POSIX sh M7 qualification gate (8 checks) |
| `proofs/om3_om4/EngineeredIntelM7.lean` | `77f3f8eaf84fb5b82f063eb6bf1e6b6b27cf29bb82aad2c0014cf680db5c1600` | Lean 4.36.0 M7 proofs (10 theorems, 5 `neg_ctrl_*`, 0 sorry, 0 native_decide) |
| `docs/evidence/om4-m7/lean4_axioms.txt` | `850ece7cb8c9f26d8ba589028edcba6338f043441299d32134da9c5cab4c4ca5` | Captured Lean 4 `#print axioms` output (`10/10`) |
| `docs/evidence/om4-m7/M7_RECEIPT.md` | See `docs/evidence/om4-m7/SHA256SUMS.txt` | This M7 qualification receipt |
