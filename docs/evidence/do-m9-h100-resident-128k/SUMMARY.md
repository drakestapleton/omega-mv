# Milestone 9 Live Cloud Qualification: NVIDIA H100 SXM5 80GB (Zero-CUDA Resident Serving, B=1..8 Batched Decode, 64K Filled Context)

## What This Unlocks
Pure Seeded Omega (`OM-2`, zero `libcuda.so`, zero PTX at runtime, 47 embedded SM90 SASS kernels) now passes all `47/47` kernel unit tests on live NVIDIA H100 SXM5 80GB silicon, serves `Qwen/Qwen3.8-27B-FP8` (`28,991,029,248` bytes) from resident VRAM in `1.082 s` warm SSE (`1.284 s` warm JSON), enforces real `HTTP 503` saturation under 8 simultaneous 256-token requests (`4` real `HTTP 200` + `4` real `HTTP 503` with zero `simulate_busy`), verifies exact chunk invariance (`1x24 == 3x8`, `1x30 == 2x15 == 3x10`) and weight-shared `B=1..8` stream-0 parity, and completes real filled long-context prefill through `65,536` actual tokens inside 80GB HBM3 with `XID_DELTA=0`.

## Receipt & Hardware Scope

| Field | Value |
|---|---|
| Status | `FULL_WORKLOAD_GPU_PASS` |
| Long-Context Scope | `1,024` through `65,536` actual prompt tokens measured; `131,072` skipped by droplet TTL guard (`elapsed=772s`, `est_128k=1992s > budget=2400s`) |
| Workload | `workload_kind=transformer`, `Qwen/Qwen3.8-27B-FP8` (`HF rev 017b9c7af6b5689d5dd426a76e0bc077eb5ca20a`, 65 weight shards) |
| Payload | `payload_bytes=28991029248` |
| Hardware | DigitalOcean NVIDIA H100 SXM5 80GB (`gpu-h100x1-80gb`, `ams3`, `gpu-h100x1-base`) |
| Droplet & Spend | `629377747` (`$1.27`, `17m18s`, `remote_rc=0`, `destroyed=1`) |
| Telemetry | `XID_DELTA=0`, `AMD_RAS_DELTA=0` |

## M9-1: Kernel Self-Test, Chunk-Invariance Parity & Negative Control

| Check | Result |
|---|---|
| Embedded SM90 kernel self-test (`--kernel-test`) | `PASS` (`47/47`, including 4 new chunk kernels) |
| Corrupted `OMPLAN03` negative control | `PASS` (`rc=64`, refused before GPU submit) |
| `c24` chunk invariance (`1x24` `omega-e4` vs `3x8` `omega-e4-c8`) | `PASS` (`EXACT` 24/24 golden token parity) |
| `lh` chunk invariance (`1x30` vs `2x15` vs `3x10`, `ngen=256`) | `PASS` (`EXACT_256`, 256/256 identical tokens, `PREFIX29_EXACT`) |

## M9-2: True Filled Long-Context Sweep (`omega-e4-c512`, `ngen=16`)

| Actual Prompt Tokens | Status | Determinism | Prefill (ms) | Prefill (tok/s) | Decode (ms/tok) | Decode (tok/s) | Wall (s) |
|---:|---|---|---:|---:|---:|---:|---:|
| `1,024` | `PASS` | `REPEAT_EXACT` | `1725.211` | `593.55` | `22.614` | `44.22` | `14.568` |
| `8,192` | `PASS` | `REPEAT_EXACT` | `16311.332` | `502.23` | `22.847` | `43.77` | `29.053` |
| `32,768` | `PASS` | `SINGLE` | `120735.491` | `271.40` | `29.731` | `33.64` | `133.488` |
| `65,536` | `PASS` | `SINGLE` | `393169.776` | `166.69` | `39.915` | `25.05` | `407.265` |
| `131,072` | `SKIPPED_TTL_GUARD` | `N/A` | `0` | `0` | `0` | `0` | `0` (TTL guard: `elapsed=772s`, `est_128k=1992s > budget=2400s`) |

## M9-3: Weight-Shared Multi-Stream Batched Decode (`B=1,2,4,8`)

| Family | Batch `B` | Stream-0 Parity | Distinct Streams | Prefill (ms) | Decode (ms/step) | Per-Stream (tok/s) | Aggregate (tok/s) |
|---|---:|---|---|---:|---:|---:|---:|
| `c24` (`np=24`, `ngen=24`) | `1` | `EXACT` | `SINGLE` | `346.249` | `19.999` | `50.00` | `50.00` |
| `c24` (`np=24`, `ngen=24`) | `2` | `EXACT` | `2/2` | `404.419` | `122.636` | `8.15` | `16.31` |
| `c24` (`np=24`, `ngen=24`) | `4` | `EXACT` | `4/4` | `478.475` | `145.117` | `6.89` | `27.56` |
| `c24` (`np=24`, `ngen=24`) | `8` | `EXACT` | `7/8` | `475.152` | `174.332` | `5.74` | `45.89` |
| `lh` (`np=30`, `ngen=64`) | `1` | `PREFIX29_EXACT` | `SINGLE` | `316.653` | `20.411` | `48.99` | `48.99` |
| `lh` (`np=30`, `ngen=64`) | `2` | `PREFIX29_EXACT` | `2/2` | `414.689` | `120.093` | `8.33` | `16.65` |
| `lh` (`np=30`, `ngen=64`) | `4` | `PREFIX29_EXACT` | `4/4` | `483.678` | `143.581` | `6.96` | `27.86` |
| `lh` (`np=30`, `ngen=64`) | `8` | `PREFIX29_EXACT` | `8/8` | `537.948` | `178.356` | `5.61` | `44.85` |

## M9-4: Live `--resident --max-slots 4` HTTP/SSE & Real 8-Way Saturation

| Check | Measured Result |
|---|---|
| `GET /health` init | `PASS` (`"resident":true`, `"slots_max":4`, `"slots_busy":0`, `"vocab_loaded":1`) |
| Warm JSON (`c24`, `max_tokens=24`) | `PASS` (`1.284 s` wall, `EXACT` 24/24 golden tokens) |
| Warm SSE (`c24`, `max_tokens=24`) | `PASS` (`1.082 s` wall, `data: [DONE]`, `EXACT` 24/24 golden tokens) |
| 8 simultaneous real 256-tok `lh` requests (zero `simulate_busy`, zero `hold_ms`) | `PASS` (`n200=4`, `n200_exact=4` `PREFIX29_EXACT` 256 tokens, `n503=4` `server_busy`, `25.360 s` burst wall) |
| Post-saturation recovery (`c24`, `max_tokens=24`) | `PASS` (`1.083 s` wall, `EXACT`, `slots_busy=0`) |

## Reproduction
```sh
sh gpu/m9/gate.sh
M9_ALLOW_DIRTY=1 sh gpu/m9/pack-m9.sh nv /tmp/m9-packs
./build/omega-do-gpu run --slug gpu-h100x1-80gb --region ams3 --image gpu-h100x1-base \
  --ssh-key 61515889 --ttl 2700 --max-cents 5000 \
  --bundle /tmp/m9-packs/omega-m9-nv.tar.gz \
  --remote-cmd 'bash omega-m9-nv/run-m9.sh --arch nv --label h100 --ttl-budget 2400; rc=$?; tar -czf /tmp/omega-results.tar.gz -C omega-m9-nv results-m9; exit $rc' \
  --out /tmp/m9-h100.tar.gz
```
