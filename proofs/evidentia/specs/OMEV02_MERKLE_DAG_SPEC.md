# OMEV02 Content-Addressed Merkle DAG Slab Specification

Version: 2
Magic: `4f 4d 45 56 30 32 00 00` (`"OMEV02\0\0"`)
Byte Order: Little-Endian (all multi-byte integers)
Status: Normative (Milestone 1A)
License: Apache-2.0 WITH LLVM-exception

## 1. Design Goals and TCB Separation

`OMEV02` is a canonical, content-addressed, little-endian binary slab format for large-scale formal proof DAGs (including universe-polymorphic Lean 4 / Mathlib-scale developments and future multi-profile proof ecosystems). It lifts the fixed 65,536-expression ceiling of `OMEV01` using dynamic Pure Seeded OM-2 arenas, dense local `u32` indices, arbitrary-precision `Nat` literals, hierarchical names, and domain-separated SHA-256 Merkle hashing.

Strict TCB separation:
- `src/evidentia_store.om` (`build/evidentia_store`) is an **untrusted** storage codec, fixture emitter, and structural/cryptographic slab validator.
- A passing exit code (`0`, `OMEV02_STORAGE_VALID`) from `evidentia_store` certifies ONLY binary framing, acyclicity, canonical encoding, payload SHA-256 integrity, and bottom-up Merkle root integrity.
- `OMEV02_STORAGE_VALID` NEVER constitutes logical proof acceptance or type soundness. Only the Trusted Computing Base deductive kernel (`evidentia_kernel`) may issue logical proof acceptance.

## 2. File Structure and Overflow-Checked Length

An `OMEV02` file consists of a 128-byte fixed header followed immediately by eight contiguous sections:

```text
Offset 0                       : Header                             (128 bytes)
Offset 128                     : Section 1 - Imports Table          (n_imports   * 32 bytes)
Offset 128 + S1                : Section 2 - Blob Pool              (blob_padded      bytes)
Offset 128 + S1 + S2           : Section 3 - Names Table            (n_names     * 24 bytes)
Offset 128 + S1 + S2 + S3      : Section 4 - Levels Table           (n_levels    * 16 bytes)
Offset 128 + S1..S4            : Section 5 - Level-List Pool        (n_lvl_lists *  4 bytes)
Offset 128 + S1..S5            : Section 6 - Expressions Table      (n_exprs     * 24 bytes)
Offset 128 + S1..S6            : Section 7 - Declarations Table     (n_decls     * 64 bytes)
Offset 128 + S1..S7            : Section 8 - Decl Merkle Hash Table (n_decls     * 32 bytes)
```

Where `blob_padded` is the 8-byte-aligned size of the Blob Pool computed in unsigned 64-bit arithmetic:

```text
blob_padded = ((u64)n_blobs + 7) & ~7ULL
```

Exact file length MUST satisfy:

```text
file_len == 128
          + (u64)n_imports   * 32
          + blob_padded
          + (u64)n_names     * 24
          + (u64)n_levels    * 16
          + (u64)n_lvl_lists * 4
          + (u64)n_exprs     * 24
          + (u64)n_decls     * 64
          + (u64)n_decls     * 32
```

Every multiplication and addition in this calculation MUST be checked for unsigned 64-bit overflow. Any overflow, truncation, trailing garbage, or length mismatch MUST be rejected immediately with `rc=74` (`MALFORMED_INPUT`).

## 3. Header Layout (128 Bytes)

