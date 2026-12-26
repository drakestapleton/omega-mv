<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega 2.0: The Realized UNCOL

> **The compiler is the intelligence and it always has been.**

![Omega 2.0 GPU-Native Pure Seeded Omega compiler and NVIDIA DGX Spark Blackwell GB10 driver, studio hero photograph rendered natively on Blackwell GB10 via Pure Seeded Omega omega-sd-worker-gb10](img/launch/32-Omega-2-0-Hero.jpg)

**What this unlocks for you:** In 1958, Melvin Conway and the SHARE committee proposed **UNCOL**: `M` front ends targeting `N` machines through one shared intermediate fabric instead of `M x N` incompatible compiler silos. **Omega 2.0 (`omc`, `v2.0.0`) realizes UNCOL symmetrically on both ends inside ONE standalone `6.95 MiB` binary (shipped in the `omega-mv` monorepo and as an SPDX-normalized MIT standalone build in `drakestapleton/omega-compiler`) cold-bootstrapped from a 408-byte seed in `2.80 s` (`2,800 ms`):**
- **Any Language In (`20` built-in front ends + runtime `--lang-spec <tsv>` + `--print-langs`):** Feed **C, Python, Rust, Go, Zig, JavaScript, CUDA (`__device__` and parsed-AST `__global__`), Lean 4 (`def` and equational `theorem` -> zero-axiom Evidentia `.evp`), native Omega (`om1`/`om2`/`omi`/`om-mod`/`oir`/`oxir`/`tile`/`om3`/`om4`/`lang-strand`/`mlir`), or any external language described by a 22-column TSV (`lua.lang.tsv`, `swift.lang.tsv`)** straight into `omc` without recompiling `omc`. All 11 tested languages lower to **byte-identical canonical `OSC1IR` and identical SHA-256 `SEMANTIC_ID`** (`aa60c27f6fcee62a...` on `mix`, `0cea6d588fb2f087...` on `gcd`).
- **Any Hardware Out (`17` targets + embedded `chips.tsv` + `--print-chips` + `ommp-morph` + `8` GPU drivers + `34` built-in apps):** Emit native CPU/UEFI/RV64/WASM/WGSL/SPIR-V/StableHLO/NKI/GPU machine code, drive all 48 SMs on NVIDIA DGX Spark GB10 directly through the GSP (replacing CUDA), target Blackwell Ultra (`sm_103`), Hopper (`sm_90`), AMD KFD (`gfx942`), and Intel `drm/xe` (`Xe2`/`Xe3`), link bidirectional C `.so` shared libraries (`bridge-shlib`/`bridge-native`/`bridge-toc`), or materialize all **34** embedded drivers, Multimodal Diffusion workers, and LLM engines directly from an empty directory.

**Your coding agent can now write Pure Omega code (or feed C, Python, Rust, Go, Zig, JavaScript, CUDA, or Lean 4) straight into `omc` to talk directly to DGX Spark GB10 through the GSP.** Hand any coding agent ONE `omc` binary plus `docs/PROMPT-KIT.md` and this guide: in an empty directory with no external SDKs or sidecar files, the agent can emit single-file `driver spark` / `spark-blas` / `spark-dnn` / `spark-math` / `spark-all` / `amd-kfd` / `intel-xe` + `kernel ... target sm121` programs, compile CUDA `__global__` `.cu` kernels straight to SM121 cubins or SPIR-V/WGSL, verify Lean 4 theorems as zero-axiom Evidentia `OMEV02` proofs, self-verify every instruction with `OMC_DIAGNOSTICS=1|2`, `omc --disasm sm121`, and `omc --inspect-cubin`, probe local GPUs with `omc --gpu-doctor`, export language or chip tables with `--print-langs` / `--print-chips`, or materialize any of the 34 embedded apps via `omc --build-app <name>`.

---

## 1. Architecture: One Single Binary (`omc`) With Everything Inside

![Omega 2.0 GSP architecture diagram showing Mode A single-file driver spark and Mode B direct VFIO/SMMUv3 GSP dispatch onto 48-SM Blackwell GB10](img/launch/35-Omega-2-0-GSP-Architecture.jpg)

Omega 2.0 (`v2.0.0`) closes the symmetric UNCOL loop (`Any Language -> Canonical ΩIR + SHA-256 SEMANTIC_ID + Evidentia OMEV02 -> Any Hardware`) while replacing the entire CUDA compiler, developer toolkit, and userspace runtime stack natively in Pure Seeded OM-2 through two complementary GSP dispatch modes targeting the 48-SM Blackwell GB10 (`GB20B`, PCI `10de:2e12` at `000f:01:00.0`, 128 GiB unified LPDDR5x at 273 GB/s, 24 MiB GPU L2, 345 GB/s/dir NVLink-C2C):

```text
+------------------------------------------------------------------------------+
|      ONE SINGLE BINARY: omc (Omega 2.0 / v2.0.0, 6.95 MiB, 408-byte seed)    |
|  The Realized UNCOL: 20 front ends + --lang-spec -> OIR + chips.tsv + OMMP01 |
|       -> 17 targets | 8 single-file GPU drivers | 34 built-in --build-apps   |
+------------------------------------------------------------------------------+
        |                                                       |
        | Mode A: Single-File Host + GPU Binary                 | Mode B: Direct Userspace GSP Driver
        | (Stock DGX Spark Ubuntu Linux)                        | (Built from memory via omc --build-app)
        v                                                       v
+---------------------------------------+       +---------------------------------------+
| Single .om source (or --mode cuda):   |       | Run from an EMPTY directory:          |
|   om2                                 |       |   omc --build-app spark-iort-audit    |
|   driver spark  (or spark-blas /      |       |   omc --build-app spark-iort-patch    |
|     spark-dnn / spark-math /          |       |   omc --build-app spark-vfio-boot     |
|     spark-all / amd-kfd / intel-xe)   |       |   omc --build-app spark-vfio-compute  |
|   kernel k0 target sm121 chip sm121   |       |   (plus 30 more apps: diffusion-*,    |
|     op mxfp4_moe_gemm                 |       |    llm-gb10, bridge-*, ommp-morph,    |
|   end                                 |       |    amd-*, intel-xe*, spirv-*)         |
+-------------------+-------------------+       +-------------------+-------------------+
                    |                                               |
                    | omc compiles host A64 + SM121 SASS            | omc compiles embedded OM-2 units
                    | + static hazard/stall proof + OM3C01          | directly from memory (no repo files;
                    | + splices embedded driver/BLAS/DNN/Math       | embedded chips.tsv & langs included)
                    v                                               v
+---------------------------------------+       +---------------------------------------+
| One Static AArch64 ELF64 Executable   |       | Direct Linux VFIO + ARM SMMUv3        |
|  - Embedded 128-bit SM121 SASS        |       |  - /dev/vfio/vfio + /dev/vfio/20      |
|  - QMDv5 (384 B) + CB0 + GPFIFO       |       |  - 9 MSI-X vectors + 0x8a1d58/5c      |
|  - Direct NVRM/UVM ioctls (580.173.02)|       |  - SEC2 COTv2 (868 B) -> GSP-FMC      |
|    /dev/nvidiactl, /dev/nvidia0,      |       |  - GSP-RM RPC cmdq/statq rings        |
|    /dev/nvidia-uvm                    |       |  - 5-Level GMMU VER3 PTEs (PCF=0x11)  |
|  - Usermode Doorbell (+0x90)          |       |  - QMDv5 + CB0 + GPFIFO + BAR0 0xBB90 |
+-------------------+-------------------+       +-------------------+-------------------+
                    |                                               |
                    +-----------------------+-----------------------+
                                            |
                                            v
                    +-----------------------------------------------+
                    |  NVIDIA Blackwell GSP (RISC-V) -> 48-SM GB10  |
                    |  384 Warps | HMMA.16816 BF16 | OMMA.SF NVFP4  |
                    |  128 GiB Unified LPDDR5x | 24 MiB L2 Cache    |
                    +-----------------------------------------------+

Complete symmetric UNCOL & GPU toolkit built straight into omc (empty-dir verified):
  omc --mode <c|python|rust|go|zig|js|cuda|lean> [--emit-ir|--emit-evp|--sem-id]
  omc --lang-spec <spec.tsv> [--sem-id|--target <17 targets>]   omc --print-langs
  omc --target sm121 --op <op> [--cubin --fn <f>]               omc --target sm103 --op <op>
  omc --disasm sm121 [--pairs]                                  omc --inspect-cubin
  omc --gpu-doctor                                              omc --print-chips
  omc --build-app <name|list> [--out <path>]    -> materialize all 34 embedded apps (1.56 s)
```

### Everything Embedded Inside One `omc` Binary (Monorepo Reference Build `0ed6a73bcb7e`)

Reference sizes and digests below are from the `omega-mv` monorepo Commit 1 build (`0ed6a73bcb7e`). Because the standalone MIT distribution (`drakestapleton/omega-compiler`) normalizes source SPDX headers to `MIT`, standalone MIT users should verify against their distribution's generated `seed/out/{omc,omc-macos,omc-x86_64}.sha256` sidecars and GitHub Release `SHA256SUMS.txt` archive checksums.

- **`seed/out/omc` (`a64linux` static ELF64):** `7,285,292` B (`6.95 MiB`, `43.4%` of 16 MiB cap) | SHA-256 `b6ae8265fecd11d68bdd55e318cb2cb8e11ed3c5ecb971c8f0698a6a4e93b163`
- **`seed/out/omc-macos` (`a64macos` arm64 Mach-O + `LC_CODE_SIGNATURE`):** `7,480,096` B (`7.13 MiB`, `44.6%` of 16 MiB cap) | SHA-256 `4a10e7b199b6c5e84adcc3885f516a94db2b1345f30ca76aa7f3aadb7ce8a0f4`
- **`seed/out/omc-x86_64` (`x86linux` static ELF64):** `8,507,035` B (`8.11 MiB`, `50.7%` of 16 MiB cap) | SHA-256 `7d543cafbcf81ba04df061d0854be6f0507259c8db33fc5b3a569fba9f1d5140`

