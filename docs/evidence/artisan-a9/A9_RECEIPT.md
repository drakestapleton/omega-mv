# Milestone A9 Part 1 Receipt: Symbolic Blind Autonomous Construction Discovery

## What This Unlocks

Milestone A9 Part 1 delivers an unscripted, blind Pure Seeded OM-2 symbolic discovery loop (`seed/ng/om4/artisan_discover.om`) that searches a depth 1..3 grammar of Artisan operator ASTs using only a 12-point public training slice, dynamically emits standalone Pure-OM-2 source code and native zero-Lean `OMEV01` proof slabs for every shortlisted candidate, compiles each candidate with pinned `seed/out/omc`, binds each proof into a 128-byte `OM4C01` capability capsule, and submits every compiled ELF blind to the Milestone A8 Independent Breaker (`artisan_breaker --eval-elf`) against the 72-case sealed suite (`docs/evidence/artisan-a8/sealed_suite_a8.tsv`).

1. **Zero Prewritten Winning Recipes and Strict Blindness:** `artisan_discover.om` enumerates 15 depth 1..3 ASTs over primitives `{ID, A, B}` and combinators `{PAR, SEQ}`, scores every AST solely against the 12 public training pairs in `docs/evidence/artisan-a9/public_train_a9.tsv`, and never opens `sealed_suite_a8.tsv`. Six low-scoring ASTs (`ID`, `A`, `B`, `SEQ(A,A)`, `SEQ(B,B)`, `PAR(SEQ(A,B),B)`) are pruned at `< 8/12`; the remaining nine are dynamically lowered to `.om`, compiled to native AArch64 ELFs, bound to native zero-Lean `.omev` + `OM4C01`, and submitted blind to `artisan_breaker`.
2. **Real Blind Rejections Logged with Cryptographic Digests:** Six shortlisted compiled ELFs (`PAR(A,B)`, `SEQ(B,A)`, `SEQ(PAR(A,B),A)`, `SEQ(PAR(A,B),B)`, `SEQ(SEQ(B,A),A)`, `SEQ(SEQ(B,A),B)`) clear the 9/12 public training filter and pass capsule and Evidentia checks, then are caught and rejected blind by `artisan_breaker` (`rc=75`, `REJECT_SEALED_CASE_FAIL`, `31/72` on the unseen 72-case sealed suite) and logged in `docs/evidence/artisan-a9/A9_SYMBOLIC_LEDGER.tsv` with full 64-hex SHA-256 digests.
3. **Autonomous Discovery, Cost Reduction, and Native Zero-Lean Proof:** Three compiled candidates pass `artisan_breaker` blind (`ADMIT`, `rc=0`, `72/72`, including all 8 unseen out-of-grid points). Minimum-cost selection chooses `SEQ(A,B)` (`cand_id=4`, operator `cost=2`, `3,912`-byte ELF, breaker `wall_us=1304`) over the redundant depth-3 admitted baseline `SEQ(SEQ(A,B),B)` (`cand_id=11`, operator `cost=3`, `3,956`-byte ELF, breaker `wall_us=1373`), achieving a 33.3% operator-cost reduction (`3 -> 2`) and 44-byte smaller ELF. Its synthesized `discovered_symbolic.omev` passes unforked `evidentia_kernel --verify` (`17/17` theorems, `used_axioms=NONE`, `lean_checked=0`), and its 128-byte `discovered_symbolic.omar` (`op=13 SYNTHESIZE`) passes `artisan_spec_check --verify-omar`.

## Scope, Effect, and Audit Verdicts