| Offset | Size | Type | Field | Validation Rule |
|---:|---:|---|---|---|
| 0 | 8 | `uchar[8]` | `magic` | Must equal `"OMEV02\0\0"` (`4f 4d 45 56 30 32 00 00`); mismatch -> `rc=74` |
| 8 | 4 | `u32` | `version` | Must equal `2`; mismatch -> `rc=74` |
| 12 | 4 | `u32` | `profile_id` | `1=PROFILE_LEAN4_CIC_CORE`; reserved: `2=METAMATH`, `3=HOL_OPENTHEORY`, `4=COQ_ROCQ`. Unknown or unsupported -> `rc=85` |
| 16 | 8 | `u64` | `feature_mask` | Defined bits `0..9` (see Section 3.1). Any bit `> 9` or unsupported feature -> `rc=85` |
| 24 | 8 | `u64` | `axiom_optin_mask` | Bit `0=propext`, Bit `1=Classical.choice`, Bit `2=Quot.sound`. Any bit in `3..63` non-zero -> `rc=73` |
| 32 | 4 | `u32` | `n_names` | Must be `>= 1` (entry `0` is `NAME_ANON`); `0` -> `rc=74` |
| 36 | 4 | `u32` | `n_levels` | Must be `>= 1` (entry `0` is `LVL_ZERO`); `0` -> `rc=74` |
| 40 | 4 | `u32` | `n_lvl_lists` | Count of entries in flat `u32` Level-List Pool (`>= 0`) |
| 44 | 4 | `u32` | `n_exprs` | Must be `>= 1`; `0` -> `rc=74` |
| 48 | 4 | `u32` | `n_blobs` | Exact unpadded raw byte count of Blob Pool; padded to `blob_padded` with `0x00` bytes |
| 52 | 4 | `u32` | `n_decls` | Count of declarations (`>= 0`) |
| 56 | 4 | `u32` | `n_imports` | Count of 32-byte upstream slab Merkle roots (`>= 0`) |
| 60 | 4 | `u32` | `flags` | Reserved, must be `0`; non-zero -> `rc=74` |
| 64 | 32 | `uchar[32]` | `slab_merkle_root` | Domain-separated canonical SHA-256 Merkle root (Section 5.5); mismatch -> `rc=74` |
| 96 | 32 | `uchar[32]` | `payload_sha256` | SHA-256 over raw file bytes `[128 .. file_len - 1]`; mismatch -> `rc=74` |

### 3.1 Feature Mask Bits (`feature_mask`)

| Bit | Mask | Constant | Meaning |
|---:|---:|---|---|
| 0 | `0x001` | `FEAT_POLY_UNIV` | Universe-polymorphic declarations and level lists |
| 1 | `0x002` | `FEAT_ORDINARY_IND` | Ordinary inductive types |
| 2 | `0x004` | `FEAT_MUTUAL_NESTED_IND` | Mutual and nested inductive types |
| 3 | `0x008` | `FEAT_PROJ_ETA` | Structure projections (`EX2_PROJ`) and eta |
| 4 | `0x010` | `FEAT_QUOT` | Quotient types (`DECL2_QUOT`) |
| 5 | `0x020` | `FEAT_BIGINT_NAT` | Arbitrary-precision `Nat` literals (`EX2_NAT_LIT`) |
| 6 | `0x040` | `FEAT_STRING_LIT` | String literals (`EX2_STR_LIT`) |
| 7 | `0x080` | `FEAT_K_REDUCTION` | Proof-irrelevant K-like reduction |
| 8 | `0x100` | `FEAT_FARKAS_CERT` | Linear integer Farkas certificates |
| 9 | `0x200` | `FEAT_MACRO_GRAMMAR` | Macro and grammar metadata payloads |

Any bit outside `0..9` (`(feature_mask & ~0x3FFULL) != 0`) or any bit unsupported by the active profile or validator MUST be rejected with `rc=85` (`REJECT_UNSUPPORTED`).

### 3.2 Profile Identifiers (`profile_id`)

| Value | Constant | Status |
|---:|---|---|
| 1 | `PROFILE_LEAN4_CIC_CORE` | Active (M1A) |
| 2 | `PROFILE_METAMATH` | Reserved (`rc=85`) |
| 3 | `PROFILE_HOL_OPENTHEORY` | Reserved (`rc=85`) |
| 4 | `PROFILE_COQ_ROCQ` | Reserved (`rc=85`) |
| Other | Unknown | Rejected (`rc=85`) |

## 4. Section Layouts and Structural Invariants

All table indices are dense, 0-based `u32` values. Every structural violation, out-of-bounds reference, cycle, non-zero reserved/unused field, or non-canonical encoding MUST fail closed with `rc=74` (`MALFORMED_INPUT`).

### 4.1 Section 1: Imports Table (`n_imports * 32` Bytes)

An array of `n_imports` raw 32-byte `uchar[32]` SHA-256 Merkle roots identifying upstream `OMEV02` slabs. These roots are hashed in order into `slab_merkle_root`.

### 4.2 Section 2: Blob Pool (`blob_padded` Bytes)

- Bytes `[0 .. n_blobs - 1]` contain raw payload slices referenced by `NAME_STR`, `EX2_NAT_LIT`, `EX2_STR_LIT`, and `EX2_MDATA`.
- Bytes `[n_blobs .. blob_padded - 1]` (if `blob_padded > n_blobs`) are alignment padding and MUST all be `0x00`. Any non-zero padding byte MUST be rejected with `rc=74`.
- All `(offset, length)` slices into the Blob Pool MUST satisfy overflow-checked `offset <= n_blobs` and `length <= n_blobs - offset`.

