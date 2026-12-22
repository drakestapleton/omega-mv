<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Chapter 6: Zero-CUDA GPU Architecture & Native LLM Inference

## 6.1 How Omega Drives GPUs Without CUDA, HIP, Vulkan, or `libc`

Conventional AI stacks rely on a massive stack of proprietary user-space libraries: Python → PyTorch → `libcudart` / `libcublas` / `libcudnn` → `libcuda.so.1` → `nvcc`/`ptxas` → kernel driver.

Omega eliminates the entire user-space GPU stack. An Omega GPU program is a single statically linked AArch64 ELF binary (`ldd` reports `not a dynamic executable`) that:
1. **Encodes native GPU machine code directly in pure `.om`** (for example, NVIDIA Blackwell SM121 SASS, Hopper SM90, AMD gfx942 HSACO, Intel Xe2/Xe3 ISA, pure-Omega SPIR-V, or WGSL), with no `nvcc`, no PTX, no `ptxas`, no LLVM, and no `spirv-tools`.
2. **Constructs hardware command packets directly** (Blackwell Queue Meta Data `QMD` + GPFIFO ring entries, AMD AQL packets, or Intel Xe batch buffers).
3. **Talks straight to the Linux kernel device nodes** using Omega's typed device/mapping host words (`devctl`, `devcall`, `uvmctl`, `vfioctl`, `kfdctl`, `mapnew`).

```mermaid
flowchart TD
    APP["Pure-Omega Binary (e.g. q36-serve, 715 KB static ELF)<br/>Zero CUDA · Zero PyTorch · Zero Python · Zero libc"]
    ENC["Pure-OM ISA Encoder & Scheduler<br/>SM121 SASS / AMD gfx942 / Intel Xe / SPIR-V"]
    QMD["Hardware Command Packer<br/>GPFIFO Ring · QMD · Batch Buffers"]
    DEV["Omega Host Device Words<br/>devctl · uvmctl · vfioctl · kfdctl · mapnew"]

    subgraph Kernel["OS / Firmware Boundary"]
        NV["NVIDIA Open Kernel Modules<br/>/dev/nvidiactl · /dev/nvidia0 · /dev/nvidia-uvm<br/>+ Signed GSP Firmware"]
        VFIO["Userspace VFIO / IOMMU Path<br/>vfio-pci + ARM SMMUv3 (gpu/driver/)"]
        OTHER["AMD KFD (/dev/kfd) · Intel drm/xe"]
    end

    APP --> ENC --> QMD --> DEV
    DEV --> NV
    DEV --> VFIO
    DEV --> OTHER
```

> **Honest hardware boundary:** On the NVIDIA DGX Spark GB10 today, live production model serving (`q36-35b` / `q36-serve`) eliminates **all** user-space CUDA libraries (`libcuda.so.1`, `libcudart`, `cuBLAS`, `nvcc`), while still running above NVIDIA's open-source kernel modules (`nvidia.ko`, `nvidia-uvm.ko`) and NVIDIA's cryptographically signed GSP firmware (which the GPU hardware enforces by signature). A pure-Omega userspace VFIO/GSP driver path (`gpu/driver/`) is developed alongside it for bare-metal / zero-NVIDIA-kmod operation.

---

## 6.2 Multi-Vendor `gpu/` Architecture

Everything under `gpu/` is **100% pure seeded Omega** built by `seed/out/omc` (`405` units in `gpu/units.tsv` + `54` units in `gpu/extra-units.tsv`):

| Directory | Target / Role | Key Capabilities & Verification Scope |
| --- | --- | --- |
| `gpu/nvidia/` | NVIDIA Blackwell SM121 (`sm_121`) | SM121 SASS encoder (`bw_enc_sm121.om`), register allocator, cubin writer, QMD/GPFIFO launcher, `nvrm` context, Arboris arena/compute-lock (`gpu/nvidia/native/arboris/`), disassembler (`sm121dis`), and host/silicon checks. **Silicon-verified on DGX Spark GB10.** |
| `gpu/tile/` | Physics-synthesizing tile compiler & `OMGS01` | Pure-Omega Tile IR (`30` ops), superoptimizer, `OMGS01` canonical strand (`docs/spec/OMGS01.md`), emitters for `sm121`, `sm90`, `intel-xe`, `spirv`, `wgsl`, and `tile-a64` (integrated into unified Rung-6 `omc` M5/M6). **H200 & GB10 silicon-verified.** |
| `gpu/driver/` | Pure-Omega GB10 VFIO/GSP driver | `113` `.om` files implementing pure-Omega VFIO/SMMUv3/GSP RPC driver logic (`docs/gpu/GSP_RPC_REGISTRY_REFERENCE.md`). |
| `gpu/amd/` | AMD Instinct (`gfx942` / MI300X) | Pure-Omega HSACO object writer, gfx942 ISA encoders, KFD ioctl layer, `card.tsv` receipt table. Launcher exercised on MI300X (CPU plan prepared externally). |
| `gpu/intel/` | Intel Xe2/Xe3 (Panther Lake) | Direct `drm/xe` backend (`records.om`, `batch.om`, `isa.om`, `plan.om`, `launch.om`), 11-ioctl `-EBADF` selftest, `x86linux` cross-compile. **Host-tested** (physical Intel GPU `NOT_RUN`). |
| `gpu/spirv/` | Portable SPIR-V (OpenCL & Vulkan) | Pure-Omega SPIR-V emitter (`emit.om`), validator (`val.om`), compute executor (`run.om`), and bit-exact 0-ulp SHA-256 conformance checker (`conform.om`), with zero `spirv-tools`, Vulkan, or lavapipe required. **Host-executed** (GPU `NOT_RUN`). |
| `gpu/hw/` & `gpu/forge/` | Hardware manifests & FORGE | `hwman` capability manifest (`manifest.tsv`) and pure-Omega FORGE hardware descriptor, envelope, and realization engine. |
| `gpu/qual/` | Non-NVIDIA & x86-64 qualification kit | Strictly separates `EMULATED`/`HOST_TESTED` from physical hardware (`BLOCKED_HARDWARE` when target silicon is absent). |

