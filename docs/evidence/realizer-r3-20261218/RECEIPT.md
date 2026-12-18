# Omega Realizer Rung 3 Receipt (2026-12-18)

## Summary

What this unlocks: one pure seeded Omega (`OM-2`) control plane now owns unified Cortex memory, op `13` GPU lease arbitration with a read-only `BOARD.md` mirror, op `14` proof-gated discovery intake (`evp_path` + non-zero `proof_root`, duplicate rejection, `PREVIEW` exclusion), an installed `omega-mcp` loopback doorway, and live GB10 `qwen3.6-35b-a3b-fp8-95a723d0` serving under `XID_DELTA=0`. Legacy `astra-cortex-mcp` and `cortex` binaries are backed up and retired.

- Repository: `omega-mv` (base `bd7f35e0a20a34cc230f70bdd32e815d70ab72d8`, containing R1-R4 landing `ec4bc2343fbacefe3b919ffc86665a6ebb37d460`)
- Peer repo pins compiled into `omega-realizer`:
  - `omega-mv` `seed/out/omc`: `7d577b3d7749978acecc89abbe402cdb9087938088f58e6ecda99e008acc4e11`
  - `omega-inspector`: `904ef25bee42cab5563bdbe79d500c23664edc0e`
  - `omega-mind4d`: `2fe5d0427d64db5314eee3d291624d3dcb9da434`
  - `omega-evidentia`: `61ed15d6327b2b7d549f6ea6c8b55175175ea467`
- `omega-mcp` doorway: `da96e448ff400d6bfa0b383dc816e7e5cd642cce` (PIN `omega-mv cfc28bb2`, `omc` `39669fc8d42a028a025a3fab6e3a7f8bb4f1f87d0d99b22aa09c7aa5df0c6d66`)
- `omega-harness` board fence: `017d25c` landed on `spark:git/omega-harness.git` `main` (`HTTP 200` on `https://interplane.io/drakestapleton/omega-harness`)
- License: `Apache-2.0 WITH LLVM-exception` (`c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2`)

## 1. Live `:18080` Cutover, Op `14` Wiring, and `BOARD.md` Fence

| Artifact | Path / Endpoint | SHA-256 / Result |
|---|---|---|
| `omega-realizer` binary (static ELF64 ARM aarch64, zero dynamic libs) | `~/.local/bin/omega-realizer` (`2208256` bytes) | `e336e4316d6736eb8f334404a0a4595ae7c27c7a83996388e10db1ced2a22fd9` |
| `omega-realizer` self-test | `omega-realizer self-test nat_add_comm_v4331.omev2 bad_nac.omev2` | `OMEGA_REALIZER_R0_SELFTEST PASS checks=16` |
| `cortex.service` | `MainPID=1612546`, `NRestarts=0`, `ActiveState=active`, `SubState=running` | Passes `--port 18080 --log ~/.local/share/omega-realizer/cortex.rzl --board ~/handoffs/BOARD.md` |
| Live `GET /api/cortex/brain/usage` | `127.0.0.1:18080` | `claims=32106`, `entities=17769`, `liveEntities=14932`, `spaces=17`, `omum=171`, `cxneur=10`, `superseded=7`, `crcBad=0`, `truncTail=0`, `alarms=[]` |
| Live `GET /api/realizer/status` | `127.0.0.1:18080` | `status=ok`, `organs=5`, `records=50221`, `crcBad=0`, `truncTail=0` |
| Live `GET /api/realizer/lease/status` | `127.0.0.1:18080` | `activeCount=0`, `totalEvents=2`, `op13Records=2`, `lastExpired=0` |
| Live `GET /api/realizer/discovery/status` | `127.0.0.1:18080` | `total=0`, `visibleCount=0`, `op14Records=0`, `boardPathConfigured=false` |
| `~/handoffs/BOARD.md` | mode `444` (`189602` bytes) | Fenced read-only mirror; pre-fence backup SHA-256 `90c88bb058633de93dbc9950190ad68aff38e6b68f3f0a9c66d089527e38f4f9` |
| `~/handoffs/DISCOVERY-BOARD.md` | mode `664` (`202324` bytes) | Intentionally kept writable until `omega-harness` `discovery_board.om` migrates to op `14` HTTP intake |

### Changes Wired in This Commit

- `realizer/build.sh`: linked `realizer/src/rz_discovery.om` after `rz_boards.om` and before `rz_rollback.om`.
- `realizer/src/rz_http.om`: added `ht_set_disc_board_path`, `POST /api/realizer/discovery/intake`, `GET /api/realizer/discovery/status`, JSON string escaper `ht_res_jstr_rzd`, and startup `rzd_init` + `rzd_replay_from_cx` in `ht_serve`.
- `realizer/src/rz_main.om`: added `--discovery-board <path>` CLI flag on `serve` using globals `rm_s_dbp` / `rm_s_dbpl` (keeps `main` within the OM-2 16-register ceiling).

### Staging `:18099` Op `14` Verification (Copy of Live `cortex.rzl`)

