# NVIDIA H200 SXM 141GB Same-Box Head-to-Head Receipt: Pure-OM-2 vs vLLM vs SGLang (2026-12-13)

What this unlocks: Verified, same-box, token-for-token identical comparison of Pure Seeded Omega (`OM-2` `omega-e4`, zero CUDA, zero cuBLAS, zero Python, zero Docker) against both `vLLM` (`vllm/vllm-openai:latest`) and `SGLang` (`lmsysorg/sglang:latest`) running full 64-layer `Qwen/Qwen3.8-27B-FP8` on a live DigitalOcean **NVIDIA H200 SXM 141GB** (`atl1`). Pure-OM-2 runs from a single `21.0 MB` static ELF (`0 NEEDED`) with `12.18s` cold-to-tokens startup (**19x-21x faster** than vLLM/SGLang's `230.7s`/`259.9s` startup and **475x-768x smaller** than their `10.0 GB`/`16.2 GB` containers) and already reaches **54.5% of CUDA-graph vLLM/SGLang steady-state decode throughput** (`55.89 tok/s` vs `102.64` / `102.04 tok/s`) with 24/24 bit-identical token parity and `XID_DELTA=0`.

## Provenance & Audit Metadata

- **Hardware:** DigitalOcean `gpu-h200x1-141gb` (`atl1`, `gpu-h100x1-base`), NVIDIA H200 SXM (`143,771 MiB` HBM3E), Driver `580.196.11`, Linux `6.8.0-149-generic`
- **Droplet:** `id=629348262`, `remote_rc=0`, `destroyed=1`, `actual_cents=123` (`$1.23`), `DROPLETS count=0` post-run
- **Audit Scope:** `workload_scope=FULL_WORKLOAD_GPU_PASS`, `workload_kind=transformer`, `layers=64`, `payload_bytes=28991029248`, `XID_DELTA=0` (`xid_before=0`, `xid_after=0`)
- **Model Checkpoint:** `Qwen/Qwen3.8-27B-FP8`, pinned HF revision `017b9c7af6b5689d5dd426a76e0bc077eb5ca20a` (`66` shards including `mtp.safetensors` for vLLM/SGLang; `65` shards for Pure-OM-2; SHA-256 sealed in `results-h2h/weights-sha256.txt`)
- **Pure-OM-2 Binary:** `launch-nv-x86`, `21,043,358` bytes (`21.0 MB`), `NEEDED=0` (static ELF), `H2H_OMEGA_DETERMINISM=EXACT_256`
- **vLLM Container:** `vllm/vllm-openai:latest`, `9,998,305,618` bytes (`10.00 GB`), digest `vllm/vllm-openai@sha256:626d4b152473e627bf5e90e91e4e37a654e9e3701c27926e89acec55a6cc3c56`, VRAM `136,717 / 143,771 MiB`
- **SGLang Container:** `lmsysorg/sglang:latest`, `16,159,950,160` bytes (`16.16 GB`), digest `lmsysorg/sglang@sha256:02dea624d027bf1ecd8bbab4638b7c8481f8bb90a882c5b187e609c6b7110c97`, VRAM `123,664 / 143,771 MiB`

## Same-Box Head-to-Head Results (NVIDIA H200 SXM 141GB)

| Metric / Arm | Pure-OM-2 `omega-e4` | vLLM (`vllm-openai:latest`) | SGLang (`sglang:latest`) |
| :--- | ---: | ---: | ---: |
| Deployment Footprint | **21.0 MB (`0 NEEDED`)** | 10,000 MB (475x larger) | 16,160 MB (768x larger) |
| Cold-Start / Ready Time | **12.18 s** (load+run) | 230.73 s (server ready) | 259.85 s (server ready) |
| Resident VRAM Used | ~30 GiB (plan + weights) | 136,717 MiB (133.5 GiB) | 123,664 MiB (120.8 GiB) |
| `c24` Decode Throughput (`24/24`) | `55.894 tok/s` | `102.642 tok/s` | `102.044 tok/s` |
| `c24` Prefill / TTFT (`24` tok) | `300.251 ms` | `28.416 ms` | `46.797 ms` |
| `lh_r1..3` Decode Median (`256` tok) | `53.985 tok/s` (`EXACT_256`) | `102.354 tok/s` | `101.876 tok/s` |
| `lh_r1..3` Prefill / TTFT (`30` tok) | `307.999 ms` | `28.772 ms` | `46.689 ms` |
| `p256` Prefill (`256` tok) | `617.024 ms` | `32.771 ms` | `117.458 ms` |
| `p256` Decode (`16` tok) | `53.926 tok/s` | `102.504 tok/s` | `101.739 tok/s` |
| `c24` Output Parity (`24/24`) | `EXACT` (`C24_GOLDEN`) | `EXACT` text match | `EXACT` (`24/24` `output_ids`) |

## Honest Gap Analysis

- On NVIDIA Hopper H200, vLLM and SGLang use CUDA Graphs + cuBLAS/CUTLASS FP8 Tensor Core decode + FlashAttention prefill, giving `1.84x` faster steady-state decode than Pure-OM-2 `omega-e4`'s current non-graphed single-pass dispatch.
- Closing that remaining Hopper gap (persistent/graphed launch + FP8 W8A8 `HMMA`/`WGMMA` decode) is a clear, well-bounded next optimization target while preserving Pure-OM-2's `0 NEEDED` `21 MB` footprint and `19x-21x` faster cold start.

## Reproduction

```bash
sh gpu/h2h/gate.sh
sh gpu/h2h/pack-h2h.sh nv /tmp/h2h-nv
./build/omega-do-gpu run --slug gpu-h200x1-141gb --region atl1 --image gpu-h100x1-base \
  --ssh-key 61515889 --ttl 2400 --max-cents 5000 \
  --bundle /tmp/h2h-nv/omega-h2h-nv.tar.gz \
  --remote-cmd "bash omega-h2h-nv/run-h2h.sh --arch nv --engines both" \
  --out /tmp/m8-h200.tar.gz
```