---

## 6.3 Case Study: Serving a 35B LLM in One 715 KB Static Binary (`om/gpu/q36/`)

The flagship demonstration of Omega's GPU stack is **`q36-35b` (`q36-serve`)**, an OpenAI-compatible HTTP server for **Qwen 3.6 35B-A3B** (40 layers: 30 Gated DeltaNet + 10 Full-Attention `hd=256`, `D=2048`, 256 MoE experts with top-8 routing, `vocab=248,320`, 128K context window).

### How `q36-serve` Works End-to-End

1. **Weight loading & on-GPU Full-W4 quantization:** Reads `safetensors` shards directly from disk into GB10 Unified Virtual Memory (UVM) using Omega host words, and quantizes weights on-GPU to block-32 symmetric INT4 (`~19.5 GB` resident in VRAM, cold load in `43-72 s` across recorded windows).
2. **13 hand-tuned SM121 decode kernels (`emit_fast.om`) + 17 Tensor-Core prefill kernels (`emit_prefill.om`):**
   - **Full-W4 streaming GEMVs & 9-expert MoE:** `w4_b32_gemv_fast`, `w4_b32_grouped8_fast`, and 4-row-per-warp `LDG.E.128` kernels shrink per-token memory traffic from `2.57 GB/tok` (FP8) down to `0.79 GB/tok` (backbone) / `1.07 GB/tok` (with two-pass exact `lm_head`).
   - **W4 Two-Pass Exact `lm_head`:** Screens all `248,320` vocabulary rows in W4 (`0.286 GB`), then rescores the top-64 candidates in exact BF16, achieving `1.258 ms` (`96.1%-98.5%` of GB10's `236.9 GB/s` memory ceiling) with **100% bit-exact `argmax` parity** against full BF16.
   - **Single-Submit 40-Layer GPFIFO Replay:** Pre-records native QMD command buffers so all 40 layers + `lm_head` execute in **one single GPU submission** with zero CPU hops between layers.
   - **SM121 Tensor-Core Chunked Prefill:** Uses `HMMA.16816.F32.BF16` Flash-Attention-2, zero-barrier warp-resident chunked GDN (`SHFL.BFLY`, zero `BAR.SYNC`), and hot-first deduplicated 256-expert MoE bucketing (`B_MAX = 512` tokens/chunk).
3. **Arboris Online Co-Activation Prefetcher (`arboris/prefetch.om`):** Tracks 39 cross-layer expert transitions (`L → L+1`) in a compact Space-Saving table (`159,744` uints), running asynchronously overlapped with GPU execution (`47-100 µs/tok` overhead, `40%-52%` live prompt hit rate, `93%` on repeating domain transitions).
4. **Pure-Omega ByteLevel BPE Tokenizer & HTTP Server:** A 2-byte-indexed `65,536`-bucket BPE tokenizer (`tokenizer.om`) and bounded HTTP/1.1 + SSE server (`GET /health`, `GET /v1/models`, `POST /v1/chat/completions`) compiled into one `715 KB` static ELF.

### Recorded GB10 Silicon Measurements (Zero User-Space CUDA)

| Workload (DGX Spark GB10, exclusive quiet windows) | Measured Result | Scope / Receipt |
| --- | --- | --- |
| 35B Full-W4 real-weight decode (`q36-decode` / `q36-serve`) | **`67.09-67.91 tok/s`** (`14.72-14.91 ms/tok`) | `PARITY=EXACT`, `XID_DELTA=0` (`om/gpu/q36/README.md`, `evidence/HELIX-BRAID4-RSI-JIT-20261121/`) |
| 35B Full-W4 1K-4K chunked Tensor-Core prefill | **`1,788-1,861 tok/s`** (`550 ms` @ 1K, `2.26 s` @ 4K) | `24.5×-25.1×` over sequential W4, `XID_DELTA=0` |
| 35B Full-W4 16K context prefill | **`1,123-1,124 tok/s`** (`14.57 s`) | 128K context window supported, `XID_DELTA=0` |
| W4 Two-Pass Exact `lm_head` (`248,320 × 2,048`) | **`1.258 ms`** (`227.6-233.3 GB/s`, `96-98.5%` ceiling) | `8/8` bit-exact `argmax` vs. full BF16 (`nvrm_errors_delta=0`) |
| Inkling-2-Mini fixed-slot OOM-free server (`om/gpu/inkling2/`) | Fixed 8 stream slots, zero heap; 9th request → HTTP `503 server_busy` | Live GB10 self-test (`om/gpu/inkling2/README.md`) |
