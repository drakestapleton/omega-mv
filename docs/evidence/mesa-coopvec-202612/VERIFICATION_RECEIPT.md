# Phase 4 Part 2 Verification Receipt: Mesa ANV / Jay `VK_NV_cooperative_vector`

**Status:** OFFLINE_VERIFIED (`PASS` on Mesa unit tests, Vulkan `libintel_noop_drm_shim` BMG + PTL stub, Fossilize replay, Pure-OM-2 EU normalization, `iga64` Xe2/Xe3 disassembly, and **`38/38` `xe_verify rc=0`** with zero architectural hazards; physical Intel silicon `BLOCKED_HARDWARE`)
**Base Mesa Commit:** `d3833b65ac4afaaa97aa26cd38b9c3a40a1c910a`
**Local Mesa Branch / Commits:** `coopvec-offline-r3` (`8f90dc8` CoopVec implementation + `7c5787cf2750ca9a879c00ced1f95e323c9591d9` Jay RA & SWSB hazard repairs) — local only, NOT pushed or opened as an upstream Mesa PR.
**Extension Gating:** `VK_NV_cooperative_vector` remains **`false` by default** in `anv_physical_device.c`, gated behind explicit `ANV_EXPERIMENTAL_COOPVEC=1` for offline harness testing until release authorization.

---

## 1. Mesa Changes Implemented (`8f90dc8` + `7c5787c`)

1. **SPIR-V Frontend (`src/compiler/spirv/`):**
   - `vtn_private.h`, `vtn_cmat.c`, `spirv_to_nir.c`, `vtn_constants.c`, `vtn_variables.c`, `vtn_alu.c`, `vtn_glsl450.c`: `vtn_base_type_cooperative_vector`, `SpvCapabilityCooperativeVectorNV`, `OpTypeCooperativeVectorNV`, `OpCooperativeVectorLoadNV`, `OpCooperativeVectorStoreNV`, `OpCooperativeVectorMatrixMulNV`, `OpCooperativeVectorMatrixMulAddNV`, element-wise ALU/GLSL450 loops (including `bf2f`/`f2bf` for `bfloat16`), and clean refusal for training ops and unsupported component types (`fp8`, `fp64`, `int64`).
   - `tests/cmat.cpp`: `CooperativeMatrix.CooperativeVectorNegativeFp8Refused`.
2. **NIR (`src/compiler/nir/`, `src/compiler/shader_info.h`):**
   - Added `has_cooperative_vector`, `cvec_load`, `cvec_store`, `cvec_matvec`, `cvec_matvec_add`, `cvec_m`, `cvec_k`, `cvec_layout`, `cvec_transpose`, `cvec_bias_type`, and validation rules in `nir_validate.c`.
3. **Intel Lowering, Jay & Tools (`src/intel/`):**
   - `intel_nir.h`, `intel_nir.c`: `intel_nir_lower_cooperative_vector` lowering to `M=8, K=16/32` tiled `dpas_intel` at `SIMD16` across `ROW_MAJOR`, `COLUMN_MAJOR`, `INFERENCING_OPTIMAL`, `TRAINING_OPTIMAL`, `transpose`, odd strides, OOB-safe zero-padded tails, and scalar fallback (`FP32`, `M < 3 || K < 4`, `SIMD32`).
   - `jay/jay_nir.c`: `SIMD16` selection in `jay_select_simd` for `has_cooperative_vector`.
   - `jay/jay_register_allocate.c`: Prevent `DPAS` `dst` from coalescing/aliasing `src1` (weights) or `src2` (activations) while preserving `dst == src0` accumulator coalescing.
   - `jay/jay_lower_scoreboard.c`:
     - Replaced fallthrough-only RegDist tracking with full physical-CFG forward dataflow (`wr_ip`/`rd_ip` converted to relative ages across block boundaries), including `JAY_OPCODE_IF -> JAY_OPCODE_ENDIF` (`UIP`) skip edges.
     - Added `inst_def_footprint` so `JAY_OPCODE_SEND` `UGPR` operands expand to full physical GRFs in both SBID and RegDist tracking.
     - Added `J_ADDRESS` (`a0`) / `GATHER` (`s0`) `@1` (`{A@1}` / `SYNC.nop`) tracking and preserved non-folded `last_sync` when `need_dist1` applies.
   - `jay/test/test-optimizer.cpp`: Added `CoopVecJay.{SelectSimd16ForCooperativeVector, DpasSimd16ValidateAndPreserve, DpasDstDoesNotAliasSrc1OrSrc2, ScoreboardIfSkipEdgeRegDist}`.
   - `tools/intel_dev_info.c:196`: Fixed `char c` -> `int c = getopt_long(...)` on `aarch64`.
