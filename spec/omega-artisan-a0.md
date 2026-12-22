<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Artisan A0: Operation Inventory, Contracts, and `OMAR01` Binary Specification

Status: `ACTIVE` (Milestone A0, zero collision verified against `aien-architecture-mv/registry/MAGIC_REGISTRY.tsv`)
Date: 2026-12-13
Owning Repository: `omega-mv`
License: `Apache-2.0 WITH LLVM-exception` (see `LICENSE` and `NOTICE`)

## What This Unlocks

Omega Artisan A0 defines the complete 13-operation grammar for constructing new verified mechanisms out of existing capabilities without silently losing precision, dropping individual test cases, or inventing unproved shortcuts. Every operation has a strict mathematical contract, a machine-parseable specification table (`spec/artisan-ops.tsv`), a canonical 128-byte binary recipe capsule (`OMAR01`), and a Pure Seeded OM-2 validator (`seed/ng/om4/artisan_spec_check.om`) backed by a zero-Lean native `OMEV01` proof slab.

---

## 1. Closure Law: `R = Closure_C(F)`

Let `F` be an initial finite library of verified OM-4 capabilities (`OM4C01`, `receiver_verified = 1`, `claim_tier <= evidence_tier`, `tested_domain_hi >= claimed_domain_hi`), and let `C = {WEAVE, BRAID, KNIT, CROCHET, FORGE, TEMPER, ALLOY, CAST, SEPARATE, CATALYZE, DARN, FOLD, SYNTHESIZE}` be the 13 Artisan construction operators.

The reachable verified mechanism set is the constrained closure:

```text
R = Closure_C(F)
```

A candidate derivation `m = op(a_1, ..., a_k)` enters `R` if and only if all four closure invariants hold simultaneously:

1. **Opcode and Arity Soundness:** `1 <= opcode <= 13` and `min_arity(op) <= k <= max_arity(op) <= 8`, with every input `a_i in R`.
2. **Resource Boundedness:** Declared `cost_ceiling_ns > 0`, `mem_ceiling_bytes > 0`, and loop/recursion execution remains strictly inside static Pure-OM-2 bounds (stack `<= 8 MiB`).
3. **4-Channel Witness and 8-Bit ObserverMask Preservation:** Every Artisan operation preserves exact 4-channel Witness accounting `(P, N, R_alg, R_trunc)` under `OMWN01`/`OMWD01` and requires at minimum `OBS_NET | OBS_REJECTION | OBS_UNCERTAINTY | OBS_BOUNDS` (`0xb1 = 177`). No operation may drop `OBS_REJECTION` (`0x10`), `OBS_UNCERTAINTY` (`0x20`), or `OBS_BOUNDS` (`0x80`) to conflate exact rejection with analytic uncertainty.
4. **Strict Individual Retention Dominance:** Every operation MUST set `INDIVIDUAL` retention (`bit 1`, mask `0x02`) in `retention_mode`. Aggregate-only retention (`retention_mode == 1`) or zero retention (`0`) is refused fail-closed (`rc=72`). For protected task pass bitmaps, `(parent_bits & ~cand_bits) == 0` is mandatory so an aggregate tie `(PASS, FAIL) -> (FAIL, PASS)` (`1/2 -> 1/2`) can never pass.

---

## 2. Bitmask Contracts Shared Across All 13 Operations

### 2.1 Required 8-Bit `ObserverMask` (`obs_mask_req`)

Matches `spec/OMWN01_WITNESS.md` Section 3:

| Bit | Mask | Name | Normative Quantity |
|---:|---|---|---|
| `0` | `0x01` | `OBS_NET` | `Net(W) = P - N` |
| `1` | `0x02` | `OBS_LIVE` | `Live(W) = P + N` |
| `2` | `0x04` | `OBS_TOTAL` | `Total(W) = P + N + R_alg + R_trunc` |
| `3` | `0x08` | `OBS_TENSION` | `Tension(W) = min(P, N)` |
| `4` | `0x10` | `OBS_REJECTION` | Algebraic rejection `R_alg` |
| `5` | `0x20` | `OBS_UNCERTAINTY` | Analytic truncation error `R_trunc` |
| `6` | `0x40` | `OBS_HISTORY` | Provenance / morphism commitment `source_commit` |
| `7` | `0x80` | `OBS_BOUNDS` | Certified enclosure bounds `[D - R_trunc, D + R_trunc]` |

