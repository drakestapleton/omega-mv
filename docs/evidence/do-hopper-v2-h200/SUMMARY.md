# DigitalOcean NVIDIA H200 SXM 141GB Pure Seeded OM-2 v2 (`OMPLAN02` / `omega-e4`) Qualification

## Scope & Outcome
- **GPU Scope Label:** `FULL_WORKLOAD_GPU_PASS` (`workload_kind=transformer`, `payload_bytes=28991029248`, full 64-layer `Qwen/Qwen3.8-27B-FP8` inference, 128K KV cache, 256-token batched `HMMA.16816` Tensor Core prefill, live `omega-serve-nv` OpenAI HTTP/SSE + HTTP `503` overload control, and 43/43 SM90 kernel unit gate with live HBM3e bandwidth probes).
- **Hardware:** DigitalOcean `gpu-h200x1-141gb` (`atl1`, droplet ID `629339675`, `destroyed=1`, `actual_cents=37`, `$0.37`), NVIDIA H200 SXM 141GB (`sm_90`), Linux `6.8.0-149-generic`, NVIDIA Open Kernel Module `580.196.11`, zero `libcuda.so` / zero CUDA runtime / zero Python on inference hot path (`ldd.txt`).
- **Kernel Safety:** `XID_DELTA=0` (`xid_before=0`, `xid_after=0`).
- **Model Weights:** `Qwen/Qwen3.8-27B-FP8` rev `017b9c7af6b5689d5dd426a76e0bc077eb5ca20a` (65 safetensors shards, sealed in `weights-sha256.txt`).

## 43-Kernel SM90 Live VRAM Unit Gate & HBM3e Bandwidth
- **Unit Gate:** `KTEST_SUMMARY=PASS passed=43/43` (`STAGE_H2_KTEST=PASS passed=43/43`).

| Kernel | Mean Latency (us) | Measured HBM3e Bandwidth (GB/s) |
| --- | ---: | ---: |
| `bf16gemv_e3` (16384x5120) | 64 | 2,621 |
| `fp8gemv_gate_up_silu` (17408x5120) | 73 | 2,441 |
| `fp8gemv_b128f_k17408_e4` (5120x17408) | 48 | 1,856 |
| `fp8gemv_b128f_k5120_e4` (12288x5120) | 45 | 1,398 |
| `fp8gemv_b128f_k6144_e4` (5120x6144) | 31 | 1,014 |

## Same-Box `v1` (`OMPLAN01`) vs `v2` (`OMPLAN02` / `omega-e4`) 64-Layer Inference Results

| Arm | Mode | Golden Verification | Prefill (ms) | Decode (ms/tok) | Decode (tok/s) | Steps |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| `v1-c24` | `omega` (`OMPLAN01`) | `EXACT` (24/24) | 1336.490 | 47.683 | 20.972 | 23 |
| `e4-c24` | `omega-e4` (`OMPLAN02`) | `EXACT` (24/24) | 272.730 | 17.867 | 55.968 | 23 |
| `e4-r1` | `omega-e4` (`OMPLAN02`) | `PREFIX29_EXACT` | 343.169 | 18.532 | 53.960 | 255 |
| `e4-r2` | `omega-e4` (`OMPLAN02`) | `PREFIX29_EXACT` | 275.158 | 18.528 | 53.973 | 255 |
| `e4-r3` | `omega-e4` (`OMPLAN02`) | `PREFIX29_EXACT` | 307.614 | 18.536 | 53.949 | 255 |
| `e4-128k` | `omega-e4` (`OMPLAN02`) | `PREFIX29_EXACT` | 308.108 | 19.148 | 52.225 | 255 |
| `e4-p256` | `omega-e4` (`OMPLAN02`) | `PASS` (256-tok batched prefill) | 615.132 | 18.504 | 54.042 | 15 |

- **Same-Box Speedup (`e4-c24` vs `v1-c24`):** `2.67x` decode (`20.972 -> 55.968 tok/s`), `4.90x` prefill (`1336.490 -> 272.730 ms`).
- **Determinism:** `STAGE_H2_DETERMINISM=EXACT_256` (`e4-r1 == e4-r2 == e4-r3 == e4-128k` across all 256 generated tokens).
- **Negative Control:** `STAGE_H2_NEG_BAD_PLAN=PASS rc=64` (corrupted plan magic rejected fail-closed).
- **Live OpenAI Server (`omega-serve-nv`):** `STAGE_H2_SERVE_LIVE=PASS health=200 models=200 json_c24=EXACT sse=DONE overload_503=503`.
- **Same-Box vLLM H2H:** `NOT_RUN` (`vllm_not_preinstalled_on_image`; scheduled for Milestone 8).

## Reproduction Command
```sh
sh gpu/nvidia/hopper/infer/gate.sh
sh gpu/nvidia/hopper/session-h2/pack.sh /tmp/h2v2-bundle
./build/omega-do-gpu run --slug gpu-h200x1-141gb --region atl1 --image gpu-h100x1-base \
  --ssh-key 61515889 --ttl 1800 --max-cents 5000 \
  --bundle /tmp/h2v2-bundle/hopper-session-h2-bundle.tar.gz \
  --remote-cmd "tar -xzf /tmp/omega-bundle.tar.gz -C /tmp && sh /tmp/hopper-session-h2-bundle/run-session-h2.sh" \
  --out /tmp/h2v2-m7-2-h200.tar.gz
```
