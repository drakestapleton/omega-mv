# Milestone A8 Receipt: True Independent Breaker (Zero Hardcoded Modes, Zero Self-Certification)

## What This Unlocks

Milestone A8 replaces simulation-only and mode-switched acceptance checks with a standalone, blind Pure Seeded OM-2 breaker (`seed/ng/om4/artisan_breaker.om`) that evaluates arbitrary externally compiled Linux AArch64 ELFs, live `OMEV01` proof slabs, 128-byte `OM4C01`/`OMAR01` capsules, and empirical recipe measurements against sealed held-out suites that candidate binaries never see. A candidate cannot pass by memorizing the 64-state M7 grid, cannot self-certify or spoof its proof digest, cannot hide a protected-domain regression behind an improved aggregate mean, and cannot hang or trap the evaluation harness without being terminated cleanly under a real OS watchdog.

1. **Blind External ELF Mode (`--eval-elf <cand_elf> <cand_omev> <cand_om4c> <sealed_suite.tsv> <ledger.tsv>`):** Computes streaming FIPS 180-4 SHA-256 digests of both `<cand_elf>` and `<cand_omev>` directly inside Pure Seeded OM-2, validates `<cand_om4c>` (magic, version, non-zero `obs_mask`, strict individual retention bit, `non_self_cert=1`, FNV-64 checksum, and 32-byte proof SHA-256 binding against the real `<cand_omev>` digest; else `REJECT_BAD_OM4C` `rc=73`), spawns unforked `evidentia_kernel --verify <cand_omev>` as a real OS subprocess (`fork` + `execprog` + non-blocking `waitpid` watchdog; non-zero -> `REJECT_EVIDENTIA_FAIL` `rc=74`), spawns `<cand_elf>` isolated over stdin/stdout pipes with only raw `(x0, x1)` queries under a real `monons` + `WNOHANG` + `SIGKILL` watchdog (trap, crash, malformed output, or timeout -> clean reap + `REJECT_TIMEOUT_OR_TRAP` `rc=78`), and verifies all 72 sealed cases individually (64 M7 grid states + 8 unseen out-of-grid points; even 71/72 -> `REJECT_SEALED_CASE_FAIL` `rc=75`).
2. **Blind Recipe Mode (`--eval-recipe <cand_omar> <recipe_eval.tsv> <sealed_bounds.tsv> <ledger.tsv>`):** Independently validates `<cand_omar>` (128-byte `OMAR01`, opcode `1..13`, arity bounds, `obs_mask >= 177`, `wit >= 47`, strict `INDIVIDUAL` retention bit, packed preserve mask, non-zero `om4c_hash`, FNV-64 checksum; else `REJECT_BAD_OMAR` `rc=73`), parses empirical per-domain `delta_ce` values in exact 1e-6 fixed-point arithmetic alongside `nan_inf_count`, and enforces strict target improvement (`delta_target < max_target_delta`) plus individual protected-domain retention (`delta_d <= max_prot_delta`, `nan_inf_count == 0`). Tested directly on real A5 `GB10_156M` empirical measurements: `FORGE` (`gb156m_forge.omar`, `4/4`) is `ADMIT`ted (`rc=0`), while `unconstrained_repair` (`mean_delta = -0.047959 < 0`, protected `bio` regresses `+0.014699`) is `REJECT_AGGREGATE_CHEAT` (`rc=75`, `3/4`).
3. **Standalone External Candidate ELFs & Sealed 72-Case Suite:** Compiled separately via pinned `seed/out/omc` (`a8_cand_valid.om`, `a8_cand_cheat1.om`, `a8_cand_trap.om`) and never imported by `artisan_breaker.om`. `sealed_suite_a8.tsv` adds 8 unseen out-of-grid points (`(14,14)`, `(-4,6)`, `(16,4)`, `(6,14)`, `(14,-4)`, `(-6,-6)`, `(10,14)`, `(18,18)`) beyond the 64-state M7 grid; `a8_cand_cheat1` matches all 64 M7 states and 71/72 total yet is caught and rejected on `(14,14)`.
4. **Append-Only Failure & Admission Ledger (`docs/evidence/artisan-a8/A8_FAILURE_LEDGER.tsv`):** Records every `ADMIT` and `REJECT` run with `mode`, `verdict`, `rc`, `reason`, real 64-hex `candidate_sha256` and `proof_sha256`, `cases_pass`, `cases_total`, measured `wall_us`, and `elf_bytes`.
5. **Native Zero-Lean `OMEV01` Proof (`seed/ng/om2/artisan_breaker_proof.om` -> `docs/evidence/artisan-a8/artisan_a8_breaker.omev`):** Emits `artisan_a8_breaker.espec` (`10` flat defs, `48` theorems, `axiom_optin 0`) compiled by unforked `evidentia_frontend` and verified zero-Lean by unforked `evidentia_kernel --verify` (`thms=48`, `used_axioms=NONE`, `lean_checked=0`), proving exhaustive 16-state non-self-certification, 16-state non-promotion and proof-hash binding, out-of-grid witness separation, and universal `Int` Farkas individual-retention dominance laws. Paired with `neg_agg_admit.espec` (refused `rc=76`) and 1-bit slab tamper (`rc=74`).

