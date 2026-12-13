# Milestone 9 Live Cloud Qualification: AMD MI325X 256GB (Resident Serving, B=1..8 Batched Decode, 128K Filled Context)

## What This Unlocks
Pure Seeded Omega (`OM-2`) now serves the full 64-layer `Qwen/Qwen3.8-27B-FP8` model (`28,991,029,248` bytes) directly from resident MI325X VRAM in `0.522 s` per warm JSON request and `0.561 s` per warm SSE stream without reloading weights, enforces real `HTTP 503` backpressure under genuine 8-way 256-token load (`4` real `HTTP 200` + `4` real `HTTP 503` with zero `simulate_busy`), scales weight-shared batched decode to `158.74 tok/s` aggregate at `B=8` (`1.48x` single-stream `B=1`), and prefills real filled prompts all the way to `131,072` actual tokens (128K) in fixed-memory 512-token chunks with `AMD_RAS_DELTA=0`.

## Receipt & Hardware Scope

| Field | Value |
|---|---|
| Status | `FULL_WORKLOAD_GPU_PASS` |
| Workload | `workload_kind=transformer`, `Qwen/Qwen3.8-27B-FP8` (`HF rev 017b9c7af6b5689d5dd426a76e0bc077eb5ca20a`, 65 weight shards) |
| Payload | `payload_bytes=28991029248` |
| Hardware | DigitalOcean AMD Instinct MI325X 256GB (`gpu-mi325x1-256gb`, `nyc2`, `gpu-amd-base`, KFD node `1`) |
| Droplets & Spend | `629368309` (`$1.23`, `destroyed=1`, Stages M9-1/M9-2/M9-3) + `629373164` (`~$0.40`, `destroyed=1`, Stages M9-4/M9-5 after fixing `res_spawn_worker` 128-line startup cap) |
| Telemetry | `XID_DELTA=0`, `AMD_RAS_DELTA=0` |

## M9-1: Chunk-Invariance Parity & Negative Control

| Check | Result |
|---|---|
| Corrupted `OMPLAN03` negative control | `PASS` (`rc=64`, refused before KFD submit) |
| `c24` chunk invariance (`1x24` `omega-e4` vs `3x8` `omega-e4-c8`) | `PASS` (`EXACT` 24/24 golden token parity) |
| `lh` chunk invariance (`1x30` vs `2x15` vs `3x10`, `ngen=256`) | `PASS` (`EXACT_256`, 256/256 identical tokens, `PREFIX29_EXACT`) |

## M9-2: True Filled Long-Context Sweep (`omega-e4-c512`, `ngen=16`)

| Actual Prompt Tokens | Status | Determinism | Prefill (ms) | Prefill (tok/s) | Decode (ms/tok) | Decode (tok/s) | Wall (s) |
|---:|---|---|---:|---:|---:|---:|---:|
| `1,024` | `PASS` | `REPEAT_EXACT` | `736.870` | `1389.66` | `11.267` | `88.76` | `7.046` |
| `8,192` | `PASS` | `REPEAT_EXACT` | `7363.563` | `1112.50` | `11.931` | `83.82` | `12.923` |
| `32,768` | `PASS` | `SINGLE` | `49131.707` | `666.94` | `16.012` | `62.45` | `54.821` |
| `65,536` | `PASS` | `SINGLE` | `158433.605` | `413.65` | `22.304` | `44.83` | `165.830` |
| `131,072` | `PASS` | `SINGLE` | `589103.986` | `222.49` | `39.981` | `25.01` | `596.756` |

## M9-3: Weight-Shared Multi-Stream Batched Decode (`B=1,2,4,8`)

| Family | Batch `B` | Stream-0 Parity | Distinct Streams | Prefill (ms) | Decode (ms/step) | Per-Stream (tok/s) | Aggregate (tok/s) |
|---|---:|---|---|---:|---:|---:|---:|
| `c24` (`np=24`, `ngen=24`) | `1` | `EXACT` | `SINGLE` | `43.480` | `9.345` | `107.01` | `107.01` |
| `c24` (`np=24`, `ngen=24`) | `2` | `EXACT` | `2/2` | `60.679` | `36.552` | `27.36` | `54.72` |
| `c24` (`np=24`, `ngen=24`) | `4` | `EXACT` | `4/4` | `88.746` | `41.177` | `24.29` | `97.14` |
| `c24` (`np=24`, `ngen=24`) | `8` | `EXACT` | `8/8` | `129.455` | `50.395` | `19.84` | `158.74` |
| `lh` (`np=30`, `ngen=64`) | `1` | `PREFIX29_EXACT` | `SINGLE` | `46.076` | `9.512` | `105.13` | `105.13` |
| `lh` (`np=30`, `ngen=64`) | `2` | `PREFIX29_EXACT` | `2/2` | `64.832` | `36.890` | `27.11` | `54.21` |
| `lh` (`np=30`, `ngen=64`) | `4` | `PREFIX29_EXACT` | `4/4` | `95.912` | `41.981` | `23.82` | `95.28` |
| `lh` (`np=30`, `ngen=64`) | `8` | `PREFIX29_EXACT` | `8/8` | `182.673` | `51.992` | `19.23` | `153.87` |

## M9-4: Live `--resident --max-slots 4` HTTP/SSE & Real 8-Way Saturation

| Check | Measured Result |
|---|---|
| `GET /health` init | `PASS` (`"resident":true`, `"slots_max":4`, `"slots_busy":0`, `"vocab_loaded":1`) |
| Warm JSON (`c24`, `max_tokens=24`) | `PASS` (`0.522 s` wall, `EXACT` 24/24 golden tokens) |
| Warm SSE (`c24`, `max_tokens=24`) | `PASS` (`0.561 s` wall, `data: [DONE]`, `EXACT` 24/24 golden tokens) |
| 8 simultaneous real 256-tok `lh` requests (zero `simulate_busy`, zero `hold_ms`) | `PASS` (`n200=4`, `n200_exact=4` `PREFIX29_EXACT` 256 tokens, `n503=4` `server_busy`) |
| Post-saturation recovery (`c24`, `max_tokens=24`) | `PASS` (`0.552 s` wall, `EXACT`, `slots_busy=0`) |

## Reproduction
```sh
sh gpu/m9/gate.sh
M9_ALLOW_DIRTY=1 sh gpu/m9/pack-m9.sh amd /tmp/m9-packs
./build/omega-do-gpu run --slug gpu-mi325x1-256gb --region nyc2 --image gpu-amd-base \
  --ssh-key 61515889 --ttl 2700 --max-cents 5000 \
  --bundle /tmp/m9-packs/omega-m9-amd.tar.gz \
  --remote-cmd 'bash omega-m9-amd/run-m9.sh --arch amd --label mi325x --ttl-budget 2400; rc=$?; tar -czf /tmp/omega-results.tar.gz -C omega-m9-amd results-m9; exit $rc' \
  --out /tmp/m9-mi325x.tar.gz
```
