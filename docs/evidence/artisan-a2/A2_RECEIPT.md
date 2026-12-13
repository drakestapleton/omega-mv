# Milestone A2 Receipt: Crossing Calculus (`K_{A,B}`, DEC Loop Circulation, 4-Channel Witness Accounting, `OMAR01` Capsules, and Zero-Lean `OMEV01` Proof)

## What This Unlocks

Milestone A2 turns order sensitivity during mechanism braiding from an informal observation into an exact, machine-verified calculus. When two rank-1 mechanisms `A` and `B` interact across shared coordinates, applying `B(A(x))` vs `A(B(x))` produces a measurable crossing commutator `K_{A,B}(x) = B(A(x)) - A(B(x))` that equals the exact discrete exterior calculus (DEC) 1-chain loop circulation `C(x) = (A(x) - x) + (B(A(x)) - A(x)) - (A(B(x)) - B(x)) - (B(x) - x)` on every state, while 4-channel Witness accounting `(P, N, R_alg, R_trunc)` preserves every cancelled unit of mass without truncation error (`R_trunc = 0`). When the cross-coupling entries are removed (the restricted orthogonal pair), the commutator collapses to zero across all 64 states (`64/64`). Every single check runs natively in Pure Seeded OM-2 with zero Python, zero C/gcc, zero Node in the gate, and zero Lean anywhere in the proof path:

1. **Pure Seeded OM-2 Crossing Calculus Engine (`seed/ng/om4/artisan_braid.om`):** Evaluates the exact 64 M7 grid states `(x_0, x_1) in {-8,-4,0,4,8,12,16,20}^2`, `x_2 = i`, `x_3 = j` for both the coupled M7 pair (`w_0=(2,0,0,0), v_0=(-2,-1,0,0)`, `w_1=(0,2,0,0), v_1=(-1,-2,0,0), r=4`) and the restricted decoupled orthogonal pair (`w_0=(2,0,0,0), v_0=(-2,0,0,0)`, `w_1=(0,2,0,0), v_1=(0,-2,0,0), r=4`). Confirms `states=64`, `zero_cross=39`, `nonzero_cross=25`, `dec_loop_exact=64/64`, `(4,4) -> K=(-1,1), norm2=2`, Witness `(P=9, N=9, cancel_ralg=16, r_trunc=0)` on `(4,4)`, total cancelled Witness mass `wit_cancel25=1256` across the 25 non-commuting states, and `orth_zero_cross=64/64`, `orth_nonzero_cross=0/64`. Writes deterministic `braid_64_crossing.tsv` (65 lines), `braid_counterexamples.tsv` (26 lines preserving all 25 counterexamples), and 2 canonical 128-byte `OMAR01` capsules (`braid_m7.omar`, `braid_orth.omar`, opcode `2` `BRAID`) verified by `artisan_spec_check --verify-omar`.
2. **Native Zero-Lean Crossing Proof Generator (`seed/ng/om2/artisan_braid_proof.om`):** Verifies signed vs shifted-`Nat` (`bias=64`) parity, non-saturation (`ba0 <= ab0` and `ab1 <= ba1`), exact DEC loop identity, orthogonal zero-crossing, and `(4,4)` commutator/norm2 bounds, then dynamically emits `artisan_a2_crossing.espec` (`13 defs`, `64 thms`, `axiom_optin 0`) proving the universal `Int` DEC loop identity `C(x) = K_{A,B}(x)`, exact `(4,4)` commutator `K=(-1,1)` and `||K||_2^2 = 2`, the full 64-state M7 partition (`39` zero / `25` nonzero, `64/64` sign-exact and DEC-exact), restricted orthogonal zero-crossing (`64/64` + universal decoupled step commutativity), and universal 4-channel Witness total mass and net conservation across the crossing loop.
3. **Zero-Lean Native `OMEV01` Proof Slab (`docs/evidence/artisan-a2/artisan_a2_crossing.omev`):** Compiled by unforked `evidentia_frontend emit` and verified by unforked `evidentia_kernel --verify` (`thms=64`, `used_axioms=NONE`, `lean_checked=0`), paired with two broken-model negative `.espec` controls (`neg_false_commute_m7.espec` and `neg_false_norm_zero.espec`, both refused `rc=76`), a 1-bit slab tamper control (`rc=74`), a runtime false-commutation negative control (`--neg-fake-commute`, `rc=75`), and a 1-byte tampered `OMAR01` control (`rc=73`).

