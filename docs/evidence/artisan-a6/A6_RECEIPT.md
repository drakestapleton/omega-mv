# Milestone A6 Receipt: Backward Chemical Retrosynthesis (`SYNTHESIZE`, `opcode=13`, 3x `OMAR01`, Obstruction Witnesses, and Zero-Lean `OMEV01` Proof)

## What This Unlocks

Milestone A6 turns goal-directed mechanism construction into an automated, proof-carrying backward planner. Given a formal `OM4C01` target postcondition, an `ObserverMask`, a 6-bit Witness preservation contract, strict individual retention, a cost ceiling, and a finite primitive library `F`, `SYNTHESIZE` (`opcode=13`) works backward from the target behavior to peel outer reactions into subgoals solvable from `F` instead of relying on hardcoded templates. When a target is realizable within budget, it emits a verified executable operator tree and a canonical 128-byte `OMAR01` recipe capsule. When a target is impossible under the active primitive library or cost budget, it refuses fail-closed and outputs an explicit mathematical obstruction witness explaining why no derivation can exist. Everything executes natively in Pure Seeded OM-2 with zero Python, zero C/gcc, zero Node in the gate, and zero Lean anywhere in the proof path:

1. **Pure Seeded OM-2 Backward Retrosynthesis Engine (`seed/ng/om4/artisan_synth.om`):** Searches backward from `OM4C01`-bound postconditions across both the M7 rank-1 mechanism domain (`{A, B}`) and the Boolean circuit domain (`{AND, XOR, OR}`):
   - `TARGET_WEAVE_AB`: from target `(4,4) -> (-1,0)` and `64/64` idempotence over `{A, B}`, peels outer reaction `B` and solves preimage subgoal `A` to synthesize `B(A(x))` (depth `2`, cost `2`, verified `64/64` idempotence).
   - `TARGET_WEAVE_BA`: from target `(4,4) -> (0,-1)` and `64/64` idempotence over `{A, B}`, peels outer reaction `A` and solves preimage subgoal `B` to synthesize `A(B(x))` (depth `2`, cost `2`, verified `64/64` idempotence).
   - `TARGET_DIST_MASK`: from M6 masked-XOR truth table `0x60` (`(a XOR b) AND m`) over `{AND, XOR}` with zero-leakage mask isolation (`m=0 => intermediate=0`), peels outer `XOR` into conjugate subgoals `AND(a,m)` (`0xA0`) and `AND(b,m)` (`0xC0`) to synthesize `((a&m)^(b&m))` (depth `3`, cost `3`, executed dynamically via an iterative zero-recursion AST interpreter across `8/8` Boolean inputs and `256/256` 8-bit inputs).
   - Writes deterministic `docs/evidence/artisan-a6/synth_plans.tsv` (6 lines: header plus 3 admitted plans and 2 audited obstructions) and 3 canonical 128-byte `OMAR01` capsules (`synth_weave_ab.omar`, `synth_weave_ba.omar`, `synth_dist_mask.omar`, `op=13`, `obs=255`, `wit=63`, `ret=15`) verified by `artisan_spec_check --verify-omar`.
   - Enforces fail-closed obstruction reporting: `--neg-unsat-parity` restricts `F` to monotone `{AND, OR}`, exhausts the backward search, dynamically scans `target_tt` to extract the minimal monotonicity obstruction witness `(a=1,b=0,m=1)->1` vs `(a=1,b=1,m=1)->0`, and refuses (`rc=76`); `--neg-over-budget` bounds `TARGET_DIST_MASK` to cost ceiling `1` and refuses (`rc=77`, `OBSTRUCTION_COST_CEILING`).
2. **Native Zero-Lean Retrosynthesis Proof Generator (`seed/ng/om2/artisan_synth_proof.om`):** Independently verifies all M7 postconditions and `64/64` idempotence bounds, `8/8` Boolean and Nat distributive parity, `16/16` monotonicity of `{AND, OR}`, and the `(1,0,1) <= (1,1,1)` obstruction witness, then emits `artisan_a6_synth.espec` (`16 defs`, `64 thms`, `axiom_optin 0`) covering all 3 synthesized trees, exhaustive `16/16` monotonicity preservation for both `AND` and `OR`, the masked-XOR monotonicity obstruction (both Boolean and linear Farkas `False`), and linear Farkas cost admissibility and infeasibility (`cost=3 > ceiling=1`).
3. **Zero-Lean Native `OMEV01` Proof Slab (`docs/evidence/artisan-a6/artisan_a6_synth.omev`):** Compiled by unforked `evidentia_frontend emit` and verified by unforked `evidentia_kernel --verify` (`thms=64`, `used_axioms=NONE`, `lean_checked=0`), paired with two broken-model negative `.espec` controls (`neg_monotone_xor.espec` and `neg_over_budget.espec`, both refused `rc=76`), a 1-bit slab tamper control (`rc=74`), runtime obstruction controls (`rc=76`, `rc=77`), and a 1-byte tampered `OMAR01` control (`rc=73`).

