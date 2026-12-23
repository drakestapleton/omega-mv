# Milestone 1 Evidence Receipt: Verified Empirical Certificate Layer & Kernel Soundness Re-Validation Engine

Status: PASS
Scope: `omega-evidentia` Milestone 1 (Empirical Certificate Layer + Self-Correction Ledger)
Compiler Pin: Pure Seeded OM-2 (`~/omega-mv/seed/out/omc`, SHA-256 `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`)
Static Scanner: `omega-inspector scan --strict --json` (`rc=0 CLEAN`, `call_cycles=0`, zero hazards)

## 1. What This Unlocks

Omega Evidentia now enforces two hard scientific guarantees in compiled Pure Seeded OM-2 with zero C, zero Python, and zero external runtime dependencies:

1. **Unfakeable Separation of Math vs Empirical Evidence (`build/evidentia_cert`):** Every empirical claim is sealed into a 512-byte SHA-256 authenticated `OMEC01` certificate and `.emanifest.tsv` along three independent axes (5-grade Diamond Lattice Evidence Quality, Mathematical Proof Status, and Scientific Outcome). Swapping a bound dataset immediately breaks empirical certificate verification (`rc=74`) while the mathematical proof kernel still passes (`rc=0`). Attempting to jump grades across dependencies (`rc=75`), promote empirical replication into a mathematical theorem (`rc=73`), hide an open critique (`rc=78`), or claim `SUPPORTED` when an interval crosses the decision threshold (`rc=77`) is mechanically refused. Negative (`CONTRADICTED`) findings are first-class citizens capable of earning top grade `4 = REPRODUCED_AND_REPLICATED`.
2. **Self-Correcting Proof History Without Erasure (`build/evidentia_reval`):** When a soundness bug is discovered in an older kernel hash, the engine walks the transitive dependency graph iteratively (`call_cycles=0`), appends `QUARANTINED` records without deleting or modifying a single historical byte, re-executes every quarantined proof live against the patched `build/evidentia_kernel` via native `fork` + `execprog` + `waitpid`, and automatically appends `REVALIDATED_PASS`, `REVOKED_INVALID`, and downstream `REVOKED_DEPENDENCY` records across an immutable SHA-256 hash-chained ledger (`data/evidentia_ledger.tsv`).

## 2. Owned Artifacts & Exact SHA-256 Fingerprints

| Artifact | Role | SHA-256 |
|---|---|---|
| `specs/EPISTEMIC_LATTICE_SPEC.md` | 3-axis diamond lattice & 512-byte `OMEC01` spec | `383353dfba4dd387b536bff49caa910d919fb694181f126e6176248d367aeb39` |
| `specs/REVALIDATION_LEDGER_SPEC.md` | Append-only hash-chained ledger & cascade spec | `2ab4dad79286b2e0d45c588123b2b98ef6e486c1924042ecfd5c79a04431e2e8` |
| `src/evidentia_cert.om` | Pure OM-2 certificate sealer, verifier & red-team suite | `37729c6622b842ebc8faaf85d0f5d2883119b5cb7be6916298df04d23a73494a` |
| `build/evidentia_cert` | Compiled static AArch64 ELF binary (`71,092` bytes) | `8c6b9a4f4d1cbcfc50d43217f2b771d53e9a4b2ddeb9db585552c3876b9fbc7e` |
| `src/evidentia_reval.om` | Pure OM-2 quarantine, re-execution & ledger auditor | `5807291bfa6e268c74d93c9345c22057ae6cce7a658a5633534571d38cb7c0d2` |
| `build/evidentia_reval` | Compiled static AArch64 ELF binary (`53,476` bytes) | `0f5ae30af764292a448151c68effec75054e01d489889253256cc0c6d06dca7c` |
| `build/evidentia_kernel` | Live patched deductive kernel audited during re-validation | `1d9c0f07c401fd31213cf76995fcfea2432c4aa24c2eb794eb6c4e1f16c80131` |
| `data/evidentia_ledger.tsv` | Verified 13-row append-only SHA-256 re-validation trace | `eb7e1d666c946336f96b23c0ba4d8b16f13e4075bb8f27e11274cfa2b5a9d966` |

## 3. Static Hazard Audit (`omega-inspector scan --strict --json`)

| Source File | Exit Code | Verdict | Functions | `call_cycles` | `eager_bounds` | `unbounded_while` | `nested_new` | `reg_over` | `param_over6` |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|
| `src/evidentia_cert.om` | `0` | `CLEAN` | `112` | `0` | `0` | `0` | `0` | `0` | `0` |
| `src/evidentia_reval.om` | `0` | `CLEAN` | `59` | `0` | `0` | `0` | `0` | `0` | `0` |

## 4. 5-Grade Diamond Lattice GLB Matrix & Self-Test Verification

Command:
```sh
timeout --kill-after=10s 120s ./build/evidentia_cert self-test
```

