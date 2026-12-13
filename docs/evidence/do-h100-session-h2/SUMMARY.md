# NVIDIA Hopper (sm_90) Qwen3.8-27B-FP8 Session H2 Hardware Receipt (2026-12-13)

What this unlocks: Pure seeded Omega (`OM-2`) now executes full 64-layer `Qwen/Qwen3.8-27B-FP8` hybrid DeltaNet/GQA inference and serves live OpenAI-compatible HTTP/SSE requests (`omega-serve-nv`) directly on NVIDIA Hopper silicon from static x86-64 ELFs (`launch-nv-x86`, `omega-serve-nv`, `emit-plan-x86`, zero `NEEDED` dynamic libraries, zero `libcuda.so`, zero `libcudart.so`, zero `ptxas` at runtime) over `/dev/nvidiactl`, `/dev/nvidia0`, and `/dev/nvidia-uvm`. Across live DigitalOcean hardware, all 18 `sm_90` SASS kernels passed on both NVIDIA H200 SXM 141GB (`atl1`, Burst M4-1c) and NVIDIA H100 SXM5 80GB (`nyc2`, Burst M4-2) with `XID_DELTA=0`, bit-exact `c24` and `256`-token determinism across repeated runs and `128K` context allocation, `50.037 ms/tok` (`19.985 tok/s`) on `c24` and `50.610 ms/tok` (`19.759 tok/s` mean) on 256-token decode, plus live HTTP `/health`, `/v1/models`, JSON `c24`, SSE `[DONE]`, and `503 server_busy` backpressure.

- **Winning full Session H2 target (Burst M4-2):** DigitalOcean `gpu-h100x1-80gb` (`nyc2`, droplet ID `629314080`, `destroyed=1`, `actual_cents=43`), `NVIDIA H100 SXM5 80GB` (`81559 MiB` FB, `131072 MiB` BAR1, PCIe Gen5 x16 `32GT/s`), Linux `6.8.0-149-generic`, NVIDIA Open Kernel Module `580.196.11`. (Primary `atl1` `gpu-h200x1-141gb` request returned HTTP `422` `Size is not available in this region`, triggering the planned `nyc2` H100 fallback at `$0.00` charge.)
- **Live H200 SXM 141GB 18-kernel verification (Burst M4-1c):** DigitalOcean `gpu-h200x1-141gb` (`atl1`, droplet ID `629313711`, `destroyed=1`, `actual_cents=10`) passed all `18/18` SM90 kernels on live HBM3e VRAM (`KTEST_SUMMARY=PASS passed=18/18`, `STAGE_H2_KTEST=PASS passed=18/18`, `XID_DELTA=0`).
- **Source & bundle:** `gpu/nvidia/hopper/{context.om,qmd.om,infer/sm90_q38_k1.om,infer/sm90_q38_k2.om,infer/sm90_q38_k3.om,infer/sm90_q38_table.om,infer/launch_nv.om,infer/gate.sh,serve/omega_serve_nv.om,session-h2/pack.sh,session-h2/run-session-h2.sh}`, `hopper-session-h2-bundle.tar.gz` SHA-256 `2d94f3a5aa78b2a85c3dbb1f0de5d3858788ef99e6310c65411bd2fdc5346ef2`.
- **Spend accounting (DO hard cap `$50.00`):** M4 Bursts 1a (`$0.10`, droplet `629311255`), 1b (`$0.14`, droplet `629311865`), 1c (`$0.10`, droplet `629313711`), 2a (`$0.00` HTTP 422), and 2b (`$0.43`, droplet `629314080`) total `$0.77` (`77` cents); cumulative DO spend across M1-M4 is `$2.72` (`272` cents, `$47.28` remaining), `0` active droplets (`DROPLETS count=0`).
- **Clean telemetry & Zero-CUDA ELF proof:** `XID_BEFORE=0`, `XID_AFTER=0`, `XID_DELTA=0`, zero `stderr` bytes across all kernel test and inference arms, and `ldd.txt` (`file` + `ldd` + `readelf -d`) confirms `emit-plan-x86`, `launch-nv-x86`, and `omega-serve-nv` are statically linked x86-64 ELFs with `not a dynamic executable` and no dynamic section.

## 1. Stage H2-0b: 18-Kernel SM90 Live VRAM Gate

- **Audit metadata:** `workload_scope=MICROKERNEL_SASS_PASS`, `workload_kind=sm90_q38_kernels`, `code_bytes=49408`, `kernels=18`, `XID_DELTA=0`.

| Target | Burst / Droplet | Passed | XID Delta | Result |
| :--- | :--- | :--- | :--- | :--- |
| `gpu-h200x1-141gb` (`atl1`) | M4-1c (`629313711`) | `18/18` (`argmax_final..step_advance`) | `0` | `STAGE_H2_KTEST=PASS` |
| `gpu-h100x1-80gb` (`nyc2`) | M4-2 (`629314080`) | `18/18` (`argmax_final..step_advance`) | `0` | `STAGE_H2_KTEST=PASS` |

