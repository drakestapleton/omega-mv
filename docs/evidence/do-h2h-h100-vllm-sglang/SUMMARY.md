# NVIDIA H100 SXM5 80GB Same-Box Head-to-Head Receipt: Pure-OM-2 vs vLLM vs SGLang (2026-12-13)

What this unlocks: Verified, token-for-token identical comparison of Pure Seeded Omega (`OM-2` `omega-e4`, zero CUDA, zero cuBLAS, zero Python, zero Docker) against both `vLLM` (`vllm/vllm-openai:latest`, `--max-num-seqs 256` required on 80GB VRAM) and `SGLang` (`lmsysorg/sglang:latest`) running full 64-layer `Qwen/Qwen3.8-27B-FP8` on live DigitalOcean **NVIDIA H100 SXM5 80GB** (`ams3`). Pure-OM-2 delivers **`51.271 tok/s`** (`c24` `EXACT`, `60.2%-60.5%` of CUDA-graph vLLM/SGLang's `84.80`/`85.18 tok/s`) from a `21.0 MB` static ELF (`0 NEEDED`) in `12.40s` cold-to-tokens (**19x-21x faster** startup than vLLM's `238.74s` and SGLang's `257.92s`), with `XID_DELTA=0` across both bursts.

## Provenance & Audit Metadata

- **Hardware:** DigitalOcean `gpu-h100x1-80gb` (`ams3`, `gpu-h100x1-base`), NVIDIA H100 SXM5 (`81,559 MiB` HBM3), Driver `580.196.11`, Linux `6.8.0-149-generic`
- **Droplets:**
  - Burst A (Pure-OM-2 + SGLang, unpacked in `results-h2h-sglang/`): `id=629351498`, `remote_rc=0`, `destroyed=1`, `actual_cents=103` (`$1.03`). Note: vLLM default `--max-num-seqs 1024` exceeded the 80GB H100's 905 Mamba cache blocks; preserved raw in `results-h2h-sglang/vllm-server.log`.
  - Burst B (Pure-OM-2 + vLLM with `--max-num-seqs 256`, unpacked in `results-h2h-vllm/`): `id=629353940`, `remote_rc=0`, `destroyed=1`, `actual_cents=75` (`$0.75`).
- **Audit Scope:** `workload_scope=FULL_WORKLOAD_GPU_PASS`, `workload_kind=transformer`, `layers=64`, `payload_bytes=28991029248`, `XID_DELTA=0` (`xid_before=0`, `xid_after=0` on both bursts)
- **Model Checkpoint:** `Qwen/Qwen3.8-27B-FP8`, pinned HF revision `017b9c7af6b5689d5dd426a76e0bc077eb5ca20a` (`66` shards for vLLM/SGLang; `65` shards for Pure-OM-2)
- **Pure-OM-2 Binary:** `launch-nv-x86`, `21,043,358` bytes (`21.0 MB`), `NEEDED=0` (static ELF), `H2H_OMEGA_DETERMINISM=EXACT_256`
- **vLLM Container:** `vllm/vllm-openai:latest`, `9,998,305,618` bytes (`10.00 GB`), digest `vllm/vllm-openai@sha256:626d4b152473e627bf5e90e91e4e37a654e9e3701c27926e89acec55a6cc3c56`, VRAM `77,859 / 81,559 MiB`
- **SGLang Container:** `lmsysorg/sglang:latest`, `16,159,950,160` bytes (`16.16 GB`), digest `lmsysorg/sglang@sha256:02dea624d027bf1ecd8bbab4638b7c8481f8bb90a882c5b187e609c6b7110c97`, VRAM `66,144 / 81,559 MiB`

## Same-Box Head-to-Head Results (NVIDIA H100 SXM5 80GB)

| Metric / Arm | Pure-OM-2 `omega-e4` (Burst B / A) | vLLM (`--max-num-seqs 256`) | SGLang (`sglang:latest`) |
| :--- | ---: | ---: | ---: |
| Deployment Footprint | **21.0 MB (`0 NEEDED`)** | 10,000 MB (475x larger) | 16,160 MB (768x larger) |
| Cold-Start / Ready Time | **12.40 s** (load+run) | 238.74 s (server ready) | 257.92 s (server ready) |
| Resident VRAM Used | ~30 GiB (plan + weights) | 77,859 MiB (76.0 GiB) | 66,144 MiB (64.6 GiB) |
| `c24` Decode Throughput (`24/24`) | `51.271 tok/s` (`50.692` Burst A) | `84.797 tok/s` | `85.179 tok/s` |
| `c24` Prefill / TTFT (`24` tok) | `282.718 ms` (`272.581` Burst A) | `57.207 ms` | `46.427 ms` |
| `lh_r1..3` Decode Median (`256` tok) | `49.189 tok/s` (`49.268` Burst A, `EXACT_256`) | `84.174 tok/s` | `85.238 tok/s` |
| `lh_r1..3` Prefill / TTFT (`30` tok) | `345.551 ms` (`320.772` Burst A) | `31.806 ms` | `50.571 ms` |
| `p256` Prefill (`256` tok) | `578.133 ms` (`619.766` Burst A) | `32.437 ms` | `114.913 ms` |
| `p256` Decode (`16` tok) | `49.839 tok/s` (`49.673` Burst A) | `83.845 tok/s` | `84.906 tok/s` |
| `c24` Output Parity (`24/24`) | `EXACT` (`C24_GOLDEN`) | `EXACT` text match | `EXACT` (`24/24` `output_ids`) |

## Reproduction

```bash
sh gpu/h2h/gate.sh
sh gpu/h2h/pack-h2h.sh nv /tmp/h2h-nv
./build/omega-do-gpu run --slug gpu-h100x1-80gb --region ams3 --image gpu-h100x1-base \
  --ssh-key 61515889 --ttl 2400 --max-cents 5000 \
  --bundle /tmp/h2h-nv/omega-h2h-nv.tar.gz \
  --remote-cmd "bash omega-h2h-nv/run-h2h.sh --arch nv --engines both" \
  --out /tmp/m8-h100.tar.gz
```