Minimum floor across all 13 Artisan operations: `OBS_FLOOR = 0xb1 (177)` (`OBS_NET | OBS_REJECTION | OBS_UNCERTAINTY | OBS_BOUNDS`).

### 2.2 Required 6-Bit Witness Preservation Mask (`witness_req`)

| Bit | Mask | Name | Preservation Obligation |
|---:|---|---|---|
| `0` | `0x01` | `W_P_PRESERVE` | Positive surviving channel `P` tracked without silent loss |
| `1` | `0x02` | `W_N_PRESERVE` | Negative surviving channel `N` tracked without silent loss |
| `2` | `0x04` | `W_RALG_PRESERVE` | Algebraic rejection `R_alg` never folded into `R_trunc` or dropped |
| `3` | `0x08` | `W_RTRUNC_BOUND` | Analytic uncertainty `R_trunc` remains bounded by certified envelope |
| `4` | `0x10` | `W_TOTAL_CONSERVE` | Total Witness mass `P + N + R_alg + R_trunc` strictly conserved |
| `5` | `0x20` | `W_SIGN_SAFE` | Sign certification requires `OBS_REJECTION`, `OBS_UNCERTAINTY`, and `OBS_BOUNDS` |

Minimum floor: `0x2f (47)` (all channels, bounds, and sign safety); exact mass-conserving operations require `0x3f (63)`.

### 2.3 Required 4-Axis Retention Mask (`retention_mode`)

Matches `spec/omegese-om4.md` Section 5:
- `bit 0 (0x01)`: `AGGREGATE`
- `bit 1 (0x02)`: `INDIVIDUAL` (mandatory on all 13 operations)
- `bit 2 (0x04)`: `BEHAVIORAL`
- `bit 3 (0x08)`: `RECONSTRUCTION`

### 2.4 Required `OM4C01` Capability Contract Fields

Every input and output capability bound by an `OMAR01` recipe MUST satisfy full `OM4C01` schema validity (`object_mask == 0x03ff` all 10 objects, `field_mask == 0x3fff` all 14 mandatory fields, `self_cert == 0`, `claim_tier <= evidence_tier`, `claimed_domain_hi <= tested_domain_hi`).

---

## 3. Complete 13-Operation Inventory (`opcodes 1..13`)

Authoritative machine-parseable table: `spec/artisan-ops.tsv`.

### Opcode 1: `WEAVE`
- **Mathematical Definition:** Orthogonal parallel tensor/product composition `(f_1 || ... || f_k)(x_1, ..., x_k) = (f_1(x_1), ..., f_k(x_k))` over pairwise disjoint domains and state footprints.
- **Arity:** Input `2..8`, Output `1` composite capability (`order_sensitive=0`, `stateful=0`).
- **Required `OM4C01` Fields:** All 14 fields (`0x3fff`); disjoint `operating_domain` fibers, union `dependencies`, summed `resource_requirements`.
- **Witness & ObserverMask Obligations:** `obs_mask_req=183 (0xb7)`, `witness_req=63 (0x3f)`, `retention_mode=7 (0x07)` (AGGREGATE | INDIVIDUAL | BEHAVIORAL). Exact mass conservation `Total(out) = sum_i Total(in_i)` and additive uncertainty `R_trunc(out) <= sum_i R_trunc(in_i)`.
- **Applicability Conditions:** Input capabilities share no conflicting writable state and hold disjoint or read-only shared observers.
- **Failure / Obstruction Condition (`failure_code=81`, `ERR_ART_WEAVE_INTERFERENCE`):** Refused if two woven strands write overlapping state, exceed combined resource ceilings, or drop any required observer bit.