| Capability Category | Built-In `omc` Interface | What Lives Inside `omc` |
|---|---|---|
| **20 Built-In Front Ends + Any Language via `--lang-spec`** | `--mode <c\|python\|rust\|go\|zig\|js\|cuda\|lean\|om1\|om2\|omi\|om-mod\|oir\|oxir\|tile\|om3\|om4\|lang-strand\|mlir\|auto>`, `--lang-spec <tsv>`, `--print-langs`, `--emit-om2`, `--emit-ir`, `--emit-evp`, `--sem-id` | Data-driven UNCOL front-end engine (`seed/uncol/uncol_front.om`) lowering C, Python, Rust, Go, Zig, JavaScript, CUDA `__device__`, Lean 4 `def`, native `om2`, and runtime `--lang-spec` languages (Lua, Swift) to **11-way byte-identical `OSC1IR` & SHA-256 `SEMANTIC_ID`**, plus faithful parsed-AST CUDA `__global__` lowering (`vecadd` signed `int n` -> `ISETP.GE.AND` / `OpSLessThan`, `vecadd_un` unsigned `uint32_t n` and ordered nested integer casts -> `ISETP.GE.U32.AND` / `OpULessThan`, canonical SPIR-V index addressing + width-aware C11 mixed-width widening, `vecsub`, `vecmul`, `vecrev`, `axpy` -> real SM121 SASS/cubin via `bw_enc_sm121` + `cubin_pack`, validated 32-bit WGSL refusing 64-bit casts `rc=61`, `spirv-val`/`spirv-dis`-verified SPIR-V, and complete 12-pair trap-free modulo integer + short-circuit WASM; unsupported GPU ops/targets or 64-bit SM121 casts fail closed `rc=61`, `--chips`/`--chip`/`--op` refused `rc=2` on UNCOL modes) and Lean 4 `theorem` -> zero-axiom Evidentia `.evp` (refusing `sorry`/`axiom`/`native_decide` `rc=61`) |
| **17 Targets + Embedded `chips.tsv`** | `--target <a64linux\|x86linux\|a64macos\|a64efi\|x86efi\|rv64\|wasm\|wgsl\|spirv\|stablehlo\|nki\|sm90\|sm103\|sm121\|gfx942\|intel-xe\|tile-a64>`, `--print-chips`, `--chips <tsv>` | Embedded `seed/ng/target/chips.tsv` fallback on all GPU/tile/IR paths (explicit bad `--chips` fails closed `rc=73`; `--print-chips --chips` fails closed `rc=2`), `short {}` infix + `argview(i)`, WebAssembly MVP, WebGPU `WGSL`, `SPIR-V`, `StableHLO`/`MLIR`, `NKI`, `RV64`, UEFI PE/COFF, multi-vendor GPUs |
| **8 Single-File GPU Drivers** | `driver spark`, `spark-nvrm`, `spark-blas`, `spark-dnn`, `spark-math`, `spark-all`, `amd-kfd`, `intel-xe` | NVIDIA NVRM/UVM `580.173.02` + QMDv5 runtime, Tensor Core BF16 `HMMA` & NVFP4 `OMMA.SF` BLAS (`spark_blas`), FlashAttention-2 + fused RMSNorm/MLP (`spark_dnn`), XORWOW PRNG + Blelloch scan + GPU Graphs + 128B TMA (`spark_math`), AMD `/dev/kfd` HSA AQL runtime (`amd-kfd`), and Intel `drm/xe` Xe2 EU/batch runtime (`intel-xe`) |
| **GPU Compiler & Toolkit CLI** | `--target sm121`, `--target sm103`, `--disasm sm121 [--pairs]`, `--cubin [--fn]`, `--inspect-cubin`, `--gpu-doctor` | Direct 128-bit Blackwell GB10 & B300 SASS emission, 392-form disassembler, ELF64 cubin packer & `0xba55ed50` fatbin/cubin inspector, read-only multi-vendor GPU doctor (NVRM + VFIO/IORT + `/dev/kfd` + `/dev/dri/renderD128`) |
| **Direct VFIO/GSP Driver Apps (6)** | `omc --build-app spark-{iort-audit,iort-patch,bar0-ident,vfio-probe,vfio-boot,vfio-compute}` | Full Mode B direct VFIO + ARM SMMUv3 -> SEC2 COTv2 -> GSP-RM + 64 GiB 5-level GMMU suite built from memory in an empty directory (`spark-vfio-probe` `27,280` B with exact `VFIO_IOMMU_UNMAP_DMA` size checks; `spark-vfio-boot` `247,300` B; `spark-vfio-compute` `294,972` B with canonical physical anti-FLR authority, exclusive `O_EXCL\|O_NOFOLLOW` quarantine staging + parent-dir `fsync`, collision-safe isolated selftest dirs, non-bypassable shared `/run/omega-vfio-quarantine-000f-01-00.0` + legacy custody, initiating `(step, rc)` preservation & strict RX correlation) |
| **Multimodal GB10 Diffusion (5)** | `omc --build-app {diffusion-gb10,diffusion-av,diffusion-cpu,omav-tool,diffusion-parity}` | SDXL Ultra-HD Image + HyperLoRA (`33 ms` / `549,544` B), `LTX-2.3` + `OMAV01` 60fps Cinema Video + 48 kHz Stereo Sound (`BigVGAN v2`, `38 ms` / `725,204` B), portable NEON/SSE2 CPU worker, `OMAV01` tool, `19/19` + `17/17` SM121 parity auditor (user brings model weights) |
| **Native GB10 LLM Engine (1)** | `omc --build-app llm-gb10` | Pure Seeded OM-2 Blackwell GB10 Qwen4/NVFP4/Bonsai/Arboris inference engine compiled directly from embedded units (`47 ms` build, `1,344,844` B ELF) |
| **GPU Dev Tools & CUDA Shims (8)** | `omc --build-app {gpu-prof,gpu-omtrace,gpu-tilelab,gpu-dagsim,libcuda-emit,libcudart-emit,libcublas-emit,libcublaslt-emit}` | Roofline profiler, `OTR1`/Chrome/OTLP tracer, TileLab replay, `OEV1` DAG simulator, and Pure Seeded Omega AArch64 `ET_DYN` shared-library emitters (`libcuda.so.1` `9 ms` / `107,244` B, `libcudart.so.13`, `libcublas.so.13`, `libcublasLt.so.13`) |
| **Bidirectional C, FFI & `.so` Bridge (3)** | `omc --build-app {bridge-shlib,bridge-native,bridge-toc}` | Bidirectional ELF64 `.so` linker for `export fn`/`extern fn` (`bridge-shlib` `5 ms` / `63,360` B, verified with Linux `ld.so`), C/`.h`/Python/Rust/Zig/Go FFI generator (`bridge-native` `4 ms` / `152,468` B), and bounded `.om` -> C/Python emitter (`bridge-toc` `5 ms` / `220,056` B) |
| **Standalone IR, VM, Poly-Silicon & OpenXLA (4)** | `omc --build-app {rv64-sim,oxir-check,pjrt-x86-emit,ommp-morph}` | RISC-V 64 ELF simulator, independent `OXIR01` verifier (`9 ms` / `49,916` B), x86-64 `libomega_pjrt.so` OpenXLA PJRT emitter, and `OMMP01` Poly-Silicon Chameleon runtime morpher (`15 ms` / `213,312` B; adapts to unfamiliar chips via `--print-chips` + `--chips` without recompiling `omc`) |
| **Multi-Vendor GPU & Portable Compute (7)** | `omc --build-app {amd-kfd-launch,amd-serve,intel-xe-launch,intel-xe3-launch,spirv-val,spirv-run,multi-vendor-qual}` | AMD Instinct `gfx942` `/dev/kfd` HSA AQL launcher (`5 ms` / `118,180` B) & OpenAI HTTP/SSE server, Intel Arc `Xe2` & Panther Lake `Xe3` (`3 ms` / `39,228` B) `drm/xe` launchers, Khronos SPIR-V structural validator & OpenCL 2.1 ICD runner, and vendor-verified multi-vendor host probe CLI |

### Choosing Mode A vs Mode B on DGX Spark

| Mode | Kernel Driver Used | What You Need on DGX Spark | Best For |
|---|---|---|---|
| **Mode A (`driver spark`)** | Stock Linux `nvidia.ko` / `nvidia-uvm.ko` (`580.173.02`) | Standard DGX Spark Ubuntu OS; no reboot or ACPI change | Single-file applications, coding-agent workflows, instant SM121 SASS + Tensor Core launches |
| **Mode B (`gpu/spark/vfio/`)** | Linux `vfio-pci` + ARM SMMUv3 only (direct to GSP) | Opt-in early-initrd `iort.aml` override + host `/lib/firmware/nvidia/580.173.02/gsp_ga10x.bin` | Direct userspace GSP-RM boot, 64 GiB 5-level GMMU ownership, full-silicon research |

---

## 2. How It Works: The Six Technical Stages

Every byte from ACPI table inspection through 128-bit SM121 Tensor Core machine words is authored and verified in Pure Seeded OM-2 (incorporating Final Omega 2.0.0 hardened NVIDIA `580.173.02` GSP ABI, canonical anti-FLR, exact `VFIO_IOMMU_UNMAP_DMA` size checks, collision-safe selftests, unified `strace` write/fcntl capture, post-rename destination durability, symlink-aware path resolution, and exclusive-staged VFIO quarantine custody synced at `8b13c54651ab`).

### Stage 1: ACPI IORT `RMR_NODE idx=50` Early-Initrd Override (No UEFI/SPI Touch)

On factory DGX Spark Linux, `000f:01:00.0` (`10de:2e12`, sole member of IOMMU Group 20) cannot bind directly to `vfio-pci` because the firmware ACPI IORT table declares strict Reserved Memory Region (`ACPI_IORT_NODE_RMR`, `type=6`) entries with `ACPI_IORT_RMR_REMAP_PERMITTED` (`flags` bit `0`) cleared (`RMR_NODE idx=50`, `remap_permitted=0`, covering `0xa1600000..0xb97fffff` and `0x280000000..0x302ffffff`). Linux `iommu.c` marks `dev->iommu->require_direct=1` and refuses VFIO/IOMMUFD device attachment with `-EINVAL`.

Omega solves this cleanly in memory at boot without ever touching UEFI NVRAM, `efivars`, ESP firmware capsules, or SPI/MTD flash:

