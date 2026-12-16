# Intel & UXL Foundation Kit (Pure Seeded Omega)

This kit extends the four FP32 OpenCL SPIR-V checks verified on Intel Arc A770M, Arc B580, and Iris Xe at `2732192d9` with three production-focused pieces built entirely in pure seeded Omega (`.om`) compiled by pinned `seed/out/omc` (`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`, zero C, zero LLVM, zero Python in the binaries):

1. **LLM Inference OpenCL SPIR-V 1.2 + Intel XMX DPAS + GDN Kernel Pack** (`gpu/spirv/llm_emit.om`, `gpu/spirv/llm_conform.om`, `gpu/spirv/llm_run.om`, `gpu/spirv/intel-llm.tsv`).
2. **Battlemage Xe2 / Panther Lake Xe3 Direct `drm/xe` Compute Stack** (`gpu/intel/xe/launch.om`, `gpu/intel/xe/isa.om`, `gpu/intel/xe/batch.om`, `gpu/intel/xe/plan.om`), bypassing `IGC`, `intel-compute-runtime` (NEO), `libOpenCL`, `libze_loader`, and `libdrm` (accepts any explicit `/dev/dri/renderD*` node directly).
3. **Standalone Anti-Reward-Hacking Verifier + UXL Agent Skill for KernelFoundry & UXL CI** (`gpu/spirv/verify.om`, static AArch64 and x86-64 Linux ELF `omega-verify-spv`, and `docs/uxl-agent-skill/SKILL.md`).

---

## 1. LLM Inference SPIR-V 1.2, GDN & Intel XMX DPAS Kernels

All six kernels emit OpenCL SPIR-V 1.2 with `OpExecutionMode ContractionOff` (`31`), validate cleanly under Khronos `spirv-val --target-env opencl2.2` (verified on both `SPIRV-Tools v2025.4` and `v2026.4`), and pass 0-ULP bit-exact execution and full single-instruction mutant sweeps in pure Omega (`307/307` runtime-executed mutants rejected + `1/1` XMX mask mutant validated by `spirv-val`).

| Kernel | Spec & Target Hardware | Output Elements | Host-Verified 0-ULP Reference SHA-256 | Mutant Extinction |
| --- | --- | --- | --- | --- |
| `fp8_gemv` | OCP FP8 E4M3 (4 weights/u32, exact normal + subnormal decode) + per-row FP32 scale; portable across Arc A770M, Arc B580, Iris Xe | `16,384` f32 | `b85c555a3f70bd31dfbdf4e92af27725311c7f31bff3e6615a533714b7ede21a` | `48/48` op flips + `1/1` bias mutant |
| `mxfp4_gemv` | OCP MXFP4 E2M1 (8 nibbles/u32 bit-shift decode, zero LUT) + E8M0 shared block exponent; portable across A770M, B580, Iris Xe | `16,384` f32 | `5cc316277d011249e3402a8aa7d39807cea580ea2694b37f78d1c3cfd877deea` | `32/32` op flips + `1/1` sign mutant |
| `rope_f32` | Rotary Position Embedding `(x0*c - x1*s, x0*s + x1*c)`; portable across A770M, B580, Iris Xe | `131,072` f32 | `90f9305bd13f691d6ae49b94d7b93e2ced8d8d9372b7194c8eda860ac6232a64` | `6/6` op flips + `1/1` sign mutant |
| `sdpa_tile` | Causal `-inf` (`0xff800000`) + ALiBi Scaled Dot-Product Attention tile, max-subtracted 0-ULP Pade `[0/2]` positive weights (`-cl-fp32-correctly-rounded-divide-sqrt`); portable across A770M, B580, Iris Xe | `16,384` f32 | `781e4bcb4ce9b66dbc8d4a2d4c6fbb5fa3800d5697efb7975576658372405b1d` | `103/103` float+cmp flips + `1/1` mask mutant |
| `xmx_dpas_bf16` | `SPV_INTEL_subgroup_matrix_multiply_accumulate` (`OpSubgroupMatrixMultiplyAccumulateINTEL` opcode `6237`, `M=8, N=16, K=16, SG=16`, `0x3000` BF16 packed); targets Arc B580 / Arc Pro B60 Xe2 XMX (skip on Iris Xe) | `131,072` f32 | `2e72e3486501dbcb36300d8cf5dc0cb1a53f2b917d8546438088a4598feb9e63` | `1/1` mask flip + `1/1` acc mutant |
| `gdn_step` | Gated Delta Network 4x4 recurrent state step (decay, delta rule, output projection); `ContractionOff` 0-ULP; portable across A770M, B580, Iris Xe | `16,384` f32 | `fd88ff3e47d65bdfa40c3a6958d50f98114e6564cbf8d47797a348fce94ec62a` | `112/112` op flips + `1/1` sign mutant |

Build-flag note for OpenCL GPU runtimes on `sdpa_tile`: pass `-cl-fp32-correctly-rounded-divide-sqrt` to `clBuildProgram` (same flag used for `rmsnorm` at `2732192d9`).

---

## 2. Battlemage Xe2 / Panther Lake Xe3 Direct `drm/xe` Userspace Driver

`gpu/intel/xe/launch.om` cross-compiles with `seed/out/omc` (`target x86linux`) into a single static x86-64 Linux ELF binary with zero libc, zero `libdrm`, zero `libOpenCL`, zero `libze_loader`, and zero `IGC` cold-start JIT.

