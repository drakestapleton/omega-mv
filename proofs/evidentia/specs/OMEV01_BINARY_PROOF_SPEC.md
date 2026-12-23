# OMEV01 Binary Proof Format Specification

Version: 1
Magic: `4f 4d 45 56 30 31 00 00` (`"OMEV01\0\0"`)
Byte Order: Little-Endian (all multi-byte integers)
Status: Normative

## 1. Design Goals

`OMEV01` is a compact, fixed-record, single-pass binary proof wire format designed for Pure Seeded OM-2 verification with zero heap allocation, zero recursion, and cryptographic integrity checking. Any untrusted producer (`evidentia_frontend`, `evidentia_gb10_search`, or external tools) can emit `OMEV01` files; `evidentia_kernel` rejects any malformed, truncated, tampered, or unsound file fail-closed.

## 2. File Structure

An `OMEV01` file consists of an 80-byte fixed header followed immediately by four contiguous fixed-stride sections:

```text
Offset 0                           : Header (80 bytes)
Offset 80                          : Section 1 - Levels Table       (n_levels * 24 bytes)
Offset 80 + L                      : Section 2 - Expressions Table  (n_exprs  * 32 bytes)
Offset 80 + L + E                  : Section 3 - Inductives Table   (n_inds   * 128 bytes)
Offset 80 + L + E + I              : Section 4 - Declarations Table (n_decls  * 96 bytes)
```

Exact file length MUST satisfy:
```text
file_len == 80 + n_levels * 24 + n_exprs * 32 + n_inds * 128 + n_decls * 96
```
Any mismatch is rejected immediately with `rc=74` (`K_ERR_CORRUPT`).

## 3. Header Layout (80 Bytes)

| Offset | Size | Type | Field | Validation Rule |
|---:|---:|---|---|---|
| 0 | 8 | `uchar[8]` | `magic` | Must equal `"OMEV01\0\0"` (`rc=74`) |
| 8 | 4 | `u32` | `version` | Must equal `1` (`rc=74`) |
| 12 | 4 | `u32` | `kernel_min_ver` | Must be `<= 1` (`rc=74`) |
| 16 | 8 | `u64` | `axiom_optin_mask` | Default `0`; only bits `0..2` allowed (`bit 0=propext`, `bit 1=Classical.choice` [OMEV02], `bit 2=Quot.sound` [OMEV02]); bits `3..63` non-zero -> `rc=73`. In `OMEV01`, only `propext` (with exact canonical type) is accepted; `Classical.choice` and `Quot.sound` require `OMEV02` (`rc=73`). |
| 24 | 4 | `u32` | `n_levels` | Must be `1 <= n_levels <= 4096` (`rc=80` if `> 4096`, `rc=74` if `0`) |
| 28 | 4 | `u32` | `n_inds` | Must be `<= 512` (`rc=80` if `> 512`) |
| 32 | 4 | `u32` | `n_exprs` | Must be `1 <= n_exprs <= 65536` (`rc=80` if `> 65536`, `rc=74` if `0`) |
| 36 | 4 | `u32` | `n_decls` | Must be `<= 2048` (`rc=80` if `> 2048`) |
| 40 | 8 | `u64` | `payload_fnv64` | FNV-1a 64-bit hash of `bytes[80 .. file_len-1]` (init `0xcbf29ce484222325`, prime `0x100000001b3`); mismatch -> `rc=74` |
| 48 | 32 | `uchar[32]` | `payload_sha256` | SHA-256 digest of `bytes[80 .. file_len-1]`; mismatch -> `rc=74` |

## 4. Section 1: Levels Table (24 Bytes per Entry)

| Offset | Size | Type | Field | Semantics |
|---:|---:|---|---|---|
| 0 | 8 | `u64` | `kind` | `0=LVL_ZERO`, `1=LVL_SUCC`, `2=LVL_MAX`, `3=LVL_IMAX`, `4=LVL_PARAM` |
| 8 | 8 | `u64` | `a` | Child level id (`< entry_id` for `SUCC/MAX/IMAX`) or parameter id (`PARAM`) |
| 16 | 8 | `u64` | `b` | Second child level id (`< entry_id` for `MAX/IMAX`), else `0` |