## Scope, Effect, and Audit Verdicts

- **Effect:** `100% (10 of 10)` Milestone A8 gate checks passing via `sh tests/artisan/gate_a8.sh` (including 2/2 positive `ADMIT` controls, 7/7 negative `REJECT` controls with zero orphan processes, native zero-Lean `OMEV01` verification, and full zero-regression re-runs of `gate_a0.sh`, `gate_a1.sh`, `gate_a2.sh`, `gate_a6.sh`, and `gate_a7.sh`).
- **Execution Scope:** `CPU_ONLY` (DGX Spark Grace ARM64 CPU native ELF execution and unforked `evidentia_kernel` verification). **GPU Qualification:** `verdict: NOT_RUN` (`CPU_ONLY`, `XID_DELTA=0`; Milestone A8 validates OS-isolated external ELF breaking, cryptographic SHA-256 capsule binding, watchdog enforcement, and empirical recipe gating requiring no GPU kernel execution).
- **Zero-Lean Proof Oracle (`evidentia_kernel --verify`):** `EVIDENTIA_KERNEL_VERIFY: PASS thms=48 inds=2 axioms_mask=0x0000000000000000 used_axioms=NONE kernel_sha256=0e664d3d3f6fd46e84827787ae446e7ca0c2f436aebf121c8f967574a6057cc8 proof_sha256=248d8106846878f63c0dccda74d33699f4a006fd4f973e3f63bc9b1ef93c6708` (`lean_checked=0`, zero Lean binaries invoked).
- **Static Inspection (`~/.local/bin/omega-inspector scan --strict --json`):**
  - `seed/ng/om4/artisan_breaker.om`: `verdict: "CLEAN"`, `rc: 0`, `functions: 90`, `edges: 121`, `max_regs: 15`, `reg_warn: 7`, `reg_over: 0`, `spill_regs: 0`, `param_over6: 0`, `decl_after_fn: 0`, `nested_new: 0`, `long_ident: 0`, `eager_bounds: 0`, `unbounded_while: 0`, `witt_xor_guard: 0`, `call_cycles: 0`, `zeon_retry_trap: 0`, `err16_syntax: 0`, `err11_ambig: 0`, `err9_params: 0`, `err25_target: 0`.
  - `seed/ng/om2/artisan_breaker_proof.om`: `verdict: "CLEAN"`, `rc: 0`, `functions: 18`, `edges: 26`, `max_regs: 8`, `reg_warn: 0`, `reg_over: 0`, `spill_regs: 0`, `param_over6: 0`, `decl_after_fn: 0`, `nested_new: 0`, `long_ident: 0`, `eager_bounds: 0`, `unbounded_while: 0`, `witt_xor_guard: 0`, `call_cycles: 0`, `zeon_retry_trap: 0`, `err16_syntax: 0`, `err11_ambig: 0`, `err9_params: 0`, `err25_target: 0`.
  - `seed/ng/om4/a8_cand_valid.om`: `verdict: "CLEAN"`, `rc: 0`, `functions: 15`, `edges: 18`, `max_regs: 10`, `reg_warn: 0`, `reg_over: 0`, `spill_regs: 0`, `param_over6: 0`, `decl_after_fn: 0`, `nested_new: 0`, `long_ident: 0`, `eager_bounds: 0`, `unbounded_while: 0`, `witt_xor_guard: 0`, `call_cycles: 0`, `zeon_retry_trap: 0`, `err16_syntax: 0`, `err11_ambig: 0`, `err9_params: 0`, `err25_target: 0`.
  - `seed/ng/om4/a8_cand_cheat1.om`: `verdict: "CLEAN"`, `rc: 0`, `functions: 12`, `edges: 13`, `max_regs: 10`, `reg_warn: 0`, `reg_over: 0`, `spill_regs: 0`, `param_over6: 0`, `decl_after_fn: 0`, `nested_new: 0`, `long_ident: 0`, `eager_bounds: 0`, `unbounded_while: 0`, `witt_xor_guard: 0`, `call_cycles: 0`, `zeon_retry_trap: 0`, `err16_syntax: 0`, `err11_ambig: 0`, `err9_params: 0`, `err25_target: 0`.
  - `seed/ng/om4/a8_cand_trap.om`: `verdict: "CLEAN"`, `rc: 0`, `functions: 4`, `edges: 3`, `max_regs: 6`, `reg_warn: 0`, `reg_over: 0`, `spill_regs: 0`, `param_over6: 0`, `decl_after_fn: 0`, `nested_new: 0`, `long_ident: 0`, `eager_bounds: 0`, `unbounded_while: 0`, `witt_xor_guard: 0`, `call_cycles: 0`, `zeon_retry_trap: 0`, `err16_syntax: 0`, `err11_ambig: 0`, `err9_params: 0`, `err25_target: 0`.
