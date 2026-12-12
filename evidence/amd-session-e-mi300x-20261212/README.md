# AMD MI300X Session E Hardware Receipt (2026-12-12)

What this unlocks: Pure seeded Omega (`OM-2`) now runs live hybrid E4v2 (`5/6/8-wave` Split-K `gfx942` + double-buffered CDNA3 MFMA) inference and serves live OpenAI HTTP/SSE completions from a single static x86-64 executable (`omega-serve-amd`) directly over `/dev/kfd` on ephemeral DigitalOcean AMD Instinct MI300X silicon (`$0.23` burst cost, auto-destroyed immediately after run), reaching `90.114 tok/s` (`coding24` 24/24 EXACT) and `87.505 tok/s` (`+2.10%` over E3's `85.705 tok/s`) on long-horizon 256-step decode.

- **Hardware target:** DigitalOcean `gpu-mi300x1-192gb` (`atl1`, droplet ID `629296213`, destroyed=`1`, `actual_cents=23`), `AMD Instinct MI300X VF` (`DEVICE_ID=0x74b5`, `TARGET_GRAPHICS_VERSION=gfx942`, `NUM_COMPUTE_UNITS=304`, 192 GiB Micron HBM3 `5325 GB/s`), Linux `6.8.0-151-generic`, `amdgpu` `7.1.3.31500000`, `PIN_NODE=1`.
- **Audit metadata:** `workload_scope=FULL_WORKLOAD_GPU_PASS`, `workload_kind=transformer`, `layers=64`, `tokens=286`, `payload_bytes=30166540000`, `XID_DELTA=0` (`AMD_RAS_DELTA=0`, `ras_before=0`, `ras_after=0`), zero non-empty `.stderr` logs.
- **Source bundle:** commit `25fafd96e0b003a5ef3726e29a144c792978aa29`, `amd-session-e-bundle.tar.gz` SHA-256 `56f29d64f5c226f3d660b969ee7fff28580fb4da9134bb489c80eb75d505d7cd` built by pinned `seed/out/omc` (`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`), all 35 E4 HSACOs validated by `targets load AMDGPU_HSACO ... gfx942` + corrupted-magic negative control caught.
- **Results archive:** `/tmp/amd-session-e-mi300x-results.tar.gz` SHA-256 `3640c4630ba8ff6c497808e26c975a0da5f4f79de51e096cd1eed403b39c3ace` (unpacked under `results-e/`, verified via `sha256sum -c SHA256SUMS`).
- **Model checkpoint:** `Qwen/Qwen3.8-27B-FP8` at revision `017b9c7af6b5689d5dd426a76e0bc077eb5ca20a` (65 shards, `mtp.safetensors` excluded).

## 1. Live MI300X Session E Benchmark & Parity Matrix (`FULL_WORKLOAD_GPU_PASS`)

| Arm | Mode / Capacity | Prompt / Gen | Prefill (ms) | Decode Mean (ms/tok) | Decode Throughput (tok/s) | Golden / Determinism |
| :--- | :--- | :--- | ---: | ---: | ---: | :--- |
| `warmup-e4` | `omega-e4` `plan4` (`cap=286`) | 30 / 256 | 46.296 | 11.421 | 87.559 | `PREFIX29_EXACT` |
| `e3-r1` | `omega-e3` `plan4` (`cap=286`) | 30 / 256 | 46.325 | 11.661 | 85.755 | `PREFIX29_EXACT` |
| `e4-r1` | `omega-e4` `plan4` (`cap=286`) | 30 / 256 | 46.296 | 11.428 | 87.505 | `PREFIX29_EXACT` |
| `e3-r2` | `omega-e3` `plan4` (`cap=286`) | 30 / 256 | 46.324 | 11.668 | 85.705 | `PREFIX29_EXACT` |
| `e4-r2` | `omega-e4` `plan4` (`cap=286`) | 30 / 256 | 46.286 | 11.423 | 87.542 | `PREFIX29_EXACT` |
| `e3-r3` | `omega-e3` `plan4` (`cap=286`) | 30 / 256 | 46.340 | 11.671 | 85.684 | `PREFIX29_EXACT` |
| `e4-r3` | `omega-e4` `plan4` (`cap=286`) | 30 / 256 | 46.284 | 11.428 | 87.501 | `PREFIX29_EXACT` |
| `e4-128k` | `omega-e4` `plan4` (`cap=131072`) | 30 / 256 | 46.405 | 11.667 | 85.710 | `PREFIX29_EXACT` (`== e4-r1..3` 256/256) |
| **`e4-c24`** | **`omega-e4` `plan4` (`cap=64`)** | **24 / 24** | **43.663** | **11.097** | **90.114** | **24/24 `C24_GOLDEN` EXACT** |
| `e4-p256` | `omega-e4` `plan4` (`cap=512`) | 256 / 16 | 191.664 | 11.425 | 87.529 | `SKIP` (synthetic 256-tok scaling prompt) |

- **Interleaved E3 vs. E4v2 comparison (3 pairs, median):**
  - E3 median (`e3-r1..3`): `85.705 tok/s` (`11.668 ms/tok`, `46.325 ms` prefill).
  - E4v2 median (`e4-r1..3`): **`87.505 tok/s`** (`11.428 ms/tok`, **`+2.10%`** over E3), **`100%` bit-identical (`256/256`)** across `warmup-e4`, `e4-r1`, `e4-r2`, `e4-r3`, and `e4-128k`.

## 2. Live Pure-Omega OpenAI Server (`omega-serve-amd`) & Negative Controls

- **Pure-OM server (`bin/omega-serve-amd`, port `18099`, `--mode omega-e4 --node 1`):**
  - `GET /health`: HTTP `200`, `{"status":"ok","engine":"omega-amd-e4","model":"Qwen/Qwen3.8-27B-FP8","slots_busy":0,"slots_max":4,"vocab_loaded":1}`.
  - `GET /v1/models`: HTTP `200`, lists `Qwen/Qwen3.8-27B-FP8`.
  - `POST /v1/chat/completions` (JSON `coding24`): HTTP `200`, returns all 24 exact golden token IDs (`71093,...,535,292`) and decoded C text via `tokenizer.json`.
  - `POST /v1/chat/completions` (`stream: true`): HTTP `200` `text/event-stream` with exact tokens and terminating `data: [DONE]`.
  - `POST /v1/chat/completions` (`simulate_busy: true`): HTTP `503` `server_busy`.
- **Negative controls caught:** corrupted 1-byte HSACO magic refused by `targets load AMDGPU_HSACO`, corrupted 1-byte `e4-c24.plan` refused by `launch-e2-x86` (`rc=64`).
- **Stage E4 (`vLLM` ROCm H2H):** `NOT_RUN` (`vllm_not_preinstalled_on_image` on `gpu-amd-base`; the separate DigitalOcean marketplace image `amddeveloperclou-vllm0271vllmomni` printed an interactive SSH banner that rejected `scp` in preflight, `droplet=629295875` destroyed cleanly for `$0.12`).
- **Evidence verification:** `(cd evidence/amd-session-e-mi300x-20261212/results-e && sha256sum -c SHA256SUMS)` and `sha256sum -c evidence/amd-session-e-mi300x-20261212/SHA256SUMS.txt` from repository root.
