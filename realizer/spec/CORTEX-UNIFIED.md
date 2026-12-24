<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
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
- **Unified Realizer & Astra Ops (`8..14`):**
  - `8` `OMRZ_STRAND`: `blob32 strand_id`, `blob32 parent_id`, `blob32 supersedes_id`, `blob32 semantic_id`, `blob32 slab_merkle_root`, `u32 kind`, `u32 verdict_mask`, `str name`, `str created_at`, `blob omrz_payload`
  - `9` `ASTRA_OMUM`: `blob32 semantic_id`, `str family`, `str record_kind`, `str label`, `str meaning`, `str proof_name`, `str proof_system`, `str proof_sha256`, `str source_path`, `str witness_text`
  - `10` `ASTRA_CXNEUR`: `blob32 semantic_id`, `str witness_name`, `str patch_sha256`, `str intact_sha256`, `str damaged_sha256`, `str result_sha256`, `str source_path`
  - `11` `COUNTEREX`: `blob32 parent_id`, `u32 failed_gate`, `u32 error_code`, `str diag`, `str created_at`, `blob candidate_src`
  - `12` `SUPERSEDE`: `str old_id`, `str new_id`, `str space_slug`, `str reason`, `str created_at`
  - `13` `GPU_LEASE`: `blob32 lease_id`, `u32 action` (`1=CLAIM`, `2=RELEASE`, `3=EXPIRED`), `u32 device_mask`, `u32 mode` (`1=EXCLUSIVE`, `2=SHARED`), `u64 pid`, `u64 ttl_sec`, `u64 ts_sec`, `u64 xid_delta`, `str holder`, `str lane_job`, `str created_at`, `str board_ref` (`77` fixed bytes including op byte, min payload `93` bytes; remote callers pass `pid=0` as a TTL-only lease requiring `ttl_sec > 0` on `CLAIM` and never invoking `killpid 0 0`)
  - `14` `DISCOVERY`: `blob32 disc_id`, `blob32 proof_root`, `str claim_id`, `str repo`, `str commit_sha`, `str evp_path`, `str repro_cmd`, `str created_at`, `str status`

Note: `blob32` is exactly 32 raw bytes (no length prefix).

## Invariants
1. **Zero 992 MiB static global cap:** All string arenas, row indices, inverted FTS tables, and `supersedes` maps live in dynamic `global *` pools grown with `enlarge`.
2. **Supersedes filtering:** Default `recall` and `search` hide any entity/strand superseded by op `12` (or Spark `metadata_json.supersedes`), while `get` and `include_superseded=1` preserve full immutable audit history.
3. **Crash safety:** Torn or CRC-failing tail records stop replay cleanly and are never indexed.
4. **Unified import parity:** Importing Spark `cortex.log` and Astra `wsp-bind-64/` writes exact SHA-256 provenance digests for every imported record and source file.
5. **Encoder honesty:** Rung 0.5 runs pure-OM-2 `lexical_fuzzy` (`rz_embed.om`: exact-name boost, BM25 TF-IDF, Q15 char 3/4-gram + word-bigram postings) + exact ID/semantic/witness/`CXNEUR01`/hash recall (standalone Pure Omega inside `omega-realizer`), reporting `recallMode: "lexical_fuzzy"` and `semantic: 0.0`. Tier 2 pure-OM-2 BERT/BGE forward engine (`realizer/embed_worker/`) refuses with `503`/`MISSING_WEIGHTS` until real BGE weights are packed into `OMBG01`.