## 5. Section 2: Expressions Table (32 Bytes per Entry)

| Offset | Size | Type | Field | Semantics |
|---:|---:|---|---|---|
| 0 | 8 | `u64` | `kind` | Expression tag (see table below) |
| 8 | 8 | `u64` | `a` | First operand / payload |
| 16 | 8 | `u64` | `b` | Second operand / payload |
| 24 | 8 | `u64` | `c` | Third operand / payload |

All child expression indices must be `< entry_id` (acyclic DAG) and `< n_exprs`; out-of-range references fail with `rc=75`.

### Expression Tags

| Tag | Name | `a` | `b` | `c` |
|---:|---|---|---|---|
| 1 | `EX_BVAR` | De Bruijn index | 0 | 0 |
| 2 | `EX_FVAR` | Free var id (internal) | 0 | 0 |
| 3 | `EX_SORT` | `level_id` | 0 | 0 |
| 4 | `EX_CONST` | `const_id` | `level_id` | 0 |
| 5 | `EX_APP` | `fn_expr` | `arg_expr` | 0 |
| 6 | `EX_LAM` | `dom_type_expr` | `body_expr` | 0 |
| 7 | `EX_FORALL` | `dom_type_expr` | `body_expr` | 0 |
| 8 | `EX_LET` | `type_expr` | `body_expr` | `val_expr` |
| 9 | `EX_NAT` | `u64` Nat literal | 0 | 0 |
| 10 | `EX_ADD` | `lhs_expr` (`Nat`) | `rhs_expr` (`Nat`) | 0 |
| 11 | `EX_MUL` | `lhs_expr` (`Nat`) | `rhs_expr` (`Nat`) | 0 |
| 12 | `EX_POW` | `base_expr` (`Nat`) | `exp_expr` (`Nat`) | 0 |
| 13 | `EX_BLE` | `lhs_expr` (`Nat`) | `rhs_expr` (`Nat`) | 0 |
| 14 | `EX_BOOL` | `0` (false) or `1` (true) | 0 | 0 |
| 15 | `EX_IND` | `ind_id` | `level_id` | 0 |
| 16 | `EX_CTOR` | `ind_id` | `ctor_idx` | `level_id` |
| 17 | `EX_REC` | `ind_id` | `elim_level_id` | 0 |
| 18 | `EX_INT` | `u64` bitcast of `i64` | 0 | 0 |
| 19 | `EX_IADD` | `lhs_expr` (`Int`) | `rhs_expr` (`Int`) | 0 |
| 20 | `EX_ISUB` | `lhs_expr` (`Int`) | `rhs_expr` (`Int`) | 0 |
| 21 | `EX_IMUL` | `lhs_expr` (`Int`) | `rhs_expr` (`Int`) | 0 |
| 22 | `EX_ILE` | `lhs_expr` (`Int`) | `rhs_expr` (`Int`) | 0 |
| 23 | `EX_ILT` | `lhs_expr` (`Int`) | `rhs_expr` (`Int`) | 0 |
| 24 | `EX_IGE` | `lhs_expr` (`Int`) | `rhs_expr` (`Int`) | 0 |
| 25 | `EX_IGT` | `lhs_expr` (`Int`) | `rhs_expr` (`Int`) | 0 |
| 26 | `EX_BAND` | `lhs_expr` (`Bool`) | `rhs_expr` (`Bool`) | 0 |
| 27 | `EX_BOR` | `lhs_expr` (`Bool`) | `rhs_expr` (`Bool`) | 0 |
| 28 | `EX_BNOT` | `arg_expr` (`Bool`) | 0 | 0 |
| 29 | `EX_NSUB` | `lhs_expr` (`Nat`) | `rhs_expr` (`Nat`) | 0 |
| 30 | `EX_NLT` | `lhs_expr` (`Nat`) | `rhs_expr` (`Nat`) | 0 |
| 31 | `EX_NGE` | `lhs_expr` (`Nat`) | `rhs_expr` (`Nat`) | 0 |
| 32 | `EX_NGT` | `lhs_expr` (`Nat`) | `rhs_expr` (`Nat`) | 0 |
| 33 | `EX_BEQ` | `lhs_expr` | `rhs_expr` | 0 |
| 34 | `EX_FARKAS` | `c0` (`u64 >= 0`) | packed `m_0..m_7` (8 x `u8`) | `goal_expr` (inequality or `False`) |