### Opcode 2: `BRAID`
- **Mathematical Definition:** Order-sensitive non-commutative composition `BRAID_pi(f_1, ..., f_k)` governed by an explicit crossing permutation / schedule `pi` where `BRAID(f, g) != BRAID(g, f)` whenever `OMWD01.COMM == 0`.
- **Arity:** Input `2..8`, Output `1` ordered composite (`order_sensitive=1`, `stateful=0`).
- **Required `OM4C01` Fields:** All 14 fields (`0x3fff`); explicit `io_types` compatibility along crossing edges, `numerical_contract` `OMWD01` commutation flags, and `provenance` crossing order.
- **Witness & ObserverMask Obligations:** `obs_mask_req=247 (0xf7)` (adds `OBS_HISTORY`), `witness_req=63 (0x3f)`, `retention_mode=7 (0x07)`. Preserves crossing order in `source_commit` and forbids silent operand swapping.
- **Applicability Conditions:** Adjacent crossing interfaces type-match under `io_types` and satisfy entry `preconditions`.
- **Failure / Obstruction Condition (`failure_code=82`, `ERR_ART_BRAID_CROSSING_ORDER`):** Refused on illegal commutation when `COMM=0`, type/domain mismatch across a crossing, or dropped `OBS_HISTORY`.

### Opcode 3: `KNIT`
- **Mathematical Definition:** Bounded loop-carried stateful recurrence `(s_{t+1}, y_t) = step(s_t, x_t)` for `0 <= t < T <= T_max` linking sequential verified cells through an explicit state invariant `I(s_t)`.
- **Arity:** Input `2..4` (init, step, optional invariant/guard, optional finalize), Output `1` bounded stateful mechanism (`order_sensitive=1`, `stateful=1`).
- **Required `OM4C01` Fields:** All 14 fields (`0x3fff`); explicit loop `preconditions`, `protected_invariants` covering `I(s_t)`, and bounded `resource_requirements` (`T_max` statically bounded).
- **Witness & ObserverMask Obligations:** `obs_mask_req=255 (0xff)` (all 8 bits including `OBS_TENSION` and `OBS_HISTORY`), `witness_req=63 (0x3f)`, `retention_mode=7 (0x07)`. Tracks cumulative `R_trunc(T)` across all `T` iterations.
- **Applicability Conditions:** `I(s_0)` holds on entry, `step` preserves `I`, and `T_max` fits static Pure-OM-2 loop bounds.
- **Failure / Obstruction Condition (`failure_code=83`, `ERR_ART_KNIT_RECURRENCE_DIVERGE`):** Refused if loop horizon is unbounded, invariant `I` breaks, or accumulated `R_trunc` exceeds declared ceiling.

### Opcode 4: `CROCHET`
- **Mathematical Definition:** Single-strand incremental extension `M_{n+1} = extend(M_n, delta)` attaching one verified unit `delta` onto an existing verified chain `M_n` while locking all prior nodes.
- **Arity:** Input `1..2` (base chain and optional extension step), Output `1` extended mechanism (`order_sensitive=1`, `stateful=1`).
- **Required `OM4C01` Fields:** All 14 fields (`0x3fff`); `dependencies` explicitly imports `M_n` digest, `protected_invariants` carries prior `parent_retention_bits`.
- **Witness & ObserverMask Obligations:** `obs_mask_req=247 (0xf7)`, `witness_req=63 (0x3f)`, `retention_mode=7 (0x07)`. Monotonic provenance chain in `OBS_HISTORY`.
- **Applicability Conditions:** Base chain `M_n` is receiver-verified and `delta` respects `M_n`'s output domain.
- **Failure / Obstruction Condition (`failure_code=84`, `ERR_ART_CROCHET_RETENTION_DROP`):** Refused if extending the chain regresses any previously passing individual task (`(parent_bits & ~cand_bits) != 0`).

