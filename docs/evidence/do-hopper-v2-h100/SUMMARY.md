# DigitalOcean NVIDIA H100 SXM5 80GB Pure Seeded OM-2 v2 (`OMPLAN02` / `omega-e4`) Qualification

## Scope & Outcome
- **GPU Scope Label:** `FULL_WORKLOAD_GPU_PASS` (`workload_kind=transformer`, `payload_bytes=28991029248`, full 64-layer `Qwen/Qwen3.8-27B-FP8` inference, 128K KV cache, 256-token batched `HMMA.16816` Tensor Core prefill, live `omega-serve-nv` OpenAI HTTP/SSE + HTTP `503` overload control, and 43/43 SM90 kernel unit gate with live HBM3 bandwidth probes).
- **Hardware:** DigitalOcean `gpu-h100x1-80gb` (`ams3`, droplet ID `629340543`, `destroyed=1`, `actual_cents=37`, `$0.37`), NVIDIA H100 SXM5 80GB (`sm_90`), Linux `6.8.0-149-generic`, NVIDIA Open Kernel Module `580.196.11`, zero `libcuda.so` / zero CUDA runtime / zero Python on inference hot path (`ldd.txt`).
- **Kernel Safety:** `XID_DELTA=0` (`xid_before=0`, `xid_after=0`).
- **Model Weights:** `Qwen/Qwen3.8-27B-FP8` rev `017b9c7af6b5689d5dd426a76e0bc077eb5ca20a` (65 safetensors shards, sealed in `weights-sha256.txt`).

## 43-Kernel SM90 Live VRAM Unit Gate & HBM3 Bandwidth
- **Unit Gate:** `KTEST_SUMMARY=PASS passed=43/43` (`STAGE_H2_KTEST=PASS passed=43/43`).

| Kernel | Mean Latency (us) | Measured HBM3 Bandwidth (GB/s) |
| --- | ---: | ---: |
| `bf16gemv_e3` (16384x5120) | 79 | 2,123 |
| `fp8gemv_gate_up_silu` (17408x5120) | 85 | 2,097 |
| `fp8gemv_b128f_k17408_e4` (5120x17408) | 56 | 1,591 |
| `fp8gemv_b128f_k5120_e4` (12288x5120) | 49 | 1,283 |
| `fp8gemv_b128f_k6144_e4` (5120x6144) | 34 | 925 |

## Same-Box `v1` (`OMPLAN01`) vs `v2` (`OMPLAN02` / `omega-e4`) 64-Layer Inference Results

| Arm | Mode | Golden Verification | Prefill (ms) | Decode (ms/tok) | Decode (tok/s) | Steps |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| `v1-c24` | `omega` (`OMPLAN01`) | `EXACT` (24/24) | 1304.129 | 49.887 | 20.045 | 23 |
| `e4-c24` | `omega-e4` (`OMPLAN02`) | `EXACT` (24/24) | 305.800 | 19.559 | 51.126 | 23 |
| `e4-r1` | `omega-e4` (`OMPLAN02`) | `PREFIX29_EXACT` | 299.189 | 20.329 | 49.191 | 255 |
| `e4-r2` | `omega-e4` (`OMPLAN02`) | `PREFIX29_EXACT` | 320.216 | 20.318 | 49.217 | 255 |
| `e4-r3` | `omega-e4` (`OMPLAN02`) | `PREFIX29_EXACT` | 288.743 | 20.286 | 49.295 | 255 |
| `e4-128k` | `omega-e4` (`OMPLAN02`) | `PREFIX29_EXACT` | 309.485 | 20.934 | 47.770 | 255 |
| `e4-p256` | `omega-e4` (`OMPLAN02`) | `PASS` (256-tok batched prefill) | 613.568 | 20.159 | 49.605 | 15 |

- **Same-Box Speedup (`e4-c24` vs `v1-c24`):** `2.55x` decode (`20.045 -> 51.126 tok/s`), `4.26x` prefill (`1304.129 -> 305.800 ms`).
- **Determinism:** `STAGE_H2_DETERMINISM=EXACT_256` (`e4-r1 == e4-r2 == e4-r3 == e4-128k` across all 256 generated tokens).
- **Negative Control:** `STAGE_H2_NEG_BAD_PLAN=PASS rc=64` (corrupted plan magic rejected fail-closed).
- **Live OpenAI Server (`omega-serve-nv`):** `STAGE_H2_SERVE_LIVE=PASS health=200 models=200 json_c24=EXACT sse=DONE overload_503=503`.
- **Same-Box vLLM H2H:** `NOT_RUN` (`vllm_not_preinstalled_on_image`; scheduled for Milestone 8).

## Reproduction Command
```sh
sh gpu/nvidia/hopper/infer/gate.sh
sh gpu/nvidia/hopper/session-h2/pack.sh /tmp/h2v2-bundle
./build/omega-do-gpu run --slug gpu-h100x1-80gb --region ams3 --image gpu-h100x1-base \
  --ssh-key 61515889 --ttl 1800 --max-cents 5000 \
  --bundle /tmp/h2v2-bundle/hopper-session-h2-bundle.tar.gz \
  --remote-cmd "tar -xzf /tmp/omega-bundle.tar.gz -C /tmp && sh /tmp/hopper-session-h2-bundle/run-session-h2.sh" \
  --out /tmp/h2v2-m7-3b-h100.tar.gz
```
