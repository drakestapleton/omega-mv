<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Intel Hardware Qualification Package (`gpu/intel/hw_qual`)

**What this unlocks for you:** You get a single self-contained, pure-Omega qualification kit ready to run on physical **Intel Arc B580 / B60 (Battlemage Xe2)**, **Lunar Lake (Xe2 integrated)**, and **Panther Lake (Xe3 integrated)** hardware. Offline hosts (zero Intel silicon) verify the entire corpus, SPIR-V modules, `.tsnc` v2 bundle, Omega numerical references, and tamper kill-switches cleanly while keeping physical execution explicitly marked `BLOCKED_HARDWARE`.

## 1. Target Silicon & PCI Device IDs

| Target Platform | Architecture | PCI Vendor | Recognized Device IDs |
| --- | --- | --- | --- |
| Arc B580 / B60 / G21 (`bmg`) | Xe2 discrete (`SG=16`, 128/256 GRF) | `0x8086` | `0xe202`, `0xe209`, `0xe20b`, `0xe20c`, `0xe20d`, `0xe210`-`0xe212`, `0xe216` |
| Lunar Lake (`lnl`) | Xe2 integrated (`SG=16`, 128 GRF) | `0x8086` | `0x64a0`, `0x64a1`, `0x6420` |
| Panther Lake (`ptl`) | Xe3 integrated (`SG=16`, 128 GRF) | `0x8086` | `0xb080`-`0xb087`, `0xb08f`, `0xb090` |

NVIDIA (`0x10de`) and non-display PCI devices are never misclassified as Intel GPU targets.

## 2. Corpus Contents (`gpu/intel/hw_qual/corpus/`)

All 12 corpus artifacts are pinned in `corpus/corpus.tsv` by exact byte size and FIPS 180-4 SHA-256:

| Workload / Artifact | Kind | Description | Reference Output |
| --- | --- | --- | --- |
| `matmul_dpas_bf16.spv` | SPIR-V 1.2 OpenCL (`SG=16`) | Systolic BF16->F32 `M=16, N=16, K=16` GEMM (`tilec emit-spv`) | `matmul_dpas_bf16.ref.bin` (`1,024` B) |
| `tsnc_mlp_decode.spv` | SPIR-V 1.2 OpenCL (`SG=16`) | TSNC v2 neural texture MLP decode (`tilec emit-spv`) | `tsnc_mlp_decode.ref.bin` (`2,304` B) |
| `quant_int4_gemm.spv` | SPIR-V 1.2 OpenCL (`SG=16`) | Signed INT4 + F32 scale `16x16x32` GEMM (`tilec emit-spv`) | `quant_int4_gemm.ref.bin` (`1,024` B) |
| `flash_attn_coop.spv` | SPIR-V 1.2 OpenCL (`SG=16`) | Causal Flash Attention `Sq=16, Skv=16, D=16` (`tilec emit-spv`) | `flash_attn_coop.ref.bin` (`1,024` B) |
| `coopvec_matvec.spv` | SPIR-V 1.6 (`SPV_NV_cooperative_vector`) | `VK_NV_cooperative_vector` `M=16, K=16` FP16 MatMulAdd | `coopvec_matvec.ref.bin` (`512` B) |
| `tsnc_bundle.tsnc` | `.tsnc` v2 bundle | 4-latent BC1 + 3-layer FP16 MLP fixture (`1,497` B) | Verified against `tsnc_mlp_decode.ref.bin` |
| `tampered_ref.bin` | Negative control | 1-bit flipped `coopvec_matvec.ref.bin` (`rc=61` kill proof) | Must fail fail-closed with `rc=61` |

## 3. Running Offline (`--dry-run` and Negative Controls)

On any host without physical Intel silicon (MacBook Apple Silicon or DGX Spark Grace AArch64):

```sh
# 1. Build and run full offline dry-run (exits 0, reports PHYSICAL_EXECUTION=BLOCKED_HARDWARE)
sh gpu/intel/hw_qual/run_intel_hw_qual.sh --dry-run

# 2. Exercise tampered reference negative control directly (must exit 61)
sh gpu/intel/hw_qual/run_intel_hw_qual.sh --verify-tamper

# 3. Verify --live refuses cleanly on zero-Intel-GPU host (must exit 79, zero fake receipts)
sh gpu/intel/hw_qual/run_intel_hw_qual.sh --live
```

Or via `make -C gpu/intel/hw_qual test`.

## 4. Operator Execution on Physical Intel Silicon (`--live`)

Freestanding `omc` binaries do not call `dlopen` on `libvulkan.so` or `libOpenCL.so`. Instead, `qual_runner.om` executes external Vulkan CTS / cooperative-vector and OpenCL/Xe device executors via pure-OM-2 `fork` + `pipefds` + `dupfd` + `execprog` + `waitpid`, reads the produced binary outputs, validates every element against Omega `corpus/*.ref.bin`, records `monons` latencies (`p50`/`p95`/`p99`), reads `/sys/class/drm/card*/device/{mem_info_vram_used,gpu_busy_percent}` and `hwmon/hwmon*/power1_input`, and seals an immutable receipt directory (`QUAL_SUMMARY.tsv`, `RECEIPT.md`, `qual.xevb` `XEVB01`, and `SHA256SUMS.txt`).

### Prerequisites on Target Linux Host (Arc B580/B60, LNL, PTL)
1. Linux kernel with Intel `xe` (or `i915`) DRM driver and accessible `/dev/dri/renderD128`.
2. Intel Compute Runtime / Level Zero / OpenCL ICD under `/etc/OpenCL/vendors` and Mesa ANV (with `VK_NV_cooperative_vector` enabled) under `/usr/share/vulkan/icd.d`.
3. External device runner executables accepting `--workload <0..4> --spv <path> --out <path>` (or Vulkan CTS binary for cooperative vector):
   - `--vk-runner <bin>` (or `--cts-bin <deqp-vk>`): Vulkan / `VK_NV_cooperative_vector` executor.
   - `--ocl-runner <bin>`: OpenCL / Level Zero Xe executor.

### Live Run Command
```sh
sh gpu/intel/hw_qual/run_intel_hw_qual.sh --live \
  --vk-runner /path/to/vk_coopvec_runner \
  --ocl-runner /path/to/ocl_xe_runner \
  --iters 50 \
  --out-dir docs/evidence/intel-hw-qual-live
```

Verify the sealed receipt output:
```sh
cd docs/evidence/intel-hw-qual-live/intel-hw-qual-<timestamp>
sha256sum -c SHA256SUMS.txt
```

## 5. Exit Codes

| Exit Code | Meaning |
| ---: | --- |
| `0` | `--dry-run` verified cleanly, or `--live` completed on physical Intel silicon with `0` mismatches |
| `2` | CLI usage error |
| `61` | SHA-256 mismatch, tampered corpus file, or `--verify-tamper` negative control triggered |
| `72` | Numerical/SPIR-V/TSNC mismatch against Omega reference |
| `73` | Missing file, missing manifest, or `--live` hardware present without external runner binary |
| `79` | `BLOCKED_HARDWARE` (no physical Arc B580/B60, Lunar Lake, or Panther Lake device attached) |