### Opcode 5: `FORGE`
- **Mathematical Definition:** Structural lowering `FORGE(C_spec, target) -> M_real` transforming a verified abstract `OM4C01` capability specification into a standalone concrete realization (such as lowered Pure-OM-2 machine code or RTL).
- **Arity:** Input `1..2` (capability spec and optional target profile), Output `1` concrete realization (`order_sensitive=0`, `stateful=0`).
- **Required `OM4C01` Fields:** All 14 fields (`0x3fff`); `compatible_realizations`, `reconstruction`, `numerical_contract`, and `resource_requirements`.
- **Witness & ObserverMask Obligations:** `obs_mask_req=245 (0xf5)`, `witness_req=47 (0x2f)`, `retention_mode=15 (0x0f)` (requires full `RECONSTRUCTION` bit `0x08`).
- **Applicability Conditions:** Target realization is listed in `compatible_realizations` and supports all required `OMWD01` checked arithmetic operations.
- **Failure / Obstruction Condition (`failure_code=85`, `ERR_ART_FORGE_REALIZATION_MISMATCH`):** Refused if lowered code fails standalone replay, violates `compatible_realizations`, or depends on an opaque external checkpoint.

### Opcode 6: `TEMPER`
- **Mathematical Definition:** Iterative tightening `TEMPER(M, budget) -> M'` that strictly reduces analytic uncertainty `R_trunc(M') <= R_trunc(M)` or lowers latency/memory under identical semantics and unchanged `INDIVIDUAL` pass bits.
- **Arity:** Input `1..2` (target mechanism and optional tightening schedule), Output `1` hardened mechanism (`order_sensitive=1`, `stateful=1`).
- **Required `OM4C01` Fields:** All 14 fields (`0x3fff`); `operating_domain`, `protected_invariants`, `numerical_contract`, and `resource_requirements`.
- **Witness & ObserverMask Obligations:** `obs_mask_req=255 (0xff)`, `witness_req=47 (0x2f)`, `retention_mode=15 (0x0f)`. Enforces `R_trunc(M') <= R_trunc(M)` and exact `Net`/`R_alg` parity.
- **Applicability Conditions:** Base mechanism `M` passes all individual retention checks and admits tighter enclosure or lower working memory without dropping observers.
- **Failure / Obstruction Condition (`failure_code=86`, `ERR_ART_TEMPER_UNCERTAINTY_INCREASE`):** Refused if `R_trunc(M') > R_trunc(M)`, parity drifts, or any individual bit regresses.

### Opcode 7: `ALLOY`
- **Mathematical Definition:** Multi-mechanism heterogeneous fusion `ALLOY(M_1, ..., M_k)` combining distinct verified algebras or realizations into one hybrid mechanism governed by the intersection of their algebraic laws (`law_flags_out = & law_flags_i`) and the union of their observer obligations (`obs_mask_out = | obs_mask_i`).
- **Arity:** Input `2..6`, Output `1` fused mechanism (`order_sensitive=0`, `stateful=0`).
- **Required `OM4C01` Fields:** All 14 fields (`0x3fff`); compatible `numerical_contract` (`OMWD01`), `io_types`, and `operating_domain` intersection.
- **Witness & ObserverMask Obligations:** `obs_mask_req=255 (0xff)`, `witness_req=63 (0x3f)`, `retention_mode=15 (0x0f)`. Preserves every constituent's `R_alg` and `R_trunc` without cross-algebra silent coercion.
- **Applicability Conditions:** Constituent operating domains overlap non-emptily and adapter conversions satisfy `OMWN01` scale conservation.
- **Failure / Obstruction Condition (`failure_code=87`, `ERR_ART_ALLOY_LAW_INCOMPATIBLE`):** Refused if alloyed mechanisms require conflicting `OMWD01` law assumptions (e.g., assuming `ASSOC_REP=1` when an interval constituent has `ASSOC_REP=0`).