1. `gpu/spark/vfio/iort_audit.om` reads `/sys/firmware/acpi/tables/IORT` strictly read-only, parses every `type=6` RMR node and memory descriptor, and reports whether strict non-relaxable RMR nodes are present.
2. `gpu/spark/vfio/iort_patch.om` verifies the ACPI header, signature, length, and 8-bit checksum; sets bit `0` (`ACPI_IORT_RMR_REMAP_PERMITTED=1`) on strict RMR nodes; increments the ACPI SDT `OEM Revision` by `+1` so Linux `CONFIG_ACPI_TABLE_UPGRADE` accepts the override; recomputes the 8-bit ACPI checksum; and emits `iort.aml` to pack into an early-initrd cpio (`kernel/firmware/acpi/iort.aml`). Removing that initrd entry immediately restores factory behavior.
3. All three Mode B VFIO executables (`gpu/spark/vfio/vfio_probe.om`, `gpu/spark/vfio/vfio_gsp_boot.om`, and `gpu/spark/vfio/vfio_compute_v6.om`) enforce a byte-identical, fail-closed anti-FLR preflight directly on immutable `/sys/bus/pci/devices/000f:01:00.0/reset_method` (accepting only empty or ASCII whitespace `' '`/`\t`/`\r`/`\n`, looping to EOF, and refusing unreadable, NUL/control-byte, non-empty, or `>= 256` B files with `step=1 rc=-16` before opening `/dev/vfio/vfio`, because PCIe FLR on GB20B reboots the SoC; `--reset-method` is accepted strictly in offline `--preflight-only` mode and rejected `rc=22` on physical launch). On physical launch, `vfio_gsp_boot.om` additionally enforces an affirmative endpoint + root-port `no_bus_reset == 1` C6 gate (`lstat` + `O_NOFOLLOW` + `S_IFREG`), and both `vfio_gsp_boot.om` and `vfio_compute_v6.om` enforce non-bypassable shared per-device `lstat` quarantine admission (checking both `/run/omega-vfio-quarantine-000f-01-00.0` and legacy `/var/tmp/omega_vfio_gb20b.quarantine`, plus any additional `--quarantine-file <path>`, staging exclusively via `O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC`, verifying `fstat` `S_ISREG`, `fsync`, atomic `rename`, and parent-directory `fsync` to canonical + custom on unresolved custody, `EXIT_QUAR=86`, preserving exact initiating `(step, rc)` in `QUARANTINE_CAUSE` across `abort_physical`).

### Stage 2: 9 MSI-X Vectors, Sysmem Flush `0x8a1d58/5c`, SEC2 COTv2, and GSP-RM RPC Handshake

In Mode B (`gpu/spark/vfio/vfio_gsp_boot.om` and modular reference units under `gpu/spark/vfio/gsp_ref/`):

1. **VFIO + PCI + 64 MiB BAR0:** Opens `/dev/vfio/vfio` and `/dev/vfio/20`, sets `PCI_COMMAND |= 0x06` (Memory + BusMaster) via VFIO PCI config region 7, maps the 64 MiB BAR0 (`0x24000000`), and verifies silicon identity `NV_PMC_BOOT_0` (`0x000000`) = `0x1bb000a1` and `NV_PMC_BOOT_42` (`0x000a00`) = `0x1bba1000` (arch `0x1B`, impl `0xB` = `GB20B`).
2. **9 MSI-X vectors + Sysmem Flush:** Allocates 9 `eventfd` descriptors and binds 9 MSI-X vectors via `VFIO_DEVICE_SET_IRQS` (`15214`). Maps `< 4 GiB` DMA regions through ARM SMMUv3 (`IOVA_FLUSH=0xc0000000`, `IOVA_NOTIFY=0xc0010000`, `IOVA_ARENA=0xc1000000` 80 MiB, `IOVA_HEAP=0xd0000000` 133 MiB) and writes the flush page address to `NV_PFB_FBHUB0_PCIE_FLUSH_SYSMEM_ADDR_LO` (`0x008a1d58`) and `NV_PFB_FBHUB0_PCIE_FLUSH_SYSMEM_ADDR_HI` (`0x008a1d5c`).
3. **Firmware loading (mandatory `--fwdir` SHA-256 in `vfio_gsp_boot.om` vs legacy `--bundle` in `vfio_compute_v6.om`) + GB20B Profile 2 Arena:** `vfio_gsp_boot.om` requires the prepared `--fwdir` + 15-line `fw.gb20b.manifest` workflow and verifies `/lib/firmware/nvidia/580.173.02/gsp_ga10x.bin` (`75,012,080` bytes) plus every `fwprep.om` bindata artifact (`fmc.img`, `fmc.hash`, `fmc.pubkey`, `fmc.sig`, `bl.img`) via 8-of-8 runtime streaming FIPS 180-4 SHA-256 before opening VFIO (`--verify-fw-only` supported; legacy `--bundle` is refused fail-closed `rc=22`). `vfio_compute_v6.om` verifies legacy `--bundle` structural TOC count (`6..8`), fixed entry sizes (`212,992` / `212,296` B), and GSP ELF64 `.fwimage` / `4,096`-byte `.fwsignature_gb20y` sections (with `fstat` `S_ISREG` and unsigned extent wrap checks) before opening VFIO (without runtime SHA-256 hashing). Populates `GspFwWprMeta` (magic `0xdc3aae21371a60b3`), `LibosArgs`, `RMARGS`, the 4-level `.fwimage` radix tree, and 7 `LibosLog`/CrashCat buffers.
4. **Pre-queued RPCs + SEC2 COTv2:** Pre-queues `RPC 72` (`GSP_SET_SYSTEM_INFO`, `936 B`, live BAR0/PCI/PTIMER) and optional `RPC 73` (`SET_REGISTRY`, empty default `breg 0` or opt-in `--reg37` 37-key `PACKED_REGISTRY_TABLE`) into the 256 KiB `cmdq` ring (`63` x 4 KiB slots, `'VPRC'` `0x43505256`, `MQ_WRITEPTR=+16`, `SWAP_RX=+32`). Arms `gsp_live = GSP_PENDING` before publishing the SEC2 doorbell, polls `NV_PMC_SCRATCH_RESET_PLUS_2` (`0x000005e0`) == `0xFF`, transmits the `868`-byte Chain-of-Trust v2 (`COTv2`, `ver=2`, MCTP `0xc0000000`) packet through SEC2 `EMEMC`/`EMEMD` (`0x840ac0/c4`) and `QUEUE_HEAD`/`TAIL` (`0x840c00/04`), and acknowledges the SEC2 reply on `MSGQ_TAIL` (`0x840c84`) before `MSGQ_HEAD` (`0x840c80`).
5. **GSP-RM Handshake & Object Graph:** Links `statq` with 3-stage aligned RX and deferred staging (validating transport XOR-32 checksum, monotonic element sequence, `fn_id`, `sequence` correlation, outer `rpc_result == 0`, `rpc_result_private == 0`, and opcode-specific payload lengths before committing the RX consumer cursor), services `0x1002` (`GSP_RUN_CPU_SEQUENCER`) events until `0x1001` (`GSP_INIT_DONE`, `4097`, enforcing exact 4-byte payload length `length == 36` / `rqlen == 4`, outer `rpc_result == 0`, `rpc_result_private == 0`, and `sequence == 0`, accepting any 4-byte `not_used` payload value per `580.173.02` `g_rpc-structures.h:1545-1550`), then exchanges `RPC 1` (`SET_GUEST_SYSTEM_INFO`, `792 B`) and `RPC 65` (`GET_GSP_STATIC_INFO`). Allocates the Blackwell compute object hierarchy via `RPC 103` (`GSP_RM_ALLOC`) and `RPC 76` (`GSP_RM_CONTROL`): `NV01_ROOT` (`0x0000`) -> `NV01_DEVICE_0` (`0x0080`) -> `NV20_SUBDEVICE_0` (`0x2080`), `FERMI_VASPACE_A` (`0x90f1`; `vfio_compute_v6.om` allocates an RM-owned `1 TiB` VASpace with `flags=0`, `vaBase=0`, `vaSize=1,099,511,627,776`, whereas the modular `gsp_ref/` profile defines the shared `[2^56, 2^57)` VASpace with `vaSize=2^56`, `vaBase=2^56`, `flags=0x04`, `numEntries=2`), `KEPLER_CHANNEL_GROUP_A` (`0xa06c`), `FERMI_CONTEXT_SHARE_A` (`0x9067`), `BLACKWELL_CHANNEL_GPFIFO_B` (`0xca6f`, channel sysmem `NV_ADDRESS_SPACE` `PAASSYS=1` across all 5 sysmem descriptors in `gsp_ref/`, rejecting reserved runlist `127`), explicit post-channel pre-compute Profile B `RMSPROM` (`33`), and `BLACKWELL_COMPUTE_B` (`0xcec0`). Every post-SEC2 exit routes through confirmed teardown via `RPC 47` (`GSP_UNLOAD`, validating reply `status=0`, `OFF_GSPMB0` `0x80000000`, and `OFF_GSPCTL` halt bit 4) plus accumulated cleanup checking; any unresolved GSP or `VFIO_IOMMU_UNMAP_DMA` custody escalates into persistent host-level quarantine (`EXIT_QUAR=86`, `lstat` sentinel + `--quarantine-file` + `--exit-on-quarantine`) before reporting PASS.

### Stage 3: ARM SMMUv3 + 5-Level Blackwell GMMU VER3 Page Tables (`PCF=0x11`)

Mode B (`gpu/spark/vfio/vfio_compute_v6.om` and `gsp_ref/gmmu.om`) owns GPU virtual memory directly up to 64 GiB starting at `IOVA_COMP = 0x0000001000000000`:

1. **Host-side IOMMU mapping:** Maps contiguous compute slabs through ARM SMMUv3 via `VFIO_IOMMU_MAP_DMA` and verifies exact returned unmapped byte counts on `VFIO_IOMMU_UNMAP_DMA` before releasing backing memory or VFIO descriptors.
2. **5-Level Blackwell GMMU VER3 walk (`57-bit VA`, `52-bit PA`):** Constructs `PD4 -> PD3 -> PD2 -> PD1 -> PD0 -> 4 KiB PTE` tables in `SYSMEM_COHERENT` aperture (`2`):
   - **PDE (`PCF = 2`):** `VALID_CACHED_ATS_NOT_ALLOWED`, `ADDRESS[51:12]`.
   - **PTE (`PCF = 0x11` = `17`):** `REGULAR_RW_ATOMIC_UNCACHED_ACD` for all host-polled control pages, USERD, GPFIFO rings, completion semaphores, and graphics context buffers so CPU reads observe GPU writes immediately without stale L2 lines.
   - **PTE (`PCF = 0x10` = `16`):** `REGULAR_RW_ATOMIC_CACHED_ACD` for bulk compute tensors, paired with an explicit GPU L2 flush before CPU readback.
