# AMD MI300X Session C Hardware Receipt (2026-12-11)

Sealed hardware qualification, causal ablation, nanosecond phase telemetry, and live persistent-kernel grid-barrier receipt on physical **AMD Instinct MI300X VF** (`gfx942:sramecc+:xnack-`, KFD `NODE_ID=5`, `KFD_ID=24497`, `cu_count=304`, `num_xcc=8`, Linux `6.12.48+deb13-amd64`, ROCm `10.2.0`, `amdgpu` `6.14.14`).

- **Audit metadata:** `workload_scope=FULL_WORKLOAD_GPU_PASS`, `workload_kind=transformer`, `layers=64`, `tokens=286`, `payload_bytes=30166540000`, `XID_DELTA=0` (AMD `amdgpu`/KFD driver, zero GPU hangs, zero KFD timeouts, zero `EPERM` reads).
- **Source bundle:** `amd-session-c-bundle.tar.gz` (249 KiB x86-64 static binaries built by pinned `seed/out/omc` `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`, SHA-256 `878f09d4be4c29bfe2d26d4f82db60df2d226109df51f3bd995e6b6764ae59e2`).
- **Sealed results tarball:** `amd-session-c-results.tar.gz` (45,202 bytes, SHA-256 `6b580e204c489c495aac0899859522913fb9ddf582faa3158001a00d69e4646e`; all inner files verified against `results-c/SHA256SUMS`).
- **Checkpoint:** `Qwen/Qwen3.8-27B-FP8` at revision `017b9c7af6b5689d5dd426a76e0bc077eb5ca20a` (65 language-model shards; `mtp.safetensors` excluded).

## 1. Full Causal Ablation & Candidate Throughput Modes (`FULL_WORKLOAD_GPU_PASS`)

All 11 arms plus `coding24` / `coding24-control` were planned on-target by pure-Omega `bin/emit-plan-x86` (zero Python/PyTorch/`safetensors`) and executed pinned to `OMEGA_KFD_NODE=5` (`eperm_reads=False`, `XID_DELTA=0`). Every single 256-token arm matched all **256/256 golden token IDs bit-exact**; `coding24` matched **24/24** and `coding24-control` was caught (`STAGE_C3_CODING24=PASS`).

| Arm | Mode & Kernels | Prefill (30 tok, ms) | Decode Median (ms/tok) | Decode Throughput (tok/s) | Speedup vs. Base | Golden IDs |
| :--- | :--- | ---: | ---: | ---: | ---: | :--- |
| `base-plan` | `plan` + `hsaco/base` | 783.652 | 26.907 | 37.165 | 1.000x | 256/256 |
| `e2-plan` | `plan` + `hsaco/e2` | 521.480 | 18.031 | 55.460 | 1.492x | 256/256 |
| `e2-planscope` | `planscope` + `hsaco/e2` | 478.628 | 16.591 | 60.274 | 1.622x | 256/256 |
| `e2-planstage` | `planstage` + `hsaco/e2` | 514.421 | 17.799 | 56.183 | 1.512x | 256/256 |
| `e2-plan2` | `plan2` + `hsaco/e2` | 471.415 | 16.367 | 61.099 | 1.644x | 256/256 |
| `e2-plan3` | `plan3` + `hsaco/e2` | 473.987 | 16.436 | 60.842 | 1.637x | 256/256 |
| `e2-plan3a` | `plan3a` (2 MiB align) + `hsaco/e2` | 474.340 | 16.485 | 60.661 | 1.632x | 256/256 |
| `e2-plan3c` | `plan3c` (cached ring) + `hsaco/e2` | 473.138 | 16.394 | 60.998 | 1.641x | 256/256 |
| `e2-plan3v` | `plan3v` (VRAM BAR tok) + `hsaco/e2` | 473.318 | 16.464 | 60.739 | 1.634x | 256/256 |
| **`e2-plan3-cap286`** | **`plan3` (`cap=286`) + `hsaco/e2`** | **461.279** | **16.011** | **62.457** | **1.681x** | **256/256** |
| `e2-plan3t` | `plan3t` (ns telemetry) + `hsaco/e2` | 472.600 | 16.392 | 61.005 | 1.642x | 256/256 |

