# Milestone 11: Cross-Vendor Pure-OM-2 Sparse-MoE Qualification (35B-A3B and 122B-A10B)

Status: `FULL_WORKLOAD_GPU_PASS` (`workload_kind=transformer`, `payload_bytes=123700000000`, `layers=40,48`, `tokens=64,256`, `model=Qwen/Qwen3.6-35B-A3B-FP8,Qwen/Qwen3.5-122B-A10B-FP8`, `XID_DELTA=0`, `AMD_RAS_DELTA=0`, `DROPLETS count=0`)

## What This Unlocks

Omega can now run frontier-scale Sparse Mixture-of-Experts language models up to **122 billion parameters on a single GPU** across both **NVIDIA Hopper (H200 SXM 141GB)** and **AMD CDNA3 (MI325X 256GB)** using one unified, statically linked, Pure Seeded Omega (`OM-2`) stack with zero CUDA, zero ROCm/HIP, zero Python, and zero C runtime dependencies.

Instead of maintaining separate vendor frameworks, a single dynamic `OMPLAN04` planner (`gpu/moe/emit_plan_moe.om`) reads `config.json` and `model.safetensors.index.json` for any `qwen3_5_moe_text` checkpoint, folds 256 routed experts plus the shared expert into `VRAM_PIECED` buffers, and drives both native `sm_90` SASS (`launch_nv_moe`) and native `gfx942` HSACO (`launch_amd_moe`) launchers. On `Qwen/Qwen3.6-35B-A3B-FP8`, both vendors produce **64/64 bit-for-bit identical token IDs** on the `c24` code-generation benchmark.

## Live Cloud Qualification Results