### Opcode 8: `CAST`
- **Mathematical Definition:** Bounded representation projection `CAST(M, rep) -> M_rep` molding a verified mechanism into a concrete wire, packed register (`9/9/11/3`), or hardware footprint under explicit domain caps `(domain_max_p, domain_max_r)`.
- **Arity:** Input `1..2` (source mechanism and target representation descriptor), Output `1` projected mechanism (`order_sensitive=0`, `stateful=0`).
- **Required `OM4C01` Fields:** All 14 fields (`0x3fff`); `operating_domain` (`claimed_domain_hi <= domain_max_rep`), `numerical_contract`, `reconstruction`.
- **Witness & ObserverMask Obligations:** `obs_mask_req=183 (0xb7)`, `witness_req=47 (0x2f)`, `retention_mode=15 (0x0f)`. Must preserve `OBS_BOUNDS` and reject any silent overflow or bit-width truncation.
- **Applicability Conditions:** Certified operating domain fits strictly within target representation limits.
- **Failure / Obstruction Condition (`failure_code=88`, `ERR_ART_CAST_DOMAIN_TRUNCATION`):** Refused if `claimed_domain_hi` exceeds target representation bounds or `OBS_BOUNDS` is dropped.

### Opcode 9: `SEPARATE`
- **Mathematical Definition:** Orthogonal decomposition `SEPARATE(M) -> (M_1, ..., M_r)` factoring a compound mechanism into independent sub-capabilities with exact Witness partition conservation `Total(M) = sum_i Total(M_i)`.
- **Arity:** Input `1..2` (compound mechanism and optional cut specification), Output `2..r` sub-capabilities (`order_sensitive=0`, `stateful=0`).
- **Required `OM4C01` Fields:** All 14 fields (`0x3fff`); explicit `io_types`, `dependencies`, and `protected_invariants` for each extracted component.
- **Witness & ObserverMask Obligations:** `obs_mask_req=191 (0xbf)` (adds `OBS_TENSION`), `witness_req=63 (0x3f)`, `retention_mode=7 (0x07)`. No Witness mass may vanish or duplicate across the cut.
- **Applicability Conditions:** Compound mechanism admits a clean state/data cut whose recomposition reproduces the original behavior.
- **Failure / Obstruction Condition (`failure_code=89`, `ERR_ART_SEPARATE_MASS_LEAK`):** Refused if `sum_i Total(M_i) != Total(M)`, `R_alg` is discarded across the cut, or separated pieces fail to preserve individual behavior.

### Opcode 10: `CATALYZE`
- **Mathematical Definition:** Catalyst-assisted transformation `CATALYZE(A, K) -> (B, K)` where an unmodified auxiliary mechanism/lemma `K` accelerates or enables transforming `A` into `B` while `K` remains bit-exact invariant (`digest(K_out) == digest(K_in)`).
- **Arity:** Input `2..3` (subject `A`, catalyst `K`, optional witness hint), Output `1` transformed subject `B` with invariant `K` (`order_sensitive=1`, `stateful=0`).
- **Required `OM4C01` Fields:** All 14 fields (`0x3fff`); `dependencies` records `K`'s digest, `evidence` verifies that `K` discharges the obligation without altering `K`.
- **Witness & ObserverMask Obligations:** `obs_mask_req=247 (0xf7)`, `witness_req=47 (0x2f)`, `retention_mode=7 (0x07)`. `OBS_HISTORY` binds `K`'s provenance digest.
- **Applicability Conditions:** Catalyst `K` is already in `R` (`receiver_verified=1`) and matches `A`'s preconditions.
- **Failure / Obstruction Condition (`failure_code=90`, `ERR_ART_CATALYZE_MUTATED_CATALYST`):** Refused if `K` is mutated/consumed, `K` is unverified, or `B` fails independent verification without trusting `K`'s self-claim.

### Opcode 11: `DARN`
- **Mathematical Definition:** Localized defect repair `DARN(M, patch) -> M'` replacing only a failing sub-region `D_fail` of `M` while preserving exact outputs on the entire passing sub-domain `D_pass`.
- **Arity:** Input `2..3` (parent mechanism, local patch, optional fault mask), Output `1` repaired mechanism (`order_sensitive=1`, `stateful=1`).
- **Required `OM4C01` Fields:** All 14 fields (`0x3fff`); `parent_retention_bits`, `cand_retention_bits`, `protected_invariants`, and `provenance`.
- **Witness & ObserverMask Obligations:** `obs_mask_req=255 (0xff)`, `witness_req=63 (0x3f)`, `retention_mode=15 (0x0f)`. Enforces `(parent_bits & ~cand_bits) == 0` and strict progress `popcount(cand_bits) >= popcount(parent_bits)`.
- **Applicability Conditions:** Fault region is explicitly localized and patch does not widen `R_trunc` on passing inputs.
- **Failure / Obstruction Condition (`failure_code=91`, `ERR_ART_DARN_INDIVIDUAL_REGRESS`):** Refused if patching one defect breaks any previously passing individual task or masks regression behind aggregate counts.

