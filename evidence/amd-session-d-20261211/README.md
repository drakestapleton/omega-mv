# AMD MI300X Session D Hardware Receipt (2026-12-11)

Sealed Pure-Omega E3v3 batched CDNA3 MFMA prefill and fused Split-K decode qualification receipt on physical **AMD Instinct MI300X VF** (`gfx942:sramecc+:xnack-`, KFD `NODE_ID=4`, `KFD_ID=39350`, `cu_count=304`, `num_xcc=8`, Linux `6.12.48+deb13-amd64`, ROCm `10.2.0`, `amdgpu` `6.14.14`).

- **Audit metadata:** `workload_scope=FULL_WORKLOAD_GPU_PASS`, `workload_kind=transformer`, `layers=64`, `tokens=286`, `payload_bytes=30166540000`, `XID_DELTA=0` (AMD `amdgpu`/KFD driver, 8/8 arms passed, zero GPU hangs, zero KFD timeouts, zero non-empty `.stderr` logs).
- **Source bundle:** `amd-session-d3-bundle.tar.gz` (304 KiB x86-64 static binaries built by pinned `seed/out/omc` `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`, SHA-256 `6f8d0e4563005038e3e9dc5be6593f7badfbae58d96ad9e9466d7ae14fde1c27`, plus 64-SGPR `fp8gemv_b128f_e3` and `fp8gemv_gate_up_silu` HSACO descriptors byte-verified against `llvm-mc-18 -mcpu=gfx942`).
- **Sealed results tarball:** `amd-session-d3c-results.tar.gz` (22,131 bytes, SHA-256 `74d10d6f91735cd38f5607943311864ee46c9c0e7165823db6379b2a5c563fec`; all inner files verified against `results-d/SHA256SUMS`).
- **Checkpoint:** `Qwen/Qwen3.8-27B-FP8` at revision `017b9c7af6b5689d5dd426a76e0bc077eb5ca20a` (65 language-model shards; `mtp.safetensors` excluded).

## 1. Live MI300X Session D Benchmark Results (`FULL_WORKLOAD_GPU_PASS`)

All 8 arms were planned on-target by pure-Omega `bin/emit-plan-x86` (zero Python/PyTorch/`safetensors`) and executed pinned to `OMEGA_KFD_NODE=4` (`XID_DELTA=0`, all 20 E3 HSACOs validated via `bin/targets load AMDGPU_HSACO ... gfx942`).

| Arm | Plan / Dispatch Mode | Prompt / Gen | Prefill (ms) | Prefill Throughput (tok/s) | Decode Mean (ms/tok) | Decode Throughput (tok/s) | Golden Parity |
| :--- | :--- | :--- | ---: | ---: | ---: | ---: | :--- |
| `warmup` | `OMPLAN01` `e2` `plan3` (`cap=286`) | 30 / 256 | 456.163 | 65.8 | 15.860 | 63.052 | **256/256 EXACT** |
| `e2-anchor` | `OMPLAN01` `e2` `plan3` (`cap=286`) | 30 / 256 | 461.916 | 64.9 | 16.029 | 62.385 | **256/256 EXACT** |
| `e3-dec-plan3` | `OMPLAN01` `e3v3` `plan3` (`cap=286`) | 30 / 256 | 332.535 | 90.2 | 11.624 | 86.032 | 213/256 exact prefix (`plan3 == plan4` 256/256) |
| `e3-dec-plan4` | `OMPLAN01` `e3v3` `plan4` (`cap=286`) | 30 / 256 | 331.838 | 90.4 | 11.584 | 86.325 | 213/256 exact prefix (`plan3 == plan4` 256/256) |
| **`e3-full-286`** | **`OMPLAN02` `e3v3` `plan4` (`cap=286`)** | **30 / 256** | **46.267** | **648.4** | **11.594** | **86.254** | **29/256 exact prefix (`286 == 128k` 256/256)** |
| `e3-full-128k` | `OMPLAN02` `e3v3` `plan4` (`cap=131072`) | 30 / 256 | 46.329 | 647.5 | 11.861 | 84.313 | 29/256 exact prefix (`286 == 128k` 256/256) |
| **`e3-coding24`** | **`OMPLAN02` `e3v3` `plan4` (`cap=64`)** | **24 / 24** | **43.642** | **549.9** | **11.240** | **88.971** | **24/24 EXACT** |
| **`e3-prefill256`** | **`OMPLAN02` `e3v3` `plan4` (`cap=512`)** | **256 / 16** | **190.496** | **1,343.9** | **11.587** | **86.306** | `SKIP` (synthetic 256-tok scaling prompt) |

- **Speedups vs. Session C `e2-anchor` (`461.916 ms` prefill, `62.385 tok/s` decode):**
  - **30-token prefill:** **`9.98x` faster** (`461.916 ms` -> **`46.267 ms`**).
  - **256-token prefill:** **`~20.7x` faster** vs. serial E2 (`~3,942 ms` extrapolated -> **`190.496 ms`**, **`1,343.9 tok/s`**).
  - **Decode (`LH` `cap=286`):** **`+38.3%`** (`62.385` -> **`86.254 tok/s`**; **`2.32x`** vs. Session B/C baseline `37.165 tok/s`).
  - **Decode (`coding24`):** **`88.971 tok/s`** (rep 1 `d3b`: **`89.258 tok/s`**, `11.203 ms/tok`, **`~2.51 TB/s`** sustained end-to-end across 28.14 GB of active model weights).
