# Omega Evidentia: Kernel Soundness Re-Validation & Append-Only Self-Correction Ledger Specification

Status: Canonical Milestone 1 Specification (`omega-evidentia` v1.0)
License: Apache-2.0 WITH LLVM-exception
Implementation: Pure Seeded OM-2 (`src/evidentia_reval.om` -> `build/evidentia_reval`)

## 1. Purpose

Even a minimal deductive kernel can suffer an implementation bug discovered after certificates have been issued. Instead of silently editing history or leaving tainted theorems active, Omega Evidentia enforces a **Built-In Kernel Soundness Re-Validation and Self-Correction Engine** over an append-only, SHA-256 hash-chained ledger (`data/evidentia_ledger.tsv`):

1. **Zero History Erasure:** Prior ledger records are NEVER deleted, overwritten, or truncated. Every quarantine, re-validation, and revocation appends new chained records referencing `parent_seq`.
2. **Transitive Blast-Radius Discovery:** Identifying a buggy kernel hash (`<buggy_kernel_sha256>`) computes the complete transitive dependency closure via iterative graph traversal (zero recursion, `call_cycles=0`).
3. **Live Patched-Kernel Re-Execution:** Every quarantined claim with an attached proof term is re-executed directly against `<patched_kernel_bin>` via native Linux `fork` + `execprog` + `waitpid` in Pure Seeded OM-2.
4. **Automatic Downstream Cascade Revocation:** Any theorem that fails on `<patched_kernel_bin>` is appended as `REVOKED_INVALID`, and every transitive dependent is automatically appended as `REVOKED_DEPENDENCY`. Sound theorems that pass re-execution and have no revoked dependencies are appended as `REVALIDATED_PASS` bound to the patched kernel's live SHA-256.

## 2. Append-Only Ledger Schema (`data/evidentia_ledger.tsv`)

The ledger is a UTF-8/ASCII tab-separated file with a mandatory header row followed by 1-indexed sequential records:

```
seq	epoch_ns	event_type	claim_id	kernel_sha256	proof_path	deps	status	bug_id	parent_seq	prev_hash	record_hash
```

### Column Definitions

| Col | Name | Format / Domain |
|---:|---|---|
| 0 | `seq` | Strictly monotonic unsigned integer `1, 2, 3, ...` |
| 1 | `epoch_ns` | Wall-clock nanoseconds (`realns`) at append time |
| 2 | `event_type` | `RECORD`, `QUARANTINE`, `REVALIDATE`, `REVOKE`, `CASCADE_REVOKE` |
| 3 | `claim_id` | Claim or theorem identifier (max 63 chars, no tabs/commas) |
| 4 | `kernel_sha256` | 64-hex SHA-256 of the kernel binary used for this event |
| 5 | `proof_path` | Path to binary `OMEV01` proof term (or `NONE`) |
| 6 | `deps` | Comma-separated list of upstream `claim_id`s (or `NONE`) |
| 7 | `status` | `ACTIVE`, `QUARANTINED`, `REVALIDATED_PASS`, `REVOKED_INVALID`, `REVOKED_DEPENDENCY` |
| 8 | `bug_id` | Soundness advisory ID (e.g., `EVID-BUG-001`) or `NONE` |
| 9 | `parent_seq` | Prior `seq` for this `claim_id` (`0` for initial `RECORD`) |
| 10 | `prev_hash` | 64-hex `record_hash` of `seq - 1` (`000...000` 64 zeros for `seq = 1`) |
| 11 | `record_hash` | 64-hex FIPS 180-4 SHA-256 over columns `0..10` joined by `\t` |

### Hash-Chain Integrity Invariant

For every record row `i >= 1`:
- `seq_i == i`
- `prev_hash_1 == 0000000000000000000000000000000000000000000000000000000000000000`
- `prev_hash_i == record_hash_{i-1}` for `i > 1`
- `record_hash_i == SHA256(prefix_before_final_tab)`

Where `prefix_before_final_tab` is the exact byte slice from column 0 through the end of column 10 (`prev_hash`), excluding the final `\t` and `record_hash`.

Any deleted row, reordered row, modified byte in any column, or forged `prev_hash` causes `audit-ledger` to fail closed with `rc=76`.

## 3. Quarantine, Re-Validation, and Cascade Algorithm

Given `quarantine-and-reval <ledger.tsv> <buggy_kernel_sha256> <bug_id> <patched_kernel_bin>`:

1. **Pre-Audit:** Run full `audit-ledger` over `<ledger.tsv>`. If the existing chain is corrupt, abort immediately with `rc=76`.
2. **Patched Kernel Fingerprint:** Compute live FIPS 180-4 SHA-256 of `<patched_kernel_bin>` in Pure OM-2. Verify `<patched_kernel_bin>` exists and is readable (else `rc=11`).
3. **Latest-State Projection:** Scan all ledger rows `1..N` to obtain each distinct `claim_id`'s latest `seq`, `kernel_sha256`, `proof_path`, `deps`, and `status`.
4. **Seed Identification:** Mark claim `C` as `quarantined` if `C`'s latest `kernel_sha256 == <buggy_kernel_sha256>` (and not already revoked).
5. **Iterative Transitive Closure (Zero Recursion):** Repeat up to `MAX_CLAIMS` passes until no new claim is marked:
   - For every claim `C` not yet marked `quarantined`, if any `D` in `C.deps` is marked `quarantined`, mark `C` as `quarantined`.