### Opcode 12: `FOLD`
- **Mathematical Definition:** Algebraic/structural contraction `FOLD(M_1, ..., M_k) -> M_compact` collapsing redundant stages, algebraic identities, or exact discrete-calculus symmetries into a lower-cost normal form.
- **Arity:** Input `1..4`, Output `1` contracted mechanism (`order_sensitive=1`, `stateful=0`).
- **Required `OM4C01` Fields:** All 14 fields (`0x3fff`); `numerical_contract` (`OMWD01` law bits) and `evidence` (`FORMALLY_PROVED` required for structural elimination).
- **Witness & ObserverMask Obligations:** `obs_mask_req=247 (0xf7)`, `witness_req=63 (0x3f)`, `retention_mode=15 (0x0f)`. Reassociation requires `OMWD01.ASSOC_REP == 1`; rotational/non-exact folding without proof is forbidden.
- **Applicability Conditions:** Every rewrite rule used in the contraction is permitted by `OMWD01.law_flags` and backed by a verified proof digest.
- **Failure / Obstruction Condition (`failure_code=92`, `ERR_ART_FOLD_ILLEGAL_REASSOC`):** Refused if contraction reassociates with `ASSOC_REP=0`, folds non-exact curl/residual terms, or breaks bit-exact parity.

### Opcode 13: `SYNTHESIZE`
- **Mathematical Definition:** Goal-directed proof-carrying construction `SYNTHESIZE(Spec_OM4C01, F_sub) -> M_new` deriving a new verified mechanism from a formal `OM4C01` target specification and a finite subset `F_sub subseteq R`.
- **Arity:** Input `1..8` (target `OM4C01` spec plus `0..7` library primitives), Output `1` receiver-verified mechanism (`order_sensitive=1`, `stateful=1`).
- **Required `OM4C01` Fields:** All 14 fields (`0x3fff`); `evidence_tier`, `claim_tier` (`claim_tier <= evidence_tier`), `self_cert == 0`, `proof_sha256`, and `reconstruction`.
- **Witness & ObserverMask Obligations:** `obs_mask_req=255 (0xff)`, `witness_req=63 (0x3f)`, `retention_mode=15 (0x0f)`. Full 8-bit observer visibility, full 6-bit Witness conservation, full 4-axis retention.
- **Applicability Conditions:** Target spec is well-formed (`object_mask == 0x03ff`, `field_mask == 0x3fff`), proof artifact verifies independently (`used_axioms=NONE`), and external receiver validates without proposer self-certification.
- **Failure / Obstruction Condition (`failure_code=93`, `ERR_ART_SYNTH_UNPROVED_CLAIM`):** Refused on epistemic promotion (`claim_tier > evidence_tier`), self-certification (`self_cert != 0`), out-of-domain claim, or failed independent proof replay.

---

## 4. `OMAR01` Binary Artisan Recipe Capsule Layout (`128` Bytes)

All multi-byte integers are little-endian. Canonical v1 size is **exact 128 bytes**, protected by FNV-1a 64-bit (`offset=0xcbf29ce484222325`, `prime=0x100000001b3`) matching `OM4C01` and `OMWN01`:

| Offset | Size | Type | Field | Normative Meaning |
|---:|---:|---|---|---|
| `0` | `8` | `[u8; 8]` | `magic` | Exact bytes `"OMAR01\0\0"` (`4f 4d 41 52 30 31 00 00`) |
| `8` | `1` | `u8` | `version` | Must be `1` |
| `9` | `1` | `u8` | `opcode` | Artisan opcode `1..13` (`0` or `>= 14` refused `rc=71`) |
| `10` | `1` | `u8` | `min_arity` | Minimum input arity (`1 <= min_arity <= max_arity <= 8`) |
| `11` | `1` | `u8` | `max_arity` | Maximum input arity (`1..8`) |
| `12` | `1` | `u8` | `op_flags` | `bit0=ORDER_SENSITIVE`, `bit1=STATEFUL`, `bits2..7=0` |
| `13` | `1` | `u8` | `obs_mask_req` | Required 8-bit `ObserverMask` (`(obs_mask_req & 0xb1) == 0xb1`; `0` refused `rc=72`) |
| `14` | `1` | `u8` | `witness_req` | Required 6-bit Witness preservation mask (`1..63`; `0` refused `rc=72`) |
| `15` | `1` | `u8` | `retention_mode` | 4-axis retention mask (`(retention_mode & 2) != 0`; aggregate-only `1` or `0` refused `rc=72`) |
| `16` | `4` | `u32` | `failure_code` | Canonical operation obstruction exit code (`81..93`, non-zero) |
| `20` | `4` | `u32` | `cap_field_mask` | Required `OM4C01` mandatory field mask (`0x3fff`) |
| `24` | `8` | `u64` | `op_name_fnv64` | FNV-1a 64-bit digest of canonical operation name |
| `32` | `8` | `u64` | `in_mech_digest_0` | Input mechanism 0 content digest (FNV-1a 64-bit) |
| `40` | `8` | `u64` | `in_mech_digest_1` | Input mechanism 1 content digest (`0` if `min_arity == 1`) |
| `48` | `32` | `[u8; 32]` | `target_om4c_hash` | Bound 32-byte `OM4C01` capability hash (non-zero required) |
| `80` | `8` | `u64` | `preservation_mask` | Packed preservation bits: `obs_mask_req | (witness_req << 8) | (retention_mode << 16) | (cap_field_mask << 24)` |
| `88` | `8` | `u64` | `cost_ceiling_ns` | Bounded execution time ceiling in nanoseconds (`> 0`) |
| `96` | `8` | `u64` | `mem_ceiling_bytes` | Bounded working memory ceiling in bytes (`> 0`) |
| `104` | `8` | `u64` | `spec_row_fnv64` | FNV-1a 64-bit digest of canonical `spec/artisan-ops.tsv` row |
| `112` | `4` | `u32` | `payload_len` | Trailing payload length (`0` in canonical 128-byte capsule) |
| `116` | `4` | `u32` | `reserved` | Must be `0` |
| `120` | `8` | `u64` | `fnv64_checksum` | FNV-1a 64-bit checksum over bytes `[0 .. 120)` |

---

## 5. Validator Exit Codes (`seed/ng/om4/artisan_spec_check.om`)

- `0`: All contracts, TSV rows, `OMAR01` 128-byte capsules, and round-trip checks passed.
- `11`: File I/O error.
- `71`: Unknown or out-of-range Artisan opcode (`opcode == 0` or `opcode >= 14`).
- `72`: Missing or insufficient preservation obligation (`obs_mask_req == 0`, missing exactness/sign bits `0xb1`, `witness_req == 0`, `retention_mode` missing `INDIVIDUAL` bit `2` / aggregate-only, zero `target_om4c_hash`, or `cap_field_mask != 0x3fff`).
- `73`: `OMAR01` binary capsule format, length (`!= 128`), magic, version, reserved, `preservation_mask` consistency, or FNV-1a 64-bit checksum tamper violation.
- `74`: Malformed `spec/artisan-ops.tsv` row, duplicate opcode or name, invalid arity (`min < 1` or `min > max` or `max > 8`), invalid flag/cost ceiling, or incomplete inventory (`count != 13`).

- **Gate:** `sh tests/artisan/gate_a0.sh`
- **Native Zero-Lean Proof Slab:** `docs/evidence/artisan-a0/artisan_a0_contracts.omev` (verified by unforked `evidentia_kernel --verify`, `used_axioms=NONE`).