Verified outputs (`rc=0`):
- `sha256_nist_abc=PASS` (bit-exact FIPS 180-4 match against NIST `"abc"` vector `ba7816bf...15ad` and system `sha256sum` on real files)
- `diamond_lattice_glb_5x5=PASS (25/25, meet(2,3)=1, meet(4,2)=2, meet(4,3)=3)`
- `first_class_negative_result=PASS (grade=4 REPRODUCED_AND_REPLICATED, outcome=CONTRADICTED)`
- `interval_crossing_normal=PASS (pt>T with lo<=T<=hi -> INCONCLUSIVE)`
- `critique_conditional_rule=PASS (open_critiques=2 -> CONDITIONAL, forced UNCONDITIONAL -> rc=78)`
- `EVIDENTIA_CERT_SELFTEST_PASS`

Verified 5x5 GLB (`meet`) matrix (`25/25` entries exhaustively asserted):

| `meet(a, b)` | `0` | `1` | `2` | `3` | `4` |
|---:|---:|---:|---:|---:|---:|
| **`0`** | `0` | `0` | `0` | `0` | `0` |
| **`1`** | `0` | `1` | `1` | `1` | `1` |
| **`2`** | `0` | `1` | `2` | `1` | `2` |
| **`3`** | `0` | `1` | `1` | `3` | `3` |
| **`4`** | `0` | `1` | `2` | `3` | `4` |

## 5. Independent Adversarial Verification Suite (All Mandatory Controls)

| Control | Reproducible Command | Expected `rc` | Observed `rc` | Observed Rejection Reason | Status |
|---|---|---:|---:|---|---|
| 1-bit `.omec` tamper | `./build/evidentia_cert --neg-corrupt-cert` | `71` | `71` | `CORRUPT_OMEC01_TAMPER` | PASS |
| Undeclared dependency | `./build/evidentia_cert --neg-undeclared-dep` | `72` | `72` | `UNDECLARED_DEPENDENCY` | PASS |
| Empirical-to-theorem promotion | `./build/evidentia_cert --neg-emp-to-thm` | `73` | `73` | `EMPIRICAL_TO_THEOREM_PROMOTION_FORBIDDEN` | PASS |
| Bound dataset swap | `./build/evidentia_cert --neg-dataset-swap` | `74` | `74` | `DATASET_SHA256_MISMATCH` | PASS |
| Diamond GLB grade jump (`{2,1}`/`{2,2}`/`{2,3}`) | `./build/evidentia_cert --neg-grade-jump` | `75` | `75` | `LATTICE_GLB_GRADE_JUMP` | PASS |
| Interval crossing claimed `SUPPORTED` | `./build/evidentia_cert --neg-interval-cross` | `77` | `77` | `INTERVAL_CROSSES_THRESHOLD_MUST_BE_INCONCLUSIVE` | PASS |
| Forced `UNCONDITIONAL` with open critiques | `seal` with `conditional=UNCONDITIONAL` + open critiques | `78` | `78` | `OPEN_CRITIQUE_REQUIRES_CONDITIONAL` | PASS |
| `DUAL_VERIFIED` without `semantic_parity=PASS` | `seal` with `proof_status=DUAL_VERIFIED` & `semantic_parity=FAIL` | `73` | `73` | `EMPIRICAL_TO_THEOREM_PROMOTION_FORBIDDEN` | PASS |
| Ledger history tamper (standalone + file) | `./build/evidentia_reval --neg-history-tamper` & `audit-ledger data/evidentia_ledger.tsv --neg-history-tamper` | `76` | `76` | `LEDGER_HISTORY_TAMPER` | PASS |
| Ledger deleted row on disk | `sed -i '3d'` copy + `./build/evidentia_reval audit-ledger` | `76` | `76` | `LEDGER_HISTORY_TAMPER` | PASS |

### Strict Two-Layer Isolation Verification (Live Cross-Binary Test)

- Sealed empirical certificate `INTEGRATION_TWO_LAYER` bound to a live dataset TSV + `build/evidentia_kernel` (`1d9c0f07c401fd31213cf76995fcfea2432c4aa24c2eb794eb6c4e1f16c80131`) + 6-column kernel manifest (`result=PASS`) + open critique registry -> `evidentia_cert seal` `rc=0`, `evidentia_cert verify` `rc=0`, `conditional=CONDITIONAL`.
- Appended a poison row to the bound dataset on disk:
  - `./build/evidentia_cert verify` -> `rc=74` (`DATASET_SHA256_MISMATCH`)
  - `./build/evidentia_kernel --selftest` -> `rc=0` (deductive math kernel completely unaffected!)
- Restored original dataset -> `./build/evidentia_cert verify` -> `rc=0` (`EVIDENTIA_CERT_VERIFY_PASS`).

## 6. Kernel Soundness Re-Validation & Self-Correction Trace (`data/evidentia_ledger.tsv`)

Command:
```sh
timeout --kill-after=10s 120s ./build/evidentia_reval self-test
timeout --kill-after=10s 120s ./build/evidentia_reval audit-ledger data/evidentia_ledger.tsv
```