4. **ANV Vulkan Driver (`src/intel/vulkan/`):**
   - `anv_private.h`, `anv_physical_device.c`, `anv_device.c`, `anv_internal_kernels.{h,c}`, `genX_cmd_compute.c`, `genX_cmd_buffer.c`, `anv_shader_compile.c`.

---

## 2. Offline Test & Gate Results (Spark `aarch64`)

| Gate / Check | Command / Target | Result |
| :--- | :--- | :--- |
| Mesa `spirv_tests` | `~/workspace/mesa-build/src/compiler/spirv/spirv_tests` | **PASS** (`30/30`, includes `CooperativeVectorNegativeFp8Refused`) |
| Mesa `jay_tests` | `~/workspace/mesa-build/src/intel/compiler/jay/jay_tests` | **PASS** (`24/24`, includes all 4 `CoopVecJay` RA/DPAS/SWSB tests) |
| Mesa `anv_tests` | `~/workspace/mesa-build/src/intel/vulkan/anv_tests` | **PASS** (`11/11`) |
| `intel_dev_info` (`aarch64` fix) | `~/workspace/mesa-build/src/intel/tools/intel_dev_info -p bmg` | **PASS** (`exit=0`, `Intel(R) Graphics (BMG G21) gen: 20`) |
| Extension default gating | `INTEL_STUB_GPU_PLATFORM=bmg ~/workspace/cvec-work/cvec_vk_test --check-default-gated` | **PASS** (`VK_NV_cooperative_vector is false by default`) |
| BMG stub full Vulkan + dispatch | `ANV_EXPERIMENTAL_COOPVEC=1 INTEL_STUB_GPU_PLATFORM=bmg ~/workspace/cvec-work/cvec_vk_test /tmp/cvec-cases /tmp/cvec-tmp` | **PASS** (`props=18 pipelines=19 host_conv=PASS cmd_conv=PASS fp8_neg=PASS`) |
| PTL stub Vulkan compile + host/cmd | `ANV_EXPERIMENTAL_COOPVEC=1 INTEL_STUB_GPU_JSON=.../ptl_stub.json ~/workspace/cvec-work/cvec_vk_test /tmp/cvec-cases /tmp/cvec-tmp --compile-only` | **PASS** (`props=18 pipelines=19 host_conv=PASS cmd_conv=PASS fp8_neg=PASS`) |
| Fossilize `google-meet-clvk/Relight` | `fossilize-replay --compute-pipeline-range 0 10 --shader-cache-size 0` (BMG & PTL) | **PASS** (`10/10` compute pipelines each, zero regression) |
| Fossilize `google-meet-clvk/BgBlur` | `fossilize-replay --compute-pipeline-range 0 10 --shader-cache-size 0` (BMG) | **PASS** (`10/10` compute pipelines) |
| Pure-OM-2 `cvec_ref.om` & `cvec_shapes.om` | `~/omega-mv/seed/out/omc` ELF + `--selftest` (incl. `hb=1,tr=1,m!=k`) + 19 cases + 1-byte mutant control | **PASS** (`pos=2 neg=1`, `cases=19`, `negative_control_ref_mutant_detected`) |
| Pure-OM-2 `verify_jay_eu.om` | Stripped trailing 8B `gen_encoding.cpp:2014` compacted NOP where present across 19 BMG + 19 PTL `BIN16/0` files | **PASS** (`38/38` normalized cleanly) |
| `iga64` Xe2 & Xe3 disassembly | `docker run ... omega-intel-xe:26.44.40734.8-igc2.43.9 iga64 -p=2/-p=3 -d` on all 38 `.norm.bin` | **PASS** (`BMG=19/19`, `PTL=19/19`, `0` decode errors, `dpas.8x8` across 17 DPAS cases + 2 scalar) |
| **Phase 2 `xe_verify` (`OMEV02`-bound)** | `xe_verify --file <norm.bin> --chip intel-xe2 / intel-xe3-ptl --require-root 64a275917f3377e8ffe226e49e1ca7ef2eae9677eddc51fa26de35ef31d282d6` | **PASS (`38/38` `rc=0`: BMG `19/19`, PTL `19/19`, 0 hazards)** |
| Physical Intel BMG/PTL silicon | N/A on Spark/macOS | **BLOCKED_HARDWARE** |

---

## 3. Baseline (`d3833b65`) vs Post-Repair (`7c5787cf`) `shader-db` / `fossilize-replay` Comparison

