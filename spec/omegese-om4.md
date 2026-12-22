<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omegese Profile OM-4 (`omega.profile.4`): Capability Language & `OM4C01` Specification

Status: `ACTIVE` (Registered in `aien-architecture-mv/registry/MAGIC_REGISTRY.tsv` under `OM4C01`)
Date: 2026-12-13
Owning Repository: `omega-mv`
License: `Apache-2.0 WITH LLVM-exception` (see `LICENSE` and `NOTICE`)

## What This Unlocks

OM-4 (`omega.profile.4`) turns verified mathematical capabilities into portable, inspectable, proof-bound objects (`.om4cap` text specifications and `OM4C01` binary capsules) that any independent node can validate, lower into standalone Pure Seeded OM-2 machine code, and replay without trusting a checkpoint or a proposer's self-certification.

**Naming Preservation (`DEFINITION`):** `omega.profile.4` (referred to as OM-4) is strictly distinct from lowercase `om4` (the fourth bootstrap rung building `omc` in `seed/README.md`) and `OM4` (exact 4-bit signed integer sub-lattice research). Frozen OM-1 and OM-2 compatibility (`C1`, `C2`, `C3`) and `seed/out/omc` stay byte-identical.

---

## 1. Ten Core OM-4 Objects (`object_mask` bits `0..9`, full mask `0x03ff`)

| Bit | Object | Normative Role |
|---:|---|---|
| `0` | `Concept` | Abstract mathematical or cognitive entity independent of one representation |
| `1` | `Relation` | Typed structural link between concepts, mechanisms, or contexts |
| `2` | `Capability` | Verifiable transformation declaring what it preserves, discards, and leaves unresolved |
| `3` | `Mechanism` | Concrete algorithmic or neural realization implementing a capability |
| `4` | `Context` | Operating regime, coordinate gauge, and resource environment |
| `5` | `Observation` | 8-bit `ObserverMask` (`0:NET..7:BOUNDS`) declaring what downstream consumers inspect |
| `6` | `Composition` | Ordered or parallel combination of capabilities with preserved invariants |
| `7` | `Invariant` | Formal property or 4-axis retention law that must survive transformation |
| `8` | `Evidence` | Strictly typed formal proof (`OMEV01`/`OMEV02`/Lean) or bounded empirical test record |
| `9` | `Identity` | Content-addressed semantic identifier and cryptographic lineage binding |

---

## 2. Fourteen Mandatory Capability Fields (`field_mask` bits `0..13`, full mask `0x3fff`)

Every valid `.om4cap` capability declaration MUST supply all 14 fields (missing any field fails closed with `rc=72`):

| Bit | Key in `.om4cap` | Normative Meaning |
|---:|---|---|
| `0` | `semantic_id` | Stable canonical semantic identifier (hashed into `semantic_id_fnv64`) |
| `1` | `math_spec` | Exact mathematical specification of the capability |
| `2` | `io_types` | Explicit input and output types (e.g., `W4 -> W4 -> W4`) |
| `3` | `operating_domain` | Operating domain explicitly separating `tested_domain_hi` from `claimed_domain_hi` |
| `4` | `preconditions` | Entry preconditions required for sound execution |
| `5` | `required_observations` | 8-bit `ObserverMask` (`0x00..0xff`) required by consumers |
| `6` | `protected_invariants` | 4-axis retention contract (`aggregate`, `individual`, `behavioral`, `reconstruction`) |
| `7` | `dependencies` | Upstream capability or arithmetic primitive dependencies |
| `8` | `compatible_realizations` | Realizations allowed to implement this capability (e.g., `pure_om2_a64`) |
| `9` | `provenance` | Authorship, commit, and lineage provenance |
| `10` | `evidence` | Explicitly typed `evidence_tier` (`EMPIRICAL` vs `FORMALLY_PROVED`), `claim_tier`, and bound `proof_sha256` |
| `11` | `numerical_contract` | Bound `OMWD01` algebraic law descriptor (`law_flags`, adapter policy) |
| `12` | `resource_requirements` | Bounded memory, stack, and execution budget |
| `13` | `reconstruction` | Checkpoint-independent reconstruction rule lowering the capability to standalone Pure-OM-2 |

---

## 3. Four Non-Negotiable OM-4 Safety Laws

1. **Epistemic Non-Promotion (`rc=73`):** `evidence_tier = EMPIRICAL (1)` MUST NEVER satisfy `claim_tier = FORMAL_PROOF_CLAIM (2)`. Empirical testing cannot silently promote itself into a formal proof.
2. **Domain Non-Extension (`rc=74`):** Under empirical evidence (or bounded domain certification), `claimed_domain_hi` MUST NOT exceed `tested_domain_hi`. Claims outside the verified operating domain fail closed.
3. **Strict 4-Axis Retention Separation (`rc=73`):** Aggregate pass-count non-regression (`score(cand) >= score(parent)`) does NOT imply individual retention (`(parent_bits & ~cand_bits) == 0`). When `INDIVIDUAL` retention (`bit 1`) is required, a candidate swapping `(PASS, FAIL)` to `(FAIL, PASS)` (`1/2 -> 1/2`) MUST be refused with `rc=73`.
4. **Receiver Non-Self-Certification (`rc=76`):** A proposer cannot mark a capability accepted via a self-certified flag (`self_cert=1` / `receiver_verified=0x80`). Only independent receiver validation + proof digest verification may accept a capability.

---

## 4. `.om4cap` Human-Inspectable Text Grammar (v1)