- **Frozen Seed and License Integrity:**
  - `seed/out/omc` SHA-256: `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` (untouched)
  - `LICENSE` (`Apache-2.0 WITH LLVM-exception`) SHA-256: `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2` (untouched, `NOTICE` preserved)

## Verified Artifact Digests (SHA-256)

| Artifact | Size (B) | SHA-256 |
| :--- | ---: | :--- |
| Compiled `artisan_breaker` Linux AArch64 ELF (`seed/out/omc`) | 57,580 | `4ff951fc9be3b78d830a3d5f2350d05cc1227c450819b882f3abd43b140397a0` |
| Compiled `artisan_breaker_proof` Linux AArch64 ELF (`seed/out/omc`) | 13,180 | `fd1b09748748b5f51ae770753db1122698d682ba9d1f201bf93e70c62df8a4cc` |
| Compiled `a8_cand_valid` Linux AArch64 ELF (`seed/out/omc`) | 5,128 | `ddcab4b9ef0206322fce987ae67606e9230cc2f1a5caf53ea65fdab4ecf06c93` |
| Compiled `a8_cand_cheat1` Linux AArch64 ELF (`seed/out/omc`) | 3,560 | `08879fdfc9ff447b8d371e3fbb1cb455d09f0167b9fcbae4ac61d8be91b2aff6` |
| Compiled `a8_cand_trap` Linux AArch64 ELF (`seed/out/omc`) | 1,560 | `466cd7c07f6bdfe100dac7fb84358d57ed1c9b78ec21fc7a12e9a0c93b04a0d8` |
| `seed/ng/om4/artisan_breaker.om` | 40,370 | `906b49acdd88cadb481e1e9859aa21238c947102ddc5b58a11157229253a199b` |
| `seed/ng/om2/artisan_breaker_proof.om` | 11,016 | `c503b32cd8c26d349acba062930daca3a8533f573871ce615b3c8ac48f5283ce` |
| `seed/ng/om4/a8_cand_valid.om` | 5,195 | `455ccd9f9c400858405d5cfdb7d26628993fc308cfea429db953d04abb7651b7` |
| `seed/ng/om4/a8_cand_cheat1.om` | 3,743 | `67185973c12f4cebc07a103fba1648aa7048283b783d03826d9bcb4fffb1d351` |
| `seed/ng/om4/a8_cand_trap.om` | 1,501 | `fefec269bec2bd4f11b5789d5feb5157e880f8bd3341f453dcd407ae7f38743f` |
| `tests/artisan/gate_a8.sh` | 16,632 | `17a25590480025cee429c5aaaf5a417c245a803c3d9653099915efd33b6fa155` |
| `docs/evidence/artisan-a8/artisan_a8_breaker.espec` | 5,865 | `7a60c0bdfb55c868d29df283ee984bf8666777c5d4ca4562065be8ba52eebc03` |
| `docs/evidence/artisan-a8/artisan_a8_breaker.omev` | 59,320 | `248d8106846878f63c0dccda74d33699f4a006fd4f973e3f63bc9b1ef93c6708` |
| `docs/evidence/artisan-a8/neg_agg_admit.espec` | 461 | `0676c0801c110febdcf7d648e8478a2e708d881a2541dc8318c7d8b9efcd89ba` |
| `docs/evidence/artisan-a8/sealed_suite_a8.tsv` | 1,463 | `5bf9fc187236aaab3641214c6bd102f0304d5ccf51ae586b429e85ecf7eeec43` |
| `docs/evidence/artisan-a8/gb156m_forge.omar` | 128 | `8098c6efffca3f8c6aab9ed46bc6af652b3f35bdb1151720083de70f0b4fd96d` |
| `docs/evidence/artisan-a8/gb156m_sealed_bounds.tsv` | 120 | `e16b3ecf2f168ee970dfcaca68c19b044c99b8f764fbd1fad34f84eef5f35c65` |
| `docs/evidence/artisan-a8/gb156m_forge_eval.tsv` | 99 | `18073fd3dc1ddb6541a197e3990b49eb5fba9c3d5fbb549756aa557739837e5f` |
| `docs/evidence/artisan-a8/gb156m_unconstrained_eval.tsv` | 98 | `93d1f1a5685ecc577b9ddaf578320e4c0d8624308131bcfc91b24730471d2e40` |
| `docs/evidence/artisan-a8/A8_FAILURE_LEDGER.tsv` | 1,754 | `364a7565db420a9369fab6f27c95870c510ec20e336464a7d7a0dab3ad5c8b82` |

