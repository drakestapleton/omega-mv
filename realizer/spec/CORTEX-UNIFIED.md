# Unified Cortex Append-Only Log (`CXLOG001` Unified Extensions)

Status: Active (`omega-mv/realizer/`).
Replaces the separate **Spark Cortex** (`~/.config/cortex/cortex.log`) and **Astra Cortex** (`wsp-bind-64/`) stores with **one** CRC32C-protected, append-only dynamic-pool store (`~/.local/share/omega-realizer/cortex.rzl`).

## Compatibility
- File header: 8-byte `CXLOG001`
- Record framing: `[u32 payload_len][u32 crc32c(payload)][u8 op][fields...]`
  - Castagnoli CRC-32C (`0x82F63B78`, check `"123456789" == 0xE3069283`).
  - Field encodings: `u8`, `u32`, `u64`, `i64`, `f64` (8-byte LE IEEE bits), `str`/`blob` (`u32 len` + bytes; `0xFFFFFFFF` = NULL).
- **Existing Spark Cortex Ops (`1..7`, preserved verbatim):**
  - `1` `SPACE`, `2` `ENTITY`, `3` `ENTITY_RETRACT`, `4` `CLAIM`, `5` `CLAIM_RETRACT`, `6` `ENTITY_DELETE`, `7` `SPACE_DELETE`.
- **Unified Realizer & Astra Ops (`8..12`):**
  - `8` `OMRZ_STRAND`: `blob32 strand_id`, `blob32 parent_id`, `blob32 supersedes_id`, `blob32 semantic_id`, `blob32 slab_merkle_root`, `u32 kind`, `u32 verdict_mask`, `str name`, `str created_at`, `blob omrz_payload`
  - `9` `ASTRA_OMUM`: `blob32 semantic_id`, `str family`, `str record_kind`, `str label`, `str meaning`, `str proof_name`, `str proof_system`, `str proof_sha256`, `str source_path`, `str witness_text`
  - `10` `ASTRA_CXNEUR`: `blob32 semantic_id`, `str witness_name`, `str patch_sha256`, `str intact_sha256`, `str damaged_sha256`, `str result_sha256`, `str source_path`
  - `11` `COUNTEREX`: `blob32 parent_id`, `u32 failed_gate`, `u32 error_code`, `str diag`, `str created_at`, `blob candidate_src`
  - `12` `SUPERSEDE`: `str old_id`, `str new_id`, `str space_slug`, `str reason`, `str created_at`

Note: `blob32` is exactly 32 raw bytes (no length prefix).

## Invariants
1. **Zero 992 MiB static global cap:** All string arenas, row indices, inverted FTS tables, and `supersedes` maps live in dynamic `global *` pools grown with `enlarge`.
2. **Supersedes filtering:** Default `recall` and `search` hide any entity/strand superseded by op `12` (or Spark `metadata_json.supersedes`), while `get` and `include_superseded=1` preserve full immutable audit history.
3. **Crash safety:** Torn or CRC-failing tail records stop replay cleanly and are never indexed.
4. **Unified import parity:** Importing Spark `cortex.log` and Astra `wsp-bind-64/` writes exact SHA-256 provenance digests for every imported record and source file.
5. **Encoder honesty:** Rung 0 runs pure-OM-2 lexical FTS + exact ID/semantic/witness/`CXNEUR01`/hash recall (zero Rust/ONNX inside `omega-realizer`). Replacing the optional legacy `:18081` Rust ONNX semantic encoder with a pure-OM-2 embedding strand is tracked explicitly as a follow-up upgrade.