- **Effect:** `100% (9 of 9)` Milestone A9 Part 1 gate checks passing via `sh tests/artisan/gate_a9.sh` (including 6/6 real blind rejections, 3/3 blind admissions, bit-exact artifact parity, 4/4 fail-closed negative controls, and full zero-regression re-run of `gate_a8.sh` + A0/A1/A2/A6/A7).
- **Execution Scope:** `CPU_ONLY` (DGX Spark Grace ARM64 CPU native ELF compilation, blind OS subprocess execution via `artisan_breaker`, and unforked `evidentia_kernel` verification). **GPU Qualification:** `verdict: NOT_RUN` (`CPU_ONLY`, `XID_DELTA=0`; symbolic grammar search and OS-isolated ELF breaking require no GPU kernel execution).
- **Zero-Lean Proof Oracle (`evidentia_kernel --verify` on `discovered_symbolic.omev`):** `EVIDENTIA_KERNEL_VERIFY: PASS thms=17 inds=2 axioms_mask=0x0000000000000000 used_axioms=NONE kernel_sha256=0e664d3d3f6fd46e84827787ae446e7ca0c2f436aebf121c8f967574a6057cc8 proof_sha256=f964dd44d46f71bccff21d6948f4bc2afdfdb9151b6ece759091bb66aa80c593` (`lean_checked=0`, zero Lean invoked).
- **Static Inspection (`~/.local/bin/omega-inspector scan --strict --json`):**
  - `seed/ng/om4/artisan_discover.om`: `verdict: "CLEAN"`, `rc: 0`, `functions: 79`, `edges: 124`, `max_regs: 15`, `reg_warn: 6`, `reg_over: 0`, `spill_regs: 0`, `param_over6: 0`, `decl_after_fn: 0`, `nested_new: 0`, `long_ident: 0`, `eager_bounds: 0`, `unbounded_while: 0`, `witt_xor_guard: 0`, `call_cycles: 0`, `zeon_retry_trap: 0`, `err16_syntax: 0`, `err11_ambig: 0`, `err9_params: 0`, `err25_target: 0`.
  - `docs/evidence/artisan-a9/discovered_symbolic.om` (dynamically generated winner): `verdict: "CLEAN"`, `rc: 0`, `functions: 13`, `edges: 14`, `max_regs: 10`, `reg_warn: 0`, `reg_over: 0`, `spill_regs: 0`, `param_over6: 0`, `decl_after_fn: 0`, `nested_new: 0`, `long_ident: 0`, `eager_bounds: 0`, `unbounded_while: 0`, `witt_xor_guard: 0`, `call_cycles: 0`, `zeon_retry_trap: 0`, `err16_syntax: 0`, `err11_ambig: 0`, `err9_params: 0`, `err25_target: 0`.
- **Frozen Seed and License Integrity:**
  - `seed/out/omc` SHA-256: `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` (untouched)
  - `LICENSE` (`Apache-2.0 WITH LLVM-exception`) SHA-256: `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2` (untouched, `NOTICE` preserved)

## Grammar Search and Blind Breaker Outcomes

| `cand_id` | Expression | Depth | Cost | Public Train | Submitted | Breaker Exit | Sealed Cases | ELF Size | Role |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---|
| 0 | `ID` | 1 | 0 | `4/12` | No | `0` | `N/A` | `0` | `PRUNED` |
| 1 | `A` | 1 | 1 | `7/12` | No | `0` | `N/A` | `0` | `PRUNED` |
| 2 | `B` | 1 | 1 | `6/12` | No | `0` | `N/A` | `0` | `PRUNED` |
| 3 | `PAR(A,B)` | 2 | 2 | `9/12` | Yes | `75` | `31/72` | `3,868` | `REJECTED_BLIND` |
| 4 | `SEQ(A,B)` | 2 | 2 | `12/12` | Yes | `0` | `72/72` | `3,912` | `WINNER_MIN_COST` |
| 5 | `SEQ(B,A)` | 2 | 2 | `9/12` | Yes | `75` | `31/72` | `3,912` | `REJECTED_BLIND` |
| 6 | `SEQ(A,A)` | 2 | 2 | `7/12` | No | `0` | `N/A` | `0` | `PRUNED` |
| 7 | `SEQ(B,B)` | 2 | 2 | `6/12` | No | `0` | `N/A` | `0` | `PRUNED` |
| 8 | `SEQ(PAR(A,B),A)` | 3 | 3 | `9/12` | Yes | `75` | `31/72` | `3,912` | `REJECTED_BLIND` |
| 9 | `SEQ(PAR(A,B),B)` | 3 | 3 | `9/12` | Yes | `75` | `31/72` | `3,912` | `REJECTED_BLIND` |
| 10 | `SEQ(SEQ(A,B),A)` | 3 | 3 | `12/12` | Yes | `0` | `72/72` | `3,956` | `ADMITTED_ALT` |
| 11 | `SEQ(SEQ(A,B),B)` | 3 | 3 | `12/12` | Yes | `0` | `72/72` | `3,956` | `BASELINE_REDUNDANT` |
| 12 | `SEQ(SEQ(B,A),A)` | 3 | 3 | `9/12` | Yes | `75` | `31/72` | `3,956` | `REJECTED_BLIND` |
| 13 | `SEQ(SEQ(B,A),B)` | 3 | 3 | `9/12` | Yes | `75` | `31/72` | `3,956` | `REJECTED_BLIND` |
| 14 | `PAR(SEQ(A,B),B)` | 3 | 3 | `7/12` | No | `0` | `N/A` | `0` | `PRUNED` |