## Scope, Effect, and Audit Verdicts

- **Effect:** `100% (9 of 9)` Milestone A6 gate checks passing via `sh tests/artisan/gate_a6.sh` (including full zero-regression re-runs of `tests/artisan/gate_a0.sh`, `tests/artisan/gate_a1.sh`, and `tests/artisan/gate_a2.sh`).
- **Execution Scope:** `CPU_ONLY` (DGX Spark Grace ARM64 CPU). **GPU Qualification:** `verdict: NOT_RUN` (`CPU_ONLY`, `XID_DELTA=0`; Milestone A6 is an exact integer/Boolean backward retrosynthesis engine, `OMAR01` capsule emitter, and native zero-Lean `OMEV01` proof gate requiring no GPU kernel execution).
- **Zero-Lean Proof Oracle (`evidentia_kernel --verify`):** `EVIDENTIA_KERNEL_VERIFY: PASS thms=64 inds=2 axioms_mask=0x0000000000000000 used_axioms=NONE kernel_sha256=0e664d3d3f6fd46e84827787ae446e7ca0c2f436aebf121c8f967574a6057cc8 proof_sha256=682f62b6766e92b763029bd0169fe27e1b0b89123a5cd4057fd9ba0187efb0dd` (`lean_checked=0`, zero Lean binaries invoked).
- **Static Inspection (`~/.local/bin/omega-inspector scan --strict --json`):**
  - `seed/ng/om4/artisan_synth.om`: `verdict: "CLEAN"`, `rc: 0`, `functions: 74`, `edges: 129`, `max_regs: 12`, `reg_warn: 2`, `reg_over: 0`, `spill_regs: 0`, `param_over6: 0`, `decl_after_fn: 0`, `nested_new: 0`, `long_ident: 0`, `eager_bounds: 0`, `unbounded_while: 0`, `witt_xor_guard: 0`, `call_cycles: 0`, `zeon_retry_trap: 0`, `err16_syntax: 0`, `err11_ambig: 0`, `err9_params: 0`, `err25_target: 0`.
  - `seed/ng/om2/artisan_synth_proof.om`: `verdict: "CLEAN"`, `rc: 0`, `functions: 31`, `edges: 59`, `max_regs: 11`, `reg_warn: 0`, `reg_over: 0`, `spill_regs: 0`, `param_over6: 0`, `decl_after_fn: 0`, `nested_new: 0`, `long_ident: 0`, `eager_bounds: 0`, `unbounded_while: 0`, `witt_xor_guard: 0`, `call_cycles: 0`, `zeon_retry_trap: 0`, `err16_syntax: 0`, `err11_ambig: 0`, `err9_params: 0`, `err25_target: 0`.
- **Frozen Seed and License Integrity:**
  - `seed/out/omc` SHA-256: `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` (untouched)
  - `LICENSE` (`Apache-2.0 WITH LLVM-exception`) SHA-256: `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2` (untouched, `NOTICE` preserved)

## Verified Artifact Digests (SHA-256)