### 4.3 Section 3: Names Table (`n_names * 24` Bytes)

Hierarchical name DAG entries (24 bytes each):

| Offset | Size | Type | Field | Semantics |
|---:|---:|---|---|---|
| 0 | 4 | `u32` | `kind` | `0=NAME_ANON`, `1=NAME_STR`, `2=NAME_NUM` |
| 4 | 4 | `u32` | `parent` | Parent name index (`< i` for `i > 0`; `0` for `i == 0`) |
| 8 | 8 | `u64` | `a` | `NAME_STR`: blob offset; `NAME_NUM`: numeric value; `NAME_ANON`: `0` |
| 16 | 8 | `u64` | `b` | `NAME_STR`: blob byte length (`a + b <= n_blobs`); `NAME_NUM`/`NAME_ANON`: `0` |

Invariants:
- Entry `0` MUST be `NAME_ANON` with all fields `0` (`kind=0, parent=0, a=0, b=0`).
- For every `i > 0`, `kind` MUST be `1` or `2` (never `NAME_ANON`), and `parent < i` (strictly acyclic).
- For `NAME_STR`, `a` and `b` MUST stay within `[0 .. n_blobs]` without `u64` overflow.
- For `NAME_NUM`, `b` MUST be `0`.

### 4.4 Section 4: Levels Table (`n_levels * 16` Bytes)

Universe level DAG entries (16 bytes each):

| Offset | Size | Type | Field | Semantics |
|---:|---:|---|---|---|
| 0 | 4 | `u32` | `kind` | `0=LVL_ZERO`, `1=LVL_SUCC`, `2=LVL_MAX`, `3=LVL_IMAX`, `4=LVL_PARAM` |
| 4 | 4 | `u32` | `a` | `SUCC`/`MAX`/`IMAX`: child level id (`< i`); `PARAM`: `name_id` (`< n_names`); `ZERO`: `0` |
| 8 | 4 | `u32` | `b` | `MAX`/`IMAX`: second child level id (`< i`); `ZERO`/`SUCC`/`PARAM`: `0` |
| 12 | 4 | `u32` | `reserved` | Must be `0` |

Invariants:
- Entry `0` MUST be `LVL_ZERO` (`kind=0, a=0, b=0, reserved=0`).
- Every child level reference MUST satisfy `child < i` (strictly acyclic).
- For `LVL_PARAM`, `a < n_names` and `b == 0`.
- Unused fields and `reserved` MUST be `0`.

### 4.5 Section 5: Level-List Pool (`n_lvl_lists * 4` Bytes)

A flat pool of `n_lvl_lists` little-endian `u32` level IDs. Every entry `lvl_list[k]` MUST satisfy `lvl_list[k] < n_levels`. All `(off, len)` slices into this pool MUST satisfy overflow-checked `off <= n_lvl_lists` and `len <= n_lvl_lists - off`.

### 4.6 Section 6: Expressions Table (`n_exprs * 24` Bytes)

Expression DAG entries (24 bytes each):

| Offset | Size | Type | Field | Semantics |
|---:|---:|---|---|---|
| 0 | 4 | `u32` | `kind` | Expression tag `1..11` (table below) |
| 4 | 4 | `u32` | `flags` | Kind-specific flags (must be `0` unless specified) |
| 8 | 4 | `u32` | `a` | First operand / index / offset |
| 12 | 4 | `u32` | `b` | Second operand / index / length |
| 16 | 4 | `u32` | `c` | Third operand / index / length |
| 20 | 4 | `u32` | `d` | Fourth operand / index |

Every child expression reference MUST satisfy `child_expr < i` (strict acyclic topological DAG). Every unused field MUST be `0`.