Measured via `MESA_SHADER_CACHE_DISABLE=true INTEL_DEBUG=cs fossilize-replay --compute-pipeline-range 0 10 --shader-cache-size 0` on `google-meet-clvk/Relight.1f58fdf742c27594.1.foz` and `BgBlur.1f58fdf742c27594.1.foz` (`bmg` via `INTEL_STUB_GPU_PLATFORM=bmg` and `ptl` via `ptl_stub.json`). Across all `43` compiled compute kernels (`Relight` `10` BMG / `12` PTL + `BgBlur` `10` BMG / `11` PTL), instruction counts, sends, loops, and spill/scratch counts (`0:0`, `0 B`) are **100% unchanged**; minor code-size (`-16 B` to `+32 B`) and cycle differences reflect the repaired CFG RegDist / `SEND` `UGPR` / `a0` SWSB barriers:

| Trace & Platform | Shader Hash (SIMD) | Before `d3833b65` (`instrs / code B / cycles / spills`) | After `7c5787cf` (`instrs / code B / cycles / spills`) | Delta |
| :--- | :--- | :--- | :--- | :--- |
| `Relight` BMG | `22482b3d3a1b5a40` (32) | `836 / 12800 / 6219 / 0:0` | `836 / 12784 / 6423 / 0:0` | `0 instrs, -16 B, +3.3% cyc` |
| `Relight` BMG | `8ca8f6729e30cb9f` (32) | `876 / 13328 / 6726 / 0:0` | `876 / 13312 / 6785 / 0:0` | `0 instrs, -16 B, +0.9% cyc` |
| `Relight` BMG | `84d3fb5169ed9dfe` (16) | `497 / 7584 / 7147 / 0:0` | `497 / 7584 / 7275 / 0:0` | `0 instrs, 0 B, +1.8% cyc` |
| `Relight` BMG | `9da365ded7e084e3` (16) | `313 / 4720 / 4767 / 0:0` | `313 / 4720 / 4905 / 0:0` | `0 instrs, 0 B, +2.9% cyc` |
| `Relight` PTL | `22482b3d3a1b5a40` (16) | `1432 / 22656 / 6011 / 0:0` | `1432 / 22640 / 6198 / 0:0` | `0 instrs, -16 B, +3.1% cyc` |
| `Relight` PTL | `8ca8f6729e30cb9f` (16) | `1414 / 22352 / 5956 / 0:0` | `1414 / 22368 / 5977 / 0:0` | `0 instrs, +16 B, +0.4% cyc` |
| `Relight` PTL | `84d3fb5169ed9dfe` (16) | `507 / 7696 / 7377 / 0:0` | `507 / 7696 / 7505 / 0:0` | `0 instrs, 0 B, +1.7% cyc` |
| `BgBlur` BMG | `cd137443b6de56ff` (32) | `734 / 11344 / 5722 / 0:0` | `734 / 11344 / 5722 / 0:0` | `0 instrs, 0 B, 0 cyc` |
| `BgBlur` BMG | `c9d866421c171285` (32) | `586 / 9040 / 1612 / 0:0` | `586 / 9072 / 1616 / 0:0` | `0 instrs, +32 B, +0.2% cyc` |
| `BgBlur` BMG | `20580eef3349f40e` (16) | `560 / 8448 / 7335 / 0:0` | `560 / 8448 / 7537 / 0:0` | `0 instrs, 0 B, +2.8% cyc` |
| `BgBlur` PTL | `cd137443b6de56ff` (32) | `777 / 11920 / 6512 / 0:0` | `777 / 11920 / 6563 / 0:0` | `0 instrs, 0 B, +0.8% cyc` |
| `BgBlur` PTL | `c9d866421c171285` (32) | `612 / 9472 / 2186 / 0:0` | `612 / 9472 / 2186 / 0:0` | `0 instrs, 0 B, 0 cyc` |
| `BgBlur` PTL | `20580eef3349f40e` (16) | `570 / 8560 / 7565 / 0:0` | `570 / 8560 / 7767 / 0:0` | `0 instrs, 0 B, +2.7% cyc` |

- **Cooperative Vector (`METRICS.tsv`, `19` BMG + `19` PTL):** `17/19` matrix shapes lower to hardware `dpas.8x8 (16|M0)` (`1`–`128` DPAS instructions); `c0` (`1x1`) and `c9` (`16x16` FP32) use the clean scalar fallback (`0` DPAS). All `<= 32`-element shapes (`c0..c5`, `c8..c18`) have `0:0 spills:fills` and `0` scratch on both BMG (128 GRFs) and PTL (96 GRFs).

---

## 4. Extracted Jay EU Binaries Under `bins/{bmg,ptl}/`

Updated post-repair (`7c5787c`) raw + `verify_jay_eu`-normalized `.norm.bin` + `.iga` samples for `case_00`, `case_02`, `case_06`, `case_12`, `case_16`, and `case_18` on both `bmg` and `ptl` (all 12 samples and all 38 full-corpus binaries verified `xe_verify rc=0`).