| Artifact | Size (B) | SHA-256 |
| :--- | ---: | :--- |
| Compiled `artisan_synth` ELF (`seed/out/omc`) | 34,824 | `83b20086cf6e6574434550ed16645390669300dc42a027dda82fe9f051eb88e0` |
| Compiled `artisan_synth_proof` ELF (`seed/out/omc`) | 22,868 | `ac30eb9b4b5b97464a10698f799dad00edafa6712e4a1d661ed36c3e77199cb8` |
| `seed/ng/om4/artisan_synth.om` | Pure OM-2 | `c922c8bee0a2ef3cdb6b9d1166f0c6d6076493a93758d4af2e7c332dc7de09a2` |
| `seed/ng/om2/artisan_synth_proof.om` | Pure OM-2 | `542d306ee5c64c5b4df6da75403830f544b5699aee029ef55fe49cd519fb621f` |
| `tests/artisan/gate_a6.sh` | POSIX sh | `ca2b7ed378969a2e9975d3dea8dcab7378cb3d1fd7808ff30ec95e5d2100aa16` |
| `docs/evidence/artisan-a6/artisan_a6_synth.espec` | 10,080 | `8af8e7efb4d6e48027cb79da1734b4e7963de93620ccdea8e2ce370d7b8f67e7` |
| `docs/evidence/artisan-a6/artisan_a6_synth.omev` | 108,024 | `682f62b6766e92b763029bd0169fe27e1b0b89123a5cd4057fd9ba0187efb0dd` |
| `docs/evidence/artisan-a6/neg_monotone_xor.espec` | 493 | `cbc673305d295393b2fe50c9193fc0175a90bd89e4e4e6f9a9bcd75536673d59` |
| `docs/evidence/artisan-a6/neg_over_budget.espec` | 381 | `b9925223de4f93a8aaddbc1f14a49404ab89c7f62ffc50f9084ba50f788dbb2c` |
| `docs/evidence/artisan-a6/synth_plans.tsv` | 508 | `105893bd5c3e2091e6209ca37b9aa9a10e4c982c527e685c1453dfd0400800c2` |
| `docs/evidence/artisan-a6/synth_weave_ab.omar` | 128 | `d158e9436f0c974266e16ba7e491897d6e5e1cc51578af845b8581ac046eed2d` |
| `docs/evidence/artisan-a6/synth_weave_ba.omar` | 128 | `c3e28fe2377c1cd859bebec1d54e84f76986756ca8ed57ce7cfbe3e44d0e912e` |
| `docs/evidence/artisan-a6/synth_dist_mask.omar` | 128 | `dc17f99f65d702844561e989f95021bfbd3fe79710c2c7b67e16f18b65702e8c` |

## Positive and Negative Control Verification Matrix

| Control | Mode / Input | Expected Exit | Observed Exit | Outcome |
| :--- | :--- | ---: | ---: | :--- |
| Retrosynthesis selftest | `artisan_synth --selftest` | `0` | `0` | `targets=3/3 weave_ab=B(A(x)):d2:c2:64/64 weave_ba=A(B(x)):d2:c2:64/64 dist_mask=((a&m)^(b&m)):d3:c3:8/8:256/256` |
| Deterministic TSV + 3x `OMAR01` | `artisan_synth --run` (x2) + `artisan_spec_check --verify-omar` | `0` | `0` | Bit-exact `synth_plans.tsv` (6 lines), 3/3 `OMAR01` 128B (`op=13 obs=255 wit=63 ret=15`) |
| Neg 1: monotone parity obstruction | `artisan_synth --neg-unsat-parity` | `76` | `76` | `OBSTRUCTION_MONOTONE_PARITY target=TARGET_DIST_MASK lib={AND,OR} w1=(1,0,1)->1 w2=(1,1,1)->0 rc=76` |
| Neg 2: over-budget obstruction | `artisan_synth --neg-over-budget` | `77` | `77` | `OBSTRUCTION_COST_CEILING target=TARGET_DIST_MASK lib={AND,XOR} budget=1 rc=77` |
| Neg 3: tampered synth capsule | 1-byte `dd` tamper on `synth_dist_mask.omar` -> `--verify-omar` | `73` | `73` | Checksum tamper refused |
| Native proof generator selftest | `artisan_synth_proof --selftest` | `0` | `0` | `ARTISAN_A6_PROOF_PASS checks=6/6 ab_idemp=64/64 ba_idemp=64/64 dist_bool=8/8 mono_and=16/16 mono_or=16/16 defs=16 thms=64` |
| Native `OMEV01` positive | `evidentia_kernel --verify artisan_a6_synth.omev` | `0` | `0` | `PASS thms=64 used_axioms=NONE lean_checked=0` |
| Native `OMEV01` neg 1 | `neg_monotone_xor.espec` -> `evidentia_kernel --verify` | `76` | `76` | False monotone `f(1,0,1) <= f(1,1,1)` claim refused |
| Native `OMEV01` neg 2 | `neg_over_budget.espec` -> `evidentia_kernel --verify` | `76` | `76` | False `cost=3 <= ceiling=1` Farkas claim refused |
| Native `OMEV01` neg 3 | 1-bit tampered `artisan_a6_synth.omev` -> `evidentia_kernel --verify` | `74` | `74` | Slab checksum tamper refused |
| Milestone A0, A1, A2 regression | `sh tests/artisan/gate_a0.sh`, `gate_a1.sh`, `gate_a2.sh` | `0` | `0` | `A0_GATE_PASS checks=8/8`, `A1_GATE_PASS checks=9/9`, `A2_GATE_PASS checks=9/9` |

## Reproduction Commands

```sh
timeout --kill-after=10s 120s sh tests/artisan/gate_a6.sh
shasum -a 256 -c docs/evidence/artisan-a6/SHA256SUMS.txt
node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js check docs/evidence/artisan-a6/A6_RECEIPT.md
```