| Tag | Name | `flags` | `a` | `b` | `c` | `d` |
|---:|---|---|---|---|---|---|
| 1 | `EX2_BVAR` | `0` | De Bruijn index | `0` | `0` | `0` |
| 2 | `EX2_SORT` | `0` | `level_id` (`< n_levels`) | `0` | `0` | `0` |
| 3 | `EX2_CONST` | `0` | `name_id` (`< n_names`) | `lvl_list_off` | `lvl_list_len` | `0` |
| 4 | `EX2_APP` | `0` | `fn_expr` (`< i`) | `arg_expr` (`< i`) | `0` | `0` |
| 5 | `EX2_LAM` | `binder_info` | `binder_name_id` (`< n_names`) | `dom_type_expr` (`< i`) | `body_expr` (`< i`) | `0` |
| 6 | `EX2_FORALL` | `binder_info` | `binder_name_id` (`< n_names`) | `dom_type_expr` (`< i`) | `body_expr` (`< i`) | `0` |
| 7 | `EX2_LET` | `non_dep` | `binder_name_id` (`< n_names`) | `type_expr` (`< i`) | `val_expr` (`< i`) | `body_expr` (`< i`) |
| 8 | `EX2_PROJ` | `0` | `struct_name_id` (`< n_names`) | `field_idx` | `struct_expr` (`< i`) | `0` |
| 9 | `EX2_NAT_LIT` | `0` | `blob_off` | `blob_len` | `0` | `0` |
| 10 | `EX2_STR_LIT` | `0` | `blob_off` | `blob_len` | `0` | `0` |
| 11 | `EX2_MDATA` | `0` | `inner_expr` (`< i`) | `blob_off` | `blob_len` | `0` |

Canonical `EX2_NAT_LIT` encoding:
- Encodes an unsigned arbitrary-precision integer in minimal canonical little-endian base-256 in `blob[a .. a + b - 1]`.
- The value `0` MUST be encoded with `blob_len == 0`.
- For any `blob_len > 0`, the most-significant byte `blob[a + b - 1]` MUST be non-zero (`!= 0x00`). Trailing `0x00` bytes are non-canonical and MUST be rejected with `rc=74`.

### 4.7 Section 7: Declarations Table (`n_decls * 64` Bytes)

Declaration records (64 bytes each):

| Offset | Size | Type | Field | Semantics |
|---:|---:|---|---|---|
| 0 | 4 | `u32` | `kind` | `1=AXIOM`, `2=DEF`, `3=THEOREM`, `4=OPAQUE`, `5=QUOT`, `6=IND`, `7=CTOR`, `8=REC` |
| 4 | 4 | `u32` | `flags` | Declaration flags (hashed into `DeclHash[i]`) |
| 8 | 4 | `u32` | `name_id` | Declaration name (`< n_names`) |
| 12 | 4 | `u32` | `lp_off` | Universe parameter slice start in Level-List Pool |
| 16 | 4 | `u32` | `lp_len` | Universe parameter slice length (`lp_off + lp_len <= n_lvl_lists`) |
| 20 | 4 | `u32` | `ty_expr` | Declared type expression (`< n_exprs`) |
| 24 | 4 | `u32` | `val_expr` | Value/proof expression (`< n_exprs` for `DEF`/`THEOREM`/`OPAQUE`; `0` for all other kinds) |
| 28 | 4 | `u32` | `aux_a` | Kind-specific auxiliary field A |
| 32 | 4 | `u32` | `aux_b` | Kind-specific auxiliary field B |
| 36 | 4 | `u32` | `aux_c` | Kind-specific auxiliary field C |
| 40 | 4 | `u32` | `aux_d` | Kind-specific auxiliary field D |
| 44 | 20 | `uchar[20]` | `reserved` | Must be all `0x00` |

Invariants:
- Every entry `lvl_list[lp_off + k]` for `0 <= k < lp_len` MUST reference a level entry whose `kind == LVL_PARAM` (`4`); any non-`LVL_PARAM` entry MUST be rejected with `rc=74`.
- For `DECL2_AXIOM` (1), `DECL2_QUOT` (5), `DECL2_IND` (6), `DECL2_CTOR` (7), and `DECL2_REC` (8), `val_expr` MUST be `0`.
- All 20 `reserved` bytes MUST be `0x00`.

Declaration `flags` and `aux` conventions (Normative, M1D):
- `DECL_IND` (`kind=6`):
  - `flags`: bit 0 `isUnsafe`, bit 1 `isRec`, bit 2 `isReflexive`, bits 16..31 `mutual_block_size` (`0` for single inductive, `>= 2` for mutual block size up to `65535`).
  - `aux_a=numParams`, `aux_b=numIndices`, `aux_c=numNested`, `aux_d=numCtors`.
