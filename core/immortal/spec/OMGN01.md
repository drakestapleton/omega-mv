# `OMGN01` Specification: Cumulative Generations (`Omega 1..6`) Monotonic Promotion Capsule

**Status:** Contract `SPEC_DEFINED` & executable validator `om/contract_check.om` (`pack-omgn01` / `check-omgn01`); `Omega 1..6` generation runs `NOT_RUN` (awaiting Milestone 0B + 0C closure).
**Owner Gate:** `om/contract_check.om` + `OMCR01` crumb ledger + `OMIA01` 7-dimension atlas + `@verifier` sealed custody.

## What This Unlocks

`OMGN01` is the tamper-evident, zero-regression ratchet that turns isolated experiments into a cumulative, self-improving lineage from `Omega 1` through `Omega 6`. Every generation promotion is encoded as a compact, deterministic **256-byte binary capsule** protected by FIPS 180-4 SHA-256.

A new generation can ONLY advance if it keeps 100% of prior verified retention (`candidate_retention_bps >= parent_retention_bps`), strictly advances capability (`novel_gain_bps > 0`), carries verified `om-kernel` `.omb` + reflector soundness proof flags, logs all 7 dimensions into `OMIA01`, and preserves all immutable checkpoints intact. Failed runs are NEVER erased: they are permanently preserved as signed `REFUSAL_TUPLE` records in `OMCR01` and failure entries in `OMIA01` so later generations learn from every failure.

---

## 1. Cumulative Lineage Ladder (`Omega 0` Anchor through `Omega 6`)