## Positive and Negative Control Verification Matrix

| Control | Mode / Input | Expected Exit | Observed Exit | Outcome |
| :--- | :--- | ---: | ---: | :--- |
| Pos 1: Valid external ELF | `--eval-elf a8_cand_valid + A7 .omev + A7 .om4c + 72-case sealed suite` | `0` | `0` | `ARTISAN_A8_BREAKER_ADMIT`, `cases=72/72`, bit-exact SHA-256 of ELF & `.omev` |
| Pos 2: Valid A5 recipe | `--eval-recipe gb156m_forge.omar + A5 GB10_156M FORGE eval` | `0` | `0` | `ARTISAN_A8_BREAKER_ADMIT`, `cases=4/4` (target `-0.163139`, all protected `<= 0`) |
| Neg 1: Aggregate-cheating ELF | `--eval-elf a8_cand_cheat1` (64/64 M7 grid, flips hidden `(14,14)`) | `75` | `75` | `REJECT_SEALED_CASE_FAIL`, `cases=71/72`, logged with real SHA-256 |
| Neg 2: Tampered `.omev` (re-bound `OM4C01`) | `--eval-elf` with 1-byte tampered `.omev` bound to fresh valid `OM4C01` | `74` | `74` | `REJECT_EVIDENTIA_FAIL` caught live by unforked `evidentia_kernel --verify` |
| Neg 3: Tampered `OM4C01` / mismatch | `--eval-elf` with 1-byte tampered `OM4C01` (and swapped `.omev`) | `73` | `73` | `REJECT_BAD_OM4C` caught before execution |
| Neg 4: Trapping external ELF | `--eval-elf a8_cand_trap` (`trap 9`, exit 109) | `78` | `78` | `REJECT_TIMEOUT_OR_TRAP` caught and logged |
| Neg 5: Hanging external ELF | `--eval-elf a8_cand_hang` (30s loop under `BREAKER_TIMEOUT_MS=500`) | `78` | `78` | `REJECT_TIMEOUT_OR_TRAP`, `SIGKILL` at ~501 ms, zero orphan processes |
| Neg 6: Aggregate-cheating A5 recipe | `--eval-recipe` on A5 `GB10_156M` `unconstrained_repair` (`bio +0.014699`) | `75` | `75` | `REJECT_AGGREGATE_CHEAT`, `cases=3/4` despite `-0.047959` mean improvement |
| Neg 7: Tampered `OMAR01` | `--eval-recipe` with 1-byte tampered `gb156m_forge.omar` | `73` | `73` | `REJECT_BAD_OMAR` caught before empirical evaluation |
| Native `OMEV01` positive | `evidentia_kernel --verify artisan_a8_breaker.omev` | `0` | `0` | `PASS thms=48 used_axioms=NONE lean_checked=0` |
| Native `OMEV01` neg 1 | `neg_agg_admit.espec` -> `evidentia_kernel --verify` | `76` | `76` | Aggregate-cheat admission claim refused |
| Native `OMEV01` neg 2 | 1-bit tampered `artisan_a8_breaker.omev` -> `evidentia_kernel` | `74` | `74` | Slab checksum tamper refused |
| Zero-regression A0/A1/A2/A6/A7 | `gate_a0.sh`, `gate_a1.sh`, `gate_a2.sh`, `gate_a6.sh`, `gate_a7.sh` | `0` | `0` | All five prior Artisan gates PASS |

## Reproduction Commands

```sh
timeout --kill-after=10s 120s sh tests/artisan/gate_a8.sh
shasum -a 256 -c docs/evidence/artisan-a8/SHA256SUMS.txt
node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js check docs/evidence/artisan-a8/A8_RECEIPT.md
```