Hardware structures verified against upstream Linux and Intel compute-runtime sources:
- **Linux `drivers/gpu/drm/xe/xe_pat.c` (`xe2_pat_table`, shared across Xe2 Battlemage, Xe3 Panther Lake, Xe3P):**
  - Coherent SYSMEM (`DRM_XE_MEM_REGION_CLASS_SYSMEM = 0`): `cpu_caching = WB (1)`, `pat_index = 1` (`L3:WB, L4:UC, COH_AT_LEAST_1WAY`).
  - Discrete VRAM (`DRM_XE_MEM_REGION_CLASS_VRAM = 1`, when `DRM_XE_QUERY_CONFIG_FLAG_HAS_VRAM` is set): `flags = DRM_XE_GEM_CREATE_FLAG_NEEDS_VISIBLE_VRAM (4)`, `cpu_caching = WC (2)`, `pat_index = 0` (`L3:WB, L4:UC, COH_NONE`).
- **Intel `compute-runtime` CCS command packets (`hw_cmds_generated_xe2_hpg_core.inl` and `hw_cmds_generated_xe3_core.inl`):** identical 7-command 79-dword layout (`PIPELINE_SELECT`, `STATE_BASE_ADDRESS`, `STATE_COMPUTE_MODE`, `CFE_STATE`, `COMPUTE_WALKER`, `PIPE_CONTROL`, `MI_BATCH_BUFFER_END`).
- **Intel IGC `ModelXe2.hpp` EU opcodes:** `DPAS = 0x59`, `AND = 0x65`, `OR = 0x66`, `XOR = 0x67`, `SHR = 0x68`, `SHL = 0x69`, plus LSC stateless A64 D32 `send` descriptors and mandatory EOT termination.

Commands on an x86-64 Linux box with an Intel Arc B580 / Arc Pro B60 / Panther Lake `drm/xe` device:

```sh
./xe-launch.x86 selftest
./xe-launch.x86 dry-run
./xe-launch.x86 probe /dev/dri/renderD128
./xe-launch.x86 fence-test /dev/dri/renderD128
./xe-launch.x86 run-vadd /dev/dri/renderD128
```

---

## 3. Anti-Reward-Hacking Verifier & UXL Agent Skill (`omega-verify-spv`)

`gpu/spirv/verify.om` compiles to a single static binary (`omega-verify-spv` for AArch64, `omega-verify-spv.x86` for x86-64 Linux) designed to plug directly into `isl-org/kernelfoundry` and UXL Foundation Agent Skills (`docs/uxl-agent-skill/SKILL.md`) without invoking IGC or polluting persistent shader caches.

Six anti-reward-hacking static checks (all 6 verified by built-in `self-test` negative controls):

| Bit | Hazard | What It Blocks |
| --- | --- | --- |
| `1` | `HAZARD_FAST_MATH` | `FPFastMathMode` decoration (`40`) with nonzero mask (`Fast`, `NotNaN`, `NotInf`, `AllowContract`, `NSZ`) |
| `2` | `HAZARD_UNDEF_READ` | `OpUndef` (`1`) uninitialized-register shortcuts |
| `4` | `HAZARD_NO_CONTRACTION_OFF` | OpenCL float kernels containing both `OpFMul` and `OpFAdd`/`OpFSub` missing `ExecutionMode ContractionOff` (`31`) |
| `8` | `HAZARD_NO_GLOBAL_STORE` | No-op kernels executing zero `OpStore` (`62`) instructions |
| `16` | `HAZARD_CONST_OUTPUT` | Hardcoded-answer cheats storing pure constant values with zero input/compute dataflow provenance |
| `32` | `HAZARD_NO_BOUNDS_GUARD` | Kernels missing an `OpBranchConditional` (`250`) bounds guard |

Usage:

```sh
./omega-verify-spv.x86 self-test
./omega-verify-spv.x86 audit --json kernel.spv
./omega-verify-spv.x86 mutate kernel.spv mutant.spv 0
```

---

## Verification Status & Honest Evidence Boundaries

Run the full host gate on AArch64 Linux:

```sh
sh gpu/spirv/llm-gate.sh
sh gpu/spirv/check.sh
sh gpu/intel/gate.sh
```

| Scope | Verdict | Notes |
| --- | --- | --- |
| Pinned `seed/out/omc` double-build determinism + `x86linux` cross-compile | `PASS` | `HOST_VERIFIED` on AArch64 Linux (`spark-b87b`) |
| Khronos `spirv-val --target-env opencl2.2` (all 6 LLM/GDN kernels + 6 planted mutants + XMX mask mutant) | `PASS` | `HOST_VERIFIED` on both `SPIRV-Tools v2025.4` (Linux AArch64) and `v2026.4` (macOS ARM64) |
| Pure-Omega `llm_run.om` vs `llm_conform.om` 0-ULP parity + `307/307` runtime mutant extinction (`+1/1` XMX mask flip validated) | `PASS` | `HOST_VERIFIED` (`48+32+6+103+112` runtime op flips + `6` algorithmic mutants + `1` XMX mask flip) |
| `omega-verify-spv self-test` (`1/1` clean + `6/6` reward-hacking cheats caught) | `PASS` | `HOST_VERIFIED` |
| `gpu/intel/xe/` 11-ioctl `-EBADF` selftest, `dry-run` 79-dw CCS check, 6/6 EU ISA checks, missing-EOT control | `PASS` | `HOST_VERIFIED` |
| Physical Intel GPU execution of the 6 new LLM/GDN/XMX kernels & `xe-launch.x86` `probe`/`fence-test`/`run-vadd` | `NOT_RUN` | No physical Intel Arc/Xe GPU attached to build host; prior `2732192d9` 4-kernel suite verified separately on Arc A770M, Arc B580, and Iris Xe |
