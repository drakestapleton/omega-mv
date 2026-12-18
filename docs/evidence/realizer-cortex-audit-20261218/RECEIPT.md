# Unified Cortex Implementation Audit & Hardening Receipt (2026-12-18)

## Scope
Full line-by-line security, data-integrity, crash-safety, and wire-parity audit and remediation of the Pure-OM-2 Unified Cortex implementation in `realizer/`:
- `realizer/build.sh`
- `realizer/src/rz_os_linux.om`, `realizer/src/rz_os_macos.om`
- `realizer/src/rz_core.om`, `realizer/src/rz_cortex.om`
- `realizer/src/rz_http.om`
- `realizer/src/rz_embed.om`, `realizer/src/rz_boards.om`, `realizer/src/rz_blobs.om`, `realizer/src/rz_rollback.om`, `realizer/src/rz_import.om`, `realizer/src/rz_main.om`

## Key Fixes Landed
1. **Durability & Crash Safety (`rz_cortex.om`, `rz_core.om`):**
   - `cx_load`: records `valid_end` and truncates torn/CRC-corrupt tails on disk (`truncate`) before accepting subsequent `O_APPEND` writes.
   - `cx_ensure_header`: validates 8-byte `CXLOG001` header on existing files and initializes 0-byte files.
   - `cx_append_staged`: guards `total`/`plen` bounds, ensures in-memory `cx_log` has `CXLOG001` header when `cx_live_idx != 0`, `ftrunc`s on short-write failure, checks `fsync`, and returns `cx_index_rec` status.
   - `cx_ens_rec` / `cx_ens_sup`: checks every individual `enlarge` call.
   - `cx_index_rec` / `cx_space_exists` / `cx_parse_ent`: parses `CX_OP_CLAIM` `retracted` + trailing fields, uses `retracted = 3` for hard deletes (`EDEL`/`SDEL`), checks `retracted == 0` in `cx_space_exists`, decodes 64-bit `cx_e_rev`, emits 20-byte timestamps, adds `cx_append_supersede_len`, and excludes ops `13..14` from `cx_rec_match_score`.
   - `rz_iso_now`: fixes inverted century leap-year signs; `rz_lock_acquire` tightens path bound to `<= 4096`.
2. **HTTP Security, Framing & Brain Immutability (`rz_http.om`):**
   - Eliminated pre-auth & post-auth OM-2 `trap 4` (loop bound) and eager `and`/`or` OOB crashes in `ht_read_http`, `ht_decode_chunked`, `ht_chunk_complete`, `ht_parse_u64_req`, `ht_parse_cl_req`, `ht_parse_hex_req`, `ht_req_contains_ci`, `ht_json_get`, `ht_j_skip_ws`, `ht_j_read_u64`, and `ht_br_*`.
   - Fixed `Content-Length` overflow/negative/duplicate handling, `want_cl == 0` clamping, truncated 64 MiB body rejection, `EINTR` retries, and stale `ht_method` across requests.
   - Closed all Company Brain immutability bypasses (`/api/cortex/write` `brain.*` `entityType`, cross-space `id` overwrite/retract, `/api/cortex/delete` on Brain IDs, duplicate `id` on `/api/cortex/brain/write`, `confirmed: yes` on `/api/cortex/brain/import`, non-contract target on `/api/cortex/brain/confirm`), preserved superseded history in `/api/cortex/brain/get`, and wired JSON boolean `include_superseded` in `/api/cortex/brain/records`.
   - Replaced hardcoded `:0` metrics in `/api/cortex/brain/usage` with live dynamic pool/index counters.
   - Fixed JSON escaping (`ht_res_admit_diag`, claim `literalValue`, negative large `f64`, UTF-8 `\uXXXX` unescaping), `/api/cortex/get` `retracted`/`404`/hex32 lookup, `/api/cortex/write` supersede indexing, `/api/realizer/admit` child reaping, `/api/realizer/seal` indexing, `405` method enforcement, and `ht_serve` macOS/Linux socket constants.
3. **Auxiliary Modules & Build (`rz_embed.om`, `rz_boards.om`, `rz_blobs.om`, `rz_rollback.om`, `rz_import.om`, `rz_main.om`, `build.sh`):**
   - `rz_embed.om`: added `rze_doc_dead` + `rze_idx_mark_dead`, checked `e3..e10`, clamped token/query/text lengths `<= 4096`.
   - `rz_boards.om`: rejected `pid > 2147483647` (`u32` wrap to `0`/`-1`), deactivated prior active lease in `rzl_claim`, checked `rzl_masks_overlap` on release/replay, bounded `rzl_dec_str <= 4096`, sanitized `BOARD.md` newlines.
   - `rz_blobs.om`: refused `rzb_compact_cxlog` overwrite on CRC/frame corruption (`RZB_ERR_TAMPER`), guarded `rzb_parse_ref` length/overflow.
   - `rz_rollback.om`: wired `rz_rollback_check_op_bounds` into `rz_rb_verify_loaded` via `rz_rb_use_loaded`.
   - `rz_import.om`: checked read/write loops, `op`/`plen`/CRC in `im_import_spark`, checked all 23 returns in `im_import_astra`, reset `P`-row globals, split `.witness` lines.
   - `rz_main.om`: fixed `supersede` `<space>`/`reason_len`, `compact` flock, `seal` `ce_off=0`, strict `rm_parse_u_arg`/port `<= 65535`, and expanded `rm_selftest` to 17 checks.
   - `build.sh`: replaced GNU `sed` with portable `perl`.

## Verification (`a64linux` on DGX Spark)
- Cross-compile: `OMC=seed/out/omc-macos sh realizer/build.sh` -> `adbc0e06ee304aa1a617f77db58983d03f19b4579303d47cbe0fdb0b63cf517f`
- `self-test` on Spark: `OMEGA_REALIZER_R0_SELFTEST PASS checks=17` (exit `0`, including torn-tail truncation + post-truncation append/reload, rollback malformed-op negative control, boards `pid=4294967296` rejection, and blobs compact CRC-corruption refusal).
- Isolated `:18189` live HTTP & storage probes on Spark:
  - Pre-auth crash probes (40-space `Authorization:`, 20-byte method, `Content-Length: 18446744073709551616`, `Content-Length: -5`, chunked `ffffffffffffffff` & `zzzz`, 65536-byte payload) -> server survived (`/health` `200`), returned `400`/`413`.
  - Company Brain immutability probes -> all `409`/`422`; `GET /api/cortex/write` -> `405`.
  - `/api/cortex/brain/usage` -> live non-zero `dictionary`/`entityCapacity`/`contentBytes`/`ftsTokens`/`brainEntries` with `0` mismatches.
  - Superseding `/api/cortex/write` -> immediately searchable, old ID hidden from search and auditable via `/api/cortex/get`, `/api/cortex/delete` on missing ID returns `{"deleted":0}`, `/api/cortex/delete` on existing non-Brain ID returns `{"deleted":1}` and `/api/cortex/get` returns `404`, `/api/realizer/lease/claim` with `pid=4294967296, ttl_sec=0` returns `400`.
