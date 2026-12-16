# Milestone A1 Receipt: Literal Functional Weaving (`T_par`, `T_AB`, `T_BA`), `OMAR01` Capsules, and Zero-Lean `OMEV01` Proof

## What This Unlocks

Milestone A1 proves that two verified zero-gradient rank-1 mechanisms (`A` and `B` extracted in M7) can be woven directly into three distinct composite mechanisms with zero additional parameters and zero gradient updates, while every single weave stays 100% idempotent across the entire 64-state grid and splits into three distinct behaviors on the active quadrant (`25` states 3-way distinct, `39` states identical across all three weaves). Every claim is checked natively in Pure Seeded OM-2 with zero Python, zero C/gcc, zero Node in the gate, and zero Lean anywhere in the proof path:

1. **Literal Functional Weaving Engine (`seed/ng/om4/artisan_weave.om`):** Evaluates the exact 64 M7 grid states `(x_0, x_1) in {-8,-4,0,4,8,12,16,20}^2`, `x_2 = i`, `x_3 = j` across `T_par(x) = A(x) + B(x) - x`, `T_AB(x) = B(A(x))`, and `T_BA(x) = A(B(x))` using exact M7 weights (`w_0=(2,0,0,0), v_0=(-2,-1,0,0)`, `w_1=(0,2,0,0), v_1=(-1,-2,0,0)`, `r=4`, `ReLU`, integer floor-div by 4). Confirms `states=64`, `agree=39`, `distinct3=25`, `idemp_par=64/64`, `idemp_ab=64/64`, `idemp_ba=64/64`, and `(4,4) -> par=(-2,-2), ab=(-1,0), ba=(0,-1)`. Writes deterministic `weave_64_grid.tsv` and emits 3 canonical 128-byte `OMAR01` capsules (`weave_par.omar`, `weave_ab.omar`, `weave_ba.omar`, opcode `1` `WEAVE`) verified by `artisan_spec_check --verify-omar`.
2. **Native Piecewise-Linear Tactic and Proof Generator (`seed/ng/om2/artisan_tactic.om`):** Extends the native OM-2 tactic toolbox without touching pinned M2 files. Verifies signed-integer vs shifted-`Nat` (`EX_NSUB` bias `64`) bit-exact parity across all 64 states, checks linear Farkas refutations, and dynamically emits `artisan_a1_weave.espec` (`15 defs`, `64 thms`, `axiom_optin 0`) covering all `64 x 3 = 192` idempotence obligations, all `39` agreeing states, all `25` 3-way distinct states, exact `(4,4)` witness coordinates, partition identities (`39 + 25 = 64`), and universal `Z^2` Farkas idempotence and non-commutation proofs.
3. **Zero-Lean Native `OMEV01` Proof Slab (`docs/evidence/artisan-a1/artisan_a1_weave.omev`):** Compiled by unforked `evidentia_frontend emit` and verified by unforked `evidentia_kernel --verify` (`thms=64`, `used_axioms=NONE`, `lean_checked=0`), paired with two broken-model negative `.espec` controls (`neg_false_commute.espec` and `neg_broken_idempotence.espec`, both refused `rc=76`), a 1-bit slab tamper control (`rc=74`), a runtime broken-weave negative control (`--neg-broken-weave`, `rc=75`), and a 1-byte tampered `OMAR01` control (`rc=73`).

## Scope, Effect, and Audit Verdicts

- **Effect:** `100% (9 of 9)` Milestone A1 gate checks passing via `sh tests/artisan/gate_a1.sh` (including full zero-regression re-run of `tests/artisan/gate_a0.sh`).
- **Execution Scope:** `CPU_ONLY` (DGX Spark Grace ARM64 CPU). **GPU Qualification:** `verdict: NOT_RUN` (`CPU_ONLY`, `XID_DELTA=0`; Milestone A1 is an exact integer functional weaving engine, `OMAR01` capsule emitter, and native zero-Lean `OMEV01` proof gate requiring no GPU kernel execution).
- **Zero-Lean Proof Oracle (`evidentia_kernel --verify`):** `EVIDENTIA_KERNEL_VERIFY: PASS thms=64 inds=2 axioms_mask=0x0000000000000000 used_axioms=NONE kernel_sha256=0e664d3d3f6fd46e84827787ae446e7ca0c2f436aebf121c8f967574a6057cc8 proof_sha256=2d4288da66c37621827fd31a0776fb6d301f5327876a9c66f8cf0a5fc8d3be89` (`lean_checked=0`, zero Lean binaries invoked).
- **Static Inspection (`~/.local/bin/omega-inspector scan --strict --json`):**
  - `seed/ng/om2/artisan_tactic.om`: `verdict: "CLEAN"`, `rc: 0`, `functions: 46`, `edges: 107`, `max_regs: 13`, `reg_over: 0`, `spill_regs: 0`, `param_over6: 0`, `decl_after_fn: 0`, `nested_new: 0`, `long_ident: 0`, `eager_bounds: 0`, `unbounded_while: 0`, `witt_xor_guard: 0`, `call_cycles: 0`, `zeon_retry_trap: 0`, `err16_syntax: 0`, `err11_ambig: 0`, `err9_params: 0`, `err25_target: 0`.
  - `seed/ng/om4/artisan_weave.om`: `verdict: "CLEAN"`, `rc: 0`, `functions: 44`, `edges: 77`, `max_regs: 11`, `reg_warn: 0`, `reg_over: 0`, `spill_regs: 0`, `param_over6: 0`, `decl_after_fn: 0`, `nested_new: 0`, `long_ident: 0`, `eager_bounds: 0`, `unbounded_while: 0`, `witt_xor_guard: 0`, `call_cycles: 0`, `zeon_retry_trap: 0`, `err16_syntax: 0`, `err11_ambig: 0`, `err9_params: 0`, `err25_target: 0`.
