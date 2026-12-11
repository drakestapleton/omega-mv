# AMD MI300X Session B Hardware Receipt (2026-12-11)

Sealed end-to-end hardware qualification receipt on physical **AMD Instinct MI300X VF** (`gfx942:sramecc+:xnack-`, PCI `0000:83:00`, KFD `NODE_ID=2`, `KFD_ID=21947`, Linux `6.12.48+deb13-amd64`, ROCm `10.2.0`, `amdgpu` `6.14.14`).

- **Audit metadata:** `workload_scope=FULL_WORKLOAD_GPU_PASS`, `workload_kind=transformer`, `layers=64`, `tokens=286`, `payload_bytes=30166540000`, `XID_DELTA=0` (AMD `amdgpu`/KFD driver, zero GPU hangs, zero KFD alarm timeouts, zero `EPERM` reads).

- **Source bundle:** `amd-session-b-bundle.tar.gz` (231 KiB x86-64 static binaries built by pinned `seed/out/omc` `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`, SHA-256 `64cc91c79fdc5a19c21323abf761f1d999b1146070615616c03e4ec4e9395bc9`).
- **Sealed results tarball:** `amd-session-b-results.tar.gz` (30,710 bytes, SHA-256 `e567d6933600d197565afb52451f3aa9395231c585b3ef67d9c5f3d9f149b4f6`; all 36 files verified against `results/SHA256SUMS`).
- **Checkpoint:** `Qwen/Qwen3.8-27B-FP8` at revision `017b9c7af6b5689d5dd426a76e0bc077eb5ca20a` (65 language-model shards `layers-0..63.safetensors` + `outside.safetensors`; `mtp.safetensors` excluded).
- **Zero Python/PyTorch/safetensors in plan generation or inference:** Both `real2.plan` and `real2-controls.plan` were generated on-target by pure-Omega `bin/emit-plan-x86` (`gpu/amd/plan-gen/emit_plan.om`), and all GPU dispatches were executed directly over `/dev/kfd` by pure-Omega `bin/launch-e2-x86` (`gpu/amd/kfd/launch-e2/`).

## Summary of Hardware Stages (Stages 0–6: All PASS)

| Stage | Target | Status | Verified Result |
| :--- | :--- | :--- | :--- |
| Stage 0 | Bundle `SHA256SUMS` | `PASS` | All bundle binaries and HSACOs verified |
| Stage 1 | Single-node KFD discovery | `PASS` | `node=2`, `gpu_id=21947`, `render_minor=128` |
| Stage 2a | `x86linux_qual` (`OMEGA-X86LINUX-QUAL v1`) | `HARDWARE_PASS` | `EXEC_CLASS=PHYSICAL_X86_64`, `VERDICT=PASS checks=12 traps=4/4` |
| Stage 2b | `non_nvidia_qual` (`gpu/qual/non_nvidia_qual.om`) | `HARDWARE_PASS` | `rc=0`, `GPU_AMD_PCI count=0`, `GPU_AMD_KFD_NODES count=1`, `DEV_KFD=present`, `VERDICT=NON_NVIDIA_HARDWARE_PRESENT` |
| Stage 2c | `targets load AMDGPU_HSACO` | `PASS` | 5/5 `gfx942` HSACOs validated |
| Stage 3 | `DRA-523` pin-to-node guards + live `vadd` | `HARDWARE_PASS` | `node-unset`/`node-bad`/`node-empty` caught (`rc=66`); `vadd-live` `OMEGA vadd=PASS count=256` pinned to `node=2` with zero unpinned node reads |
| Stage 4 | `fp8gemv_stream` microkernel (`MICROKERNEL_SASS_PASS`, `XID_DELTA=0`) | `MICROKERNEL_SASS_PASS` | `fp8gemv check pass`, `plain ref pass`, **`device check PASS`** across all 16 shape/swizzle pairs (`4096x4096`..`28672x8192`), full hot/cold benchmark vs `hipblasLtMatmul` |
| Stage 5a | `DRA-601` pure-Omega `emit-plan-x86` | `PASS` | `omega` plan: `1064 ms`, `33,777,539 B` (`26967090…`); `controls` plan: `1134 ms`, `36,452,227 B` (`ea0effc9…`) |
| Stage 5b | `DRA-523` + `DRA-534` + `DRA-601` full-model interleaved (`workload_kind=transformer`, `layers=64`, `tokens=286`, `payload_bytes=30166540000`, `XID_DELTA=0`) | `FULL_WORKLOAD_GPU_PASS` | 1 warmup + 3x interleaved E2 (`plan3` + `hsaco/e2`) vs Baseline (`plan` + `hsaco/base`), both pinned to `OMEGA_KFD_NODE=2` (0 `EPERM` reads); **256/256 golden token IDs bit-exact match** across all 6 timed runs; changed-weights control caught (`STAGE5_CONTROL_CAUGHT=PASS`) |

