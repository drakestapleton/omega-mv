<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega as a Proof-Carrying StableHLO & Zero-CUDA PJRT Prototype for Google's 2027 AI Stack

**For Sergey Brin and Google AI Infrastructure Leadership** | **Author:** Drake Stapleton | **Date:** 2026-12-18

## What This Unlocks

Every model coming out of TensorFlow 2.22 (now in maintenance mode), Keras 3, JAX, and PyTorch/XLA crosses one narrow bridge: **StableHLO** into **OpenXLA PJRT (`GetPjrtApi()`)**. Going into 2027, that bridge has two structural bottlenecks:

1. **The Recursive Self-Improvement (RSI) verification wall:** When AI systems rewrite their own compiler passes or kernels, running each candidate twice and hoping floating-point outputs agree is slow and still misses silent data corruption (SDC).
2. **Hardware lock-in and CUDA sprawl:** Supporting GPUs outside TPU requires shipping dozens of closed CUDA packages and an LLVM-scale compiler stack, while migrating legacy TensorFlow 2.22 models risks silent numerical drift.

I built a pure-Omega prototype (zero C, zero GCC, zero LLVM, zero CUDA) that sits underneath StableHLO, lowers parsed StableHLO ops into real Tile IR nodes for chip-specific `OM3C01` SMEM/register checks, checks rewrite pairs in `shlo_rsi_gate`, and exports OpenXLA's PJRT C API (`GetPjrtApi()`, `struct_size=1144`, `138` slots, `api=0.116`) from a **16 KiB** statically linked `DT_NEEDED=none` ELF64 shared library (`libomega_pjrt.so`).

## Live Results Verified on Google Cloud Hardware (Scoped by Workload)

I ran the repository end to end on **Google Colab Pro+ TPU `v5e-1`**, **Google Colab `G4` (NVIDIA RTX PRO 6000 Blackwell, 96 GB)**, **Google Colab Linux `x86_64` CPU** (M1-M4 upgrade pass), **Apple Silicon**, and **Spark `qemu-x86_64`**. Workloads of different sizes sit on separate rows so timings are never conflated.

| Workload / Metric | Google Colab TPU `v5e-1` | Google Colab Blackwell `G4` | Colab Linux `x86_64` (M1-M4) / Mac |
|---|---|---|---|
| **Closed XLA Compile (`1024x1024x2048` BF16 MLP on silicon)** | `562.5 ms` (`jax.jit`, `libtpu cl/994787025`) | `1,149.1 ms` (`TF 2.22.0` `@tf.function(jit_compile=True)`) | N/A |
| **Omega Host Gate Build + Self-Test + `ld.so` PJRT Probe** | `359 ms` (prior `api=0.76` run) | `214.0 ms` (prior `api=0.76` run) | `395.3 ms` (M1-M4 `api=0.116` run) |
| **`shlo_rsi_gate` Policy/Rewrite Check (`8`-elem `i32` `madi32` on CPU)** | `1.006 ms` (`h200-sxm`) / `1.143 ms` (`sm121`) | `0.536 ms` (`h200-sxm`) / `0.550 ms` (`sm121`) | `1.259 ms` (Colab CPU) / `0.420 ms` (Mac) |
| **Closed XLA Oracle (`7` 8-element StableHLO cases)** | **`6/7` bitwise** (`f64` drifted live, see below) | **`7/7` bitwise** (incl. IEEE-754 `f64`) | Host verified |
| **1-ULP `f32` Negative Control** (`3.75` vs `3.7500002`) | Caught (`rc=1`, `MISMATCH index 0`) | Caught (`caught=True`) | Caught (`rc=1`) |
| **M2 Real Tile IR Lowering (`64x64 f64 dot_general`, `131,072` B SMEM)** | N/A (added in M2) | N/A (added in M2) | `h200-sxm` admit (`rc=0`), `sm121` reject (`rc=72`) |
| **M3 `libomega_pjrt.so` (`16,384` B, `DT_NEEDED=none`, `api=0.116`)** | Prior `api=0.76` (`21324f80...`) | Prior `api=0.76` (`21324f80...`) | Non-square `[2,3]`, `8192B`, concurrent, `0` `/tmp/om_*`, SHA `7d43d26d...` |
| **M4 Evidentia `OMEV02` Proof** (gate lattice + lowering + SMEM/spill model) | Prior `decls=43` policy proof | Prior `decls=43` policy proof | `decls=66`, `axiom_mask=0`, mutant killed `rc=76` |

### Three Concrete Things I Caught Live on Google's Stack

1. **Silent `f64` emulation corruption on live TPU `v5e-1`:** `libtpu` (`cl/994787025`) did not refuse `f64`. It silently returned `0.1 + 0.2 = 0.2999999999999998` (expected `0.30000000000000004`) and overflowed `1e300 + 1e300` to `inf` (expected `2e+300`), while Blackwell `G4` returned bitwise IEEE-754 results on all `7/7` cases. Omega's bitwise gate caught the drift on TPU immediately (`rc=1`).
2. **CUDA 13 dependency sprawl vs. a 16 KiB PJRT C ABI plugin:** Colab's default `G4` Blackwell image ships 30+ NVIDIA/CUDA 13 packages (`jax-cuda13-plugin`, `tensorflow_cuda13`, `cublas 13.1`, `cudnn 9.24`, `nccl 2.30`, `nvshmem 3.4`, and more). `libomega_pjrt.so` is one `16,384`-byte ELF64 shared object (`DT_NEEDED=none`, `api=0.116`, `struct_size=1144`). After M3, it allocates per-executable `SYS_mmap` handles, dynamic `SYS_mmap` buffers (verified at `8,192` bytes with `munmap` delete), exact `OutputElementTypes`/`OutputDimensions` via `shlo_rsi_gate --meta` (verified on `2x4 @ 4x3 -> 2x3` `f32`), and atomic `pid`+`seq` IPC paths unlinked immediately after each call (`0` leftover `/tmp/om_*` files).
3. **Default JAX backend fragility on `G4`:** On `jax 0.11.1` inside Colab's default Blackwell `G4` image, `JAX_PLATFORMS=gpu` failed with `RuntimeError: Unable to initialize backend 'rocm'` while `JAX_PLATFORMS=cuda` initialized `[CudaDevice(id=0)]` (`cuda 13000`).