## 2. Stage H2-1 & Stage H2-2: Qwen3.8-27B-FP8 Live H100 Inference & Determinism

- **Audit metadata:** `workload_scope=FULL_WORKLOAD_GPU_PASS`, `workload_kind=transformer`, `layers=64`, `tokens=286`, `payload_bytes=30166540000`, `XID_DELTA=0`.
- **Weights provenance:** `Qwen/Qwen3.8-27B-FP8` revision `017b9c7af6b5689d5dd426a76e0bc077eb5ca20a`, `65` safetensors weight shards + `config.json` + `tokenizer.json` + `model.safetensors.index.json` sealed in `weights-sha256.txt` (`STAGE_H2_1_WEIGHTS=PASS`).

| Arm | Prompt / Context Cap | Gen Steps | Golden / Parity | Prefill (`ms`) | Decode (`ms/tok`) | Decode (`tok/s`) |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `warmup-c24` | `24` / `64` | `23` (`24` total) | `EXACT` | `1363.529` | `50.098` | `19.961` |
| `nv-r1` | `30` / `286` | `255` (`256` total) | `PREFIX29_EXACT` | `1673.963` | `50.618` | `19.756` |
| `nv-r2` | `30` / `286` | `255` (`256` total) | `PREFIX29_EXACT` | `1649.332` | `50.599` | `19.763` |
| `nv-r3` | `30` / `286` | `255` (`256` total) | `PREFIX29_EXACT` | `1619.839` | `50.614` | `19.757` |
| `nv-128k` | `30` / `131072` | `255` (`256` total) | `PREFIX29_EXACT` | `1679.026` | `51.221` | `19.523` |
| `nv-c24` | `24` / `64` | `23` (`24` total) | `EXACT` | `1306.887` | `50.037` | `19.985` |
| `nv-p256` | `256` / `512` | `15` (`16` total) | `SKIP` (throughput probe) | `13071.384` | `50.620` | `19.755` |

- **Determinism:** `STAGE_H2_DETERMINISM=EXACT_256` (`ids-nv-r1.txt`, `ids-nv-r2.txt`, `ids-nv-r3.txt`, and `ids-nv-128k.txt` are byte-identical across all 256 generated tokens).
- **Negative control (corrupted plan header):** `STAGE_H2_NEG_BAD_PLAN=PASS rc=64` (`neg-bad-plan.stdout`).

## 3. Stage H2-3 & Stage H2-4: Live `omega-serve-nv` HTTP/SSE & Bounded H2H Status

| Check | Endpoint / Target | Result |
| :--- | :--- | :--- |
| Health check | `GET /health` (`:18099`) | `200`, `{"status":"ok","engine":"omega-nv-sm90","model":"Qwen/Qwen3.8-27B-FP8","slots_busy":0,"slots_max":4,"vocab_loaded":1}` |
| Models list | `GET /v1/models` (`:18099`) | `200`, `owned_by=omega-nv`, `context_window=131072` |
| JSON completion | `POST /v1/chat/completions` (`c24`, `stream=false`) | `200`, exact 24 golden tokens (`"```c\nint max(int a, int b) {\n    return (a > b) ? a : b"`) |
| SSE stream completion | `POST /v1/chat/completions` (`c24`, `stream=true`) | `200`, token-identical SSE delta + `data: [DONE]` |
| Overload backpressure | `POST /v1/chat/completions` (`simulate_busy=true`) | `503`, `{"error":{"message":"server_busy","type":"server_busy","code":"server_busy"}}` |
| Bounded vLLM NVIDIA H2H | `gpu-h100x1-base` image | `NOT_RUN` (`vllm_not_preinstalled_on_image`) |

## 4. Reproducible Gates & Checksums

- **Offline gates:**
  - `sh gpu/nvidia/hopper/gate.sh` -> `H100_OFFLINE_GATE=PASS units=4 kernels=3 neg_controls=6`
  - `sh gpu/nvidia/hopper/infer/gate.sh` -> `HOPPER_INFER_GATE=PASS units=8 kernels=18 neg_controls=2` (`LAUNCH_NV_DRY=PASS kernels=18 bytes=49408`)
- **Bundle gate:** `sh gpu/nvidia/hopper/session-h/pack.sh` (M3) and `sh gpu/nvidia/hopper/session-h2/pack.sh /tmp/h2-session-live && sh /tmp/h2-session-live/hopper-session-h2-bundle/run-session-h2.sh --dry` -> `SESSION_H2_DRY_GATE=PASS`.
- **Checksum verification (from repo root):**
  - `(cd docs/evidence/do-h100-session-h2 && sha256sum -c SHA256SUMS)`
  - `sha256sum -c docs/evidence/do-h100-session-h2/SHA256SUMS.txt`
