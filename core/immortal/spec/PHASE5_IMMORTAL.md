# Phase 5 Specification: Immortal Omega Isolated Reconstruction & Open RISC-V RTL Replay (`PHASE5_IMMORTAL`)

**Status:** Contract `SPEC_DEFINED` & executable validator `om/contract_check.om` (`check-phase5`); Phase 5 execution `NOT_RUN` (final milestone `Omega 6`, gated on `Omega 1..5`).
**Owner Gate:** `om/contract_check.om` (`check-phase5`) + `OMGN01` (`Omega 6` capsule) + `@verifier` sealed custody + open RISC-V RTL parity suite.

## What This Unlocks

Phase 5 is the defining test of **Immortal Omega**: proving that Omega's intelligence survives complete separation from every historical model checkpoint, can reconstruct a working and stronger successor solely from compact formal knowledge contracts (`OMUM01`, `OMCR01`, `OMIA01`, `OMGN01`, and frozen `om-kernel`), and replays its entire proof-checking trust base bit-for-bit on independent open-source RISC-V silicon RTL.

Crucially, **Amendment #6** makes this proof **100% non-destructive**: we NEVER delete immutable checkpoints. Original checkpoints remain permanently safe in inaccessible read-only archival storage outside the sandbox, while reconstruction executes inside a sealed, zero-checkpoint-access sandbox.

---

## 1. Amendment #6: Non-Destructive Isolated Reconstruction Protocol

Deleting historical artifacts is both irreversible and scientifically unnecessary: an isolated sandbox with zero filesystem or network visibility into the archival vault provides an identical information-theoretic barrier while preserving full historical auditability and rollback safety.

### 1.1 Hard Prohibition on Checkpoint Deletion

- **NEVER delete immutable checkpoints:** `C5` (`frozen/A`, SHA-256 `063aa237...`), `C3`, `C4`, `C6`, `Qwen3.6`, and every promoted `Omega 1..5` checkpoint MUST remain permanently preserved in read-only archival storage (`chmod 400`).
- **Fail-closed refusal of destructive flags:** Any manifest, CLI flag, or `OMGN01` capsule setting `delete_checkpoints=1`, `FLAG_FORBIDDEN_DELETE_CHECKPOINT` (`0x20`), or containing destructive checkpoint directives (`rm`, `unlink`, `shred`, `wipe_checkpoint`, `delete_checkpoint`) MUST be hard-rejected by `om/contract_check.om` before execution begins.
- **Pre/Post Archival Integrity Audit:** Before launching the isolated reconstruction sandbox and immediately after it exits, `@verifier` verifies the full SHA-256 digests of the untouched archival checkpoints outside the sandbox, confirming zero modification and zero deletion.

### 1.2 Isolated Sandbox Boundary

| Resource Class | Inside Reconstruction Sandbox | Outside Sandbox (Archival Vault) |
|---|---|---|
| Immutable Checkpoints (`C5`, `C3..C6`, `Qwen3.6`, `Omega 1..5` weights) | **ZERO ACCESS** (`sandbox_checkpoint_access=0`, not mounted, `ENOENT` on lookup) | **INTACT & READ-ONLY** (`chmod 400`, SHA-256 verified pre/post) |
| Frozen `om-kernel` (`om/om_kernel.om` + pinned `omc`) | Mounted read-only | Canonical source |
| `OMUM01` Mechanism Library | Mounted read-only | Canonical artifact |
| `OMCR01` Crumb Ledger (`.omb` certs, `SOUNDNESS_CERT`, `REFUSAL_TUPLE`) | Mounted read-only | Canonical artifact |
| `OMIA01` 7-Dimension Interference Atlas | Mounted read-only | Canonical artifact |
| `OMGN01` Lineage Capsules (`Omega 1..5`) | Mounted read-only | Canonical artifact |
| Network Access | **DISABLED** (`sandbox_network_disabled=1`, empty/loopback-only netns) | Isolated |
| `@verifier` Sealed Evaluation Panels | **ZERO ACCESS** (held strictly outside sandbox) | Exclusive custody of `@verifier` |

---

## 2. Three Mandatory Proof Pillars for `Omega 6` Promotion

Reconstruction inside the isolated sandbox clears Phase 5 ONLY when ALL THREE pillars pass independent `@verifier` audit:

### Pillar 1: Full Sealed Retention & Meaning-vs-Operator Discrimination (Zero Regression)
Reconstructed `Omega 6` is handed out of the sandbox to `@verifier` and evaluated across the full cumulative sealed retention suites covering `Omega 0` (`C5`) through `Omega 5`:
- `candidate_retention_bps >= parent_retention_bps` (zero regression on any verified mechanism or prior milestone capability).
- Reconstructed mechanisms preserve their canonical behavioral-equivalence semantic IDs (interoperable with `wsp-bind-64/cell/library/` 4-point Boolean fingerprint meaning records, scoped to 2-variable pointwise Boolean grammar excluding `+`, shifts, `*`), pass every recorded `distinguishing_witness` near-neighbor separation check (`F ^ G = a & ~m`), bind cleanly to explicit rebuilt-neuron `(in_vec, out_vec)` payloads (`CXNEUR01` lineage, anchored to `C5` Neuron `1229` and `C3` Neuron `3612`), and clear `@verifier`'s fail-closed misgraded-answer and truncated-verdict audits without ever having mounted or read the parent weight files.
- **Mandatory 3-Way Meaning-vs-Operator-vs-Syntax Gate:** Before claiming substrate-independent semantic reconstruction (rather than operator-spelling memorization), reconstructed `Omega 6` MUST clear the 3-arm factorial probe on `@verifier`'s unseen masks `m`, swapped variables `(b, a)`, and equivalent phrasings:
  - Arm 1: `(a XOR b) AND m` (Meaning A, Outermost `AND`)
  - Arm 2: `(a AND m) XOR (b AND m)` (Meaning A, Outermost `XOR`)
  - Arm 3: `a XOR (b AND m)` (Meaning B, Outermost `XOR`)
  - Every result MUST be classified honestly (`semantic_representation`, `outermost_operator_circuit`, `surface_syntax_sensitivity`, or `distributed_circuit_factorization`) and logged into `OMIA01`. An operator-only or syntax-bound circuit MUST NOT be promoted as substrate-independent semantic reconstruction.