## Scope, Effect, and Audit Verdicts

- **Effect:** `100% (9 of 9)` Milestone A2 gate checks passing via `sh tests/artisan/gate_a2.sh` (including full zero-regression re-runs of `tests/artisan/gate_a0.sh` and `tests/artisan/gate_a1.sh`).
- **Execution Scope:** `CPU_ONLY` (DGX Spark Grace ARM64 CPU). **GPU Qualification:** `verdict: NOT_RUN` (`CPU_ONLY`, `XID_DELTA=0`; Milestone A2 is an exact integer crossing calculus engine, `OMAR01` capsule emitter, and native zero-Lean `OMEV01` proof gate requiring no GPU kernel execution).
- **Zero-Lean Proof Oracle (`evidentia_kernel --verify`):** `EVIDENTIA_KERNEL_VERIFY: PASS thms=64 inds=2 axioms_mask=0x0000000000000000 used_axioms=NONE kernel_sha256=0e664d3d3f6fd46e84827787ae446e7ca0c2f436aebf121c8f967574a6057cc8 proof_sha256=361e8b16ae0c39cf4b574968d017c46cdf81d1e30b07155469ee9f465053a099` (`lean_checked=0`, zero Lean binaries invoked).
- **Static Inspection (`~/.local/bin/omega-inspector scan --strict --json`):**
  - `seed/ng/om4/artisan_braid.om`: `verdict: "CLEAN"`, `rc: 0`, `functions: 45`, `edges: 80`, `max_regs: 13`, `reg_warn: 2`, `reg_over: 0`, `spill_regs: 0`, `param_over6: 0`, `decl_after_fn: 0`, `nested_new: 0`, `long_ident: 0`, `eager_bounds: 0`, `unbounded_while: 0`, `witt_xor_guard: 0`, `call_cycles: 0`, `zeon_retry_trap: 0`, `err16_syntax: 0`, `err11_ambig: 0`, `err9_params: 0`, `err25_target: 0`.
  - `seed/ng/om2/artisan_braid_proof.om`: `verdict: "CLEAN"`, `rc: 0`, `functions: 41`, `edges: 95`, `max_regs: 11`, `reg_warn: 0`, `reg_over: 0`, `spill_regs: 0`, `param_over6: 0`, `decl_after_fn: 0`, `nested_new: 0`, `long_ident: 0`, `eager_bounds: 0`, `unbounded_while: 0`, `witt_xor_guard: 0`, `call_cycles: 0`, `zeon_retry_trap: 0`, `err16_syntax: 0`, `err11_ambig: 0`, `err9_params: 0`, `err25_target: 0`.
- **Frozen Seed and License Integrity:**
  - `seed/out/omc` SHA-256: `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` (untouched)
  - `LICENSE` (`Apache-2.0 WITH LLVM-exception`) SHA-256: `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2` (untouched, `NOTICE` preserved)

## Verified Artifact Digests (SHA-256)