## Honest Scope Boundary & Open Engineering Items

- **Subprocess IPC vs. in-process compiler:** `libomega_pjrt.so` still invokes the companion `shlo_rsi_gate` binary via `fork`/`execve` using atomic per-call files unlinked immediately on return (zero leftover files and concurrent multi-executable verified, not yet single-binary in-process execution).
- **JAX `0.11.1` plugin registration:** Live registration through `jaxlib.xla_client.load_pjrt_plugin` returned `AttributeError: module 'jaxlib.xla_client' has no attribute 'load_pjrt_plugin'` in `jax 0.11.1`. Testing against JAX `0.11.1`'s current `register_plugin` / `jax.extend.backend` interface and TensorFlow `NextPluggableDevice` remains open.
- **Evidentia `OMEV02` proof boundary:** `seed/stablehlo/proofs/shlo_rsi_gate.evp` (`decls=66`, `axiom_mask=0`, `slab_merkle_root=3a1d58d392fc7fe6eaf9e32662b012bc2cf31ad8f544c58deaee50258ee14635`, broken `sm121` admit control killed `rc=76`) formally models the gate admission lattice, `sgLowerSlotToTileIR` primitive dispatch, and SMEM/register budget guardrails. Full operational-semantics correspondence of the `.om` parser/evaluator to machine code is not yet mechanized.
- **Physical silicon scope (`NOT_RUN` for direct Omega SASS):** Direct Omega SASS kernel execution over KFD/driver on Colab's Blackwell `G4` GPU is `NOT_RUN` (`DMESG_READABLE=NO`, so kernel XID delta is `NOT_OBSERVABLE`; `nvidia-smi` reported `ecc.errors.uncorrected.volatile.total=0`). The `7` StableHLO oracle cases, `1-ULP` negative controls, and BF16 MLP cold-compile timings ran through Google's closed `libtpu` / `TF 2.22.0` XLA runtime. The TF `G4` `0.3357 ms` / `25.59 TFLOP/s` timing includes per-iteration host sync (`y[0,0].numpy()`), not peak Tensor Core throughput.

## Reproduce Everything in 60 Seconds

- **1-Click Google Colab Notebook:** https://colab.research.google.com/github/drakestapleton/omega-mv/blob/main/docs/colab/Omega_Google_2027_StableHLO_PJRT_Wedge.ipynb
- **Canonical Interplane Repository:** https://interplane.io/drakestapleton/omega-mv
- **GitHub Mirror:** https://github.com/drakestapleton/omega-mv
- **Full Evidence Receipt & Verbatim Logs:** https://github.com/drakestapleton/omega-mv/blob/main/docs/evidence/google-stablehlo-pjrt-wedge-20261218/RECEIPT.md

```sh
git clone --depth 1 https://interplane.io/projects/omega-mv/repo.git
cd omega-mv
sh seed/stablehlo/gate-google-wedge.sh
shasum -a 256 -c docs/evidence/google-stablehlo-pjrt-wedge-20261218/SHA256SUMS.txt
```

## No Small Pilots: Build the 2027 Underside Directly

I am not here to pitch a timid 30-day shadow trial on toy kernels. You did not walk back onto the floor in Mountain View to optimize committees, and I did not bootstrap a language, compiler, proof kernel, and multi-architecture backend from a 408-byte seed to sit in a slide deck.

Every frontier lab is hitting the same wall: recursive self-improvement breaks down when the compiler stack is opaque, the GPU runtime needs 30+ closed vendor wheels just to boot, and production silicon silently drifts on `f64` while the verifier stays green.

Put me directly in the room with the OpenXLA, TPU, and RSI leads in Mountain View and I will go straight at the full stack:

1. **In-process production PJRT:** Move `shlo_rsi_gate` in-process inside `libomega_pjrt.so` and wire it directly beneath JAX, Keras 3, and TensorFlow 2.22 with zero LLVM and zero CUDA dependency sprawl.
2. **Full-graph StableHLO to Tile IR on real fleet silicon:** Lower production frontier graphs across TPU `v5e`/`v6e`, Hopper `SM90`, and Blackwell `SM121`, cutting compile bloat and enforcing zero-spill hardware budgets from the ground up.
3. **Proof-carrying RSI as the default gate:** Promote Evidentia `OMEV02` from policy-table and lowering-dispatch proofs to full operational-semantics verification so AI-authored rewrites earn admission mathematically in sub-millisecond time instead of gambling on heuristic reruns.

If this holds up against your hardest compilers and silicon, Google owns a sovereign, auditable, zero-CUDA underside for the next decade. If any piece breaks, the negative controls flag the exact line in milliseconds. Put the real problem on the table.