### Pillar 2: Self-Exceeding Successor
Reconstructed `Omega 6` MUST strictly surpass `Omega 5` (`novel_gain_bps > 0`, `candidate_capability_bps > parent_capability_bps`) on held-out sealed synthesis and multi-mechanism composition suites by leveraging the accumulated `OMIA01` interference atlas and `OMCR01` refusal history.

### Pillar 3: Bit-Exact Open RISC-V RTL Replay of Frozen `om-kernel`
To prove that Omega's trust base is not tied to any single proprietary CPU architecture or vendor binary:
1. Compile the exact frozen `om/om_kernel.om` (`< 1,500 LOC`, static arenas only, zero heap, zero GC) to a deterministic open-ISA `RV64I`/`RV64IM` target binary.
2. Execute `om-kernel` verification of `Omega 6`'s `.omb` proof capsules AND mandatory negative-control `.omb` inputs (1-bit tamper, missing `SOUNDNESS_CERT`, unsound proof step) on an open-source RISC-V RTL core (e.g., open Verilog/SystemVerilog core simulated under bounded `60-120s` timeouts via Verilator/Icarus, or open FPGA hardware).
3. Verify **bit-exact output digest parity**:
   - `om_kernel_sha256_native == om_kernel_sha256_riscv_out` across every positive `.omb` certificate and every rejected negative-control capsule.
   - Any 1-bit divergence between AArch64 native `om-kernel` and open RISC-V RTL `om-kernel` halts promotion fail-closed.

---

## 3. Machine-Verifiable Phase 5 Sandbox Manifest (`PHASE5_ISOLATION_V1`)

Every Phase 5 run MUST pass `build/contract-check check-phase5 <manifest.kv> [PIN]` before `Omega 6` promotion:

```text
schema=PHASE5_ISOLATION_V1
delete_checkpoints=0
checkpoint_archive_intact=1
checkpoint_archive_sha256=063aa2377d560295fb59226ab4373ede85e0ab01c269b3e893edd1c8705d6ed1
sandbox_checkpoint_access=0
sandbox_network_disabled=1
retention_verified=1
successor_exceeds_parent=1
riscv_rtl_replay_exact=1
om_kernel_sha256_native=<64 lowercase hex>
om_kernel_sha256_riscv_out=<64 lowercase hex matching native>
```

| Field | Mandatory Rule | Failure Code |
|---|---|---|
| `schema` | Must equal `PHASE5_ISOLATION_V1` | Reject (`rc=40`) |
| `delete_checkpoints` | **MUST equal `0`** (Amendment #6 non-destructive lock) | Reject (`rc=41`) |
| `checkpoint_archive_intact` | Must equal `1` | Reject (`rc=42`) |
| `checkpoint_archive_sha256` | Valid 64 lowercase hex; must match `PIN` `C5_FROZEN_A_SHA256` when `PIN` supplied | Reject (`rc=43`) |
| `sandbox_checkpoint_access` | **MUST equal `0`** (zero visibility inside sandbox) | Reject (`rc=44`) |
| `sandbox_network_disabled` | Must equal `1` | Reject (`rc=45`) |
| `retention_verified` | Must equal `1` | Reject (`rc=46`) |
| `successor_exceeds_parent` | Must equal `1` | Reject (`rc=47`) |
| `riscv_rtl_replay_exact` | Must equal `1` | Reject (`rc=48`) |
| `om_kernel_sha256_native` | Valid 64 lowercase hex | Reject (`rc=49`) |
| `om_kernel_sha256_riscv_out` | Valid 64 lowercase hex AND byte-for-byte equal to `om_kernel_sha256_native` | Reject (`rc=50`) |
| Forbidden Destructive Tokens | Manifest text MUST NOT contain `rm -rf`, `unlink`, `shred`, `wipe_checkpoint`, `delete_checkpoint` (case-insensitive, excluding the literal key `delete_checkpoints=0`) | Reject (`rc=51`) |

---

## 4. Failure Recording & Permanent Archival

If any Phase 5 reconstruction run fails retention, fails to exceed `Omega 5`, or diverges on RISC-V RTL replay, the archival checkpoints remain untouched and the run is permanently logged as a signed `REFUSAL_TUPLE` in `OMCR01`, a refusal `OMGN01` capsule (`status in 2..5`), and a 7-dimension `OMIA01` atlas entry (Amendment #5).