| Check | Expected | Observed |
|---|---|---|
| `GET /api/cortex/brain/usage` | `claims == 32106` | `claims=32106`, `crcBad=0`, `truncTail=0` |
| Unauthenticated `GET /api/realizer/discovery/status` | HTTP `401` | `UNAUTH_CODE=401` |
| `POST /api/realizer/discovery/intake` missing `evp_path` | HTTP `422`, `code=62` | `HTTP=422`, `code=62` |
| `POST /api/realizer/discovery/intake` all-zero `proof_root` | HTTP `422`, `code=62` | `HTTP=422`, `code=62` |
| `POST /api/realizer/discovery/intake` empty `repro_cmd` | HTTP `400`, `code=68` | `HTTP=400`, `code=68` |
| `POST` `PREVIEW` record (`DISC-PREVIEW-SECRET`) | HTTP `201`, `visible=false`, excluded from mirror | `HTTP=201`, `visible=false`, `DISCOVERY-BOARD.test.md` mode `444`, `PREVIEW_EXCLUDED_OK` |
| `POST` `VERIFIED` record (`DISC-VER-1`) | HTTP `201`, `visible=true`, mirror mode `444` | `HTTP=201`, `visible=true`, `boardEmitted=true`, mode `444` (`488` bytes) |
| Duplicate `claim_id` | HTTP `409`, `dupKind=1` | `HTTP=409`, `dupKind=1` |
| Duplicate `(repo, commit_sha, proof_root)` | HTTP `409`, `dupKind=2` | `HTTP=409`, `dupKind=2` |
| Op `13` lease `claim` + `release` on staging | HTTP `201` / `200`, `BOARD.test.md` mode `444` | `HTTP=201` / `200`, mode `444` (`605` bytes) |
| Process restart replay | Identical op `14` state | `total=2`, `visibleCount=1`, `previewCount=1`, `verifiedCount=1`, `op14Records=2` |

## 2. `omega-mcp` Doorway Deployment (`da96e448`)

- Installed `~/.local/bin/omega-mcp` (`222724` bytes, SHA-256 `3908da38efc824b2826caa439b632307e7f94b8e31316482b765db1af710ec23`) and `~/.local/share/omega-mcp-data`.
- Backed up prior `~/.local/lib/omega-mcp-codex/current/omega-mcp` (`ecb7321e49381b46ebc74d2290bab603ec3fcce25f5cd2a0be3ddaf89c55fd50`) to `~/.local/share/omega-realizer/backups/pre-r3-20261218/`.
- `pincheck: files 43 findings 0`.
- Read-only stdio smoke test with `CORTEX_TOKEN` loaded via `atlas-vault run`: `initialize` OK, `tools/list` OK, `cortex_status` HTTP `200` (`records=50219`, `crcBad=0`), `router_status` HTTP `200` (`engine=omega-router`, `mode=b8-mux`, `gpu_phase=idle`), `cortex_search` HTTP `200`, `LEAK_CHECK_PASS`.
- Honest deployment note: `src/state.om` opens `omc` with `ofrd=557056` (`O_CLOEXEC | O_NOFOLLOW`), and `~/.local/bin/omc` is a symlink managed by `omega-mcp-codex`. Invoke `~/.local/bin/omega-mcp --omc /home/drakestapleton/.local/lib/omega-mcp-codex/current/omc --data /home/drakestapleton/.local/share/omega-mcp-data`.

## 3. Live GB10 GPU Qualification

Defaults: `device=GB10`, `sm_count=48`, `driver=nvidia.ko 580.173.02`, `XID_BEFORE=0`, `XID_AFTER=0`, `XID_FINAL=0`, `XID_DELTA=0`, `workload_kind=transformer`, `spark_window_mode=exclusive`.

- Windows closed: `20261218T202049Z-3025ce`, `20261218T202614Z-fc0aaf`.
- `BOARD.md` `CLAIM` (`2026-12-18T20:20:32Z`) and `RELEASE` (`2026-12-18T20:27:30Z`) posted; op `13` lease claimed (`128f3560aa6b746811245ef07b685a6c96533796b7c80fb59da2c91526a3a7fc`) and released (`fd846a084643b9ace97d2298eff05df920bca1298f86c3a98ff7ccb98f654130`).

### `qwen3.6-35b-a3b-fp8-95a723d0` (W4, default, LIVE `:18091` PID `1457347`)

- Verdict: `FULL_WORKLOAD_GPU_PASS` (`XID_DELTA=0`, `model=qwen3.6-35b-a3b-fp8-95a723d0`, `workload_kind=transformer`, `payload_bytes=37493022320`, `tokens=36`, `context_window=131072`, `vram_mib=27789`)
- Binary: `~/tortoise-bench/q36-tile-h3fix/q36-serve` (SHA-256 `e5a500289b7b66f723be9a87d4d8240e951db1ca66d8c32d52cb575b5d5a5ae7`)
- Load: `46.5s` (`58s` health), VRAM: `27789 MiB`, context: `131072`, Arboris: `40%` (`7349/18296`), post-SSE `38%` (`11421/29528`)
- Non-stream (`max_tokens=128`): HTTP `200`, `36` tokens, `prefill=73ms`, `decode=501ms` (`71.86 dec tok/s`), `wall=584ms` (`61.64 e2e tok/s`)
- SSE (`max_tokens=64`): HTTP `200`, `wall=278ms`, `DATA_LINES=16`, `DONE=1`

