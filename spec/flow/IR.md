<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Flow Canonical IR and 7-Digest Identity (`OMFL01-IR-V1`)

Magic Registry Entry: `OMFL01` / `OMFL01-IR-V1` (`aien-architecture-mv/registry/MAGIC_REGISTRY.tsv`, status `ACTIVE`).

## 1. Binary Wire Format (`OMFL01`)

All multi-byte integers are unsigned little-endian. All reserved or padding bytes MUST be zero. Any unknown enum value, non-zero reserved byte, out-of-range index, unsorted canonical table, truncation, or trailing byte fails closed with exit/error code `60` (`FC_ERR_NONCANONICAL`).

### 1.1 Header (64 bytes at offset 0)

| Offset | Size | Field | Value / Constraint |
|---:|---:|---|---|
| 0 | 8 | `magic` | Exact ASCII `"OMFL01\0\0"` |
| 8 | 4 | `version` | Exact `1` |
| 12 | 4 | `flags` | Bits `0..3` capability flags; bits `4..31` MUST be `0` |
| 16 | 4 | `n_components` | Component count (`>= 1`) |
| 20 | 4 | `n_belts` | Belt count (`>= 0`) |
| 24 | 4 | `n_edges` | Directed edge count (`>= 0`) |
| 28 | 4 | `n_feedback` | Feedback contract count (`>= 0`) |
| 32 | 4 | `n_policies` | Policy entry count (`>= 0`) |
| 36 | 4 | `n_layouts` | Studio layout entry count (`>= 0`) |
| 40 | 4 | `numeric_contract` | `0=EXACT_0ULP`, `1=TOL_1ULP`, `2=BOUNDED_EPS` |
| 44 | 4 | `privacy_domain` | `0=PRIVATE_LOCAL`, `1=POOL_AUTHORIZED`, `2=PUBLIC_EXPLICIT` |
| 48 | 4 | `schedule_mode` | `0=DETERMINISTIC`, `1=THROUGHPUT`, `2=LATENCY`, `3=ENERGY`, `4=ADAPTIVE` |
| 52 | 4 | `reserved0` | MUST be `0` |
| 56 | 8 | `graph_mem_budget` | Admitted total graph memory ceiling in bytes (`> 0`) |

### 1.2 Component Record (48 bytes each, sorted canonically by `comp_hash` then `comp_id`)

`[u32 comp_id][u8 kind (1..19)][u8 in_type][u8 out_type][u8 domain][u32 op_code][u32 flags][u64 param0][u64 param1][u64 name_hash][u64 reserved=0]`

### 1.3 Belt Record (48 bytes each, sorted canonically by `belt_id`)

`[u32 belt_id][u8 elem_type][u8 overflow_policy (0..7)][u8 allow_drop (0..1)][u8 reserved0=0][u32 capacity][u32 max_transfers][u32 max_pins][u32 max_res_ticks][u64 byte_budget][u64 name_hash][u64 reserved1=0]`

### 1.4 Edge Record (32 bytes each, sorted lexicographically by `(src_comp, src_port, belt_id, dst_comp, dst_port, edge_kind)`)

`[u32 src_comp][u16 src_port][u16 dst_port][u32 dst_comp][u32 belt_id][u8 own_op (0..3)][u8 cap_type (0..4)][u8 edge_kind (0=data,1=feedback,2=control,3=telemetry)][u8 reserved0=0][u32 flags][u64 reserved1=0]`

Including explicit sorted Edge Records in `SEMANTIC_ID` guarantees that changing any dependency edge while preserving all node attributes ALWAYS changes `SEMANTIC_ID` (closing the `TI_F_DEP` omission observed in `gpu/tile/ir.om`).

### 1.5 Feedback Record (32 bytes each, sorted by `comp_id`)

`[u32 comp_id][u32 initial_tokens][u32 cycle_capacity][u32 max_iterations][u8 exhausted_policy (0..3)][u8 pad0..2=0][u32 flags][u64 reserved=0]`

### 1.6 Policy Record (24 bytes each, sorted by `(policy_key_id, value)`)

`[u32 policy_key_id][u32 reserved0=0][u64 value][u64 aux]`

### 1.7 Layout Record (24 bytes each, sorted by `comp_id`, excluded from `SEMANTIC_ID`)

`[u32 comp_id][i32 x][i32 y][u32 group_id][u32 color_tag][u32 reserved=0]`

### 1.8 Trailing Integrity Digest (32 bytes)

`SHA-256("OMFL01-WIRE-V1\0" || all_preceding_bytes)`

## 2. Seven Independent Canonical Blueprint Identities

Each identity is a 32-byte FIPS 180-4 SHA-256 digest with a unique ASCII domain tag:

| Identity | Domain Tag | Inputs Hashed | Invariance / Sensitivity Contract |
|---|---|---|---|
| `SOURCE_ID` | `OMFL01-SRC-V1` | Exact raw authored source bytes | Changes on any byte, comment, whitespace, or order edit |
| `SEMANTIC_ID` | `OMFL01-SEM-V1` | Canonical sorted components, belts, **sorted edges**, feedback contracts, ownership ops, capabilities, numeric contract, privacy domain | Invariant under comment edits, independent declaration reordering, and Studio layout moves; changes on any edge swap, ownership change, or numeric contract change |
| `POLICY_ID` | `OMFL01-POL-V1` | Schedule mode, sorted policy records, belt overflow policies, lifecycle actions | Changes when routing/scheduling policy changes; preserves `SEMANTIC_ID` when computational semantics are unchanged |
| `LAYOUT_ID` | `OMFL01-LAY-V1` | Sorted Studio `layout_pos` coordinates, groups, and color tags | Changes when dragging nodes in Studio; NEVER alters `SEMANTIC_ID` or `PROOF_ID` |
| `REALIZATION_ID` | `OMFL01-REAL-V1` | `SEMANTIC_ID` + target profile + compiled execution plan / `OM3C01` hashes | Separates hardware-specific binaries from portable semantics |
| `PROOF_ID` | `OMFL01-PRF-V1` | `SEMANTIC_ID` + sorted `(law_id, slab_merkle_root)` pairs with `axiom_mask == 0` | Invalidated only when `SEMANTIC_ID` or proof roots change; unaffected by `LAYOUT_ID` |
| `RELEASE_ID` | `OMFL01-REL-V1` | All 6 digests above + pinned `DEPENDENCIES.tsv` + qualification receipts (`OMBP01`) | Cryptographically seals the complete publishable blueprint |

## 3. Convergence with Omega X (`OXIR01`), `ΩIR`, and Tile IR

Flow IR represents stream topology, ownership, routing, backpressure, and lifecycle. Contiguous pure compute subgraphs lower to Execution Regions compatible with `ΩIR` and `OXIR01` memory-residency tiers (`REG`, `SCRATCH`, `CONST_LUT`, `L2_PIN`, `DRAM`, `OMWT_STREAM`) and then into `gpu/tile/` (`Tile IR`). Growable `enlarge` pools replace fixed node/edge caps (`128` nodes in legacy `omega-x`), bounded instead by explicit `graph_mem_budget`.