3. **Directory bind & TLB invalidation:** Binds the root page directory via `RPC 54` (`SET_PAGE_DIRECTORY`, `48 B`, `PAPDAPCOH=1` sysmem aperture), writes `NV_VIRTUAL_FUNCTION_PRIV_MMU_INVALIDATE_PDB` (`0x00B830A0`) and `UPPER_PDB` (`0x00B830A4`), and triggers `MMU_INVALIDATE` (`0x00B830B0`, bit `31`) before submitting work.

In Mode A (`gpu/spark/spark_nvrm_rt.om`), the exact same coherency invariant holds over Linux NVRM/UVM (`NV01_MEMORY_SYSTEM` `0x003e`): `spark_alloc(bytes, false)` allocates GPU-uncached system memory (`attr2 = 9`) for host-visible control/semaphores, and `spark_alloc(bytes, true)` allocates GPU-cached memory (`attr2 = 5`) for bulk data with automatic L2 dirty-line flush on completion.

### Stage 4: QMDv5, CB0 Constant Bank, GPFIFO Pushbuffer, and Usermode Doorbell

Both Mode A (`gpu/spark/spark_nvrm_rt.om`) and Mode B (`gpu/spark/vfio/vfio_compute_v6.om`) launch SM121 kernels using the exact Blackwell `BLACKWELL_COMPUTE_B` (`0xcec0`) hardware packet format:

1. **QMDv5 (`384` bytes / `96` dwords):** Encodes `PROGRAM_ADDRESS` (`code_va >> 4`), CTA dimensions (`CTA_THREAD_DIMENSION`), grid dimensions (`CTA_RASTER_WIDTH/HEIGHT/DEPTH`), `REGISTER_COUNT_V` (strictly honoring Blackwell's 2-register `B0` reserve: `<= R61` for 64-reg kernels and `<= R125` for 128-reg kernels), `SHARED_MEMORY_SIZE`, and `CONSTANT_BUFFER_ADDR(0)` pointing to the 896-byte driver `CB0` buffer.
2. **CB0 Constant Bank + User Parameters:** Uploads the 896-byte (`224` x `u32`) Blackwell driver constant template (`CB0[0..223]`, including grid/block dimensions at `CB0[216..222]` and the memory descriptor slot at `CB0 + 856`), followed immediately by kernel arguments at **`CB0 + 0x380` (`+896` bytes)** via `spark_arg_ptr(va)` (`2` x `u32`, little-endian 64-bit GPU VA) and `spark_arg(u)` (`1` x `u32`, up to 32 `u32` words).
3. **Inline Pushbuffer + Two-Stage C3 Coherency Tail:**
   - Subchannel 1 (`0xcec0`): selects compute class (`0x0184`), inline-DMA uploads `CB0` + args (`0x0180`/`0x0188`/`0x01B0`), and submits the 98-dword inline QMD launch (`0x0318`).
   - Subchannel 0 (GPFIFO host): emits WFI semaphore release #1 (`0x005C..0x006C`, payload `0x44444444`, execute `0x100001`), flushes GPU L2 dirty lines (`0x0028`, `0x80000000`), and emits WFI semaphore release #2 (`0x46464646`) to uncached memory so host polling sees coherent data with deterministic latency.
4. **GPFIFO Entry & Doorbell Kick:** Writes the 64-bit GPFIFO entry `(va & ~3) | ((words & 0x1FFFFF) << 42) | (1 << 41)`, updates USERD `GPPut` at offset **`0x8C`** (`140` B), executes `DSB SY`, and writes the GB20B work-submit token `0x40000000 | ((runlist & 0x7F) << 16) | (chId & 0xFFF)` (bit 30 `RUNLIST_DOORBELL_ENABLE`) to mapped `VOLTA_USERMODE_A`/`HOPPER_USERMODE_A` offset `+0x90` (Mode A) or BAR0 `0x00BB0090` (Mode B).

### Stage 5: Direct 128-Bit SM121 SASS Encoding, Scoreboard Scheduling, and Static Hazard Verification

`omc` emits raw 128-bit Blackwell SM121 machine instructions (`lo` bits `0..63`, `hi` bits `64..127`) directly from Pure Seeded OM-2 (`om/encoder/bw_enc_sm121.om`, `gpu/spark/bw_enc_sm121_v2.om`, `gpu/tile/emit_sm121.om`), encoding every control word (`stall[3:0]`, `yield`, `wr_bar[2:0]`, `rd_bar[2:0]`, `wait_mask[5:0]` in `w3` bits `9..25`) explicitly:

- **Silicon-verified Blackwell latency floors:**
  - **6 cycles:** Fixed ALU dependency floor (`SHF`, `SHR`, `LOP3`, `I2F`, `FMUL`, `FFMA`, `F2FP`) enforced by `tmStallsValid`.
  - **22 cycles:** `HMMA.16816.F32.BF16` (`0x723c`) same-accumulator RAW floor (`3 x stall(4) + stall(10) = 22` across 4 interleaved accumulators, or explicit post-HMMA drain before epilogue).
  - **29 cycles:** Native NVFP4 `OMMA.SF.16864.F32.E2M1.E2M1.UE4M3.4X` (`0x747f`) same-accumulator RAW floor (`4-tile interleaved 3 x 8 + 15 = 39` cycles), plus 2:4 structured sparse `OMMA.SF.SP.168128` (`1.0` PFLOP/s class).
  - **Explicit L2 cache policies:** Per-load/store `.EF` (evict-first), `.EL` (evict-last), `.LU` (last-use) hints in `bw_enc_sm121_v2.om` for GB10's 24 MiB L2.
- **Compile-time static hazard verification (`gpu/tile/sm121_addresses.om` `taCheck`):** Before emitting a single byte of SASS from `kernel ... target sm121`, `omc` runs a full control-flow BFS over every asynchronous memory instruction (`LDG`, `STG`, `LDS`, `STS`, `LDSM`, `ATOMG`), traversing both edges of predicated `BRA` and backward loops to prove that no address register (including upper 32-bit halves of 64-bit pointers) is overwritten before its matching read/write scoreboard barrier wait completes. Any stall underflow, address WAR hazard, or budget/domain violation fails closed (`rc=72`, `rc=75`, `rc=76`) with empty stdout and no `--out` file.
- **Proof-carrying artifacts:** Every Tile SM121 kernel embeds its SHA-256 digest (`<k>_sha256`), a 96-byte `OM3C01` FNV-1a-64 verification certificate (`<k>_load_cert`), an `HXP1` capsule (`<k>_load_hxp`), and (when `driver spark` is active) an auto-generated `<k>_upload` helper.

### Stage 6: ELF64 Cubin Packing, Inspection, and Built-In `omc --disasm sm121`

- **Built-in SM121 Disassembler (`gpu/spark/sm121_disasm.om`):** `omc --disasm sm121 [--pairs] [--out <path>]` decodes raw 128-bit SM121 SASS (up to `32 MiB` dynamic input) across **53 opcode groups and 392 instruction forms** straight from stdin (no 64 KiB offset wrap: verified past `/*10000*/`). Every recognized word prints canonical SASS text (with `--pairs` showing exact 128-bit `hi`/`lo` hex words). Unrecognized instructions are never guessed: they print `?? 0x<hi><lo>` and return exit code `1`. Empty, non-16-byte-aligned inputs, or unsupported architecture names fail closed with exit code `2` and create no `--out` file.
- **Built-in ELF64 Cubin Packer & Inspector (`gpu/spark/cubin_pack.om`, `gpu/spark/sdk/cubin_inspect.om`):** `omc --target sm121 --op <op> --cubin [--fn <sym>]` (and parsed-AST `omc --mode cuda --target sm121 --cubin < vecadd.cu` / `vecadd_u32.cu` / `axpy.cu`, emitting distinct signed `ISETP.GE.AND` vs unsigned `ISETP.GE.U32.AND` guards, `FADD`/`FADD -`/`FMUL`/`FFMA`/`IADD3` SASS, and exact 4/5-param CB0 ABI per parsed kernel) extracts exact CB0 `LDC.64`/`LDC.32` parameter offsets (`>= 0x380`) directly from emitted SASS and packs verified SM121 SASS into an `ELFCLASS64` `EM_CUDA` (`190`) executable cubin (`ELFOSABI_NV` `0x41`, ABI version `8`), emitting `.text.<fn>`, `.nv.constant0.<fn>`, `.nv.info.<fn>`, `.nv.info`, `.nv.shared.reserved.0` (when `smem` is requested), and `.note.nv.tkinfo` (note type `2000`, required by SM121 loaders). `omc --inspect-cubin` validates ELF64 `EM_CUDA` cubins and `0xBA55ED50` fatbins cleanly from stdin. Invalid symbol identifiers, misaligned text, unsupported CUDA GPU ops/targets or 64-bit/mixed-sign bounds (`rc=61`), or corrupt inputs fail closed with empty stdout and no `--out` file.

---

## 3. Honest Multi-Vendor Hardware Evidence Table

Every verdict below follows the 2026-11-28 audit discipline: host verification is never conflated with physical silicon execution, micro-kernel SASS probes (`<= 512` B or bounded micro-kernels) are separated from full GEMM/transformer workloads, and absent non-NVIDIA silicon or stock unpatched ACPI IORT limitations are stated explicitly.

| Scope / Workload | Target / Mode | Hardware Scope Verdict | Measured Evidence & Scale Metadata | Telemetry & Source Receipt |
|---|---|---|---|---|
| `omc` Final Omega 2.0.0 UNCOL full compiler, 11-way `SEMANTIC_ID`, 6-variant ordered-cast CUDA `__global__`, 7-seed suite, C-bridge, multi-vendor, Pi 5 `aienux/pi5/{hailo,dory2}/` & strict release host suites (`0ed6a73bcb7e`: `omc` `b6ae8265fecd...`, `gate-release-strict.sh` `415cc33fdf8a...`, 1,092-file `composition_manifest_sha256` `2c9f63c61ae0...`) | 20 built-in front ends + `--lang-spec` + 17 targets + 34 `--build-app` apps (offline host + native Apple Silicon + native x86-64 CI + `qemu-x86_64` + `node`) | `HOST_VERIFIED` | `verify-compiler.sh` `14/14` (`scope=FULL_RELEASE_LINUX`, `GATE_UNI_M7` `30/30`, `GATE_UNI_M8` `27/27`, Stage 14 `74/74`, `--full-seed` `76/76`, `apps=34`, `apps_verified=24` incl. live `bridge-shlib` `.so` + `ld.so`, `neg=30`, `47/47` strict-gate mutants), **11-way identical `SEMANTIC_ID`** (`mix=aa60c27f6fcee62a...`, `gcd=0cea6d588fb2f087...`), 6-variant all-pairs differential CUDA `__global__` (bare index subscripts, ordered nested integer casts, canonical SPIR-V index addressing, 64-bit WGSL cast refusal `rc=61`, signed `ISETP.GE.AND` vs unsigned `ISETP.GE.U32.AND`, C11 mixed-width SPIR-V widening, SM121 cubin+SASS, `spirv-val`+`spirv-dis` SPIR-V, 12-pair trap-free modulo + short-circuit Node WASM), Lean 4 -> Evidentia `OMEV02` binary-disassembly AST check + proof root pin `719e8c8e476b3989...` (`decls=24`, `axiom_mask=0`), 408-byte cold-seed fixpoint (`omc` `7,285,292` B in `2,800 ms` / `2.80 s`), native Apple Silicon (`NATIVE_MACOS_FIXPOINT=BIT_EXACT` + `GATE-MACOS-LIB PASS 18/18`), native x86-64 GitLab runner (`linux-x86_64-seed-verify` pipeline `#3248638720` `ALL_X86_64_SEED_VERIFY_PASS` `27/27` + `crucible_x86_64 3/3 + 7/7`), AIEN Crucible 64 MiB `min 138.96 ms` on `--gb10` / `139.08 ms` on `verify-compiler.sh` vs `HISTORY.tsv:Linux_aarch64` `139.29 ms` (baseline parity), `test_uncol_front.sh` `13/13` (`63` neg, `54/54` mutants: `52` semantic + `2` trap, `tool_meta_controls=24/24`), `test_vfio_host.sh` (`9` tools / `9` selftests / `9` preflights / `130` neg + `5` trace controls), `gpu/tsnc/tsnc_gate.om` (`10/10` neg, `11/11` mutants), Pi 5 `aienux/pi5/hailo/test_hailo_pci.sh` (`5/5` mutants, `BOOTAA64.EFI` `556,544 B`, `pi5_silicon=NOT_RUN`), `aienux/pi5/dory2/test_dory2_pi5.sh` (`17` units, `dit=0`, `15` neg, `5/5` mutants, `pi5_silicon=NOT_RUN`) & `aienux/pi5/dory2/m2/test_dory2_m2.sh` (`23` units, `116,224 B` `BOOTAA64.EFI`, `dit=0 icc=0 ich=0 svc0=0`, `5/5` mutants, QEMU 4-core `3/3 PASS`, `pi5_silicon=NOT_RUN`), 7-seed suite (`6` full ladders + RV64 R0..R2 partial ladder w/ `36` NCs, `si/seed-challenge/test.om` `27/27`), `omega-inspector scan --strict` CLEAN on `49/49` `gpu/spark/` + `seed/uncol/` + `57/57` `apps/omega-diffusion/` + `3/3` `examples/spark/` + `3/3` `gpu/tsnc/` + `5/5` `aienux/pi5/hailo/` + `2/2` `aienux/pi5/dory2/` + `4/4` `aienux/pi5/dory2/m2/` + `uni_uncol`/`uni_apps`/`uni_cli`/`omgc` | Offline host verification (`0` GPU devices opened); verified on Commit 1 `0ed6a73bcb7e` + native Apple Silicon + native x86-64 CI (`linux-x86_64-seed-verify`), with the 7 standalone seed gates (`seed/challenge/test-seed-*.sh`) and `seed/challenge/expected-*-v2.0.0.txt` tables added in Commit 2 checking Commit 1 `0ed6a73bcb7e` as their pinned source commit |
| Stock unpatched DGX Spark ACPI IORT VFIO bind (`000f:01:00.0`, `10de:2e12`, IOMMU Group 20) | NVIDIA GB10 Mode B (stock firmware IORT) | `BLOCKED_HARDWARE` | `iort_audit` detects `RMR_NODE idx=50` (`remap_permitted=0`), causing Linux `iommu.c require_direct=1` -> VFIO `-EINVAL` until early-initrd `iort.aml` override is booted | Read-only probe `hw_writes=0`; `evidence/OM3-GB20B-DRIVER-20261127/RECEIPT.txt` |
| NVIDIA B300 (`sm_103`), AMD KFD (`gfx942`), Intel Arc/Panther Lake (`Xe2`/`Xe3`, `drm/xe`), and Khronos SPIR-V on DGX Spark host | `sm_103`, `amd-kfd`, `intel-xe`, `spirv` (no physical B300/AMD/Intel GPU on Spark) | `BLOCKED_HARDWARE` | Offline `HOST_VERIFIED` (`sm_103` `47/47` kernels offline; Intel `Xe2`/`Xe3` `94/94` corpus + `62/62` `iga64` parity + `Evidentia OMEV02` `0`-axiom replay; `amd-kfd-launch`/`amd-serve`/`intel-xe-launch`/`intel-xe3-launch`/`spirv-val`/`spirv-run` verified on `a64linux` + `x86linux`); `multi-vendor-qual` verifies per-node `/sys/class/drm/renderD*/device/vendor` and exits `3` (`VERDICT=BLOCKED_HARDWARE`) when non-NVIDIA silicon is absent | `docs/evidence/do-m10-b300-spot-sm103/SUMMARY.md`, `docs/evidence/intel-unified-qual-202612/RECEIPT.md`, `gpu/spark/vendors/test_vendors.sh` |
| Direct VFIO BAR0 Doorbell Reflex & Sparse `OMMA.SF.SP.168128` Microkernel Peaks (`omega-vfio-compute` 64 GiB 5-level GMMU, `256` reflex ticks + VFIO holder `1000.19 TF OMMA` + `kid=42` `OMMA.SF.SP.168128` 2:4 sparse kernel peak inside 8 GiB aperture) | NVIDIA GB10 Mode B (early-initrd IORT override, historical `2026-11-29` & `2026-12-06` receipts) | `MICROKERNEL_SASS_PASS` | `workload_kind=vfio_bar0_doorbell_reflex_and_omma_sp1p`, `payload_bytes=256`, `min_ns=5952`, `p50_ns=9376`, `p99_ns=16896`, `fault_st=0x00000000`, VFIO holder `1000.19 TF OMMA`, `kid=42` `984.72 TFLOP/s` peak (`907.95 TFLOP/s` under load, `neg_ctrl_zero=0`, 48 SMs / 384 warps; `vfio_compute_v6.om` validates hardware `OFF_FAULT == 0` fail-closed) | `XID_DELTA=0`, `DMESG_FAULTS=0`; `evidence/SI2-PRODUCTION-QUAL-20261129/RECEIPT.txt`, `docs/evidence/qwen4_35b_blackwell_5suite_20261206.txt` (Section 1), `gpu/spark/vfio/README.md` |
| Final Round 13 `examples/spark/01_vecadd_spark --run` (single-file `driver spark`, `512`-byte SM121 vecadd on 48-SM GB10; Wave 1 `66,660` B ELF + Final Round 13 `0ed6a73bcb7e` `--gb10` `82/82` verification) | NVIDIA GB10 Mode A (`driver spark`, Final Round 13 `0ed6a73bcb7e` + Wave 1 `b1ea7ded4d4f` timing) | `MICROKERNEL_SASS_PASS` | `workload_kind=vecadd_u32_4096`, `payload_bytes=512`, `n=4096`, `mismatch=0`, `unwritten=0`, `sm_id=2564`, Wave 1 compile `4.24 ms`, wall `207.17 ms`, Final Round 13 `crucible_ms=138.96` | `XID_DELTA=0` (Final Round 13 `20261226T023738Z-07576e` `82/82`; monotonic `sudo -n dmesg` baseline-to-end check `MONOTONIC_XID_DELTA=0`) |
| Final Round 13 `examples/spark/02_tile_mxfp4_spark --run` (`driver spark` + `kernel k_moe target sm121`, `4,096` tiles on 48-SM GB10; Wave 1 `99,204` B ELF + Final Round 13 `0ed6a73bcb7e` `--gb10` `82/82` verification) | NVIDIA GB10 Mode A (`driver spark`, Final Round 13 `0ed6a73bcb7e` + Wave 1 `b1ea7ded4d4f` timing) | `FULL_WORKLOAD_GPU_PASS` | `workload_kind=gemm`, `payload_bytes=409600`, `gemm_shape=4096x2x16_mxfp4_moe`, `0`-ULP CPU parity (`wrong=0`, `unwritten=0`), `9,728` B SASS, Wave 1 compile `11.21 ms`, wall `291.13 ms`, Final Round 13 `crucible_ms=138.96` | `XID_DELTA=0` (Final Round 13 `20261226T023738Z-07576e` `82/82`; monotonic `sudo -n dmesg` baseline-to-end check `MONOTONIC_XID_DELTA=0`) |
| Final Round 13 `examples/spark/03_bf16_hmma_spark --run` (`driver spark` + `HMMA.16816.F32.BF16` GEMM on 48-SM GB10; Wave 1 `72,148` B ELF + Final Round 13 `0ed6a73bcb7e` `--gb10` `82/82` verification) | NVIDIA GB10 Mode A (`driver spark`, Final Round 13 `0ed6a73bcb7e` + Wave 1 `b1ea7ded4d4f` timing) | `FULL_WORKLOAD_GPU_PASS` | `workload_kind=gemm`, `payload_bytes=11264`, `gemm_shape=64x32x16`, `checked=2048`, `mismatch=0` (0-ULP dyadic BF16 parity), `640` B SASS (`40` insns, derived `max_gpr=31`, drain `25` cyc), Wave 1 compile `4.61 ms`, wall `265.43 ms`, Final Round 13 `crucible_ms=138.96` | `XID_DELTA=0` (Final Round 13 `20261226T023738Z-07576e` `82/82`; monotonic `sudo -n dmesg` baseline-to-end check `MONOTONIC_XID_DELTA=0`) |
| Historical M6 manually-composed `mxfp4_moe_gemm` binary (`91,244` B ELF, pre-`driver spark` composition, `4,096` tiles on 48-SM GB10) | NVIDIA GB10 Mode A (historical M6 receipt) | `FULL_WORKLOAD_GPU_PASS` | `workload_kind=gemm`, `payload_bytes=409600`, `gemm_shape=4096x2x16_mxfp4_moe`, `0`-ULP oracle parity (`wrong=0`, `unwritten=0`), `9,728` B SASS | `XID_DELTA=0`; historical baseline in `docs/evidence/omc-uni-m6-20261218/RECEIPT.md` |
| SDXL Turbo Ultra-HD + HyperLoRA (`2,406` tensors, `19/19` SM121 kernels, `HMMA.16816.F32.BF16`) | NVIDIA GB10 Mode A (`580.173.02`) | `FULL_WORKLOAD_GPU_PASS` | `workload_kind=transformer`, `payload_bytes=6671227648`, `layers=2406`, `model=sdxl-turbo-bf16-hmma`, `1.62 s` `512x512` (`1.67 s` 722-layer rank-32 GPU-baked HyperLoRA), `4.17 s` `768x768`, untiled `1536x1024`, `cos_sim >= 0.999947` | `XID_DELTA=0`; `apps/omega-diffusion/` (`19/19` SDXL+LoRA SM121 kernels) |
| Omega Cinema Video (`LTX-2.3 22B` + `Gemma-3-12B`) & 48 kHz Sound (`BigVGAN v2 AMP1`, `17/17` AV SM121 kernels, `k16 v2` HMMA FA2) | NVIDIA GB10 Mode A (`580.173.02`) | `FULL_WORKLOAD_GPU_PASS` | `workload_kind=transformer`, `payload_bytes=21381529600`, `layers=10935`, `model=ltx-2.3-22b-fp8-av`, `61.67 s @ 60 fps` `1280x704` (`3,700` frames, `2,960,000` 48 kHz samples, `0.000 ms` A/V drift), `OMAV01` Merkle verify `162 MB/s` | `XID_DELTA=0`; `apps/omega-diffusion/` (`17/17` AV SM121 kernels, `34/34` live parity) |
| Qwen4-35B-A3B Full 40-Layer Dense NVFP4 Transformer Inference (`.omnv4` coherent UVM slab cache, `21 GiB`, 10 slabs, `2026-12-06` receipt) | NVIDIA GB10 Mode B (Direct VFIO + 5-level GMMU, `NVIDIA_MODS=0`) | `FULL_WORKLOAD_GPU_PASS` | `workload_kind=transformer`, `payload_bytes=29539631104`, `gemm_shape=qwen4_35b_a3b_40L_256E_H2048_I512`, `layers=40`, `model=qwen4-35b-a3b-nvfp4`, `103.18 tok/s` B=8, `26.50 tok/s` B=1, back-to-back 64-tok greedy bit-exact parity (`Pass A == Pass B`, `Arboris=46.1%`, `128`-tok zero drift) | `XID_DELTA=0`, `NVIDIA_MODS=0`; `docs/evidence/qwen4_35b_blackwell_5suite_20261206.txt` (Section 5) |
| Historical NVIDIA H200 SXM (`sm_90`, `Qwen/Qwen3.8-27B-FP8`, `47/47` SM90 Tile kernels, 2-MiB UVM huge pages, `2026-12-16`) | Historical cloud receipt (`droplet=630700093`) | `FULL_WORKLOAD_GPU_PASS` | `workload_kind=decode`, `payload_bytes=27520000000`, `layers=64`, `tokens=256`, `model=Qwen/Qwen3.8-27B-FP8`, `105.458 tok/s` (`9.482 ms/tok`, `EXACT` / `EXACT_256`, `KTEST 47/47`, `12.76 s` cold start, `25.4 MB` static ELF) | `XID_DELTA=0`; historical receipt `docs/evidence/do-h2h-h200-tile-sm90-20261216/RECEIPT.md` |
| Historical AMD Instinct MI325X 256GB (`gfx942`, `/dev/kfd` HSA AQL, `Qwen/Qwen3.8-27B-FP8`, `35` `.hsaco` kernels, `2026-12-13`) | Historical cloud receipt (`droplet=629355445` / `629359303`) | `FULL_WORKLOAD_GPU_PASS` | `workload_kind=transformer`, `payload_bytes=28991029248`, `layers=64`, `model=Qwen/Qwen3.8-27B-FP8`, `108.426 tok/s` (`EXACT` / `EXACT_256`, `7.15 s` cold start, `1.01 MB` static ELF) | `XID_DELTA=0`, `AMD_RAS_DELTA=0`; historical receipt `docs/evidence/do-h2h-mi325x-vllm-sglang/SUMMARY.md` |

---

## 4. Run in 60 Seconds With `omc`

### Host Binary & Target Selection

Select the matching host compiler and native target for your OS/CPU (note: `driver spark`, `amd-kfd`, `intel-xe`, and Linux ELF runtime apps run on Linux hosts; Apple Silicon macOS supports SASS/cubin/WASM/WGSL/SPIR-V/Evidentia emission, `--disasm sm121`, `--inspect-cubin`, `--sem-id`, `--print-langs`, `--print-chips`, and portable macOS apps such as `ommp-morph`, `oxir-check`, and `rv64-sim` with `codesign -s - -f`):

```sh
REPO="$PWD"
case "$(uname -s):$(uname -m)" in
  Linux:aarch64) OMC="$REPO/seed/out/omc"; HOST_TARGET="a64linux" ;;
  Linux:x86_64)  OMC="$REPO/seed/out/omc-x86_64"; HOST_TARGET="x86linux" ;;
  Darwin:arm64)  OMC="$REPO/seed/out/omc-macos"; HOST_TARGET="a64macos" ;;
  *) echo "Unsupported host: $(uname -s):$(uname -m)" >&2; exit 1 ;;
esac
```

### Mode A: Single-File `driver spark` Examples (Linux Hosts; Live `--run` on DGX Spark GB10)

All three `.om` examples compile with ONE `omc` invocation into a single static native Linux binary (`--target "$HOST_TARGET"` selects `a64linux` on Spark ARM64 or `x86linux` on x86-64 Linux). Every example supports `--host-only` (offline verification without opening GPU devices) and `--run` (live 48-SM DGX Spark GB10 execution):

```sh
# 1. Single-file SM121 vecadd (512-byte SASS via spark_vecadd_emit, checks exact c[i] == a[i] + b[i])
"$OMC" --target "$HOST_TARGET" --out /tmp/ex01_vecadd < "$REPO/examples/spark/01_vecadd_spark.om" && chmod +x /tmp/ex01_vecadd
/tmp/ex01_vecadd --host-only
/tmp/ex01_vecadd --run                  # live DGX Spark GB10 (Linux aarch64)

# 2. Single-file Tile MXFP4 MoE GEMM (driver spark + kernel k_moe target sm121 chip sm121)
"$OMC" --target "$HOST_TARGET" --out /tmp/ex02_mxfp4 < "$REPO/examples/spark/02_tile_mxfp4_spark.om" && chmod +x /tmp/ex02_mxfp4
/tmp/ex02_mxfp4 --host-only             # verifies SHA-256, 96B OM3C01 cert, and full HXP1 header/digests/PC map
/tmp/ex02_mxfp4 --run                   # uploads via k_moe_upload and runs 4,096 tiles on GB10 (checks cleanup)

# 3. Single-file Blackwell HMMA.16816.F32.BF16 Tensor Core GEMM
"$OMC" --target "$HOST_TARGET" --out /tmp/ex03_hmma < "$REPO/examples/spark/03_bf16_hmma_spark.om" && chmod +x /tmp/ex03_hmma
/tmp/ex03_hmma --host-only              # derives max_gpr, ALU >=6 cyc stall floor, HMMA >=22 cyc drain, and EXIT from SASS
/tmp/ex03_hmma --run                    # executes HMMA.16816 on GB10 Tensor Cores & checks exact 0-ULP CPU parity + cleanup

# 4. Built-in SM121 SASS emit, disassembler (--pairs), and ELF64 cubin packing (works on Linux ARM64, Linux x86-64, and macOS)
sh "$REPO/examples/spark/04_disasm_and_cubin.sh" "$OMC"
```

### UNCOL Multi-Language Lifter, CUDA `.cu`, Lean 4 `.lean`, and Empty-Directory Built-In Apps

First, run the repository's UNCOL example inputs from the checkout root (`$REPO`), then copy ONLY `$OMC` into a brand-new empty directory (`/tmp/omc-empty`) to run the strictly binary-only toolkit and embedded `--build-app` apps with zero files beside `omc`:

```sh
# Part A: From the repository root, feed C, Python, Rust, Lua (--lang-spec), CUDA, or Lean 4 into $OMC (all 3 host OS/ISAs)
# -> ALL 11 languages produce identical SEMANTIC_ID=aa60c27f6fcee62a5c92dc002f8ba1fadab8f0f1e2d770e00aa29f6a2c7c9d6d
"$OMC" --mode c --sem-id < "$REPO/examples/uncol/mix.c"
"$OMC" --mode python --sem-id < "$REPO/examples/uncol/mix.py"
"$OMC" --mode rust --sem-id < "$REPO/examples/uncol/mix.rs"
"$OMC" --lang-spec "$REPO/examples/uncol/lua.lang.tsv" --sem-id < "$REPO/examples/uncol/mix.lua"
"$OMC" --mode cuda --target sm121 --cubin --out /tmp/vecadd.cubin < "$REPO/examples/uncol/vecadd.cu"
"$OMC" --inspect-cubin < /tmp/vecadd.cubin
"$OMC" --mode lean --emit-evp --out /tmp/ident.evp < "$REPO/examples/uncol/ident.lean"

# Part B: Copy ONLY $OMC into an empty directory and run binary-only commands + embedded --build-app apps
mkdir -p /tmp/omc-empty && cp "$OMC" /tmp/omc-empty/omc && cd /tmp/omc-empty
./omc --build-app list
./omc --gpu-doctor
./omc --print-langs
./omc --print-chips > chips.tsv
./omc --build-app ommp-morph --target "$HOST_TARGET" --out ./ommp-morph && chmod +x ./ommp-morph
if [ "$HOST_TARGET" = "a64macos" ]; then codesign -s - -f ./ommp-morph; fi
./ommp-morph selftest --chips chips.tsv

# Linux-hosted runtime apps (also work on x86-64 Linux via --target x86linux; Linux-only runtime syscalls)
if [ "$HOST_TARGET" != "a64macos" ]; then
  ./omc --build-app bridge-shlib --target "$HOST_TARGET" --out ./bridge-shlib
  ./omc --build-app amd-kfd-launch --target "$HOST_TARGET" --out ./amd-kfd-launch && ./amd-kfd-launch --selftest
  ./omc --build-app intel-xe3-launch --target "$HOST_TARGET" --out ./intel-xe3-launch && ./intel-xe3-launch --selftest
  ./omc --build-app spirv-val --target "$HOST_TARGET" --out ./spirv-val && ./spirv-val --selftest
  ./omc --build-app diffusion-parity --target "$HOST_TARGET" --out ./diffusion-parity && ./diffusion-parity --audit
fi

# Return to the repository root before running checkout scripts below
cd "$REPO"
```

### Mode B: Direct Userspace VFIO + GSP-RM Tools (`gpu/spark/vfio/`, Linux ARM64 DGX Spark)

Compile every Mode B tool directly with `omc` from the repository root (`$REPO`, or materialize via `omc --build-app spark-vfio-*`) and run the offline host verification suite without opening `/dev/vfio/*`:

```sh
# Host-only build and offline selftest suite (9 tools, 9 selftests, 9 preflights, 130 neg + 5 trace controls; never opens VFIO)
sh gpu/spark/vfio/test_vfio_host.sh

# Compile standalone tools directly with omc
./seed/out/omc --out /tmp/iort_audit < gpu/spark/vfio/iort_audit.om && chmod +x /tmp/iort_audit
./seed/out/omc --out /tmp/iort_patch < gpu/spark/vfio/iort_patch.om && chmod +x /tmp/iort_patch
./seed/out/omc --out /tmp/vfio_gsp_boot < gpu/spark/vfio/vfio_gsp_boot.om && chmod +x /tmp/vfio_gsp_boot
./seed/out/omc --out /tmp/vfio_compute_v6 < gpu/spark/vfio/vfio_compute_v6.om && chmod +x /tmp/vfio_compute_v6

# Compile standalone fwprep from gpu/spark/vfio/gsp_ref/ (extracts 580.173.02 bindata locally)
cat gpu/spark/vfio/gsp_ref/sha2.om gpu/spark/vfio/gsp_ref/inflate.om \
    gpu/spark/vfio/gsp_ref/fw.om gpu/spark/vfio/gsp_ref/bindata.om \
    gpu/spark/vfio/fwprep.om | ./seed/out/omc --out /tmp/fwprep && chmod +x /tmp/fwprep

# Offline selftests inside an isolated scratch directory (host-only, 0 /sys/ or /dev/vfio* opens verified via strace)
ST_DIR=$(mktemp -d /tmp/vfio_st.XXXXXX)
/tmp/vfio_gsp_boot --selftest --selftest-dir "$ST_DIR"
/tmp/vfio_compute_v6 --selftest --selftest-dir "$ST_DIR"
rm -rf "$ST_DIR"
```

Hardware-authorized DGX Spark operator commands (only inside an authorized VFIO window with opt-in early-initrd `iort.aml` and a user-owned `0700` firmware directory):

```sh
: "${OGKM_DIR:?set path to local NVIDIA/open-gpu-kernel-modules 580.173.02 checkout}"
: "${FW_DIR:?set path to local 0700 firmware output directory}"
: "${BUNDLE_IMG:?set path to local spark-bundle.img}"
sudo /tmp/iort_audit
sudo /tmp/iort_patch
/tmp/fwprep /lib/firmware/nvidia/580.173.02/gsp_ga10x.bin "$OGKM_DIR" "$FW_DIR" gb20b
sudo /tmp/vfio_gsp_boot --fwdir "$FW_DIR" --vfio-group /dev/vfio/20 --empty-reg
sudo /tmp/vfio_compute_v6 64 --reflex --bundle "$BUNDLE_IMG" --vfio-group /dev/vfio/20
```

CLI reference for the Mode B tools:
- `vfio_probe [--selftest] [--preflight-only [--reset-method <path>]] [--vfio-group <path>]` (`--reset-method` restricted strictly to `--preflight-only`, refused `rc=22` on physical launch; enforces exact `VFIO_IOMMU_UNMAP_DMA` size validation)
- `vfio_gsp_boot [--selftest [--selftest-dir <dir>]] [--preflight-only [--reset-method <path>]] [--verify-fw-only] [--fwdir <dir>] [--fwfile <path>] [--vfio-group <path>] [--quarantine-file <path>] [--exit-on-quarantine] [--reg37 | --empty-reg]` (requires `--fwdir` 15-line manifest + 8-of-8 SHA-256; refuses legacy `--bundle` fail-closed `rc=22`; physical admission always checks canonical `/sys/.../reset_method` and both shared quarantine sentinels)
- `vfio_compute_v6 [0..64] [--hold | --reflex | selftest | --selftest] [--selftest-dir <dir>] [--preflight-only [--reset-method <path>]] [--verify-bundle-only] [--bundle <path>] [--vfio-group <path>] [--quarantine-file <path>] [--exit-on-quarantine]` (enforces non-bypassable shared quarantine custody `EXIT_QUAR=86` via `O_EXCL|O_NOFOLLOW` staging + parent-dir `fsync`, preserving initiating `(step, rc)` in `QUARANTINE_CAUSE`, and validates real hardware `OFF_FAULT == 0` fail-closed)
- `vfio_v6_selftest [--v6-bin <path>] [--guard-bin <path>]`
- `gb10_vfio_guard [--check-only | --status] [--no-pre-tv] [--no-post-tv] [--probe-bin <abs_path>] [--] <abs_cmd> [args...]` (requires explicit absolute regular executable file `--probe-bin <abs_path>` verified via `stat` `S_ISREG` + `faccess X_OK` before lock acquisition whenever pre/post probes are enabled; fails closed `rc=81` unless disabled via `--no-pre-tv --no-post-tv` or `--check-only --no-pre-tv`)

See [gpu/spark/vfio/README.md](../gpu/spark/vfio/README.md) for full firmware bring-your-own instructions and [gpu/spark/LEGAL.md](../gpu/spark/LEGAL.md) for clean-room provenance and trademark disclosures.

---

## 5. Verification All the Way Down (Four Reproducible Layers)

![Omega 2.0 four-layer verification and measured speed infographic across cold seed, single-file compile, native ELF boot, and live 48-SM Blackwell GB10](img/launch/34-Omega-2-0-Speed-Infographic.jpg)

Every claim in Omega 2.0 (`v2.0.0`) is backed by an executable, fail-closed verification command at all four layers of the stack (see Section 3 for full per-workload GPU scope labels and `XID_DELTA=0` receipts):

| Layer | What Is Verified (Measured on DGX Spark Grace + GB10) | Fail-Closed Guardrails & Receipts | 1-Line Reproducible Command |
|---|---|---|---|
| **1. 408-Byte Cold Seed -> Fixpoint** | `seed0.hex` (408 B) -> `hex1` -> `asm2` -> `om4` -> `omc` -> Unified Rung-6 `uni_stage2 == uni_stage3` bit-exact SHA-256 (`2,800 ms` / `2.80 s` on Spark Grace CPU; `6.95 MiB` `a64linux`, `7.13 MiB` `a64macos`, `8.11 MiB` `x86linux` on `0ed6a73bcb7e`, verified across 6 full-ladder roots + RV64 R0..R2 partial ladder, native Apple Silicon `NATIVE_MACOS_FIXPOINT=BIT_EXACT` + `GATE-MACOS-LIB PASS 18/18`, and native x86-64 GitLab CI `ALL_X86_64_SEED_VERIFY_PASS` `27/27`) | Independent 3-stage self-host fixpoint + cross-host bit-exact match + 1,092-file `composition_manifest_sha256` (`2c9f63c61ae0...` via `seed/omc/omc-manifest.sh`) + `verify-compiler.sh` `14/14` PASS (`scope=FULL_RELEASE_LINUX`, `GATE_UNI_M8` `27/27`, AIEN Crucible 64 MiB `min 138.96 ms` on `--gb10` / `139.08 ms` on `verify-compiler.sh` vs `HISTORY.tsv` `139.29 ms`) | `sh seed/omega-from-seed.sh && sh seed/omc/verify-compiler.sh seed/out/omc` |
| **2. Single-File Compile + 11-Way UNCOL + Static SM121 Audit** | Host AArch64 + embedded `sm121` SASS compilation (`3.34 - 10.20 ms` 25x median), **11-way identical `SEMANTIC_ID`** across C/Python/Rust/Go/Zig/JS/CUDA/Lean/Lua/Swift/OM-2, parsed-AST 6-variant ordered-cast CUDA `__global__` (`ISETP.GE.AND` vs `ISETP.GE.U32.AND`, canonical SPIR-V addressing, 64-bit WGSL refusal `rc=61`, C11 mixed-width SPIR-V widening) -> real SM121 SASS/cubin + WGSL + `spirv-val`/`spirv-dis` SPIR-V + 12-pair trap-free modulo & short-circuit Node WASM, Lean 4 -> Evidentia `OMEV02` binary-disassembly AST check + root `719e8c8e476b3989...` (`decls=24`, `axiom_mask=0`), `sm121_addresses.om` (`taCheck`), 6-cycle ALU floor, `OM3C01` 96-byte cert, full `HXP1` capsule | Refuses bad `driver` or unsupported CUDA GPU ops/targets or casted CUDA subscripts or 64-bit SM121/WGSL casts or Lean `sorry`/`axiom`/`native_decide` or malformed `--lang-spec` (`rc=61`), ambiguous `--emit-*`/`--sem-id` or UNCOL `--chips`/`--chip`/`--op` (`rc=2`), stall/hazard mutants (`rc=72`), bad explicit `--chips` (`rc=73`), domain (`rc=75`), observer (`rc=76`), failed sidecar writes cleanly unlinked | `OMC_RECEIPT=1 ./seed/out/omc --out /tmp/ex02 < examples/spark/02_tile_mxfp4_spark.om && /tmp/ex02 --host-only` |
| **3. Empty-Dir Strict Release Gate & Independent Subsystem Suites (Host-Only)** | Commit 1 `0ed6a73bcb7e` (`omc` `b6ae8265fecd...`, `gate-release-strict.sh` `415cc33fdf8a...`, 1,092-file `composition_manifest_sha256` `2c9f63c61ae0...`): empty-dir strict gate Stage 14 `74/74` / `--full-seed` `76/76` (`30` neg, `34` apps built in `0.37-1.56 s` incl. `bridge-shlib` `.so` + `ld.so`, `node` WASM, `qemu-x86_64`, `ommp-morph selftest`); independently invoked suites: strict mutants `47/47`, UNCOL `13/13` (`54/54` mutants, `24/24` meta), Mode B VFIO `9` tools / `9` selftests / `9` preflights / `130` neg + `5` trace (`strace` correlated), multi-vendor `7/7`, `gpu/tsnc/tsnc_gate.om` `10/10` neg (`11/11` mutants), 7-seed suite (`test-seed-{a64,x86,e0,rv64,b0,c0,d0}.sh`), native x86-64 CI (`linux-x86_64-seed-verify` `27/27` + `crucible_x86_64 3/3 + 7/7`) | Each suite runs independently and fails closed: `gate-release-strict.sh` (`30` neg + redirect-free sentinel `assert_files_differ`), `test-release-strict-mutants.sh` (`47/47` strict non-crash mutants, `positive=5`), `test_uncol_front.sh` (`54/54` mutants), `test_vfio_host.sh` (`130` neg + `5` trace), `test_vendors.sh` (`7/7`), `gpu/tsnc/tsnc_gate.om` (`10/10` neg); `49/49` `gpu/spark/` + `seed/uncol/` + `3/3` `gpu/tsnc/` Inspector CLEAN | `bash seed/omc/gate-release-strict.sh --omc ./seed/out/omc --x86 ./seed/out/omc-x86_64 --macos ./seed/out/omc-macos --full-seed` (and independently: `bash seed/omc/test-release-strict-mutants.sh ./seed/out/omc`, `sh seed/uncol/test_uncol_front.sh`, `sh gpu/spark/vfio/test_vfio_host.sh`, `sh gpu/spark/vendors/test_vendors.sh`, `sh seed/challenge/test-seed-a64.sh`) |
| **4. Live 48-SM GB10 Silicon (`--run`)** | Physical 48-SM GB10 Final Round 13 `--gb10` gate (`82/82` `FULL_WORKLOAD_GPU_PASS`, `workload_kind=gemm`, `payload_bytes=409600`, `gemm_shape=4096x2x16_mxfp4_moe`, window `20261226T023738Z-07576e`, `crucible_ms=138.96`, verifying `01_vecadd_spark --run` `MICROKERNEL_SASS_PASS` + `02_tile_mxfp4_spark --run` / `03_bf16_hmma_spark --run` / empty-dir `diffusion-parity --parity` `FULL_WORKLOAD_GPU_PASS`; Wave 1 `b1ea7ded4d4f` timings: `207.17 ms` / `291.13 ms` / `265.43 ms`), WFI + GPU L2 flush markers, 0-ULP CPU reference parity, strict cleanup checks | Fail-closed affirmative `BOARD.md` `CLAIM` + monotonic `sudo -n dmesg` timestamp baseline (clock-continuity + equal-timestamp multiplicity checks) captured before the live example + parity loop and checked after the loop confirms zero newly appended `NVRM: Xid` entries (`XID_DELTA=0`); cleanup failure (`spark_free`/`spark_close`) fails the run; `receipt-lint-cli.js` enforces scope labels (`0` GPU errors) | `bash seed/omc/gate-release-strict.sh --omc ./seed/out/omc --gb10` (or `/tmp/ex01_vecadd --run && /tmp/ex02_mxfp4 --run && /tmp/ex03_hmma --run`) |

---

## 6. Set Up Your Coding Agent in 60 Seconds

Omega 2.0 was designed from the ground up so coding agents (**Claude Code, Codex, Gemini CLI, Cursor, or Antigravity / AGY**) can reliably generate, inspect, and execute Blackwell GPU kernels and multi-language UNCOL code without external compiler toolchains.

### 1. Give Your Agent 1 Binary + 3 Docs

- **One compiler binary:** `seed/out/omc` (Linux ARM64 / DGX Spark), `seed/out/omc-macos` (Apple Silicon), or `seed/out/omc-x86_64` (Linux x86-64 / WSL 2), or `./omc` from a prebuilt `omega-compiler` release tarball.
- **Three reference docs:**
  1. `docs/SPARK-GPU-DRIVER.md` (this file: Mode A/Mode B architecture, CLI toolkit, and verification commands)
  2. `docs/PROMPT-KIT.md` (16 concise recipes for GPU kernels, UNCOL front ends, proofs, and apps)
  3. `si/harness/prompts/OMEGA-SYSTEM-PROMPT.md` in `omega-mv` (or `docs/one_layer/OMEGESE.md` in the standalone MIT `omega-compiler` repo)
- No IDE plugins, Python virtualenv, or CUDA SDK are required (optional `omega-mcp` is available if you already run MCP servers).

### 2. The 4-Step Self-Verification Loop Your Agent Runs

1. **Probe attached silicon safely:** `./omc --gpu-doctor` (read-only check across NVRM/GSP, VFIO/IORT, AMD `/dev/kfd`, and Intel `/dev/dri/renderD*`).
2. **Compile with structured diagnostics:** `OMC_DIAGNOSTICS=1 ./omc --out prog < prog.om` (use `OMC_DIAGNOSTICS=2` for line, column, span, and SHA-256 digests, `OMC_RECEIPT=1` for build receipts, or `--mode cuda|c|python|rust|go|zig|js|lean` / `--lang-spec <spec.tsv>`). `omc` statically rejects SM121 ALU stall underflows, address-register WAR hazards, GPR ceiling violations, and malformed `driver`/`kernel` directives before a single byte reaches the GSP.
3. **Inspect emitted GPU machine code:** Pipe raw SASS into `./omc --disasm sm121 --pairs < k.sass` and inspect cubins/fatbins with `./omc --inspect-cubin < k.cubin` (or export grammar/hardware tables with `./omc --print-langs` and `./omc --print-chips`).
4. **Prove offline before running on silicon:** Always run `./prog --host-only` (exit `0`, no GPU opens) before running `./prog --run` on physical DGX Spark GB10 with exact CPU parity checks.

### 3. What You Need on Your Machine

- **Stock DGX Spark Ubuntu (Mode A):** Nothing extra to install and no reboot. Single-file `driver spark` binaries talk directly to `/dev/nvidiactl`, `/dev/nvidia0`, and `/dev/nvidia-uvm` through the GSP.
- **DGX Spark Direct VFIO (Mode B, opt-in):** Early-initrd `iort.aml` generated by `omc --build-app spark-iort-patch` (in-memory only, no UEFI NVRAM or SPI flash writes) plus the host's stock `/lib/firmware/nvidia/580.173.02/gsp_ga10x.bin`.
- **Any Mac, Linux x86-64, WSL 2, or ARM64 laptop:** All 20+ UNCOL front ends, SM121/SM103 SASS emission, `--disasm sm121`, `--cubin`, `--inspect-cubin`, Evidentia `.evp` proof checks, WASM/WGSL/SPIR-V emission, and portable `--build-app` tools (`ommp-morph`, `oxir-check`, `rv64-sim`, plus `bridge-shlib` on Linux) run offline (`HOST_VERIFIED`).

### 4. Copy-Paste Starter Prompt (DGX Spark & Mac/x86 Laptop)

```text
You have the Omega 2.0 compiler binary `omc` (`seed/out/omc`, `seed/out/omc-macos`, or `seed/out/omc-x86_64`).
Read `docs/SPARK-GPU-DRIVER.md`, `docs/PROMPT-KIT.md`, and `si/harness/prompts/OMEGA-SYSTEM-PROMPT.md` (or `docs/one_layer/OMEGESE.md` in standalone `omega-compiler`) first.
1. Run `./omc --gpu-doctor` (read-only) to see whether a live DGX Spark GB10 GPU is attached or if you are offline on a Mac/x86 laptop.
2. Write either a single-file Pure Seeded Omega program (`om2` + `driver spark` + `kernel ... target sm121 chip sm121` or `spark_load_sass`) OR feed `--mode cuda|c|python|rust|go|zig|js|lean` / `--lang-spec <spec.tsv>`.
3. Compile with `OMC_DIAGNOSTICS=1 ./omc --out prog < prog.om` (pass `--target a64macos` on macOS or `--target x86linux` on x86-64 for host tools), and inspect GPU outputs with `./omc --disasm sm121 --pairs` and `./omc --inspect-cubin`.
4. Support `--host-only` (offline verification with exit 0 and no GPU opens) and `--run` (live GB10 execution with exact CPU parity checks). Always pass `--host-only` first; run `--run` only when `--gpu-doctor` reports a ready GB10.
```

---

## 7. Clean-Room Provenance and Related References

- **Clean-room provenance & trademarks:** [gpu/spark/LEGAL.md](../gpu/spark/LEGAL.md)
- **Direct VFIO/GSP-RM driver kit:** [gpu/spark/vfio/README.md](../gpu/spark/vfio/README.md)
- **Language specification & agent prompt kit:** [docs/one_layer/OMEGESE.md](one_layer/OMEGESE.md), [docs/PROMPT-KIT.md](PROMPT-KIT.md)
- **Full monorepo GSP-RM RPC reference & receipts:** [`drakestapleton/omega-mv`](https://github.com/drakestapleton/omega-mv) (`docs/gpu/GSP_RPC_REGISTRY_REFERENCE.md`, `evidence/`, `docs/evidence/`)