- **Pure-Omega `emit-plan-x86` wall times on MI300X host:** `cap=131072` `omega` `1.019 s` (`33,777,539 B`), `omega-vram` `1.074 s` (`33,777,539 B`), `cap=286` `0.028 s` (`296,323 B`), `coding24` `0.027 s` (`235,371 B`), `coding24-controls` `0.069 s` (`2,910,059 B`).

## 2. Per-Step Nanosecond Phase Telemetry (`plan3t`, 255 Decode Steps)

- `d1` (first doorbell): **1.13 us**
- `dn` (all 1,126 AQL packets published & rung): **229.16 us** (host publish span: **228.03 us**)
- `sig` (GPU completion signal seen): **16,392.60 us** (98.6% of total decode time is GPU-side execution)
- `tok` (host token readback): **16,393.09 us** (readback delta: **0.49 us**)

## 3. Live MI300X Persistent-Kernel Grid Barrier vs. AQL Dispatch Barrier (`MICROKERNEL_SASS_PASS`, `XID_DELTA=0`)

Measured via pure-Omega `gpu/amd/bench/barrier/live_barrier.om` across all **304 CUs / 8 XCDs** (`resident_cap=9728`, `cold_bytes=603979776` = 576 MiB MALL+L2 flush, 2.0 s 100 MHz `s_memrealtime` hardware watchdog, **zero timeouts, `status=0` across all arms**):

| Arm | Scope / Cache Policy | Mode | Iters | p50 (ns) | p99 (ns) | Mean (ns) | Source |
| :--- | :--- | :--- | ---: | ---: | ---: | ---: | :--- |
| `aql-barrier-1000` | Hardware CP AQL barrier (`nop_barrier`) | Warm | 1,000 | — | — | **4,939** | `OMEGA dispatch_ns=4938782` |
| `barrier_persist_agent` | `buffer_wbl2 sc1` + `atomic sc0` + `inv sc1` | Warm | 1,000 | 12,840 | 16,440 | 13,098 | `s_memrealtime_100mhz` |
| `barrier_persist_agent_nt` | `buffer_wbl2 sc1` + `atomic sc0 nt` + `inv sc1` | Warm | 1,000 | 13,320 | 16,640 | 13,317 | `s_memrealtime_100mhz` |
| `barrier_persist_sys` | `buffer_wbl2 sc0 sc1` + `atomic sc0 sc1` + `inv sc0 sc1` | Warm | 1,000 | 12,160 | 15,440 | 12,459 | `s_memrealtime_100mhz` |
| `barrier_persist_agent` | `sc0` after 576 MiB MALL+L2 flush | Cold | 5 | 11,920 | 14,480 | 12,024 | `s_memrealtime_100mhz` |
| `barrier_persist_agent_nt` | `sc0 nt` after 576 MiB MALL+L2 flush | Cold | 5 | 14,920 | 19,120 | 14,920 | `s_memrealtime_100mhz` |
| `barrier_persist_sys` | `sc0 sc1` after 576 MiB MALL+L2 flush | Cold | 5 | 15,240 | 15,600 | 14,168 | `s_memrealtime_100mhz` |

**Architectural finding:** Across 8 XCDs (304 CUs), a software sense-reversing persistent grid barrier (`12.16–13.32 us` warm) is ~2.5x slower than MI300X's hardware Command Processor AQL barrier (`4.94 us` per packet), and setting `NT=1` on the ticket atomic is slightly slower (`+0.48 us` warm, `+3.00 us` cold). The next throughput leap beyond **62.46 tok/s** comes from **intra-layer kernel fusion** (fewer AQL barriers) and **multi-wave / `dwordx4 nt` HBM saturation in `fp8gemv_b128f`**, rather than replacing AQL barriers with cross-XCD software spin barriers.

## 4. Optional Diagnostic ROCm 10.2 PyTorch H2H (`NOT_RUN`)

- `torch=2.15.0+rocm10.2.0` (`transformers`) spent **56.967 s** loading the 30 GB checkpoint onto the MI300X VF and hit the 90 s diagnostic time cap (`rc=124`, `STAGE_C4_ROCM_H2H=NOT_RUN`) before completing warmup + 256-token generation.