- **Frozen Seed and License Integrity:**
  - `seed/out/omc` SHA-256: `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` (untouched)
  - `LICENSE` (`Apache-2.0 WITH LLVM-exception`) SHA-256: `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2` (untouched, `NOTICE` preserved)

## Verified Artifact Digests (SHA-256)

| Artifact | Size (B) | SHA-256 |
| :--- | ---: | :--- |
| Compiled `artisan_tactic` ELF (`seed/out/omc`) | 31,740 | `8f052f5fbe9fe729e80e1806faaeae8a3641f66dd986575ee94569a44a766fea` |
| Compiled `artisan_weave` ELF (`seed/out/omc`) | 24,768 | `982bae6fd41d7344349a390d7644c3c47173399db5d43450dc43b3e4ae761eaf` |
| `seed/ng/om2/artisan_tactic.om` | Pure OM-2 | `31a5168757308e61da3f5f7e8520e3a59a76f2cfad02ac3f22dd5cd5297cf09c` |
| `seed/ng/om4/artisan_weave.om` | Pure OM-2 | `bd9a8e1f9d792d6efd1bbaee1b49d7953d0e760113f69699259e5acfcc93deca` |
| `tests/artisan/gate_a1.sh` | POSIX sh | `1b65d26d9ad3edcdde02eb845b41e2ce57c1566bdfa740fa48a7c01196abd64a` |
| `docs/evidence/artisan-a1/artisan_a1_weave.espec` | 15,504 | `74fde4256480b90238869c49a4c04ba51d150070c1ed16f94b73c1461ee8c18d` |
| `docs/evidence/artisan-a1/artisan_a1_weave.omev` | 157,272 | `2d4288da66c37621827fd31a0776fb6d301f5327876a9c66f8cf0a5fc8d3be89` |
| `docs/evidence/artisan-a1/neg_false_commute.espec` | 499 | `d1f108a2ce3f54bc5fbc20dbd5a86b5c7cb907dd0cc0f1a07e5f3da63297cdc7` |
| `docs/evidence/artisan-a1/neg_broken_idempotence.espec` | 491 | `2867170ce0556c04a476b3ec16b07c255055f96d03bfe30f7ded85892c0091a5` |
| `docs/evidence/artisan-a1/weave_64_grid.tsv` | 3,135 | `3fd3024f4d7c38ad3fd31803215cbeca1fa168e8bbe7ba7301b2d9f23482d043` |
| `docs/evidence/artisan-a1/weave_par.omar` | 128 | `a0f077d3d55a83a00aa70e52456e35e96520ae1ac7d5de923177c96603e02bd7` |
| `docs/evidence/artisan-a1/weave_ab.omar` | 128 | `ec8072a4557cfcfd1e5b67e58898cebdb5599c80cbc66c98fa9a2eed297b0569` |
| `docs/evidence/artisan-a1/weave_ba.omar` | 128 | `f584ea69086f7682b66065aa85c0ced0b988a430d32e3aba1b146a404ce1eeda` |

## Positive and Negative Control Verification Matrix

| Control | Mode / Input | Expected Exit | Observed Exit | Outcome |
| :--- | :--- | ---: | ---: | :--- |
| Weaving engine selftest | `artisan_weave --selftest` | `0` | `0` | `states=64 agree=39 distinct3=25 idemp=64/64 x3 (4,4)->(-2,-2)/(-1,0)/(0,-1)` |
| Deterministic grid + 3x `OMAR01` | `artisan_weave --run` (x2) + `artisan_spec_check --verify-omar` | `0` | `0` | Bit-exact `weave_64_grid.tsv` (65 lines) & 3/3 `OMAR01` 128B (`op=1 obs=183 wit=63 ret=7`) |
| Neg 1: tampered weave capsule | 1-byte `dd` tamper on `weave_par.omar` -> `--verify-omar` | `73` | `73` | Checksum tamper refused |
| Neg 2: broken weave weights | `artisan_weave --neg-broken-weave` (`v0[0]=+2`) | `75` | `75` | Non-idempotent weave refused (`idemp_par=26/64 idemp_ab=26/64 idemp_ba=30/64`) |
| Native tactic selftest | `artisan_tactic --selftest` | `0` | `0` | `ARTISAN_A1_TACTIC_PASS checks=6/6 states=64 idemp=192/192 agree=39 distinct3=25` |
| Native `OMEV01` positive | `evidentia_kernel --verify artisan_a1_weave.omev` | `0` | `0` | `PASS thms=64 used_axioms=NONE lean_checked=0` |
| Native `OMEV01` neg 1 | `neg_false_commute.espec` -> `evidentia_kernel --verify` | `76` | `76` | False `T_AB(4,4) == T_BA(4,4)` claim refused |
| Native `OMEV01` neg 2 | `neg_broken_idempotence.espec` -> `evidentia_kernel --verify` | `76` | `76` | False idempotence of mutated `v0[0]=+2` operator refused |
| Native `OMEV01` neg 3 | 1-bit tampered `artisan_a1_weave.omev` -> `evidentia_kernel --verify` | `74` | `74` | Slab checksum tamper refused |
| Milestone A0 regression | `sh tests/artisan/gate_a0.sh` | `0` | `0` | `A0_GATE_PASS checks=8/8` |

## Reproduction Commands

```sh
timeout --kill-after=10s 120s sh tests/artisan/gate_a1.sh
shasum -a 256 -c docs/evidence/artisan-a1/SHA256SUMS.txt
node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js docs/evidence/artisan-a1/A1_RECEIPT.md
```