- `DECL_DEF` (`kind=2`):
  - `flags`: bits 0..1 `safety` (`0=safe`, `1=unsafe`, `2=partial`), bits 2..3 `hintsKind` (`0=opaque`, `1=abbrev`, `2=regular`).
  - `aux_a=hintsVal` (regular height), `aux_b=allLen`, `aux_c=0`, `aux_d=0`.
- `DECL_REC` (`kind=8`):
  - `flags`: bit 0 `isUnsafe`, bit 1 `k` (K-like reduction).
  - `aux_a=numParams`, `aux_b=numIndices`, `aux_c=numMotives`, `aux_d=numMinors`.
- `DECL_CTOR` (`kind=7`):
  - `flags`: bit 0 `isUnsafe`.
  - `aux_a=induct_name_id`, `aux_b=cidx`, `aux_c=numParams`, `aux_d=numFields`.

### 4.8 Section 8: Declaration Merkle Hash Table (`n_decls * 32` Bytes)

Entry `i` stores the expected 32-byte canonical SHA-256 Merkle hash `DeclHash[i]` (Section 5.4) of Declaration `i`. The validator recomputes `DeclHash[i]` bottom-up and requires byte-for-byte equality with Section 8; any mismatch MUST fail with `rc=74`.

## 5. Domain-Separated Canonical SHA-256 Merkle Hashing

All Merkle hashes use standard SHA-256 (FIPS 180-4) with little-endian integer serialization (`u32_le`, `u64_le`) and explicit NUL-terminated ASCII domain separation tags. Let `Z32` denote 32 consecutive `0x00` bytes.

### 5.1 Name Hash (`NameHash[i]`)

```text
NameHash[i] = SHA256(
    "OMEV02:NAME\0" (12 bytes)
    || u32_le(kind)
    || parent_hash        // Z32 if kind == NAME_ANON, else NameHash[parent]
    || name_payload       // empty if NAME_ANON
                          // blob[a .. a+b-1] if NAME_STR
                          // u64_le(a) if NAME_NUM
)
```

### 5.2 Level Hash (`LevelHash[i]`)

```text
LevelHash[i] = SHA256(
    "OMEV02:LVL\0" (11 bytes)
    || u32_le(kind)
    || level_payload      // empty if LVL_ZERO
                          // LevelHash[a] if LVL_SUCC
                          // LevelHash[a] || LevelHash[b] if LVL_MAX or LVL_IMAX
                          // NameHash[a] if LVL_PARAM
)
```

### 5.3 Expression Hash (`ExprHash[i]`)

Expression hashing is alpha-De Bruijn canonical: binder display `name_id` (`a`) is excluded from `EX2_LAM`, `EX2_FORALL`, and `EX2_LET`, and `binder_info` (`flags`) is excluded from `EX2_LAM` and `EX2_FORALL`. Alpha-equivalent terms therefore hash identically.

```text
ExprHash[i] = SHA256(
    "OMEV02:EXPR\0" (12 bytes)
    || u32_le(kind)
    || expr_payload
)
```

Where `expr_payload` by `kind` is:
- `EX2_BVAR`: `u32_le(a)`
- `EX2_SORT`: `LevelHash[a]`
- `EX2_CONST`: `NameHash[a] || u32_le(c) || LevelHash[lvl_list[b]] || ... || LevelHash[lvl_list[b + c - 1]]`
- `EX2_APP`: `ExprHash[a] || ExprHash[b]`
- `EX2_LAM`: `ExprHash[b] || ExprHash[c]` (excludes `flags` and `a`)
- `EX2_FORALL`: `ExprHash[b] || ExprHash[c]` (excludes `flags` and `a`)
- `EX2_LET`: `u32_le(flags) || ExprHash[b] || ExprHash[c] || ExprHash[d]` (excludes `a`)
- `EX2_PROJ`: `NameHash[a] || u32_le(b) || ExprHash[c]`
- `EX2_NAT_LIT`: `u32_le(b) || blob[a .. a + b - 1]`
- `EX2_STR_LIT`: `u32_le(b) || blob[a .. a + b - 1]`
- `EX2_MDATA`: `ExprHash[a] || u32_le(c) || blob[b .. b + c - 1]`

### 5.4 Declaration Hash (`DeclHash[i]`)