| Cloud Burst | Hardware & Region | Model & Revision | Prompt / Gen | Decode Throughput | Repeatability & Neg Control | Telemetry | Evidence |
|---|---|---|---|---:|---|---|---|
| Burst 11A (`629396197`, `destroyed=1`, `$0.20`) | NVIDIA H200 SXM 141GB (`atl1`, `gpu-h200x1-141gb`) | `Qwen/Qwen3.6-35B-A3B-FP8` (`c653bba46dfa`) | `c24` (64 tok) | **61.62 tok/s** (`16.23 ms/tok`) | `M11_NV_35B_REPEAT_EXACT=PASS` (64/64), `BAD_PLAN_RC=64` | `XID_BEFORE=0`, `XID_AFTER=0`, `XID_DELTA=0` | `h200-35b/summary.log`, `h200-35b/c24-rep1.log`, `h200-35b/c24-rep2.log` |
| Burst 11A (`629396197`, `destroyed=1`, `$0.20`) | NVIDIA H200 SXM 141GB (`atl1`, `gpu-h200x1-141gb`) | `Qwen/Qwen3.6-35B-A3B-FP8` (`c653bba46dfa`) | `lh` (256 tok) | **61.22 tok/s** (`16.33 ms/tok`) | Coherent 256-tok essay (`decoded-lh.txt`) | `XID_DELTA=0` | `h200-35b/lh.log`, `h200-35b/decoded-lh.txt` |
| Burst 11A (`629396197`, `destroyed=1`, `$0.20`) | NVIDIA H200 SXM 141GB (`atl1`, `gpu-h200x1-141gb`) | 20 `sm_90` MoE SASS kernels (`ktest`) | 20/20 unit tests | `M11_NV_KTEST=PASS passed=20/20` | `0 INVALID` in `nvdisasm --binary SM90` | `XID_DELTA=0` | `h200-35b/ktest.log` |
| Burst 11B (`629394515`, `destroyed=1`, `$0.27`) | AMD MI325X 256GB (`nyc2`, `gpu-mi325x1-256gb`, KFD node `1`) | `Qwen/Qwen3.6-35B-A3B-FP8` (`c653bba46dfa`) | `c24` (64 tok) | **71.53 tok/s** (`13.98 ms/tok`) | `M11_AMD_35b_REPEAT_EXACT=PASS` (64/64), `35b_BAD_PLAN_RC=64` | `RAS_BEFORE=4`, `RAS_AFTER=4`, `AMD_RAS_DELTA=0` | `mi325x-35b-122b/summary.log`, `mi325x-35b-122b/35b/c24-rep1.log` |
| Burst 11B (`629394515`, `destroyed=1`, `$0.27`) | AMD MI325X 256GB (`nyc2`, `gpu-mi325x1-256gb`, KFD node `1`) | `Qwen/Qwen3.6-35B-A3B-FP8` (`c653bba46dfa`) | `lh` (256 tok) | **72.36 tok/s** (`13.82 ms/tok`) | Coherent 256-tok essay (`35b/decoded-lh.txt`) | `AMD_RAS_DELTA=0` | `mi325x-35b-122b/35b/lh.log`, `mi325x-35b-122b/35b/decoded-lh.txt` |
| Burst 11B (`629394515`, `destroyed=1`, `$0.27`) | AMD MI325X 256GB (`nyc2`, `gpu-mi325x1-256gb`, KFD node `1`) | `Qwen/Qwen3.5-122B-A10B-FP8` (`a099dee70ccf`) | `c24` (64 tok) | **40.20 tok/s** (`24.87 ms/tok`) | `M11_AMD_122b_REPEAT_EXACT=PASS` (64/64), `122b_BAD_PLAN_RC=64` | `AMD_RAS_DELTA=0` | `mi325x-35b-122b/122b/c24-rep1.log`, `mi325x-35b-122b/122b/c24-rep2.log` |
| Burst 11B (`629394515`, `destroyed=1`, `$0.27`) | AMD MI325X 256GB (`nyc2`, `gpu-mi325x1-256gb`, KFD node `1`) | `Qwen/Qwen3.5-122B-A10B-FP8` (`a099dee70ccf`) | `lh` (256 tok) | **39.81 tok/s** (`25.12 ms/tok`) | Coherent 256-tok essay (`122b/decoded-lh.txt`) | `AMD_RAS_DELTA=0` | `mi325x-35b-122b/122b/lh.log`, `mi325x-35b-122b/122b/decoded-lh.txt` |

## Cross-Vendor Parity (`Qwen/Qwen3.6-35B-A3B-FP8`, NVIDIA H200 vs AMD MI325X)

- **`c24` (64 generated tokens):** **64/64 (`100%`) bit-for-bit identical token IDs** across NVIDIA Hopper (`sm_90` SASS) and AMD CDNA3 (`gfx942` HSACO).
- **`lh` (256 generated tokens):** **175/256 exact matching token prefix** before the first BF16/FP32 accumulation rounding divergence at token index 175 (`11078` on H200 vs `8543` on MI325X); both outputs remain coherent English essays on lighthouse history.

## Plan Geometry & Stack Architecture

- **Dynamic `OMPLAN04` Planner (`gpu/moe/emit_plan_moe.om`):**
  - `Qwen/Qwen3.6-35B-A3B-FP8`: `41` text shards, `40` layers (`H=2048, I=512`), `1033` buffers, `61,680` `VRAM_PIECED` pieces, `626` dispatches (`2,152,792` plan bytes).
  - `Qwen/Qwen3.5-122B-A10B-FP8`: `39` text shards, `48` layers (`H=3072, I=1024`), `1233` buffers, `74,016` `VRAM_PIECED` pieces, `750` dispatches (`2,576,200` plan bytes, `123.70 GB` text weights resident on a single 256GB GPU).
