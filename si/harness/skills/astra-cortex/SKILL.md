---
name: astra-cortex
description: "Query Astra's live Cortex store (wsp-bind-64 semantic IDs, distinguishing witnesses, Lean proof hashes, CXNEUR01 neuron bindings, and manifest integrity) strictly read-only via the Pure Seeded OM-2 astra-cortex MCP server."
---

# Astra Cortex (`astra-cortex` MCP)

Query Astra's live weight-lattice and semantic knowledge store without restarting the server and without ever writing into Astra's workspace.

## 1. Architecture & Read-Only Contract

- **MCP server registration:** `astra-cortex` in `~/.gemini/config/mcp_config.json` -> `/home/drakestapleton/.local/bin/astra-cortex-mcp`.
- **Source & test suite:** Pure Seeded `OM-2` at `/home/drakestapleton/workspace/omega-immortal/om/astra_cortex_mcp.om` (standalone Pure-Omega; compiled with pinned `/home/drakestapleton/omega-mv/seed/out/omc`; `omega-inspector scan --strict` `CLEAN`). End-to-end verification: `sh /home/drakestapleton/workspace/omega-immortal/tests/test_cortex_mcp.sh`.
- **Transport:** Dual-mode stdio JSON-RPC 2.0 (supports both newline-delimited JSON and `Content-Length` framed messages).
- **Live & strictly read-only:** Every tool call reads Astra's current files live from `/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/wsp-bind-64/` (`cell/library/`, `cell/C5/`, `cell/C3/`, `lattice/cortex/`, `lattice/semantic/`) using `O_RDONLY` only. Never write or modify anything inside `/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/`.

## 2. Available MCP Tools

| Tool | Key Arguments | What It Returns (Live from Disk) |
|---|---|---|
| `cortex_status` | `{}` | Live `cell/library/tip`, file/witness/words/book counts, `C5`/`C3` `.cxl` counts, `lattice/cortex` git HEAD and file counts, `lattice/semantic` tip/files, `cell/library.sha` entry count, `C5 frozen/A` presence, and `omega-immortal` `OMCR01`/`OMUM01`/`OMIA01` spec/binary/evidence status. |
| `cortex_list_records` | `kind` (`all`, `K`, `D`, `P`, `R`, `I`, `C`, `H`, `V`, `F`, `CXNEUR01`), `limit` (default `200`, max `500`) | Live semantic IDs, families (`mask-xor/v1`), Lean proofs (`Cortex.Continuity.split_is_mask`), `CXNEUR01` neuron attachments (`C5 N1229`, `C3 N3612`, plus any newly written records), and `lattice/semantic` files. |
| `cortex_get_semantic` | `query` (or alias `id` / `family`), `max_word_bindings` (default `16`, max `64`) | Looks up a family (`mask-xor/v1`), semantic ID or SHA-256 prefix (e.g. `129c44d5`, `906e6892`, `d7e76f3e`, `7c214fbb`), or neuron/witness (`Z5P`, `Z3P`, `N1229`, `N3612`). Returns meaning statements, scope-contrast distinguishing witness, Lean proof hash, `CXNEUR01` metrics (`changed_up`, `changed_down`, `changed_bits`, `up_base`, `down_base`), and sample rows from `*.words`. |
| `cortex_search` | `query` (required), `scope` (`all`, `library`, `cortex`, `semantic`), `limit` (default `25`, max `100`) | Case-insensitive live substring search across `cell/library/`, `lattice/semantic/`, and `lattice/cortex/` (docs, specs, `.om` units). Fail-closed: nonsense queries return `hit_count: 0`. |
| `cortex_verify_manifest` | `verify_c5` (boolean, default `true`), `manifest_path` (optional, strictly inside `wsp-bind-64`) | Live Pure-OM-2 FIPS 180-4 SHA-256 verification of every entry in `cell/library.sha` plus streaming verification of the 1.2 GiB immutable `C5 frozen/A` (`063aa237...`). |

## 3. Recommended Query Flow

1. Start with `cortex_status` to check live tips, file counts, and whether new records landed in `cell/library/` or `lattice/semantic/`.
2. Use `cortex_list_records` (optionally `kind: "CXNEUR01"` or `kind: "K"`) to enumerate live families and physical neuron attachments.
3. Call `cortex_get_semantic` with a family (`mask-xor/v1`), semantic ID prefix (`906e6892`), or neuron (`N1229` / `N3612`) for exact distinguishing witnesses, Lean proof hashes, and weight/bit bindings.
4. Use `cortex_search` for cross-directory keyword or hash lookups; verify fail-closed behavior with a nonsense token if results look noisy.
5. Run `cortex_verify_manifest` (`verify_c5: true` for full 6 s check including 1.2 GiB `C5 frozen/A`, or `verify_c5: false` for fast manifest-only check) whenever confirming Astra store integrity.

## 4. Safety & Negative Controls

- Path traversal (`../`) and out-of-root absolute paths (e.g. `/etc/passwd`) are refused fail-closed with `PATH_TRAVERSAL_REFUSED`.
- Unknown semantic IDs return `found: false` with `matches: 0`; malformed JSON-RPC input returns standard `-32700` Parse error.
- Rebuilding after source edits:
  ```sh
  cd /home/drakestapleton/workspace/omega-immortal
  timeout 60s ~/.local/bin/omega-inspector scan --strict om/astra_cortex_mcp.om --json
  timeout 60s /home/drakestapleton/omega-mv/seed/out/omc < om/astra_cortex_mcp.om > ~/.local/bin/astra-cortex-mcp.tmp
  chmod +x ~/.local/bin/astra-cortex-mcp.tmp && mv -f ~/.local/bin/astra-cortex-mcp.tmp ~/.local/bin/astra-cortex-mcp
  timeout 60s sh tests/test_cortex_mcp.sh
  ```