Line-oriented `key=value` format (`#` comments and blank lines ignored):
```text
om4cap_version=1
objects=Concept,Relation,Capability,Mechanism,Context,Observation,Composition,Invariant,Evidence,Identity
semantic_id=omega.cap.w4_add_conservation.v1
math_spec=W4.total(W4.add(a,b)) = W4.total(a) + W4.total(b)
io_types=W4,W4->W4
operating_domain=tested_hi=1000000;claimed_hi=1000000
tested_domain_hi=1000000
claimed_domain_hi=1000000
preconditions=nonneg_channels
required_observations=255
protected_invariants=aggregate,individual,behavioral,reconstruction
retention_flags=15
parent_retention_bits=3
cand_retention_bits=3
dependencies=omega.profile.2,OMWN01,OMWD01
compatible_realizations=pure_om2_a64
provenance=omega-mv:om4-m5
evidence_tier=2
claim_tier=2
self_cert=0
proof_artifact=docs/evidence/om3-m2/native_witness_theorems.omev
proof_sha256=02469fb34a768b959c0130527009081bfde9b067c9b64f9e3d60a00c145eec30
numerical_contract=OMWD01:W4_SCALAR:law_flags=255
omwd_law_flags=255
resource_requirements=stack<=8MiB;mem<=4KiB
resource_budget_bytes=4096
reconstruction=pure_om2_w4_add_v1
```

---

## 5. `OM4C01` Binary Capsule Layout (`OM4C01-CAPABILITY-V1`)

All multi-byte integers are little-endian. Canonical v1 size is **128 bytes** (`128 + payload_len` bytes when `payload_len > 0`), protected by FNV-1a 64-bit (`offset=0xcbf29ce484222325`, `prime=0x100000001b3`):

| Offset | Size | Type | Field | Normative Meaning |
|---:|---:|---|---|---|
| `0` | `6` | `[u8; 6]` | `magic` | Exact ASCII `"OM4C01"` |
| `6` | `1` | `u8` | `version` | Must be `1` |
| `7` | `1` | `u8` | `observer_mask` | 8-bit `ObserverMask` (`0x00..0xff`) |
| `8` | `1` | `u8` | `evidence_tier` | `1=EMPIRICAL`, `2=FORMALLY_PROVED` |
| `9` | `1` | `u8` | `claim_tier` | `1=EMPIRICAL_CLAIM`, `2=FORMAL_PROOF_CLAIM` (`claim_tier <= evidence_tier`) |
| `10` | `1` | `u8` | `retention_flags` | `bit0=AGGREGATE`, `bit1=INDIVIDUAL`, `bit2=BEHAVIORAL`, `bit3=RECONSTRUCTION` |
| `11` | `1` | `u8` | `receiver_verified` | `0=UNVERIFIED`, `1=RECEIVER_VERIFIED`; `0x80` self-cert refused (`rc=76`) |
| `12` | `4` | `u32` | `object_mask` | Must be `0x03ff` (all 10 core objects present) |
| `16` | `4` | `u32` | `field_mask` | Must be `0x3fff` (all 14 mandatory fields present) |
| `20` | `4` | `u32` | `tested_domain_hi` | Verified domain upper bound |
| `24` | `4` | `u32` | `claimed_domain_hi` | Claimed domain upper bound (`<= tested_domain_hi`) |
| `28` | `4` | `u32` | `omwd_law_flags` | Bound `OMWD01` law descriptor flags |
| `32` | `8` | `u64` | `semantic_id_fnv64` | FNV-1a 64-bit digest of `semantic_id` |
| `40` | `32` | `[u8; 32]` | `proof_sha256` | Full 32-byte SHA-256 of bound proof artifact (`OMEV01`/`OMEV02`/Lean) |
| `72` | `8` | `u64` | `spec_fnv64` | FNV-1a 64-bit digest of `.om4cap` source |
| `80` | `8` | `u64` | `recon_fnv64` | FNV-1a 64-bit digest of lowered Pure-OM-2 reconstruction source |
| `88` | `8` | `u64` | `parent_retention_bits` | Protected task pass bitmap of parent |
| `96` | `8` | `u64` | `cand_retention_bits` | Protected task pass bitmap of candidate |
| `104` | `8` | `u64` | `resource_budget_bytes` | Declared memory budget in bytes |
| `112` | `4` | `u32` | `payload_len` | Optional payload bytes (`0` in canonical 128-byte capsule) |
| `116` | `4` | `u32` | `reserved` | Must be `0` |
| `120` | `8` | `u64` | `fnv64_checksum` | FNV-1a 64-bit over `[0 .. 120 + payload_len)` (`rc=61` on mismatch) |

### Exit Codes
- `0`: Validated / emitted / verified / replayed
- `11`: File I/O error
- `61`: `OM4C01` format, length, reserved-field, proof-digest, or FNV-64 tamper violation
- `72`: Missing core object (`object_mask != 0x03ff`) or missing mandatory field (`field_mask != 0x3fff`)
- `73`: Epistemic non-promotion violation (`claim_tier > evidence_tier`) or strict individual retention violation (`(parent & ~cand) != 0`)
- `74`: Out-of-domain claim violation (`claimed_domain_hi > tested_domain_hi`)
- `76`: Proposer self-certification violation (`self_cert != 0` or `receiver_verified == 0x80`)

- **Gate:** `sh tests/om4/gate_m5.sh` (machine-checked laws in `proofs/om3_om4/Om4CapabilityLaw.lean`, `16/16` theorems, `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Classical.choice, Quot.sound]`, `broken_model_controls` `6/6` `neg_ctrl_*` refuted).