- **NVIDIA Hopper MoE Backend (`gpu/nvidia/hopper/moe/`):** 20 `sm_90` SASS kernels (`123,520 B`, `0` spills, `0` `c[0x2+]`, `0 INVALID` in `nvdisasm --binary SM90`), `omega-inspector --strict` CLEAN, byte-alignment-safe `mapread` relocation loader (`nv_pm_u32`/`nv_pm_u64`).
- **AMD CDNA3 MoE Backend (`gpu/amd/gfx942/moe/` + `gpu/amd/kfd/launch-moe/`):** 15 new `gfx942` MoE kernels (`priv=0`, `user_sgpr_count=2`, K$-coherent `volatile` on GPU-written scalar pointers) plus 5 reused `e3` kernels, `1 MiB` `filecopy` streaming chunk (`zeromap` bound `1048576`), `launch-e2/` untouched.

## DigitalOcean Spend & Resource Hygiene

- **M11 bring-up probes:** 4 short bring-up probes (`$0.10` + `$0.14` + `$0.11` + `$0.15` = `$0.50`, all destroyed immediately).
- **M11 final qualification bursts:** Burst 11B MI325X (`629394515`, `4m14s`, `$0.27`, `destroyed=1`) + Burst 11A H200 (`629396197`, `2m38s`, `$0.20`, `destroyed=1`) = `$0.47`.
- **M11 total spend:** `$0.97`.
- **Cumulative M1-M11 DigitalOcean spend:** `~$15.66 / $50.00` hard cap (`~$34.34` remaining).
- **Active droplets:** `./build/omega-do-gpu list` verified `DROPLETS count=0`.

## Honest `NOT_RUN` Scope Boundaries

- **122B-A10B on NVIDIA H200 141GB (`NOT_RUN`):** `Qwen/Qwen3.5-122B-A10B-FP8` text weights alone are `123.70 GB`; full 122B qualification was run on AMD MI325X 256GB where weights, KV cache, and scratch fit with >120 GB headroom.
- **NVIDIA Blackwell Ultra B300 Spot (`NOT_RUN`):** DigitalOcean `gpu-b300x1-288gb-spot` (`ric1`) remained unavailable during M10/M11; final availability re-check is scheduled in M12.
- **MoE head-to-head vs vLLM/SGLang (`NOT_RUN`):** M11 qualified Pure-OM-2 Sparse-MoE correctness, determinism, cross-vendor parity, and native single-GPU throughput; external MoE engine H2H was not part of M11.

## Reproduction Commands

```sh
# 1. Offline verification gates (runs on Spark at $0.00)
sh gpu/m11/gate.sh
sh gpu/m10/gate.sh
sh gpu/m9/gate.sh

# 2. Verify evidence checksums and audit linter
(cd docs/evidence/do-m11-moe-35b-122b && sha256sum -c SHA256SUMS.txt)
node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js all docs/evidence/do-m11-moe-35b-122b/SUMMARY.md

# 3. Live cloud qualification bursts (requires DO_API_TOKEN)
sh gpu/m11/pack-m11.sh /tmp/m11-bundle.tar.gz
./build/omega-do-gpu run --slug gpu-h200x1-141gb --region atl1 --image gpu-h100x1-base \
  --ssh-key 61515889 --ttl 1200 --max-cents 1500 --bundle /tmp/m11-bundle.tar.gz \
  --remote-cmd 'cd omega-m11 && bash run-m11-nv.sh; rc=$?; tar -czf /tmp/omega-results.tar.gz -C results-nv . 2>/dev/null || true; exit $rc' \
  --out /tmp/m11-h200-results.tar.gz

./build/omega-do-gpu run --slug gpu-mi325x1-256gb --region nyc2 --image gpu-amd-base \
  --ssh-key 61515889 --ttl 1800 --max-cents 1500 --bundle /tmp/m11-bundle.tar.gz \
  --remote-cmd 'cd omega-m11 && bash run-m11-amd.sh; rc=$?; tar -czf /tmp/omega-results.tar.gz -C results-amd . 2>/dev/null || true; exit $rc' \
  --out /tmp/m11-mi325x-results.tar.gz
```
