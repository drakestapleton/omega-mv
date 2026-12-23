# Rung 2 Verification Receipt — `OMBN01` Trustless Capsule Bounty Collider

- **Date (UTC):** `2026-12-10`
- **Repository:** `omega-droid-net`
- **Pure-OM-2 Source:** `src/bounty_market_ombn01.om` (`omega-inspector scan --strict`: `CLEAN`, `0` C/gcc, `0` Python)
- **Built Binaries:** `bin/omega-bounty-ombn01-a64linux` (`60,976 B`, `sha256=bb384fd9...96534a`), `bin/omega-bounty-ombn01-x86linux` (`374,849 B`, `sha256=e4d60781...5335c`), plus native `a64macos` Mach-O verified locally.
- **Lean 4 Proof:** `proofs/Ombn01Settlement.lean` (`Lean 4.36.0`, `-DwarningAsError=true`, `13/13` theorems, `0 sorry`, `0 native_decide`).
  - `#print axioms OmegaDroidNet.OMBN01.admit_enforces_progress_and_cap`: `axioms: [propext, Quot.sound]`
  - `broken_model_controls`: `neg_ctrl_tampered_sig`, `neg_ctrl_verifier_sha_mismatch`, `neg_ctrl_bad_omp`, `neg_ctrl_replay`, `neg_ctrl_replay_log_full`, `neg_ctrl_suboptimal`, `neg_ctrl_epsilon_farm`, `neg_ctrl_max_settlements` (all 8 refuted with `mintedCredits = 0`).
- **Hardware Scope:** `CPU_ONLY` (3-node cross-platform verification: Apple Silicon macOS + DGX Spark Grace AArch64 + Raspberry Pi 5 `hub` Linux `7.0.0-1023-raspi` AArch64). Multi-continent external VPS dispatch & live external `amd-cdna3`/`intel-xe3`/`rv64` submissions remain `NOT_RUN` / `OPEN` (awaiting external peer pull from `bounties/ombn01_index.tsv`).

## Verified Results

| Check | Outcome | Evidence |
| :--- | :--- | :--- |
| 6 Live Public Bounties Issued (Queues A, B, C) | `PASS` | `1001`, `1002`, `2001`, `2002`, `3001`, `3002` (256 B dual-magic `OMBN01`/`10NBMO`, RFC 8032 Ed25519 signed, pinned `verifier_binary_sha256`) |
| **LIVE Pi 5 & Spark `omega-forge-mirror` HTTP Pull + `403` Traversal + Cross-Host Settlement** | **`PASS`** | Live pure-OM-2 `omega-forge-mirror-a64linux` served `ombn01_index.tsv` (`7` lines) + `1001_ym_canyon.ombn` (`256 B`), refused `../etc/passwd` with `HTTP 403` on both Pi 5 (`hub`) & Spark; Pi 5 settled `score=11250 delta=1250` -> Spark `omega-credit-ledger` verified `CREDIT_OK pk=2c6a2895c4b3fce8 verified=1 rejected=0` |
| 3-Node Cross-Platform Manifest Verify (`6/6`) | `PASS` | Bit-exact `OMBN01_VERIFY_OK` on MacBook ARM64, DGX Spark ARM64, and Raspberry Pi 5 `hub` |
| End-to-End Settlement -> `omega-credit-ledger verify` | `PASS` | `bounty_id=1001`, `score=11000`, `delta=1000`, `minted_credits=10000` -> `CREDIT_OK verified=1 rejected=0` on Spark & Pi 5 |
| Neg Ctrl 1: 1-Bit Manifest Tamper | `PASS` | `OMBN01_REJECT reason=tamper_or_bad_sig forged_credit=0` (`rc=61`) |
| Neg Ctrl 2: Pinned `verifier_binary_sha256` Mismatch | `PASS` | `OMBN01_REJECT reason=verifier_sha256_mismatch forged_credit=0` (`rc=62`) |
| Neg Ctrl 3: Corrupted 672B `.omp` Capsule | `PASS` | `OMBN01_REJECT reason=bad_omp_capsule forged_credit=0` (`rc=15`) |
| Neg Ctrl 4: Duplicate Replay Submission | `PASS` | `OMBN01_REJECT reason=409_replay_refused forged_credit=0` (`rc=49`) |
| Neg Ctrl 5: Anti-Truncation Replay-Log Capacity Guard (`>= 64 KiB`) | `PASS` | `OMBN01_REJECT reason=replay_log_full forged_credit=0` (`rc=50`) |
| Neg Ctrl 6: Suboptimal Bound (`score <= baseline`) | `PASS` | `OMBN01_REJECT reason=suboptimal_bound forged_credit=0` (`rc=42`) |
| Neg Ctrl 7: Anti-Epsilon Farming (`delta < min_delta`) | `PASS` | `OMBN01_REJECT reason=epsilon_farming_blocked forged_credit=0` (`rc=43`) |
| Neg Ctrl 8: Exhausted `max_settlements` Cap | `PASS` | `OMBN01_REJECT reason=max_settlements_exhausted forged_credit=0` (`rc=44`) |
| Neg Ctrl 9: Credit-Forgery Tamper on `OMDN01` Receipt | `PASS` | `omega-credit-ledger-a64linux` rejected `credits=10000 -> 99999` (`verified=0 rejected=1`, `rc=1`) |
