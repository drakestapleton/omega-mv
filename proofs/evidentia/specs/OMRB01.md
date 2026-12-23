# OMRB01 Specification (Omega Rumble Cubical Proof Capsule v1)

Magic header: `OMRB01` (6 ASCII bytes: `0x4f 0x4d 0x52 0x42 0x30 0x31`, u16 version `1`).

## Design Laws

1. **Zero mutable cache:** Verification reads raw capsule bytes strictly from cold storage with an empty declaration table.
2. **Fail-closed trust boundary:** `wire.md` trust parts `17`, `18`, `19`, `20` ("add on trust") and ambient axiom conversion (`part 8`) are unconditionally refused by default (`R_ERR_TRUST_PART = 77`).
3. **Zero open blanks:** Elaborator-internal tags `51` (metavariable blank) and `52` (omitted proof) are unconditionally refused (`R_ERR_OPEN_TERM = 74`).
4. **Overflow-proof integers:** All LEB128 decoders check shift and byte bounds (`<= 10` bytes for `u64`), and arithmetic on step counters and natural literals uses bounded/trapping or multi-limb `u32` `Nat` arithmetic so wrapping can never derive bottom (`⊥`).
5. **Content-addressed integrity:** Every `OMRB01` capsule ends with a 64-bit integrity checksum over header + payload (and SHA-256 chain binding in release manifests). A single-bit flip fails closed (`R_ERR_CORRUPT = 74`).

## Capsule Wire Layout

| Offset | Size | Field | Description |
| ---: | ---: | --- | --- |
| `0` | `6` | `magic` | ASCII `OMRB01` |
| `6` | `2` | `version` | Little-endian `u16`, must equal `1` |
| `8` | `4` | `profile` | Little-endian `u32`: `2` = `PROFILE_CART_CUBICAL` |
| `12` | `4` | `flags` | Little-endian `u32`: bit 0 = allow named axioms (default `0`), bit 1 = raw `wire.md` frame payload |
| `16` | `8` | `step_limit` | Little-endian `u64` deterministic step budget (`0` invalid) |
| `24` | `8` | `payload_len` | Little-endian `u64` payload byte length |
| `32` | `N` | `payload` | `wire.md`-compatible LEB128 frame (`steps bytes part...`) |
| `32+N` | `8` | `fnv64_tag` | Little-endian FNV-1a 64-bit integrity tag over bytes `[0, 32+N)` |

## Supported Node Tags (aligned with `antt/docs/kernel/wire.md`)

- Core: `0 Var`, `1 Def`, `2 Let`, `3 The`, `4 Type`, `5 Pi`, `6 Lam`, `7 App`, `8 RecTy`, `9 Rec`, `10 Proj`, `11 DataTy`, `12 Con`, `13 Elim`, `14 PathCon`, `15 RecordTy`
- Interval & Cofibrations: `16 I`, `17 I0`, `18 I1`, `19 F`, `20 CofEq`, `21 CofAnd`, `22 CofOr`, `23 Top`, `24 Bot`, `25 PrfType`, `26 Star`, `27 Bind`, `28 ILam`, `29 CLam`, `30 LamP`
- Extensions & Subtypes: `31 Ext`, `32 ExtBody`, `33 ExtLam`, `34 ExtApp`, `35 SubTy`, `36 InS`, `37 OutS`, `38 Sys`
- Kan Operations & V-Types: `39 Coe`, `40 FCoe`, `41 TCoe`, `42 HCom`, `43 V`, `44 VIn`, `45 VProj`, `46 Box`, `47 Cap`
- Literals & Seals: `48 Lit`, `49 CofSym`, `50 Spec`, `53 Stated`
- **Hard-refused tags:** `51` (blank), `52` (omitted proof), and any tag `> 53`

## Exit / Verdict Codes (aligned with `evidentia_kernel_v2.om`)

| Code | Name | Meaning |
| ---: | --- | --- |
| `0` | `R_OK` | Accepted |
| `71` | `R_ERR_SORRY` | Omitted proof / hole tag `52` or `51` |
| `73` | `R_ERR_UNDECL_AX` | Axiom or undeclared declaration without authorization |
| `74` | `R_ERR_CORRUPT` | Bad magic, version, length, checksum, LEB128, tag, or de Bruijn index |
| `75` | `R_ERR_TYPE` | Type checking failure |
| `76` | `R_ERR_DEFEQ` | Definitional equality / cofibration / `Sys` overlap mismatch |
| `77` | `R_ERR_TRUST_PART` | Refused trust part (`17..20`) or unauthorized `part 8` |
| `78` | `R_ERR_STRICT_POS` | Non-strictly-positive data declaration or invalid HIT boundary |
| `80` | `R_ERR_CAPACITY` | Budget, step limit, or table capacity exceeded |
| `85` | `R_ERR_UNSUPPORTED` | Valid spec construct not yet implemented in current milestone |