| Artifact | Size (B) | SHA-256 |
| :--- | ---: | :--- |
| Compiled `artisan_braid` ELF (`seed/out/omc`) | 24,212 | `2c5f58ceec6c1cd97897aa1c81fc751b3125b0df51ad4f9d4753768e6bbaff2a` |
| Compiled `artisan_braid_proof` ELF (`seed/out/omc`) | 31,600 | `131fbc0df1db934761fede67bd94232724aa1ad5980ce72aea30099038af4a1f` |
| `seed/ng/om4/artisan_braid.om` | Pure OM-2 | `38e0406aa48bffe395187066eaf41868a7c99d9c566736dc5a985a88b5bb1219` |
| `seed/ng/om2/artisan_braid_proof.om` | Pure OM-2 | `55ab3d20786f846a30e40135558805eb3728283e7d34192fe0680abe388dfbe6` |
| `tests/artisan/gate_a2.sh` | POSIX sh | `ed33845d68482ed74a44e2d7caa887102cefac72e63f09a25ace66bd78e8cc26` |
| `docs/evidence/artisan-a2/artisan_a2_crossing.espec` | 13,958 | `3d032425611ea7428e8b772b8e31dee47a99ac5ee986e83587acfad96f120aae` |
| `docs/evidence/artisan-a2/artisan_a2_crossing.omev` | 139,032 | `361e8b16ae0c39cf4b574968d017c46cdf81d1e30b07155469ee9f465053a099` |
| `docs/evidence/artisan-a2/neg_false_commute_m7.espec` | 494 | `c2b201a12fce7f46003b815eb524105cb6385dfbe58480d3f5a6f59ec84aa6fd` |
| `docs/evidence/artisan-a2/neg_false_norm_zero.espec` | 853 | `4a96a51ec3ab8ca9f9fca2dce0e3dc482bbfc7197abaf1e6dbc3f843232a3fb6` |
| `docs/evidence/artisan-a2/braid_64_crossing.tsv` | 2,844 | `16a38742bb65e9c010f707b340a22dfec279ad61a952bb8c04922b430b05fa6b` |
| `docs/evidence/artisan-a2/braid_counterexamples.tsv` | 1,244 | `269b5797dc6be872d2d2d9ad4331d3e6f4d965c4de9684872d38d1ff4707ed25` |
| `docs/evidence/artisan-a2/braid_m7.omar` | 128 | `d6322d5ba355c587f206a594e3cfdbbc549547accb6fd31b2f7a84b720fe5647` |
| `docs/evidence/artisan-a2/braid_orth.omar` | 128 | `f49a2d7ff17e2e581700c19b6d7c4fa9d912b8e6cd0799063be9568c49b36df7` |

## Positive and Negative Control Verification Matrix

| Control | Mode / Input | Expected Exit | Observed Exit | Outcome |
| :--- | :--- | ---: | ---: | :--- |
| Crossing engine selftest | `artisan_braid --selftest` | `0` | `0` | `states=64 zero_cross=39 nonzero_cross=25 dec_loop_exact=64/64 (4,4)->K=(-1,1) norm2=2 wit_cancel25=1256 orth=64/64` |
| Deterministic TSVs + 2x `OMAR01` | `artisan_braid --run` (x2) + `artisan_spec_check --verify-omar` | `0` | `0` | Bit-exact `braid_64_crossing.tsv` (65 lines), `braid_counterexamples.tsv` (26 lines), 2/2 `OMAR01` 128B (`op=2 obs=247 wit=63 ret=7`) |
| Neg 1: tampered braid capsule | 1-byte `dd` tamper on `braid_m7.omar` -> `--verify-omar` | `73` | `73` | Checksum tamper refused |
| Neg 2: fake commutation assertion | `artisan_braid --neg-fake-commute` | `75` | `75` | False `K == 0` assertion on coupled M7 refused (`nonzero_cross=25`) |
| Native proof generator selftest | `artisan_braid_proof --selftest` | `0` | `0` | `ARTISAN_A2_PROOF_PASS checks=6/6 states=64 zero=39 nonzero=25 dec=64/64 orth_zero=64/64 defs=13 thms=64` |
| Native `OMEV01` positive | `evidentia_kernel --verify artisan_a2_crossing.omev` | `0` | `0` | `PASS thms=64 used_axioms=NONE lean_checked=0` |
| Native `OMEV01` neg 1 | `neg_false_commute_m7.espec` -> `evidentia_kernel --verify` | `76` | `76` | False `K(4,4) = (0,0)` claim refused |
| Native `OMEV01` neg 2 | `neg_false_norm_zero.espec` -> `evidentia_kernel --verify` | `76` | `76` | False `||K(4,4)||_2^2 = 0` claim refused |
| Native `OMEV01` neg 3 | 1-bit tampered `artisan_a2_crossing.omev` -> `evidentia_kernel --verify` | `74` | `74` | Slab checksum tamper refused |
| Milestone A0 & A1 regression | `sh tests/artisan/gate_a0.sh` & `sh tests/artisan/gate_a1.sh` | `0` | `0` | `A0_GATE_PASS checks=8/8` and `A1_GATE_PASS checks=9/9` |

## Reproduction Commands

```sh
timeout --kill-after=10s 120s sh tests/artisan/gate_a2.sh
shasum -a 256 -c docs/evidence/artisan-a2/SHA256SUMS.txt
node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js docs/evidence/artisan-a2/A2_RECEIPT.md
```