### `ternary-bonsai-2.5-27b`

- Verdict: `FULL_WORKLOAD_GPU_PASS` (`XID_DELTA=0`, `model=ternary-bonsai-2.5-27b`, `workload_kind=transformer`, `payload_bytes=6253194036`, `tokens=40`, `context_window=131072`, `vram_mib=24049`)
- Binary: `~/.local/opt/omega-engine/omega-engine` (SHA-256 `627549dc33bd31d13a936b42e49c018dc1c72cd4b8a93370d623a28b17d842e4`)
- Load: `26s`, VRAM: `24049 MiB`, context: `131072`, Arboris: `0%`
- Non-stream (`max_tokens=128`): HTTP `200`, `40` tokens, `prefill=479ms`, `decode=1238ms` (`32.31 dec tok/s`), `wall=1727ms` (`23.16 e2e tok/s`)
- SSE (`max_tokens=64`): HTTP `200`, `wall=766ms`, `DATA_LINES=16`, `DONE=1`

### `qwen4-35b-a3b-fp8` (Non-stream)

- Verdict: `FULL_WORKLOAD_GPU_PASS` (`XID_DELTA=0`, `model=qwen4-35b-a3b-fp8`, `workload_kind=transformer`, `payload_bytes=97044761545`, `tokens=128`, `context_window=131072`, `vram_mib=28919`)
- Binary: `~/.local/opt/omega-engine/omega-engine` (SHA-256 `627549dc33bd31d13a936b42e49c018dc1c72cd4b8a93370d623a28b17d842e4`), Load: `78s`, VRAM: `28919 MiB`
- Non-stream (`max_tokens=128`): HTTP `200`, `128` tokens, `prefill=689ms`, `decode=4056ms` (`31.56 dec tok/s`), `wall=4775ms` (`26.81 e2e tok/s`), Arboris `33.2%` (`arboris_hit_pct_x10=332`), tail symbol drift noted after ~100 tokens

### `qwen4-35b-a3b-fp8` (SSE)

- Verdict: `FAIL` (`model=qwen4-35b-a3b-fp8`, `max_tokens=64`, HTTP `200`, `wall=2592ms`, returned single JSON with `DATA_LINES=0`, `DONE=0`)

### Honest Serving Gaps (No Unrequested Binary Swaps)

- Installed `~/.local/opt/q36/q36-serve` (`d28a9981...`, Dec 8) is a VFIO-mode build and exits `FAIL: stage=2` under stock `nvidia.ko`; live `:18091` uses `~/tortoise-bench/q36-tile-h3fix/q36-serve`.
- Live `:18090` (`omega-router` PID `3299`) is healthy on `/health` (`gpu_phase=idle`), running Dec 11 `q4only` VFIO build (`~/work/qwen4-35b-1pflop/omega_router.om`) exposing `qwen4-35b-a3b-nvfp4`, `qwen4-35b-a3b-om2`, and `omega-llm-15.8m-om2`; its GPU spawn failed `OMEGA_ENGINE_ERR stage=2` under `nvidia.ko`.
- `qwen4-35b-a3b-fp8` SSE streaming remains `FAIL` until `omega-engine` SSE response framing is fixed for that model path.

## 4. Legacy Retirement and Preserved Data

Backed up to `~/.local/share/omega-realizer/backups/retired-20261218/` with `SHA256SUMS.txt` and confirmed `NO_LEGACY_PROCS` before removing from `~/.local/bin/`:

| Retired Artifact | SHA-256 | Action |
|---|---|---|
| `~/.local/bin/astra-cortex-mcp` | `349780999ca109bd197bae79834aff942bd8803dce48b25a1402142309f578a8` | Backed up & removed |
| `~/.local/bin/cortex` | `d747ac9a955bd8afcb68180ef8d0922b20b646bbea8b496821e21aa89689965c` | Backed up & removed |
| `~/.config/systemd/user/atlas-cortex-max-encoder.service` | `974acb75c05f796c9cff7ea23e4e5aa842a25c7f036fdf245316133aeb94235c` | Backed up (note: `aien-supervise` reports it is managed by `aien-supervise`, not systemd) |

- Preserved untouched (NOT deleted): `/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/wsp-bind-64` (`34G`).
- Unrelated helper binaries left untouched: `cortex-artisan-sync`, `cortex-brain-atlas`, `cortex-digest`, `cortex-import`, `cortex-rs`, `cortex-encoder-rs`.
- Pre-R3 backups kept in `~/.local/share/omega-realizer/backups/pre-r3-20261218/` (`omega-realizer.pre-r3` `6d3c3e42...`, `cortex.service.pre-r3` `cac30e1a...`, `BOARD.md.pre-fence` `90c88bb0...`, `omega-mcp.codex-prev` `ecb7321e...`).