All closed `Nat`, `Int`, and `Farkas` arithmetic reductions are checked against 64-bit unsigned (`u64`) and signed (`i64`) overflow before evaluation; any overflow fails closed with `rc=83` (`K_ERR_ARITH_OVF`) with zero wrapping or silent truncation.

### Built-in Constant IDs (`EX_CONST`)

| `const_id` | Name | Type / Role |
|---:|---|---|
| 1 | `Eq` | `forall {A : Sort u}, A -> A -> Prop` |
| 2 | `Eq.refl` | `forall {A : Sort u} (x : A), Eq A x x` |
| 3 | `Nat` | `Type 0` |
| 4 | `Bool` | `Type 0` |
| 5 | `Int` | `Type 0` |
| 6 | `And` | `Prop -> Prop -> Prop` |
| 7 | `And.intro` | `forall {P Q : Prop}, P -> Q -> And P Q` |
| 8 | `And.left` | `forall {P Q : Prop}, And P Q -> P` |
| 9 | `And.right` | `forall {P Q : Prop}, And P Q -> Q` |
| 10 | `False` | `Prop` |
| 11 | `True` | `Prop` |
| 12 | `True.intro` | `True` |
| 13 | `Not` | `Prop -> Prop` (`fun P => P -> False`) |
| 14 | `Int.ge` | `Int -> Int -> Prop` |
| 15 | `Int.le` | `Int -> Int -> Prop` |
| 16 | `Int.gt` | `Int -> Int -> Prop` |
| 17 | `Int.lt` | `Int -> Int -> Prop` |
| 18 | `Nat.le` | `Nat -> Nat -> Prop` |
| 19 | `Nat.lt` | `Nat -> Nat -> Prop` |
| 20 | `Nat.ge` | `Nat -> Nat -> Prop` |
| 21 | `Nat.gt` | `Nat -> Nat -> Prop` |
| 80 | `propext` | Audited opt-in axiom (`forall (a b : Prop), (a -> b) -> (b -> a) -> Eq Prop a b`; requires `axiom_optin_mask & 1`, else `rc=73`) |
| 81 | `Classical.choice` | Reserved for `OMEV02` (requires built-in `Nonempty` primitive; rejected with `rc=73` in `OMEV01`) |
| 82 | `Quot.sound` | Reserved for `OMEV02` (requires built-in `Quot` primitive; rejected with `rc=73` in `OMEV01`) |
| 90 | `sorryAx` | Permanently banned (`rc=71`) |
| 91 | `Lean.ofReduceBool` | Permanently banned (`rc=72`) |
| 92 | `custom_undeclared_ax` | Permanently banned (`rc=73`) |
| 93 | `Lean.trustCompiler` | Permanently banned (`rc=77`) |
| `>= 100` | User declaration `decl_idx = const_id - 100` | Must satisfy `decl_idx < cur_decl_idx` (acyclic dependency graph) |

## 6. Section 3: Inductives Table (128 Bytes per Entry)

| Offset | Size | Type | Field | Semantics |
|---:|---:|---|---|---|
| 0 | 32 | `uchar[32]` | `name` | ASCII identifier, zero-padded |
| 32 | 8 | `u64` | `level_id` | Target universe level (`0` = `Prop`, `>= 1` = `Type`) |
| 40 | 4 | `u32` | `n_params` | Number of uniform parameters |
| 44 | 4 | `u32` | `n_indices` | Number of indices |
| 48 | 4 | `u32` | `n_ctors` | Number of constructors (`0..8`) |
| 52 | 4 | `u32` | `flags` | Reserved, must be `0` |
| 56 | 8 | `u64` | `ind_type_expr` | Expression id of the inductive's type (`Sort` or `Forall ... Sort`) |
| 64 | 64 | `u64[8]` | `ctor_type_expr` | Expression ids of constructors `0 .. n_ctors-1` |