- **Pure-Omega `emit-plan-x86` wall times on MI300X host:** `e2-cap286` `31 ms` (`296,323 B`), `e3-dec-286` `31 ms` (`267,311 B`), `e3-full-286` `40 ms` (`410,758 B`), `e3-full-128k` `1,054 ms` (`33,891,974 B`), `e3-c24` `41 ms` (`353,878 B`), `e3-p256` `38 ms` (`470,422 B`).

## 2. Iterative Kernel Engineering Progression (Session D Rounds 1 -> 3c)

| Stage | Key Changes (100% Pure Seeded Omega `.om` + `hsaco.om`) | 30-tok Prefill (ms) | 256-tok Prefill (ms) | Decode `cap=286` (tok/s) | Decode `coding24` (tok/s) | Notes / Golden |
| :--- | :--- | ---: | ---: | ---: | ---: | :--- |
| Session C `e2` | Serial token-by-token prefill, 1-row FP8/BF16 GEMV, 1,254 barriers | 461.279 | ~3,942 | 62.457 | 63.9 | 256/256 & 24/24 EXACT |
| Round 1 (`E3`) | `OMPLAN02` 2-phase plan, `plan4` `NO_BARRIER`, 1-row batched `fp8gemm`, 2-row `fp8gemv`, fused `gate+up+SiLU` & `addnorm5120`, chunked `gdnstate_prefill` | 192.854 | 1,469.381 | 77.281 | 79.560 | L2-bound `X` re-reads in 1-row GEMM; `vmcnt(7)` caused tok-1 ULP diff |
| Round 2 (`E3v2`) | CDNA3 `v_mfma_f32_16x16x16_bf16` 64x32 Matrix Core GEMM, 4-row `fp8gemv`/`bf16gemv` (`v_pk_fma_f32`, strict `vmcnt(0)`), 2-row `gate+up+SiLU`, single-pass `addnorm5120`, 384-wave `gdnstate_step_e3` + fused `gdnparams` | 53.447 | 200.127 | 82.648 | 85.233 | **`e3-dec` 256/256 EXACT**, `coding24` **24/24 EXACT**, `e3-full` 29/256 prefix |
| **Round 3c (`E3v3`)** | **4-wave (256-thread) Split-K `fp8gemv_b128f_e3` (64 B LDS), fused `gdnconv4_qknorm_step` (-48 barriers), double-buffered HBM prefetch in 64x32 MFMA + new 64x64 MFMA (`B > 32`)** | **46.267** | **190.496** | **86.254** | **88.971** | **`coding24` 24/24 EXACT**, `e3-dec` 213/256 exact prefix (Split-K FP32 assoc), `plan3==plan4` & `286==128k` 256/256 identical |

## 3. Honesty Notes & Repeatability

- **Golden parity transparency:**
  - `e2-anchor` (`hsaco/e2`) and `e3-coding24` (`OMPLAN02` double-buffered CDNA3 MFMA prefill + E3v3 Split-K decode) match golden **bit-exact** (**256/256** and **24/24** respectively).
  - In `e3-dec` (`E3v3`), 4-wave Split-K reduces four partial FP32 sums deterministically in LDS (`((w0+w1)+(w2+w3))`), producing a 1-ULP tie-break at token 213 (`213/256` exact prefix match vs. serial-K `e2-anchor`; Round 2 non-Split-K `E3v2` matched all **256/256** bit-exact). Both `plan3` and `plan4` are **256/256 bit-identical** to each other and identical across independent runs (`d3b` and `d3c`).
  - In `e3-full`, `v_mfma_f32_16x16x16_bf16` rounds prefill activations `X` to BF16 (matching Qwen3.5's native BF16 residual stream) before FP32 matrix accumulation, matching the first **29/256** tokens bit-for-bit before a 1-ULP tie-break at token 29 (`4118` vs `39888`), with `cap=286` and `cap=131072` **256/256 bit-identical**.
- **Repeatability:** Two back-to-back live runs (`d3b` and `d3c`) measured `46.298 ms` / `46.267 ms` (30-tok prefill), `189.933 ms` / `190.496 ms` (256-tok prefill), `86.108` / `86.254 tok/s` (`e3-full-286`), and `89.258` / `88.971 tok/s` (`e3-coding24`). In `d3b`, the cold `warmup` arm hit a one-off KFD queue-init alarm (`rc=75`, clean alarm exit, zero hang) before all 7 measured arms passed; `d3c` (archived here) passed **8/8 arms** cleanly.
- **Backward compatibility:** `gpu/amd/card.tsv`, `gpu/amd/gfx942/e2/card-e2.tsv`, and all `OMPLAN01` (`omega`, `controls`, `omega-vram`) plans and negative controls remain 100% intact (`OMEGA-GPU-AMD-PLANGEN PASS units=4 plans=3 controls=10 caught=10`).
- **Compiler architecture note (`omega-resir` vs. native `gfx942` HSACO):** `seed/ng/target/chips.tsv` maps `amd-mi300x` (`isa=19`, `mma=32` MFMA) to the portable `spirv` backend in `omega-resir`, whereas peak bare-metal MI300X throughput uses native `gfx942` HSACO packed by pure-Omega `gpu/amd/gfx942/hsaco.om` (mirroring how GB10 uses native `bw_enc_sm121.om` + `om/gpu/q36/emit_prefill.om`).