Verified summary (`rc=0`):
- `patched_kernel_sha256=1d9c0f07c401fd31213cf76995fcfea2432c4aa24c2eb794eb6c4e1f16c80131`
- `quarantined_claims=4` (`THM_SOUND_CORE`, `THM_BUGGY_V0`, `THM_DOWNSTREAM_APP`, `THM_GRANDCHILD_APP`; unrelated clean claim `THM_UNRELATED_CLEAN` under kernel `cafebabe...` stayed untouched `ACTIVE`)
- `revalidated_pass=1` (`THM_SOUND_CORE`, re-run on live `build/evidentia_kernel` -> `rc=0`)
- `revoked_invalid=1` (`THM_BUGGY_V0`, re-run on live `build/evidentia_kernel` -> `rc=78` strict-positivity rejection)
- `revoked_dependency=2` (`THM_DOWNSTREAM_APP` 1-hop + `THM_GRANDCHILD_APP` 2-hop transitive cascade across distinct kernel hashes)
- `ledger_rows=13` (original `seq 1..5` 100% preserved untouched; `seq 6..13` appended with unbroken SHA-256 hash chain)
- `tail_record_hash=9d4a400def49c516ca4c3dbcf900080ce9bf6958459c635c9c75d2a6787f9732`

| `seq` | `event_type` | `claim_id` | `status` | `bug_id` | `parent_seq` | `record_hash` (prefix) |
|---:|---|---|---|---|---:|---|
| `1` | `RECORD` | `THM_SOUND_CORE` | `ACTIVE` | `NONE` | `0` | `140d297a2cc7f93d...` |
| `2` | `RECORD` | `THM_BUGGY_V0` | `ACTIVE` | `NONE` | `0` | `5ed835afef52f9f1...` |
| `3` | `RECORD` | `THM_DOWNSTREAM_APP` | `ACTIVE` | `NONE` | `0` | `21537d59255358d3...` |
| `4` | `RECORD` | `THM_GRANDCHILD_APP` | `ACTIVE` | `NONE` | `0` | `ac569672b38961dd...` |
| `5` | `RECORD` | `THM_UNRELATED_CLEAN` | `ACTIVE` | `NONE` | `0` | `f14546f68a4b3d02...` |
| `6` | `QUARANTINE` | `THM_SOUND_CORE` | `QUARANTINED` | `EVID-SOUNDNESS-001` | `1` | `2750ad2409dd3626...` |
| `7` | `QUARANTINE` | `THM_BUGGY_V0` | `QUARANTINED` | `EVID-SOUNDNESS-001` | `2` | `9c254019995daee9...` |
| `8` | `QUARANTINE` | `THM_DOWNSTREAM_APP` | `QUARANTINED` | `EVID-SOUNDNESS-001` | `3` | `ece2cb1febfc48f7...` |
| `9` | `QUARANTINE` | `THM_GRANDCHILD_APP` | `QUARANTINED` | `EVID-SOUNDNESS-001` | `4` | `30d5bf8059f75ae4...` |
| `10` | `REVOKE` | `THM_BUGGY_V0` | `REVOKED_INVALID` | `EVID-SOUNDNESS-001` | `7` | `c9fcca196a0efa8a...` |
| `11` | `CASCADE_REVOKE` | `THM_DOWNSTREAM_APP` | `REVOKED_DEPENDENCY` | `EVID-SOUNDNESS-001` | `8` | `f39b54b3e444caf9...` |
| `12` | `CASCADE_REVOKE` | `THM_GRANDCHILD_APP` | `REVOKED_DEPENDENCY` | `EVID-SOUNDNESS-001` | `9` | `c29885a98fb4c79b...` |
| `13` | `REVALIDATE` | `THM_SOUND_CORE` | `REVALIDATED_PASS` | `EVID-SOUNDNESS-001` | `6` | `9d4a400def49c516...` |

## 7. Quick CLI Reference for Downstream Consumers (`@cure-v2`, `@evid-gate`)

```sh
# Seal & verify 3-axis empirical certificates
./build/evidentia_cert seal <spec_manifest.tsv> <out_cert.omec> <out_manifest.tsv>
./build/evidentia_cert verify <cert.omec> <manifest.tsv>
./build/evidentia_cert self-test
./build/evidentia_cert --neg-corrupt-cert      # rc=71
./build/evidentia_cert --neg-undeclared-dep    # rc=72
./build/evidentia_cert --neg-emp-to-thm        # rc=73
./build/evidentia_cert --neg-dataset-swap      # rc=74
./build/evidentia_cert --neg-grade-jump        # rc=75
./build/evidentia_cert --neg-interval-cross    # rc=77

# Append-only soundness re-validation ledger
./build/evidentia_reval record <ledger.tsv> <cert_or_kernel_manifest.tsv> [proof_path]
./build/evidentia_reval quarantine-and-reval <ledger.tsv> <buggy_kernel_sha256> <bug_id> <patched_kernel_bin>
./build/evidentia_reval audit-ledger <ledger.tsv>
./build/evidentia_reval --neg-history-tamper   # rc=76
./build/evidentia_reval self-test [patched_kernel_bin sound_proof unsound_proof out_ledger]
```