## Full-Model 27B Interleaved Throughput (`Qwen3.8-27B-FP8`, 30 Prompt + 256 Gen)

Both arms ran pinned to `OMEGA_KFD_NODE=2` (`eperm_reads=False`) using the exact `real2.plan` emitted on-target by pure-Omega `emit-plan-x86`:

| Run | Mode & Kernels | Prefill (30 tok, ms) | Decode Median (ms/tok) | Decode Throughput (tok/s) | Total (ms) | 256 Golden IDs |
| :--- | :--- | ---: | ---: | ---: | ---: | :--- |
| Warmup | E2 `plan3` + `hsaco/e2` | 475.994 | 16.546 | 60.438 | 4683.086 | 256/256 exact |
| Rep 1 | E2 `plan3` + `hsaco/e2` | 477.717 | 16.602 | 60.234 | 4696.461 | 256/256 exact |
| Rep 1 | Base `plan` + `hsaco/base` | 789.663 | 27.074 | 36.936 | 7688.815 | 256/256 exact |
| Rep 2 | E2 `plan3` + `hsaco/e2` | 479.021 | 16.591 | 60.274 | 4698.171 | 256/256 exact |
| Rep 2 | Base `plan` + `hsaco/base` | 789.726 | 27.133 | 36.855 | 7699.097 | 256/256 exact |
| Rep 3 | E2 `plan3` + `hsaco/e2` | 479.037 | 16.597 | 60.252 | 4692.533 | 256/256 exact |
| Rep 3 | Base `plan` + `hsaco/base` | 788.715 | 27.063 | 36.951 | 7684.839 | 256/256 exact |
| Control | E2 `plan3` + `real2-controls.plan` | 477.345 | 16.625 | 60.150 | 4699.659 | Diverged (CAUGHT) |

- **E2 `plan3` 3-rep median decode:** **16.597 ms/tok** (**60.252 tok/s**), prefill median **479.021 ms**.
- **Baseline `plan` 3-rep median decode:** **27.074 ms/tok** (**36.936 tok/s**), prefill median **789.663 ms**.
- **Verified E2 speedup on identical silicon:** **1.6313x** (**10.477 ms/tok** saved per generated token).

## `fp8gemv_stream` Cold-Cache Bandwidth vs `hipblasLtMatmul` (MI300X, 512 MiB Flush)

After fixing the CDNA3 out-of-order `vmcnt(5)` race (`nt` HBM weight loads vs L1-cached activations) and inserting the required CDNA3 VALU-to-DPP `s_nop 1` wait states in `gpu/amd/gfx942/fp8gemv/fp8gemv_stream.s`, all 16/16 device correctness checks passed (`device check PASS`). Cold-cache medians across 21 runs per shape (best of `swizzle 0/1`):

| Shape (`M x K`) | `fp8gemv_stream` Cold (us) | `fp8gemv_stream` Cold (GB/s) | `hipblasLtMatmul` Cold (us) | `hipblasLtMatmul` Cold (GB/s) | Ratio vs `hipBLASLt` |
| :--- | ---: | ---: | ---: | ---: | ---: |
| `4096 x 4096` | 14.874 | 1131.3 | 13.992 | 1200.5 | 0.942x |
| `4096 x 8192` | 19.445 | 1729.0 | 16.598 | 2023.1 | 0.855x |
| `8192 x 4096` | 20.005 | 1681.4 | 15.676 | 2142.8 | 0.785x |
| `8192 x 8192` | 31.511 | **2132.8** | 32.233 | 2083.3 | **1.024x** |
| `14336 x 4096` | 32.033 | **1837.2** | 33.115 | 1775.1 | **1.035x** |
| `14336 x 8192` | 48.671 | 2416.0 | 46.145 | 2546.5 | 0.949x |
| `28672 x 4096` | 54.404 | 2163.2 | 52.238 | 2250.5 | 0.961x |
| `28672 x 8192` | 90.045 | 2611.4 | 78.178 | 3006.0 | 0.869x |

(Hot-cache `4096 x 4096` `fp8gemv_stream` `swizzle=1` reached `1376.1 GB/s` / `12.228 us` vs `hipblasLtMatmul` `1247.0 GB/s` / `13.471 us`.)