## Verified Artifact Digests (SHA-256)

| Artifact | Size (bytes) | SHA-256 |
|---|---:|---|
| Compiled `artisan_discover` ELF (`seed/out/omc`) | 61,576 | `16ba6d08b3135d4e9f3fd685ec9a9f029bd51f6895b8347175bbc6f7c54236f2` |
| Compiled winning `cand_4` (`SEQ(A,B)`) ELF | 3,912 | `0693de00da77b2105d8f21fd0659692ced848bd7cfb2482da41a4f45ac72e0e9` |
| Compiled baseline `cand_11` (`SEQ(SEQ(A,B),B)`) ELF | 3,956 | `0d9deab4e928250b78a3e3d7e4f4a2025cbc35ec48ad6bf4cef797a2df48f43a` |
| `seed/ng/om4/artisan_discover.om` | 44,345 | `84bf2c4bd893ca6d04273ad8b7787a4694e4f1f7d0158abb94debade5402b2eb` |
| `tests/artisan/gate_a9.sh` | 12,317 | `b15fa2f6900975c5d84851cb2c6126246a21f1b4ca8ed0a86791f6d17a600ccd` |
| `docs/evidence/artisan-a9/public_train_a9.tsv` | 221 | `1b50658b28e5313fbf3040e53e57a4bba3970dc9094e60685dec53a261616d2d` |
| `docs/evidence/artisan-a9/A9_SYMBOLIC_LEDGER.tsv` | 1,791 | `7ed1480d39b45db4aafc5538be12ce1c101736dfbc16dbf19afc163e97bdb45a` |
| `docs/evidence/artisan-a9/A9_DISCOVERY_SUMMARY.tsv` | 934 | `cb3e36360b76203eed50cd93380d19f8caa541ca29fa7a3cfc247d0dc1fb02e2` |
| `docs/evidence/artisan-a9/discovered_symbolic.om` | 3,588 | `96ffa4bd198131414cef2c9c00c5f244ff61f75f6c86472101c6b3451fe3c077` |
| `docs/evidence/artisan-a9/discovered_symbolic.espec` | 1,781 | `40eba1703a2c9b2b8751c9bed22846819b0f53961aa22d1f023f97904a78aa33` |
| `docs/evidence/artisan-a9/discovered_symbolic.omev` | 14,424 | `f964dd44d46f71bccff21d6948f4bc2afdfdb9151b6ece759091bb66aa80c593` |
| `docs/evidence/artisan-a9/discovered_symbolic.om4c` | 128 | `3050ccaac881c9c42508c4dc1ad15ca83471b7f25b6ed02382db8e3c375451aa` |
| `docs/evidence/artisan-a9/discovered_symbolic.omar` | 128 | `d2a1382a0bafe093804419cd6d488f5183122a82bb153017c7057fd34d49b3f3` |

## Negative Controls and Zero-Regression Checks

| Control | Input | Expected Exit | Observed Exit | Outcome |
|---|---|---:|---:|---|
| Unsatisfiable public training slice | 12 shifted targets (`+99`) | `75` | `75` | Refused fail-closed; no winner `.omar` emitted |
| Missing public training file | nonexistent path | `11` | `11` | Refused fail-closed with I/O error |
| Tampered winner `OMAR01` | 1-byte flip at offset 52 | `73` | `73` | `artisan_spec_check --verify-omar` rejected |
| Tampered winner `OMEV01` | 1-bit flip at offset 64 | `74` | `74` | Unforked `evidentia_kernel --verify` rejected |
| Regression suite (`gate_a8.sh` + A0/A1/A2/A6/A7) | Full prior Artisan gates | `0` | `0` | All prior gates PASS |

## Reproduction Commands

```sh
timeout --kill-after=10s 120s sh tests/artisan/gate_a9.sh
shasum -a 256 -c docs/evidence/artisan-a9/SHA256SUMS.txt
node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js check docs/evidence/artisan-a9/A9_RECEIPT.md
```
