<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# gpu: the GPU layer of Sovereign Intelligence (SI)

![1536x1024 emerald and violet aurora borealis over Lofoten peaks and glassy Arctic fjord, rendered natively on physical NVIDIA Blackwell GB10 using Pure-Omega SM121 HMMA.16816.F32.BF16 SASS and direct NVRM ioctls.](../apps/omega-diffusion/img/awe-lofoten-aurora-1536x1024.jpg)

| Kyoto Gion Twilight Rain (`1536x1024`) | Patagonia Alpenglow (`1536x1024`) | Himalayan Snow Leopard (`1536x1024`) |
| :---: | :---: | :---: |
| ![1536x1024 Kyoto Gion after autumn rain rendered natively on GB10.](../apps/omega-diffusion/img/awe-kyoto-rain-1536x1024.jpg) | ![1536x1024 Torres del Paine granite spires at sunrise rendered natively on GB10.](../apps/omega-diffusion/img/awe-patagonia-1536x1024.jpg) | ![1536x1024 backlit Himalayan snow leopard rendered natively on GB10.](../apps/omega-diffusion/img/awe-snow-leopard-1536x1024.jpg) |

> Live silicon showcase: [**`apps/omega-diffusion/gpu/`**](../apps/omega-diffusion/README.md) composes `gpu/nvidia/native/{nvrm,blackwell}/`, `gpu/tile/sm121_addresses.om`, and `om/encoder/bw_enc_sm121.om` into a **`365 KB` Pure-Omega Blackwell GB10 binary** executing all `2,406` SDXL tensors (`512x512` in `1.62 s`, seamless untiled `1536x1024` / `1024x1536` 1.57 MP Ultra-HD at `87.81%` mean GPU utilization, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=sdxl-ultra-hd-transformer-decode`, `layers=2406`, `payload_bytes=6671227648`, `XID_DELTA=0`; NVIDIA open kernel modules `580.173.02` + signed GSP firmware).

Drake named the combined stack Sovereign Intelligence (SI); Omega is its language and compiler. This
directory, "Omega GPU", holds SI's GPU back ends: code generators and object writers, driver-interface
data layers, launchers and the gates that check them. Everything here is seeded Omega (`.om`) built by
this repository's own compiler, `seed/out/omc`, plus the data tables those units read.

The initial GPU layer moved here from the retired CUDApp archive one piece at a time (aien-architecture-mv ADR 0047, accepted by
Drake on 2026-11-14). Only pure seeded Omega moved in (Drake, 2026-11-14: "make sure it's pure omega when it's in
there"): non-Omega files were rewritten in Omega or retained in the archived CUDApp repository as historical reference.
The AMD (`gpu/amd/`), NVIDIA (`gpu/nvidia/`), Intel Xe (`gpu/intel/`), SPIR-V (`gpu/spirv/`), hardware-manifest
(`gpu/hw/`), runtime-slice (`gpu/runtime/`), Tile compiler (`gpu/tile/`), TSNC codec (`gpu/tsnc/`), qualification kit
(`gpu/qual/`), and extra pure-Omega driver/adapter/compute units live here; see [`gpu/UNITS.md`](UNITS.md) and
[`gpu/nvidia/README.md`](nvidia/README.md) for the historical import notes. Rung-6 unified `omc` milestones M5 and M6
(`docs/evidence/omc-uni-m5-20261218/`, `docs/evidence/omc-uni-m6-20261218/`) compile these backends directly inside
`seed/out/omc`, including single-file mixed host+GPU `kernel ... target <gpu>` compilation.

## Layout

| Path | Contents |
| --- | --- |
| `gpu/<vendor>/` | Source: one directory per target or interface (`gpu/amd/gfx942/`, `gpu/amd/kfd/`). |
| `gpu/<vendor>/gate.om` | The back end's gate, in Omega. |
| `gpu/<vendor>/card.tsv` | The bytes the receipts record, written once from the receipts it names: what ran on hardware, and host-built references marked as such. |
| `gpu/<vendor>/import/` | How the back end came here: the filter-repo command and its commit map. |
| `gpu/amd/` | AMD Instinct MI300X (`gfx942`) HSA v5 writers (`hsaco.om`, in-memory `hsaco_lib.om`), KFD launcher (`kfd/launch/`, `kfd/launch-e2/`, `kfd/launch-moe/`), E2/E4 kernels, plan generator, and gates. |
| `gpu/nvidia/` | NVIDIA Blackwell/Hopper units, imported `om/` and `native/` trees, `checks/`, `coder/`, `compat/`, `driver/`, `lib/`, `moe-wide/`, and `tools/`. |
| `gpu/intel/` | Experimental Intel Xe2/Xe3 (`bmg`/`lnl`/`ptl`) encoder, verifier, `drm/xe` launcher, and `hw_qual/` package. |
| `gpu/spirv/` | Pure-Omega SPIR-V emitter, validator (`val.om`), OpenCL kit, and conformance checks. |
| `gpu/hw/` | Hardware capability manifest (`hwman`) and `manifest.tsv`. |
| `gpu/runtime/` | Pure-Omega CUDApp `src/` inventory, rewritten runtime units, and `OMEGA-GPU-RUNTIME` gate. |
| `gpu/tile/` | Proof-carrying Tile IR compiler (`30` ops), 6 backends (SPIR-V, Xe, SM121, SM90, WGSL, AArch64 NEON), `OMGS01` strand engine (`omg_strand.om`), typed-hole synth, and word replay. |
| `gpu/tsnc/` | Pure-Omega Intel TSNC v2 texture codec, BC1 decoder, and 3-layer MLP trainer/gate. |
| `gpu/kernels/` | Shared pure-Omega GPU kernel helper definitions. |
| `gpu/h2h/` | Head-to-head GPU benchmark harness units. |
| `gpu/m9/`, `gpu/m10/`, `gpu/m11/`, `gpu/moe/` | Milestone M9/M10/M11 serving, transfer-meter, and MoE packaging/qualification directories (`gpu/m11/serve/`). |
| `gpu/targets.om` | The shared target table and code-object loader checks. |
| `gpu/driver/` | Pure-Omega GB10/GB20B GPU driver units (initially 88 `.om` files imported from `omega-gpu-driver` `81b579e4c371`, plus `gpu/driver/om3/` and `gpu/driver/aien-gpu/` consolidated from `aienux/gpu/` with `aien-gpu` `e2dce03ad` history in `gpu/import/aien-gpu/`). |
| `gpu/cuda-crack/` | Pure-Omega sm_121 ISA table generator and reencoder moved from `cuda-crack` (`8efa1bb3f4cf`, 3 `.om` files; import record `gpu/import/cuda-crack/`). |
| `gpu/adapters/` | Pure-Omega hardware accelerator adapter and provider router (converted from `spark-adapters`, `da269adf5ff1`, 3 `.om` files). |
| `gpu/head-to-head/` | Pure-Omega paired A/B GPU benchmark comparator and parity verifier (converted from `gpu-head-to-head`, `48e331f2cf5e`, 3 `.om` files). |
| `gpu/forge/` | Pure-Omega FORGE hardware descriptor, envelope, provider and realization engine (converted from `physics-mv`, `29039514eaf8`, 6 `.om` files). |
| `gpu/algebra/`, `gpu/checker2/`, `gpu/rx/`, `gpu/physics0/`, `gpu/turing/` | Converted pure-Omega support units compiled via `gpu/extra-units.tsv` (mixed algebra, LRAT checker, adaptive regulator/router, physics0, Turing selector). |
| `gpu/extra-units.tsv`, `gpu/extra-units-gate.om` | Compile-reproducibility gate (`OMEGA-GPU-EXTRA-UNITS`, 79 units) for `gpu/driver/`, `gpu/cuda-crack/`, `gpu/adapters/`, `gpu/head-to-head/`, `gpu/forge/`, `gpu/algebra/`, `gpu/checker2/`, `gpu/rx/`, `gpu/physics0/`, `gpu/turing/`, `gpu/nvidia/coder/`, `gpu/nvidia/moe-wide/`, `gpu/nvidia/compat/`, `gpu/nvidia/lib/`, `gpu/nvidia/tools/{c5,omtrace,prof,tilelab,sm121dis,doctor,dagsim}/`, `gpu/nvidia/driver/device.om`, `om/gpu/{encoder/bw_enc_sm121_v2,encoder/nvfp4_numerics,qmd/l2_policy,blas/*,dnn/*,spiral/*}.om`, and `gpu/qual/`, kept separate so `gpu/units.tsv` (405 units, `OMEGA-GPU-UNITS`) stays unchanged. |
| `gpu/qual/` | Pure-Omega physical hardware qualification kit (`x86linux_qual.om`, `non_nvidia_qual.om`, `qual_test.om`, `gate.sh`) for x86-64 Linux and non-NVIDIA GPUs (AMD KFD, Intel Xe, OpenCL/SPIR-V), strictly separating `EMULATED`/`HOST_TESTED` from physical hardware qualification (`BLOCKED_HARDWARE` when target hardware is absent). |

A moved back end keeps the history of its Omega files: `git log --follow gpu/amd/gfx942/hsaco.om` shows
its CUDApp commits. To find the new commit for a CUDApp commit, look it up in
`gpu/<vendor>/import/commit-map`. Receipts stay in CUDApp where they were written.

## One compiler

Every unit here is built by `seed/out/omc`, and every gate refuses any other compiler before it builds
anything. The digest is read from `seed/out/omc.sha256`. No back end carries a compiler pin of its own.

## Gates

- `tests/gates/run.sh gpu-amd` (manifest `tests/gates/omega-gpu-amd.gate`) builds and runs `gpu/amd/gate.om`. See `gpu/amd/README.md`.
- `tests/gates/run.sh gpu-units` (`OMEGA-GPU-UNITS`) builds and runs `gpu/units-gate.om` over the 405 units in `gpu/units.tsv`. See `gpu/UNITS.md`.
- `gpu/extra-units-gate.om` (`OMEGA-GPU-EXTRA-UNITS`) checks the 79 units in `gpu/extra-units.tsv`.
- `tests/gates/run.sh gpu-driver`, `gpu-runtime`, `gpu-checks`, and `gpu-amd-rest` run the corresponding Omega gates under `gpu/nvidia/driver/`, `gpu/runtime/`, `gpu/nvidia/checks/`, and `gpu/amd/rest/`.
- `OMC=seed/out/omc sh gpu/spirv/check.sh` runs pure-Omega SPIR-V validation (`val.om`), execution (`run.om`), mutant, and host-conform (`conform.om`) checks over `gpu/spirv/` (also run by `./uxl-run.sh`).
- `OMC=seed/out/omc sh gpu/intel/gate.sh` compiles and checks the pure-Omega Intel Xe2/Xe3 (Panther Lake) backend under `gpu/intel/` (`records.om`, `batch.om`, `isa.om`, `plan.om`, `launch.om`, 11-ioctl `drm/xe` kernel `-EBADF` selftest, and `x86linux` cross-compile).
- `OMC=seed/out/omc sh gpu/qual/gate.sh` compiles and runs the pure-Omega x86-64 Linux and non-NVIDIA GPU qualification kit (`gpu/qual/`).

Host results are never hardware qualification. A hardware result applies to a later revision only for the bytes that are still identical, and `card.tsv` says which bytes those are.