6. **Append Quarantine Events:** For every marked claim `C` (in deterministic discovery order), append a `QUARANTINE` row with `status=QUARANTINED`, `bug_id=<bug_id>`, `parent_seq=last_seq[C]`, updating `last_seq[C]`. Prior rows are NEVER modified.
7. **Live Re-Execution Against `<patched_kernel_bin>`:**
   - For each quarantined claim `C`:
     - If `C.proof_path != "NONE"`: spawn `<patched_kernel_bin> <proof_path>` via `fork` + `execprog` + `waitpid` (with child stdout/stderr redirected to `/dev/null` or bounded pipe so ledger output stays clean).
     - Record `reval_rc[C]` (`0` = proof accepted by patched kernel, non-zero = proof rejected by patched kernel).
     - If `reval_rc[C] != 0`: mark `C` as `revoked_direct = 1`.
8. **Transitive Revocation Cascade (Iterative Fixpoint):**
   - Initialize `revoked[C] = revoked_direct[C]` (and preserve any prior `REVOKED_INVALID` / `REVOKED_DEPENDENCY` state).
   - Repeat up to `MAX_CLAIMS` passes until fixpoint:
     - For every claim `C`, if any `D` in `C.deps` has `revoked[D] != 0` and `revoked[C] == 0`, mark `C` as `revoked_dep = 1` (`revoked[C] = 2`).
9. **Append Final Verdicts:**
   - For every quarantined claim `C` with `revoked_direct[C] == 1`: append `REVOKE` row with `status=REVOKED_INVALID`, `kernel_sha256=patched_kernel_sha256`, `bug_id=<bug_id>`, `parent_seq=last_seq[C]`.
   - For every claim `C` with `revoked_dep[C] == 1`: append `CASCADE_REVOKE` row with `status=REVOKED_DEPENDENCY`, `kernel_sha256=patched_kernel_sha256`, `bug_id=<bug_id>`, `parent_seq=last_seq[C]`.
   - For every quarantined claim `C` with `revoked[C] == 0`: append `REVALIDATE` row with `status=REVALIDATED_PASS`, `kernel_sha256=patched_kernel_sha256`, `bug_id=<bug_id>`, `parent_seq=last_seq[C]`.
10. **Post-Audit:** Re-verify the entire ledger chain end-to-end before returning `rc=0`.

## 4. CLI Interface & Exit Codes (`build/evidentia_reval`)

Commands:
- `build/evidentia_reval record <ledger.tsv> <cert_manifest.tsv>`
  - Extracts `claim_id`, `kernel_sha256`, `proof_path`, and `deps` from `<cert_manifest.tsv>` (creating `<ledger.tsv>` with header if it does not yet exist, or validating existing hash chain first) and appends a new `RECORD` / `ACTIVE` entry.
- `build/evidentia_reval quarantine-and-reval <ledger.tsv> <buggy_kernel_sha256> <bug_id> <patched_kernel_bin>`
  - Runs the full transitive quarantine, live re-execution on `<patched_kernel_bin>`, and downstream cascade revocation without deleting or rewriting any prior row.
- `build/evidentia_reval audit-ledger <ledger.tsv>`
  - Verifies header, strict sequence monotonicity, `prev_hash` chain continuity, and live SHA-256 `record_hash` on every row.
- `build/evidentia_reval --neg-history-tamper [<ledger.tsv>]` (also `audit-ledger <ledger.tsv> --neg-history-tamper`)
  - Adversarial negative control: mutates/deletes a prior ledger row in memory and runs the real hash-chain auditor; MUST reject with `rc=76`.
- `build/evidentia_reval self-test <patched_kernel_bin> <sound_proof.omev> <unsound_proof.omev> [<out_ledger.tsv>]`
  - End-to-end demonstration proving both:
    1. A sound theorem initially recorded under a simulated buggy v0 kernel hash -> `QUARANTINED` -> re-run on `<patched_kernel_bin>` -> `REVALIDATED_PASS` with complete append-only history preserved.
    2. An unsound theorem accepted by the simulated buggy v0 kernel -> `QUARANTINED` -> rejected by `<patched_kernel_bin>` -> `REVOKED_INVALID` AND a downstream dependent theorem automatically marked `REVOKED_DEPENDENCY`.

| Exit Code | Meaning |
|---:|---|
| `0` | Operation / audit / self-test PASS |
| `10` | CLI usage error |
| `11` | File open / read / write / exec error |
| `76` | Ledger hash-chain tamper, sequence break, deleted row, or header corruption (`--neg-history-tamper`) |
| `79` | Malformed input manifest or ledger capacity exceeded |
