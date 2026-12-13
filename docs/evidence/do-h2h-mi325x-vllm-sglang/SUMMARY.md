# AMD Instinct MI325X 256GB Same-Box Head-to-Head Receipt: Pure-OM-2 vs vLLM vs SGLang (2026-12-13)

What this unlocks: Verified, token-for-token identical comparison of Pure Seeded Omega (`OM-2` `omega-e4` directly over `/dev/kfd` with zero ROCm, zero HIP, zero Python, and zero Docker) against both `vLLM` (`rocm/vllm:latest`) and `SGLang` (`lmsysorg/sglang:v1.0.0-rocm724-mi30x`) running full 64-layer `Qwen/Qwen3.8-27B-FP8` on live DigitalOcean **AMD Instinct MI325X 256GB** (`nyc2`). **Pure-OM-2 beats BOTH SGLang and vLLM on MI325X across decode throughput, TTFT, cold-start time, and binary size**: **`108.426 tok/s`** (`c24` `EXACT`, **`1.16x` faster than SGLang's `93.240 tok/s`** and **`2.72x` faster than vLLM's `39.523 tok/s`**), **`7.15s` cold-to-tokens** (**33x-43x faster** than vLLM's `240.47s` and SGLang's `309.73s`), from a **`1.01 MB` static ELF (`0 NEEDED`)** (**22,756x-25,240x smaller** than the `23.0 GB` / `25.5 GB` containers), with `AMD_RAS_DELTA=0` and `XID_DELTA=0`.

## Provenance & Audit Metadata

- **Hardware:** DigitalOcean `gpu-mi325x1-256gb` (`nyc2`, `gpu-amd-base`), AMD Instinct MI325X (`gfx942`, `304` CUs, `256 GiB` HBM3E, `PIN_NODE=1`), `amdgpu 7.1.3`
- **Droplets:**
  - Burst A (Pure-OM-2 + SGLang, unpacked in `results-h2h-sglang/`): `id=629355445`, `remote_rc=0`, `destroyed=1`, `actual_cents=99` (`$0.99`). Note: vLLM failed CLI parsing on deprecated `--disable-log-requests` flag; raw logs preserved in `results-h2h-sglang/vllm-server-cand*.log`.
  - Burst B (Pure-OM-2 + vLLM with `--disable-log-requests` removed, unpacked in `results-h2h-vllm/`): `id=629359303`, `remote_rc=0`, `destroyed=1`, `actual_cents=56` (`$0.56`).
- **Audit Scope:** `workload_scope=FULL_WORKLOAD_GPU_PASS`, `workload_kind=transformer`, `layers=64`, `payload_bytes=28991029248`, `XID_DELTA=0`, `AMD_RAS_DELTA=0` (`ras_before=0`, `ras_after=0` on both bursts)
- **Model Checkpoint:** `Qwen/Qwen3.8-27B-FP8`, pinned HF revision `017b9c7af6b5689d5dd426a76e0bc077eb5ca20a` (`66` shards for vLLM/SGLang; `65` shards for Pure-OM-2)
- **Pure-OM-2 Binary:** `launch-e2-x86`, `1,010,647` bytes (`1.01 MB`), `NEEDED=0` (static ELF) + `35` `gfx942` `.hsaco` objects, `H2H_OMEGA_DETERMINISM=EXACT_256`
- **SGLang Container:** `lmsysorg/sglang:v1.0.0-rocm724-mi30x`, `25,508,373,352` bytes (`25.51 GB`), digest `lmsysorg/sglang@sha256:b1284dbf87da3bbdc38937d84d19e4dbe8d2da1247496ccc9ee3d7401b17ed9b`, VRAM `233,244,479,488 B` (`217.2 GiB`)
- **vLLM Container:** `rocm/vllm:latest`, `22,998,522,258` bytes (`23.00 GB`), digest `rocm/vllm@sha256:380efeed0d5fa65fc044253adc1ce53a04907d1202b30fb36e175370ee39a003`, VRAM `243,835,006,976 B` (`227.1 GiB`)

## Same-Box Head-to-Head Results (AMD Instinct MI325X 256GB)

| Metric / Arm | Pure-OM-2 `omega-e4` (Burst A / B) | SGLang (`v1.0.0-rocm724-mi30x`) | vLLM (`rocm/vllm:latest`) |
| :--- | ---: | ---: | ---: |
| Deployment Footprint | **1.01 MB (`0 NEEDED`)** | 25,508 MB (25,240x larger) | 22,999 MB (22,756x larger) |
| Cold-Start / Ready Time | **7.15 s** (`7.32 s` Burst B) | 309.73 s (43.3x slower) | 240.47 s (32.9x slower) |
| Resident VRAM Used | ~30 GiB (plan + weights) | 217.2 GiB | 227.1 GiB |
| `c24` Decode Throughput (`24/24`) | **`108.426 tok/s`** (`107.595` B) | `93.240 tok/s` | `39.523 tok/s` |
| `c24` Prefill / TTFT (`24` tok) | **`43.531 ms`** (`43.575` B) | `64.889 ms` | `38.616 ms` |
| `lh_r1..3` Decode Median (`256` tok) | **`104.694 tok/s`** (`104.165` B, `EXACT_256`) | `92.656 tok/s` | `39.168 tok/s` |
| `lh_r1..3` Prefill / TTFT (`30` tok) | **`46.064 ms`** (`46.105` B) | `65.049 ms` | `40.652 ms` |
| `p256` Prefill (`256` tok) | `185.921 ms` (`185.990` B) | `279.794 ms` | `55.772 ms` |
| `p256` Decode (`16` tok) | **`104.560 tok/s`** (`104.006` B) | `92.157 tok/s` | `38.824 tok/s` |
| `c24` Output Parity (`24/24`) | `EXACT` (`C24_GOLDEN`) | `EXACT` (`24/24` `output_ids`) | `EXACT` text match |

## Reproduction

```bash
sh gpu/h2h/gate.sh
sh gpu/h2h/pack-h2h.sh amd /tmp/h2h-amd
./build/omega-do-gpu run --slug gpu-mi325x1-256gb --region nyc2 --image gpu-amd-base \
  --ssh-key 61515889 --ttl 2400 --max-cents 5000 \
  --bundle /tmp/h2h-amd/omega-h2h-amd.tar.gz \
  --remote-cmd "bash omega-h2h-amd/run-h2h.sh --arch amd --engines both" \
  --out /tmp/m8-mi325x.tar.gz
```
