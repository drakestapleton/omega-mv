---
name: cortex
description: "Query and store notes in Spark Cortex (Pure Seeded OM-2 on 127.0.0.1:18080 with live :18081 semantic encoder, incremental FTS, supersedes filtering, Company Brain, and Musical Score) for aien-sources, aien-lessons, and omega-conductor-score."
---

# Spark Cortex Manual (Pure Seeded Omega OM-2)

## 1. Architecture and Live Runtime
- **Server:** Pure Seeded Omega (OM-2) static AArch64 binary `~/.local/bin/cortex` (`~/workspace/cortex`, `b46960b6`) running on `http://127.0.0.1:18080` via `cortex.service`.
- **Storage:** Append-only binary log at `~/.config/cortex/cortex.log` (replaces legacy Rust SQLite `cortex-rs` / `cortex.db`; `cortex-rs` is retired from `:18080` and retained only as the parity oracle). Legacy `cortex-mcp` and `cortex-tool` are retired.
- **Semantic Encoder:** Live on `http://127.0.0.1:18081` (`cortex-encoder-rs` supervised by `aien-supervise`, ONNX INT8 `BAAI/bge-base-en-v1.5` embeddings + `bge-reranker-base` reranking and salience). Pure-OM-2 `cortex` defaults `--encoder-url` to `http://127.0.0.1:18081` (`om/main.om`).
- **Authentication:** `GET /health` requires no token and returns `{"runtime":"native-arm64-omega","service":"cortex-rs","space":"atlas-memory","status":"ok","version":"0.1.0"}` (`"service":"cortex-rs"` is kept for wire parity). All `/api/cortex/*` routes require `Authorization: Bearer $CORTEX_TOKEN`, injected at runtime ONLY via `atlas-vault run CORTEX_TOKEN -- <cmd>`. Never print, log, or save plaintext tokens.
- **Localhost curl hygiene:** Always pass `curl --noproxy '*'` for `127.0.0.1:18080` and `127.0.0.1:18081`.

## 2. Spaces and Conventions
- `aien-lessons`: Distilled verified lessons, bugs, fixes, decisions, and hard-won facts. One lesson per entry, with reproducible evidence. Kinds `lesson` and `debug` require four labeled lines:
  ```
  Symptom: Cortex search returns obsolete records after a service cutover.
  Root cause: Replacement note was written without passing supersedes: <old-id>.
  Fix: Write the updated note with supersedes pointing to the retired entry id.
  Verified: Default /search and /recall hide the old entry while /get and include_superseded=true retain history.
  ```
- `aien-sources`: File mirrors and digests (memory notes, handoffs, architecture docs). Keep full paths in source provenance; put status notes in `aien-sources`, never `aien-lessons`.
- `omega-conductor-score`: Live Cortex Musical Score routing space for `omega-conductor` (`bin/conductor-score`), storing the 9-class necessity taxonomy, parent and 17 Specialist Persistent Semantic IDs, and superseded-entry filtering.
- `science-atlas`: Dedicated science and bio-inspired architecture reference space populated via Pure-OM-2 `~/.local/bin/cortex-digest` (`~/workspace/cortex/om/digest_main.om`). Strictly separate from `aien-lessons` and `aien-sources`. Epistemic classification rules:
  - `entityType: "reference"` (confidence `0.9`): established reference notes (e.g., `archive: "cortex-neuroscience"`, 182 human brain anatomy, circuit, and predictive-processing notes + external atlas URLs + `child_of`/`links_to` claims).
  - `entityType: "measurement_residual"` (confidence `0.9`): empirical measurement-residual tables (`nodes/atoms/*.md` from science vaults).
  - `entityType: "hypothesis"` (confidence `0.3`, tagged `unverified-intuition`): speculative intuition seeds to test or falsify, NEVER treated as verified facts; supersede with verified results once tested.
- **Company Brain spaces (`/api/cortex/brain/*`):** Strictly append-only contract and decision ledger. Direct `POST /api/cortex/write` against Brain entries returns `409`; always use `/api/cortex/brain/write`.
- **Legacy `atlas-memory`:** Off limits for new agent notes.

## 3. HTTP API Surface (`127.0.0.1:18080`)
All endpoints accept/return JSON with `Authorization: Bearer $CORTEX_TOKEN` (except `GET /health`):

| Route | Method | Purpose |
|---|---|---|
| `/health` | GET | Unauthenticated health check (`runtime: "native-arm64-omega"`) |
| `/api/cortex/write` | POST | Store entity/claims in `space`; pass `supersedes` to replace an older entry cleanly |
| `/api/cortex/search` | GET/POST | Incremental FTS + substring fallback search (`q`, `space`, `limit`, `include_superseded=true` optional) |
| `/api/cortex/recall` | POST | Multi-signal recall combining lexical FTS, live `:18081` semantic embeddings/reranking, recency, and graph scores; hides superseded entries by default |
| `/api/cortex/get` | GET | Fetch full entry by `id` or `name` (optional `space`), including superseded or retracted entries for audit |
| `/api/cortex/traverse` | POST | Traverse sorted claims for `subjectId` in `space` |
| `/api/cortex/delete` | POST | Pure-OM-2 hard-delete extension (use only for test/privacy cleanup; prefer retract or `supersedes` for memory history) |
| `/api/cortex/brain/write` | POST | Append-only fsync'd Company Brain record (`kind`, `owner`, `body`, optional `id`, `date`, `space`, `supersedes`) |
| `/api/cortex/brain/read` | POST | Ranked Brain recall with citations (`task`, `space`, `limit`) |
| `/api/cortex/brain/get` | POST | Fetch any Brain record by `id` (including superseded/retracted) |
| `/api/cortex/brain/confirm` | POST | Supersede an unconfirmed contract record with `confirmed: yes` |
| `/api/cortex/brain/alerts` | POST | Query upcoming key-date alerts (`date`, `days`, optional `taxId`, `space`) |
| `/api/cortex/brain/records` | POST | List live contract records ordered by entry date and id |
| `/api/cortex/brain/import` | POST | Idempotent Brain export import (creates superseding correction only on diff) |
| `/api/cortex/brain/usage` | POST | Live capacity, `supersedeIndexMismatches`, `ftsIndexMismatches` (`fts_icheck`), and capacity `alarms` |

## 4. Querying, Superseding, and Verification
1. **Query with exact identifiers first:** Keep exact symbols, error codes, magic headers, PR/commit IDs, and space names verbatim. Multi-word incremental FTS and `:18081` semantic recall are both active.
2. **Never silently overwrite or delete history:** When a prior entry is outdated, write a new entry with `supersedes: <old-id>`. Default `/search` and `/recall` hide superseded entries automatically; pass `include_superseded=true` (or query `/get`) to inspect superseded history.
3. **Verify every write (positive + negative control):**
   - Confirm HTTP `200`/`201` and non-empty entry `id`.
   - Read back via `/api/cortex/get` and confirm exact fields/body.
   - Run `/api/cortex/search` or `/api/cortex/recall` with 2-3 keywords from the new entry (must hit) and a nonsense negative control such as `"zebra banana xylophone"` (must return 0 matches).
   - Periodically check `POST /api/cortex/brain/usage` via `atlas-vault run CORTEX_TOKEN --` and verify `ftsIndexMismatches == 0`, `supersedeIndexMismatches == 0`, and no unexpected capacity alarms.
