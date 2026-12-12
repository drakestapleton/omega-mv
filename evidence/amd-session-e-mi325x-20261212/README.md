# AMD MI325X Session E Hardware Receipt (2026-12-12)

What this unlocks: First live qualification of Pure Seeded Omega (`OM-2`) directly over `/dev/kfd` on **AMD Instinct MI325X** (256 GiB Micron HBM3E at `6144 GB/s`), surpassing **100+ tok/s sustained** on `Qwen/Qwen3.8-27B-FP8` with zero Python, zero C, zero HIP/ROCm runtime: **`107.570 tok/s`** (`9.296 ms/tok`) on `coding24` (**24/24 EXACT**) and **`104.361 tok/s`** (`9.582 ms/tok`, `+3.0%` over E3's `101.343 tok/s`) on 256-step long-horizon decode (`$0.24` burst cost, auto-destroyed immediately).

- **Hardware target:** DigitalOcean `gpu-mi325x1-256gb` (`nyc2`, droplet ID `629297139`, destroyed=`1`, `actual_cents=24`), `AMD MI325X_SRIOV_CVS_1VF` (`DEVICE_ID=0x74b9`, `SUBSYSTEM_ID=0x74a5`, `TARGET_GRAPHICS_VERSION=gfx942`, `NUM_COMPUTE_UNITS=304`, 256 GiB Micron HBM3E `6144 GB/s`), Linux `6.8.0-151-generic`, `amdgpu` `7.1.3.31500000`, `PIN_NODE=1`.
- **Audit metadata:** `workload_scope=FULL_WORKLOAD_GPU_PASS`, `workload_kind=transformer`, `layers=64`, `tokens=286`, `payload_bytes=30166540000`, `XID_DELTA=0` (`AMD_RAS_DELTA=0`, `ras_before=0`, `ras_after=0`), zero non-empty `.stderr` logs.
- **Source bundle:** commit `25fafd96e0b003a5ef3726e29a144c792978aa29`, `amd-session-e-bundle.tar.gz` SHA-256 `56f29d64f5c226f3d660b969ee7fff28580fb4da9134bb489c80eb75d505d7cd` built by pinned `seed/out/omc` (`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`), all 35 E4 HSACOs validated by `targets load AMDGPU_HSACO ... gfx942` + corrupted-magic negative control caught.
- **Results archive:** `/tmp/amd-session-e-mi325x-results.tar.gz` SHA-256 `4e2c7f55410e7f5996b2bb7a780805ec2754038424a6039781047e3128015c41` (unpacked under `results-e/`, verified via `sha256sum -c SHA256SUMS`).
- **Model checkpoint:** `Qwen/Qwen3.8-27B-FP8` at revision `017b9c7af6b5689d5dd426a76e0bc077eb5ca20a` (65 shards, `mtp.safetensors` excluded).

## 1. Live MI325X Session E Benchmark & Parity Matrix (`FULL_WORKLOAD_GPU_PASS`)

| Arm | Mode / Capacity | Prompt / Gen | Prefill (ms) | Decode Mean (ms/tok) | Decode Throughput (tok/s) | Golden / Determinism |
| :--- | :--- | :--- | ---: | ---: | ---: | :--- |
| `warmup-e4` | `omega-e4` `plan4` (`cap=286`) | 30 / 256 | 46.070 | 9.547 | 104.743 | `PREFIX29_EXACT` |
| `e3-r1` | `omega-e3` `plan4` (`cap=286`) | 30 / 256 | 46.093 | 9.857 | 101.446 | `PREFIX29_EXACT` |
| `e4-r1` | `omega-e4` `plan4` (`cap=286`) | 30 / 256 | 46.036 | 9.567 | 104.530 | `PREFIX29_EXACT` |
| `e3-r2` | `omega-e3` `plan4` (`cap=286`) | 30 / 256 | 46.108 | 9.868 | 101.343 | `PREFIX29_EXACT` |
| `e4-r2` | `omega-e4` `plan4` (`cap=286`) | 30 / 256 | 46.070 | 9.582 | 104.361 | `PREFIX29_EXACT` |
| `e3-r3` | `omega-e3` `plan4` (`cap=286`) | 30 / 256 | 46.108 | 9.892 | 101.091 | `PREFIX29_EXACT` |
| `e4-r3` | `omega-e4` `plan4` (`cap=286`) | 30 / 256 | 46.048 | 9.599 | 104.175 | `PREFIX29_EXACT` |
| `e4-128k` | `omega-e4` `plan4` (`cap=131072`) | 30 / 256 | 46.157 | 9.898 | 101.034 | `PREFIX29_EXACT` (`== e4-r1..3` 256/256) |
| **`e4-c24`** | **`omega-e4` `plan4` (`cap=64`)** | **24 / 24** | **43.540** | **9.296** | **107.570** | **24/24 `C24_GOLDEN` EXACT** |
| `e4-p256` | `omega-e4` `plan4` (`cap=512`) | 256 / 16 | 185.995 | 9.657 | 103.554 | `SKIP` (synthetic 256-tok scaling prompt) |

- **Interleaved E3 vs. E4v2 comparison (3 pairs, median):**
  - E3 median (`e3-r1..3`): `101.343 tok/s` (`9.868 ms/tok`, `46.108 ms` prefill).
  - E4v2 median (`e4-r1..3`): **`104.361 tok/s`** (`9.582 ms/tok`, **`+2.98%`** over E3), **`100%` bit-identical (`256/256`)** across `warmup-e4`, `e4-r1`, `e4-r2`, `e4-r3`, and `e4-128k`.
  - MI325X vs. MI300X E4v2 speedup: **`104.361`** vs **`87.505 tok/s`** (`+19.3%` long-horizon; **`107.570`** vs **`90.114 tok/s`** on `coding24`).

## 2. Live Pure-Omega OpenAI Server (`omega-serve-amd`) & Negative Controls

- **Pure-OM server (`bin/omega-serve-amd`, port `18099`, `--mode omega-e4 --node 1`):**
  - `GET /health`: HTTP `200`, `{"status":"ok","engine":"omega-amd-e4","model":"Qwen/Qwen3.8-27B-FP8","slots_busy":0,"slots_max":4,"vocab_loaded":1}`.
  - `GET /v1/models`: HTTP `200`, lists `Qwen/Qwen3.8-27B-FP8`.
  - `POST /v1/chat/completions` (JSON `coding24`): HTTP `200`, returns all 24 exact golden token IDs (`71093,...,535,292`) and decoded C text via `tokenizer.json` with `"timings":{"prefill_ms":44,"decode_ms":9}`.
  - `POST /v1/chat/completions` (`stream: true`): HTTP `200` `text/event-stream` with exact tokens and terminating `data: [DONE]`.
  - `POST /v1/chat/completions` (`simulate_busy: true`): HTTP `503` `server_busy`.
- **Negative controls caught:** corrupted 1-byte HSACO magic refused by `targets load AMDGPU_HSACO`, corrupted 1-byte `e4-c24.plan` refused by `launch-e2-x86` (`rc=64`).
- **Stage E4 (`vLLM` ROCm H2H):** `NOT_RUN` (`vllm_not_preinstalled_on_image` on `gpu-amd-base`).
- **Evidence verification:** `(cd evidence/amd-session-e-mi325x-20261212/results-e && sha256sum -c SHA256SUMS)` and `sha256sum -c evidence/amd-session-e-mi325x-20261212/SHA256SUMS.txt` from repository root.