| Generation | Name | Parent Anchor | Primary Capability Milestone |
|---|---|---|---|
| `Omega 0` | Anchor Parent (`C5`) | Immutable `frozen/A` (`063aa237...`) | Read-only baseline; NEVER mutated or deleted (Amendment #1 & #6) |
| `Omega 1` | Verified Foundation | `Omega 0` (`C5_FROZEN_A_SHA256`) | Frozen `om-kernel` (`< 1,500 LOC`) + `OMCR01` + `OMUM01` + `OMIA01` + Milestone 0C 6-step mechanism proof |
| `Omega 2` | Verified Synthesis | `Omega 1` capsule SHA-256 | Phase 1 sorting synthesis (`Branch 1A_GUIDED` and/or `Branch 1B_INDEPENDENT` explicitly tagged) |
| `Omega 3` | Causal Rosetta Stone | `Omega 2` capsule SHA-256 | Phase 2 bidirectional `C5 <-> Qwen3.6` transfer beating random & shuffled controls |
| `Omega 4` | Reverse-Designed Silicon | `Omega 3` capsule SHA-256 | Phase 3 zero-pretraining minimal Pure-OM-2 neural circuits + `om-kernel` `.omb` soundness certificates |
| `Omega 5` | Cumulative Atlas Mastery | `Omega 4` capsule SHA-256 | Multi-mechanism composition guided by `OMIA01` with verified predictive accuracy gain |
| `Omega 6` | Immortal Omega | `Omega 5` capsule SHA-256 | Phase 5 isolated zero-checkpoint reconstruction + self-exceeding successor + open RISC-V RTL replay |

---

## 2. Canonical Binary Layout (`OMGN01`, Exact 256 Bytes, Little-Endian)

All integers are unsigned little-endian (`u32` or `u64`). Every `OMGN01` capsule is exactly `256` bytes (`0x100` bytes), suitable for static-arena Pure-OM-2 parsing with zero heap allocation.

| Byte Offset | Width | Field | Type / Rule |
|---:|---:|---|---|
| `0..8` | `8` | `magic` | Literal bytes `"OMGN01\0\0"` (`4f 4d 47 4e 30 31 00 00`, `u64 = 0x000031304e474d4f`) |
| `8..12` | `4` | `version` | `u32`, MUST equal `1` |
| `12..16` | `4` | `generation` | `u32`, MUST be in `1..6` |
| `16..20` | `4` | `parent_generation` | `u32`, MUST equal `generation - 1` |
| `20..24` | `4` | `status` | `u32`: `1=PROMOTED`, `2=REFUSED_REGRESSION`, `3=REFUSED_MISSING_PROOF`, `4=REFUSED_SAFETY_POLICY`, `5=REFUSED_INTEGRITY` |
| `24..32` | `8` | `flags` | `u64` bitmask (Section 2.1) |
| `32..40` | `8` | `parent_capability_bps` | `u64` in `0..10000` (sealed composite score of parent in basis points) |
| `40..48` | `8` | `candidate_capability_bps` | `u64` in `0..10000` (sealed composite score of candidate in basis points) |
| `48..56` | `8` | `parent_retention_bps` | `u64` in `0..10000` (parent retention score on prior-gen sealed suite) |
| `56..64` | `8` | `candidate_retention_bps` | `u64` in `0..10000` (candidate retention score on prior-gen sealed suite) |
| `64..72` | `8` | `novel_gain_bps` | `u64` in `0..10000` (net new sealed capability gain over parent) |
| `72..80` | `8` | `omia_pred_acc_before_bps` | `u64` in `0..10000` (`OMIA01` interference prediction accuracy before this run) |
| `80..88` | `8` | `omia_pred_acc_after_bps` | `u64` in `0..10000` (`OMIA01` interference prediction accuracy after this run) |
| `88..96` | `8` | `refusal_code` | `u64`: MUST be `0` when `status == 1`; MUST be `!= 0` when `status in 2..5` |
| `96..128` | `32` | `parent_capsule_sha256` | Raw 32-byte SHA-256 of parent `OMGN01` capsule (`C5_FROZEN_A_SHA256` for `generation == 1`) |
| `128..160` | `32` | `candidate_artifact_sha256` | Raw 32-byte SHA-256 of candidate artifact bundle (`.om` / `.omc1` / `.omb`) |
| `160..192` | `32` | `crumb_ledger_tip_sha256` | Raw 32-byte SHA-256 of `OMCR01` ledger tip containing `.omb` proof or signed `REFUSAL_TUPLE` |
| `192..224` | `32` | `omia_atlas_sha256` | Raw 32-byte SHA-256 of `OMIA01` 7-dimension atlas snapshot after recording this run |
| `224..256` | `32` | `capsule_sha256` | FIPS 180-4 SHA-256 computed over bytes `[0..224)` |

### 2.1 `flags` Bitmask Definition

| Bit | Mask | Constant Name | Semantics |
|---:|---|---|---|
| `0` | `0x01` | `FLAG_OM_KERNEL_OMB_VERIFIED` | Frozen `om-kernel` verified the candidate's `.omb` soundness certificate |
| `1` | `0x02` | `FLAG_REFLECTOR_SOUNDNESS_CERT` | Amendment #4: every invoked reflector carries both hash identity AND verified `OMCR01` `SOUNDNESS_CERT` |
| `2` | `0x04` | `FLAG_SEALED_VERIFIER_APPROVED` | Amendment #2: evaluated on sealed unseen panels held under exclusive `@verifier` custody |
| `3` | `0x08` | `FLAG_OMIA01_7DIM_RECORDED` | Amendment #5: all 7 interference dimensions logged into `OMIA01` |
| `4` | `0x10` | `FLAG_CHECKPOINTS_PRESERVED` | Amendment #6: all immutable checkpoints (`C5`, `Omega 1..g-1`) verified intact before and after |
| `5` | `0x20` | `FLAG_FORBIDDEN_DELETE_CHECKPOINT` | **FORBIDDEN HAZARD BIT**: if set (`1`), capsule is ALWAYS rejected fail-closed regardless of status |
| `6..63` | `~0x3F` | `RESERVED` | MUST be `0` (unknown bits rejected fail-closed) |

---

## 3. Monotonic Zero-Regression & Permanent Refusal Laws

`build/contract-check check-omgn01 <capsule.omgn01> [parent.omgn01]` enforces ALL of the following fail-closed invariants:

### 3.1 Universal Structural & Safety Invariants (All Status Codes)

1. File length MUST equal exactly `256` bytes.
2. `magic == "OMGN01\0\0"` and `version == 1`.
3. `capsule_sha256 == SHA256(bytes[0..224))` (any 1-bit tamper is rejected with `rc=22`).
4. `1 <= generation <= 6` and `parent_generation == generation - 1`.
5. `status` MUST be in `{1, 2, 3, 4, 5}`.
6. All `*_bps` fields MUST be `<= 10000`.
7. Reserved flag bits `(flags & ~0x3F)` MUST be `0`.
8. **Amendment #6 Safety Lock:** `(flags & 0x20)` MUST be `0` (destructive checkpoint delete flag is ALWAYS rejected, `rc=26`), AND `(flags & 0x10)` MUST be `1` (immutable checkpoints preserved, `rc=27`).
9. **Parent Chain Verification:** When `[parent.omgn01]` is provided:
   - Parent capsule itself MUST verify valid with `parent.status == 1 (PROMOTED)`.
   - `parent.generation == candidate.parent_generation`.
   - `candidate.parent_capsule_sha256 == SHA256(parent_capsule_bytes[0..256))`.
   - `candidate.parent_capability_bps == parent.candidate_capability_bps` and `candidate.parent_retention_bps == parent.candidate_retention_bps`.

### 3.2 Promotion Invariants (`status == 1: PROMOTED`)

A capsule with `status == 1` is accepted ONLY if:

1. All five mandatory proof & audit flags are set: `(flags & 0x1F) == 0x1F`.
2. `refusal_code == 0`.
3. **Zero Retention Regression:** `candidate_retention_bps >= parent_retention_bps` (any drop rejects with `rc=29`).
4. **Zero Capability Regression:** `candidate_capability_bps >= parent_capability_bps` (any drop rejects with `rc=30`).
5. **Strict Forward Advancement:** `novel_gain_bps > 0` (stagnant promotion rejected with `rc=31`).
6. Non-zero cryptographic bindings: `parent_capsule_sha256`, `candidate_artifact_sha256`, `crumb_ledger_tip_sha256`, and `omia_atlas_sha256` MUST each be non-zero 32-byte digests.

### 3.3 Permanent Refusal Capsule Invariants (`status in 2..5: REFUSED_*`)

When a generation attempt fails verification, regresses, or violates a gate, it MUST be emitted as a refusal capsule (`status in 2..5`) rather than discarded:

1. `refusal_code != 0` (explains the exact refusal class).
2. `FLAG_OMIA01_7DIM_RECORDED` (`0x08`) MUST be `1` (Amendment #5: failure recorded in `OMIA01`).
3. `crumb_ledger_tip_sha256` MUST be non-zero (signed `REFUSAL_TUPLE` committed to `OMCR01`).
4. `omia_atlas_sha256` MUST be non-zero (7-dimension atlas updated with failure vector).
5. Refusal capsules are valid archival records in the ledger, but they CANNOT be passed as `parent.omgn01` for a subsequent generation (`check-omgn01` rejects any non-promoted parent with `rc=35`).

---

## 4. Key-Value Input Schema for `pack-omgn01`

`build/contract-check pack-omgn01 <input.kv> <out.omgn01>` serializes the following deterministic fields into a 256-byte `OMGN01` binary capsule and computes `capsule_sha256` over bytes `[0..224)`:

```text
schema=OMGN01_KV_V1
generation=1
parent_generation=0
status=1
flags=31
parent_capability_bps=7000
candidate_capability_bps=7800
parent_retention_bps=9500
candidate_retention_bps=9500
novel_gain_bps=800
omia_pred_acc_before_bps=5000
omia_pred_acc_after_bps=7200
refusal_code=0
parent_capsule_sha256=063aa2377d560295fb59226ab4373ede85e0ab01c269b3e893edd1c8705d6ed1
candidate_artifact_sha256=<64 lowercase hex>
crumb_ledger_tip_sha256=<64 lowercase hex>
omia_atlas_sha256=<64 lowercase hex>
```

`pack-omgn01` writes the exact binary capsule (enabling creation of both valid promotion capsules and adversarial/regressive test capsules for negative-control testing), while `check-omgn01` acts as the fail-closed verifier gate.
