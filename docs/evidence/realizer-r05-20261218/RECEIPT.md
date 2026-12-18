# Omega Realizer Rung 0.5 Integration and Audit-Fix Receipt (2026-12-18)

## What This Unlocks

`omega-realizer` now combines all 5 hardened in-process organs (`omc` + `execpure` sandbox, `omega-inspector` `pz_scan_om` + `OMSC01`, `core/physis`, `omega-mind4d` real `OM4D02` positive and mutant causal-graph/Z4 holonomy replay, and `evidentia_kernel_v2` real `OMEV02` replay) with unified `CXLOG001` ops `1..14`, content-addressed blob compaction (`rz_blobs.om`), atomic read-only GPU lease boards (`rz_boards.om`, `chmod 444`), lossless rollback verification (`rz_rollback.om`), Tier 1 `lexical_fuzzy` recall (`rz_embed.om`), and full Company Brain API routes. This build is staged and verified on Spark `:18099` against a copy of `cortex.rzl` and is ready for authorized live `:18080` cutover. Live `:18080` (PID `1917731`), live `~/handoffs/BOARD.md`, and live `~/.local/share/omega-realizer/cortex.rzl` were not modified.

> **Regression note (item #11):** Rung 0.1 (`bed4bcb1b`, currently live on `:18080`) shipped a P0 claim-loss regression caused by `CX_OP_CLAIM` keying deduplication on `subject_entity_id` instead of `claim_id`, hiding 22,188 claims (`9918` reported instead of `32106`). Rung 0.5 fixes this cleanly (`claims: 9918 -> 32106`), verified on the live store copy with multi-claim traverse and single-claim retract controls.

## Artifact Hashes and Environment

| Item | Value |
| --- | --- |
| Base commit | `8cfdebb9c` (`omega-mv` `main`, containing merged `arboris_q4.om`, `rz_embed.om`, `rz_blobs.om`+`rz_boards.om`+`rz_rollback.om`, and hardened `rz_admit_organs.om`) |
| Compiler binary (`bed4bcb1b:seed/out/omc`) | `7d577b3d7749978acecc89abbe402cdb9087938088f58e6ecda99e008acc4e11` |
| Evidentia dependency (`evidentia_kernel_v2.om`) | `61ed15d` (`omega-evidentia` `main`) |
| Inspector dependency (`src/core/{defs,codec,capsule,eng_pnp_zeon}.om`) | `904ef25` (`omega-inspector`) |
| Mind4D dependency (`om/om4d_core.om`) | `2fe5d04` (`omega-mind4d`) |
| Final built binary (Spark `/tmp/rz05_build/omega-mv/realizer/build/omega-realizer`, cleaned after verification) | `6d3c3e42e4b037911222fdd5d7506ef1a242c60ac2a331be4420b7578683c567` |
| Canonical `LICENSE` SHA-256 | `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2` |
| Verified store copy (`cortex.rzl` copy) | `50,209` records at baseline (`17759` unique non-deleted entities, `14922` live non-retracted entities, `32106` live claims, `17` spaces, `171` OMUM, `10` CXNEUR, `7` superseded, `crcBad=0`, `truncTail=0`, `brainEntries=0` pre-write) |

## Audit Fixes Landed (Board #23)

| # | Priority | Defect | Fix |
| --- | --- | --- | --- |
| 1 | P0 | `CX_OP_CLAIM` deduped on `subject_entity_id` (`9918` vs `32106`) | Keyed `CX_OP_CLAIM` by `claim_id` (`cx_so 1`), packed `subject_entity_id` in `cx_rec2[b2+3]`, updated `ht_handle_traverse` to match `subject_entity_id` |
| 2 | P0 | Unclamped `outn` in `ht_json_get`/`ht_qs_get` + request-line/eager-`and` traps | Added `ht_jdst_cap`, clamped destination writes in `ht_qs_get` and `ht_json_get`, raised request-line/header-line bounds to `65536`, replaced eager `and` array reads in `ht_qs_get`, raised `rze_prep_query`/`cx_tok_query` bounds to `4097` |
| 3 | P1 | Partial entity upsert wiped omitted fields | Added explicit `ht_have_{nm,et,ct,meta,alias,vf,vt}` flags and preserved all omitted fields (including `confidence`) from prior record while bumping `revision` |
| 4 | P1 | Forked `/api/realizer/admit` leaked `lfd` and `rz_lock_fd` | Added raw `fclose` on `ht_listen_fd` and `rz_lock_fd` in forked child (preserving parent `flock`) plus `ht_fork_active < 4` concurrency cap (`429` when saturated) |
| 5 | P1 | `COUNTEREX` logged strand `name` instead of `om_source` | Computed `ce_off = RZ_HDR_LEN + name_len` with safe bounds check in both `rz_http.om` and `rz_main.om` |
| 6 | Medium | `ht_res_f64_log` dead `lt bits 0` check and tiny values formatted as `1.0` | Removed dead branch; `< 0.000001` formats as `0.0`; `>= 1e9` formats integer if `< 2^53` else `null` |
| 7 | Medium | Truncated body dispatch, silent >64 MiB truncation, weak chunk-end heuristic, missing `\b`/`\f`/`\uXXXX` | Return `false` on EOF before `Content-Length`/chunk terminator satisfied; HTTP `413` on `Content-Length > 67108864`; full chunk framing parser in `ht_chunk_complete`; decoded `\b`, `\f`, and ASCII `\uXXXX` in `ht_json_get` |
| 8 | Medium | Storage append failures returned `400`; `cx_append_supersede` hardcoded `"realizer"` | Append failures return `500`; added `cx_sup_arg_sp`/`cx_sup_arg_spl` so `cx_append_supersede` records actual `ht_sp` |
| 9 | Medium | `EDEL` did not decrement `cx_uniq_op[2]` | Decrement `cx_uniq_op[2]` on `EDEL` (only when not already deleted), and emit additive `liveEntities` (`cx_live_op[2]`) alongside `entities` (`cx_uniq_op[2]`) in `brain/usage` |
| 10 | Medium | `realizer/build/` untracked | Added `realizer/build/` to `.gitignore` |
| 11 | Docs | Record `bed4bcb1b` claim-loss regression | Recorded explicitly above |

## Additional Bug Caught and Fixed During Staging Verification

- `rz_blobs.om`: `rzb_compact_cxlog` shared `global rzb_tmp` with `rzb_put_hashed`, causing the final `rzb_atomic_rename` to fail with `RZB_ERR_IO` (`67`) after writing blobs on large logs. Added dedicated `rzb_cmp_tmp`/`rzb_cmp_tmpl` so `compact` succeeds atomically (`96,698,877 -> 86,688,172` bytes, `1680` moved, `1171` unique `0444` blobs, `bad=0`).

## Verification Summary

| Gate | Command / Check | Result |
| --- | --- | --- |
| Build (`a64linux`) | `OMEGA_INSPECTOR_DIR=... OMEGA_MIND4D_DIR=... OMEGA_EVIDENTIA_DIR=... sh realizer/build.sh` | `PASS` (`exit 0`, SHA-256 `6d3c3e42e4b037911222fdd5d7506ef1a242c60ac2a331be4420b7578683c567`) |
| `self-test` (16 checks) | `omega-realizer self-test ev_pos.omev2 ev_neg.omev2` | `PASS checks=16` (Gates 1..5 real organs including `OM4D02` positive/mutant, `nat_add_comm_v4331.omev2`, `tier1_rz_embed_lexical_fuzzy_self_test`, supersede hide/audit, torn tail) |
| `:18099` usage & parity | `GET /api/cortex/brain/usage`, `/api/cortex/search`, `/api/cortex/recall` | `PASS` (`entities=17759`, `liveEntities=14922`, `claims=32106`, `spaces=17`, `omum=171`, `cxneur=10`, `superseded=7`, `crcBad=0`, `truncTail=0`, `CLA` rank 1, `Cerebrum rev=2 aliases`, `Cortical Laminr` fuzzy rank 1, `recallMode="lexical_fuzzy"`, `semantic=0.0`, `company-brain=409`, `unauth=401`, `flock=75`) |
| `:18099` Company Brain | `write` (`422` on `confirmed: yes`, `201` valid), `alerts`, `confirm` (`201`, repeat `409`), `import` (`201`, idempotent `200`), `get`, `records`, `usage` | `PASS` (`brainEntries=2`, superseded `c-test-1` hidden) |
| `:18099` GPU Lease API | `claim` (`201`, `chmod 444 BOARD.test.md`), conflict (`409`), `pid=0 ttl=0` (`400`), `pid=0 ttl=60` (`201 remote=true`), `status`, `release` (`200`) | `PASS` (`activeCount=2 -> 0`, `op13Records=4`, `stat 444 BOARD.test.md`) |
| `:18099` #1..#7 controls | multi-claim + retract 1, partial upsert, oversize `q`/`id`/`name`, `\u0041`, `413`, truncated body, abrupt disconnect, forked `admit`, `seal` `COUNTEREX` | `PASS` (`TRAVERSE_2=2`, `TRAVERSE_BY_ID_2=2`, `TRAVERSE_1=1`; `pu-1` rev 2 preserved all fields; `OVERSIZE_Q_HTTP=200`; `OVERSIZE_WRITE_HTTP=201`; `u-esc`=`ABC`/`uA`; `413`; `TRUNC_SAVED=404`; `counterex=1`) |
| CLI `compact` + `rollback-check` | `compact ... 4096`, `verify-store`, `rollback-check` (valid, shrunk, corrupt) | `PASS` (`96698877 -> 86688172`, `moved=1680`, `blobs=1171`, `STORE_OK records=50213`, `ROLLBACK_OK`, shrunk `RC=1 code=68`, corrupt `RC=1 code=70`) |
| Live `:18080` isolation & cleanup | `pgrep -a omega-realizer`; `rm -rf /tmp/rz05_build` | `PASS` (live PID `1917731` untouched; `TMP_CLEANED=1`) |

## Honest Gaps and Scope

- **Live cutover:** Not performed in this session per brief; `:18080` remains on `bed4bcb1b` (`claims=9918`) until operator cutover to the Rung 0.5 binary.
- **macOS `realizer/build.sh` / `a64macos`:** `realizer/build.sh` still uses GNU `sed` (`\b` and `}`), and `a64macos` cross-compile remains blocked by upstream `evidentia_kernel_v2.om` `LINUX_MAP` (`error 25`) and Linux `execpure` in Gate 1.
- **Tier 2 semantic weights:** `realizer/embed_worker/` has no local BGE/BERT weights on Spark and honestly refuses with `503`/`MISSING_WEIGHTS`; Tier 1 runs strictly as `lexical_fuzzy` (`semantic: 0.0`).
- **Entity count delta (`17759` vs `17756`):** Baseline copy of `cortex.rzl` yielded `entities=17759` (`liveEntities=14922`); 3 additional unique entity IDs exist in the live `cortex.rzl` compared to the earlier `50,206`-record snapshot (`50,209` records now).
- **`omega-inspector` pointer-alias analyzer:** Not present in `omega-inspector` `904ef25`; Gate 2 runs `pz_scan_om` + policy scan + 672 B `OMSC01` `cap_verify`.
