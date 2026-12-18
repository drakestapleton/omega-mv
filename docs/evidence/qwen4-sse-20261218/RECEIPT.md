# Qwen 4 SSE Fix Verification Receipt (2026-12-18)

## Summary

What this unlocks: `qwen4-35b-a3b-fp8` now streams standards-compliant OpenAI Server-Sent Events (`Content-Type: text/event-stream`, per-token `data:` JSON chunks, final `finish_reason: "stop"` chunk, and `data: [DONE]`) from the pure seeded OM-2 `omega-engine` binary on DGX Spark GB10.

Root cause: the installed `~/.local/opt/omega-engine/omega-engine` (`627549dc33bd31d13a936b42e49c018dc1c72cd4b8a93370d623a28b17d842e4`, built `2026-11-25 07:21`) predated commit `44b37dcf9a06b7d7f94e42bfebad38826d7778f2` (`2026-12-06`), which added SSE streaming (`ecB8Stream`, `ecB8EnsureSseHdr`, `ecB8EmitSseTok`, `ecB8SendSseEnd`, and the SSE branch in `ecB8RunSingleFast`) to the `ecServeB8` path used by Qwen 4 (`MS_ARCH == 3`). `ternary-bonsai-2.5-27b` (`ggIsGguf == 1`) bypassed `ecServeB8` and used `ecHandleHttp`, which already supported SSE. Rebuilding `om/gpu/engine/build.sh` cleanly from `spark/main` (`66893906303837b363c4c74384b2c0976bee7ca0`) with zero source edits resolved the SSE failure.

- Repository: `omega-mv` (`spark/main` `66893906303837b363c4c74384b2c0976bee7ca0`)
- Prior installed binary (backed up to `~/.local/share/omega-realizer/backups/pre-q4sse-20261218/omega-engine.627549dc`): `627549dc33bd31d13a936b42e49c018dc1c72cd4b8a93370d623a28b17d842e4` (`1407248` bytes)
- Rebuilt and installed binary (`~/.local/opt/omega-engine/omega-engine`, symlinked from `~/.local/bin/omega-engine`): `b76fff1aa6a44ab8f22f5e5a84801d395464e4eb95c3e2cdfc6656dd1f0711f8` (`1331324` bytes)
- Compiler: `seed/out/omc` (`BUILD_RC=0`, pure seeded OM-2, zero C/gcc/Python scaffolding)
- License: `Apache-2.0 WITH LLVM-exception` (`c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2`)

## Live GB10 Qualification

Defaults: `device=GB10`, `sm_count=48`, `driver=nvidia.ko 580.173.02`, `workload_kind=transformer`, `spark_window_mode=exclusive`, `XID_BEFORE=0`, `XID_AFTER=0`, `XID_FINAL=0`, `XID_DELTA=0`.

- `spark-window`: `20261218T203959Z-f9dea8` (`--lease 15 --gb10 exclusive --quiet none`, verdict: `quiet machine`, closed)
- Op `13` lease claim: `607f0e7ce33bb6e5c1b3829707af27d72a145161b399732c0b2681d6a68e1172` (HTTP `201`, `boardEmitted=true`)
- Op `13` lease release: `0a75d3325295ec8a5ad4512a6367142a3972f17efec18c46a37a764120df14ef` (HTTP `200`, `boardEmitted=true`)
- Memory before Qwen 4 load (post-`q36-serve` stop + 10s NVRM release): `MemAvailable=111159424 kB`, `Mapped=812428 kB`
- Qwen 4 load: `74103 ms` (`LOAD_WALL_S=75`), VRAM `28920 MiB`, `context_window=131072`

### `GET /health`

- HTTP `200`, `Content-Type: application/json`, `engine=omega-universal-zero-cuda`, `model_type=qwen4_moe_text`, `hidden_size=2048`, `num_hidden_layers=40`, `context_window=131072`

### Non-stream (`max_tokens=64`, `stream=false`)

- Verdict: `FULL_WORKLOAD_GPU_PASS` (`XID_DELTA=0`, `model=qwen4-35b-a3b-fp8`, `workload_kind=transformer`, `payload_bytes=97044761545`, `tokens=64`, `context_window=131072`, `vram_mib=28920`)
- HTTP `200`, `Content-Type: application/json`, `wall=3.580s`, `prompt_tokens=23`, `completion_tokens=64`, `total_tokens=87`, `prefill_ms=763`, `decode_ms=2792`, `arboris_hit_pct_x10=298`

### SSE stream #1 (`max_tokens=64`, `stream=true`)

- Verdict: `FULL_WORKLOAD_GPU_PASS` (`XID_DELTA=0`, `model=qwen4-35b-a3b-fp8`, `workload_kind=transformer`, `payload_bytes=97044761545`, `tokens=64`, `context_window=131072`, `vram_mib=28920`)
- HTTP `200`, `Content-Type: text/event-stream`, `wall=2.350s`, `S1_DATA_LINES=65`, `S1_DONE=1` (64 token chunks + final stop chunk + `data: [DONE]`)

### SSE stream #2 (`max_tokens=32`, `stream=true`)

- Verdict: `FULL_WORKLOAD_GPU_PASS` (`XID_DELTA=0`, `model=qwen4-35b-a3b-fp8`, `workload_kind=transformer`, `payload_bytes=97044761545`, `tokens=32`, `context_window=131072`, `vram_mib=28920`)
- HTTP `200`, `Content-Type: text/event-stream`, `wall=1.245s`, `S2_DATA_LINES=33`, `S2_DONE=1` (32 token chunks + final stop chunk + `data: [DONE]`), confirms clean state reset across consecutive SSE requests

## Restored Default Serving

- Default `q36-serve` restored on `:18091`: `PID=3112234`, `Q36_RESTORE_OK=1` (waited `58s`)
- `GET http://127.0.0.1:18091/health`: `{"status":"ok","model":"qwen3.6-35b-a3b-fp8","engine":"omega-zero-cuda","context_window":131072,"precision":"w4","arboris_enabled":true,"arboris_hits":0,"arboris_total":0,"arboris_hit_pct":0}`
- `XID_FINAL=0`, `XID_DELTA=0`

## Honest Remaining Notes

- `qwen4-35b-a3b-fp8` output coherence still shows prompt-echo and tail repetition under the current W4 build (separate from SSE framing). This receipt qualifies SSE framing and consecutive-stream reset only, not answer quality.
- Reproduction command: `sh om/gpu/engine/build.sh <out_dir>` followed by `omega-engine serve ~/models/qwen4-35b-a3b-fp8 --port 18091` inside an exclusive `spark-window` + op `13` lease, and `curl -sS -N -H 'Content-Type: application/json' -d '{"model":"qwen4-35b-a3b-fp8","messages":[{"role":"user","content":"..."}],"max_tokens":64,"stream":true}' http://127.0.0.1:18091/v1/chat/completions`.
- Note on R3 prior receipt: `docs/evidence/realizer-r3-20261218/RECEIPT.md` is left unchanged to preserve historical evidence; this receipt supersedes its `qwen4-35b-a3b-fp8` SSE `FAIL` entry.