```text
DeclHash[i] = SHA256(
    "OMEV02:DECL\0" (12 bytes)
    || u32_le(profile_id)
    || u32_le(kind)
    || u32_le(flags)
    || NameHash[name_id]
    || u32_le(lp_len)
    || LevelHash[lvl_list[lp_off]] || ... || LevelHash[lvl_list[lp_off + lp_len - 1]]
    || ExprHash[ty_expr]
    || val_hash           // ExprHash[val_expr] if kind in {DEF, THEOREM, OPAQUE}, else Z32
    || u32_le(aux_a)
    || u32_le(aux_b)
    || u32_le(aux_c)
    || u32_le(aux_d)
)
```

### 5.5 Slab Merkle Root (`SlabMerkleRoot`)

```text
SlabMerkleRoot = SHA256(
    "OMEV02:SLAB\0" (12 bytes)
    || u32_le(profile_id)
    || u64_le(feature_mask)
    || u64_le(axiom_optin_mask)
    || u32_le(n_imports)
    || ImportRoot[0] || ... || ImportRoot[n_imports - 1]
    || u32_le(n_decls)
    || DeclHash[0] || ... || DeclHash[n_decls - 1]
)
```

`SlabMerkleRoot` MUST match `header.slab_merkle_root` byte-for-byte, and `SHA256(file_bytes[128 .. file_len - 1])` MUST match `header.payload_sha256` byte-for-byte. Any mismatch MUST fail with `rc=74`.

## 6. Explicit Verdict and Exit Codes

| Exit Code | Constant | Verdict | Meaning |
|---:|---|---|---|
| 0 | `K_OK` | `PASS` (`OMEV02_STORAGE_VALID`) | Storage framing, acyclicity, canonical encoding, and Merkle/SHA-256 digests verified (NEVER logical proof acceptance) |
| 73 | `K_ERR_UNDECL_AXIOM` | `REJECT_INVALID` (`UNDECL_AX`) | Invalid `axiom_optin_mask` (bits `3..63` non-zero) or undeclared/unopted axiom |
| 74 | `K_ERR_CORRUPT` | `MALFORMED_INPUT` | Corrupt magic/version/flags, length mismatch/overflow, OOB ref, cycle, non-canonical `Nat`, non-zero padding/reserved bytes, or digest/Merkle mismatch |
| 80 | `K_ERR_CAPACITY` | `RESOURCE_LIMIT` | Dynamic arena `enlarge` failure or configured resource bound exceeded (zero silent truncation) |
| 85 | `K_ERR_UNSUPPORTED` | `REJECT_UNSUPPORTED` | Unknown or unsupported `profile_id` or unsupported `feature_mask` bit (`> 9` or unsupported by active validator) |
| 86 | `K_ERR_INTERNAL` | `INTERNAL_ERROR` | Unexpected internal invariant or host I/O error |

## 7. Bounded Pure-OM-2 Storage Architecture

`OMEV02` is designed to run cleanly within the Pure Seeded OM-2 (`omc`) runtime without static 65K ceilings or file-mapping exhaustion:

1. **Dynamic Growable Arenas (`global T *` + `enlarge`)**:
   - All variable-sized slab tables (imports, blobs, names, levels, level lists, expressions, declarations, and 32-byte Merkle hash arrays) are stored in dynamic OM-2 global pointer arenas (`global NAME T *`) grown on demand via `r = enlarge NAME count`.
   - Every `enlarge` result is checked (`lt r 0`); allocation failure exits cleanly with `rc=80` (`RESOURCE_LIMIT`) and zero silent truncation.
   - This eliminates the `OMEV01` fixed `MAX_EXP=65536` cap and supports 100,000+ expression slabs and Mathlib-scale proof DAGs in linear time.
2. **Dense Local `u32` Runtime IDs**:
   - Within a slab, all internal graph edges use compact 32-bit indices, keeping fixed record sizes small (16B levels, 24B names/expressions, 64B declarations) while cross-slab linking uses 32-byte content-addressed SHA-256 Merkle roots in Section 1.
3. **Consolidated Slabs and `maptab` Ceiling Discipline**:
   - The pinned `omc` runtime enforces a 128-slot `maptab` limit for `mapnew` memory mappings.
   - Proof collections are consolidated into coarse-grained `.omev2` slabs rather than thousands of tiny per-theorem files.
   - `evidentia_store` enforces a strict 64-slot active `mapnew` cap (preserving 64 slots of headroom), releases mappings with `mapdrop` immediately after read, and automatically falls back to `pread` (also selectable via `--force-pread`) whenever the 64-slot cap is reached or `mapnew` cannot allocate a slot. Both I/O paths produce byte-identical decodes and Merkle roots.