Kernel validation on every inductive entry:
1. Strict positivity: for each constructor `0 .. n_ctors-1`, the constructor's final return head must be `EX_IND ind_id`, and `EX_IND ind_id` must NOT appear in any negative position (left of any `EX_FORALL` arrow inside a constructor argument type). Violation -> `rc=78`.
2. Subsingleton computation: an inductive is `subsingleton` iff `level == 0` AND (`n_ctors == 0` OR (`n_ctors == 1` AND all non-parameter constructor arguments live in `Prop`)).
3. Large-elimination check: whenever `EX_REC ind_id elim_lvl` appears in any expression, if `ind.level == 0` and `elim_lvl != 0` and `not ind.subsingleton`, the kernel rejects with `rc=79`.

## 7. Section 4: Declarations Table (96 Bytes per Entry)

| Offset | Size | Type | Field | Semantics |
|---:|---:|---|---|---|
| 0 | 32 | `uchar[32]` | `name` | ASCII identifier, zero-padded |
| 32 | 4 | `u32` | `decl_kind` | `1=DECL_AXIOM`, `2=DECL_DEF`, `3=DECL_THEOREM` |
| 36 | 4 | `u32` | `ax_kind` | For `DECL_AXIOM`: `1=propext` (must match canonical `propext` schema and `axiom_optin_mask & 1`), `2=Classical.choice` (requires `OMEV02`, rejected `rc=73` in `OMEV01`), `3=Quot.sound` (requires `OMEV02`, rejected `rc=73` in `OMEV01`), `90=sorryAx`, `91=ofReduceBool`, `93=trustCompiler`, else undeclared (`rc=73`) |
| 40 | 8 | `u64` | `type_expr` | Expression id of declared type (must satisfy `type_expr : Sort _` for every declaration; else `rc=75`) |
| 48 | 8 | `u64` | `val_expr` | Expression id of definition body or theorem proof term |
| 56 | 8 | `u64` | `dep_count` | Explicit dependency count (`0..4`) |
| 64 | 32 | `u64[4]` | `dep_ids` | Explicit declaration indices (`< cur_decl_idx`), unioned with all `EX_CONST >= 100` references in `type_expr` and `val_expr` |

Every declaration (`DECL_AXIOM`, `DECL_DEF`, `DECL_THEOREM`) is verified by:
1. Auditing `type_expr` for banned/unopted axioms and valid `EX_REC` large-elimination (`rc=71/72/73/77/79`), and propagating transitive `used_axioms` and `deps`.
2. Checking `type_expr : Sort _` (`infer_type(type_expr)` reduces to `EX_SORT`; else `rc=75`, or `rc=83` on arithmetic overflow, or `rc=80` on capacity breach).
3. For `DECL_AXIOM`: `ax_kind == 1` (`propext`) requires `axiom_optin_mask & 1 != 0` AND `is_defeq(type_expr, forall (a b : Prop), (a -> b) -> (b -> a) -> Eq Prop a b)` (else `rc=73`). `Classical.choice` (`ax_kind == 2`) and `Quot.sound` (`ax_kind == 3`) require `OMEV02` (`Nonempty`/`Quot` primitives) and are rejected with `rc=73` in `OMEV01`.
4. For both `DECL_DEF` and `DECL_THEOREM`: auditing `val_expr` for banned/unopted axioms and valid `EX_REC` large-elimination, inferring `inferred_ty = infer_type(val_expr)` (`rc=75` on type error, `rc=83` on arithmetic overflow), and verifying `is_defeq(inferred_ty, type_expr)` (`rc=76` on mismatch, `rc=83` on arithmetic overflow).
