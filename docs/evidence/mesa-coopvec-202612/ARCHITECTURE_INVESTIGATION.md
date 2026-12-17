# Mesa ANV / Jay `VK_NV_cooperative_vector` Architecture Investigation (Phase 4, Part 1)

**What This Unlocks:** Before writing a single line of Mesa compiler or Vulkan driver code, this investigation maps the entire end-to-end path from SPIR-V shader opcodes to Intel Xe2/Xe3 XMX `DPAS` machine instructions and Vulkan host/device matrix conversions in pinned `mesa` (`d3833b65`). The key architectural finding is that `VK_NV_cooperative_vector` operates on **per-invocation** vectors (unlike `VK_KHR_cooperative_matrix`, which shares one matrix across a subgroup). On Xe2/Xe3 (`SG=16`), stacking 16 independent per-lane vectors across a SIMD16 subgroup turns a cooperative vector matrix-vector multiply (`W * x`) directly into a native `DPAS` matrix-matrix multiply (`Y = W * X`) with **zero cross-lane shuffles** for input, bias, or output vectors.

---

## 1. Pin & Scope Manifest

- **Target Repository (Read-Only Audit, Unmodified):** `/Users/drakestapleton/workspace/mesa`
- **Pinned Commit:** `d3833b65ac4afaaa97aa26cd38b9c3a40a1c910a`
- **Target Platforms:** Intel Xe2 (`bmg` / `lnl`, `ver = 20`, `grf_size = 64 B`, `SG = 16`, `128/256` GRF via VRT) and Xe3 (`ptl`, `ver = 30`, `grf_size = 64 B`, `SG = 16`, `128/256` GRF via VRT).
- **Execution Mode:** Offline investigation only. Zero files modified in `/Users/drakestapleton/workspace/mesa`. Physical Intel hardware execution remains `NOT_RUN` / `BLOCKED_HARDWARE`.
- **Extension Gating Rule:** `VK_NV_cooperative_vector` MUST remain disabled (`false`) in ANV until all scalar differential tests, non-aligned tail shapes, host/device matrix conversions, `shader-db`, `iga64`, R1 `xe_verify` (`0` architectural hazards), and Fossilize replay checks pass.

---

## 2. Stage-by-Stage Source Audit (`d3833b65ac4afaaa97aa26cd38b9c3a40a1c910a`)

### 2.1 GLSL / HLSL -> `SPV_NV_cooperative_vector` -> SPIR-V Frontend (`src/compiler/spirv/`)

#### What Already Exists in `d3833b65`
The Khronos SPIR-V headers and grammar JSON are already up to date with `SPV_NV_cooperative_vector` (and `SPV_EXT_cooperative_vector`):

| Item | Exact Definition / Value | File & Line |
|---|---|---|
| Capability: `CooperativeVectorNV` | `SpvCapabilityCooperativeVectorNV = 5394` | `src/compiler/spirv/spirv.h:1335` |
| Capability: `CooperativeVectorTrainingNV` | `SpvCapabilityCooperativeVectorTrainingNV = 5435` (note: not 5395) | `src/compiler/spirv/spirv.h:1352` |
| Capability: `CooperativeVectorEXT` / `TrainingEXT` | `5454` / `5455`; `LongVectorEXT = 5425` | `src/compiler/spirv/spirv.h:1342,1358-1359` |
| Matrix Layouts (`SpvCooperativeVectorMatrixLayout`) | `RowMajorNV = 0`, `ColumnMajorNV = 1`, `InferencingOptimalNV = 2`, `TrainingOptimalNV = 3` (aliased to `*EXT`) | `src/compiler/spirv/spirv.h:1801-1811` |
| Type Opcode | `SpvOpTypeCooperativeVectorNV = 5288` (aliased to `SpvOpTypeVectorIdEXT`) | `src/compiler/spirv/spirv.h:2364-2365` |
| Compute Opcodes | `SpvOpCooperativeVectorMatrixMulNV = 5289`, `SpvOpCooperativeVectorMatrixMulAddNV = 5292` | `src/compiler/spirv/spirv.h:2366,2369` |
| Training Opcodes | `SpvOpCooperativeVectorOuterProductAccumulateNV = 5290`, `SpvOpCooperativeVectorReduceSumAccumulateNV = 5291` | `src/compiler/spirv/spirv.h:2367-2368` |
| Memory Opcodes | `SpvOpCooperativeVectorLoadNV = 5302`, `SpvOpCooperativeVectorStoreNV = 5303` | `src/compiler/spirv/spirv.h:2379-2380` |
| Grammar Operand Specs | Full operand schemas for all 7 opcodes (`5288..5303`) | `src/compiler/spirv/spirv.core.grammar.json:6496-6703` |
| Parallel Reference (`cmat`) | `vtn_handle_cooperative_type`, `vtn_handle_cooperative_instruction`, `vtn_handle_cooperative_alu` | `src/compiler/spirv/vtn_cmat.c:27,112,456` |

#### What Is Missing in `src/compiler/spirv/`
1. **Capabilities Table (`src/compiler/spirv/spirv_to_nir.c:35-170`):** `implemented_capabilities` lists `.CooperativeMatrixKHR = true` (line 54) and `.CooperativeMatrixConversionsNV = true` (line 59), but does NOT list `.CooperativeVectorNV`, `.CooperativeVectorTrainingNV`, or `.LongVectorEXT`. `vtn_handle_preamble_instruction` (`spirv_to_nir.c:5062`) fails immediately on `SpvOpCapability` for `5394` / `5435`.
2. **Type Dispatch (`src/compiler/spirv/spirv_to_nir.c:2041,5770`):** `vtn_handle_variable_or_type_instruction` (line 5794) and `vtn_handle_type` (line 2532) handle `SpvOpTypeCooperativeMatrixKHR`, but have no `case SpvOpTypeCooperativeVectorNV` (`OpTypeVectorIdEXT`).
3. **Instruction Dispatch (`src/compiler/spirv/spirv_to_nir.c:6884-6896`):** `vtn_handle_body_instruction` dispatches `SpvOpCooperativeMatrix*` to `vtn_handle_cooperative_instruction`, but has zero handling for `SpvOpCooperativeVector{Load,Store,MatrixMul,MatrixMulAdd,OuterProductAccumulate,ReduceSumAccumulate}NV`.
4. **VTN Type Representation (`src/compiler/spirv/vtn_private.h:267-286`):** `enum vtn_base_type` has `vtn_base_type_cooperative_matrix` (line 282), but no `vtn_base_type_cooperative_vector`.

#### Critical Type-System Constraint: `NIR_MAX_VEC_COMPONENTS = 16`
- `src/compiler/nir/nir.h:119` defines `#define NIR_MAX_VEC_COMPONENTS 16`.
- `src/compiler/spirv/spirv_to_nir.c:2124` enforces `(elems < 2 || elems > 4) && (elems != 8) && (elems != 16)` for `SpvOpTypeVector`.
- `src/compiler/glsl_types.c:3120-3217` (`union packed_type` in `encode_type_to_blob`) encodes `basic.vector_elements` in **3 bits** (`0..5, 8, 16`), so `glsl_vector_type` cannot serialize >16 components.
- In contrast, `SPV_NV_cooperative_vector` requires `maxCooperativeVectorComponents >= 128` (and arbitrary counts such as `1, 12, 13, 17, 31, 33, 64, 128`).
- **Implication:** `OpTypeCooperativeVectorNV` MUST NOT be mapped to a single wide `glsl_vector_type` / `nir_def`. Instead:
  - In `vtn_type`, add `vtn_base_type_cooperative_vector` whose underlying `type` is **`glsl_array_type(component_type->type, count, 0)`** (`GLSL_TYPE_ARRAY`).
  - `GLSL_TYPE_ARRAY` already supports arbitrary lengths in `glsl_types.c:3248-3259` (`encode_type_to_blob` spills lengths `>= 0x1fff` to a 32-bit word), `vtn_constants.c:646` (`SpvOpConstantComposite`, `SpvOpConstantNull`), `vtn_variables.c` (`vtn_local_load`/`vtn_local_store`), `spirv_to_nir.c:4742` (`OpCompositeConstruct` / `OpCompositeConstructReplicateEXT` via `ssa->elems[]`), and `nir_split_array_vars` / `nir_lower_vars_to_ssa`!
  - Element-wise ALU (`OpFAdd`, `OpFMul`, `OpFNegate`, `OpFConvert`, `GLSL.std.450` activations like `Exp`/`Tanh`/`FMax`/`Fma`, `OpSelect`, `OpCompositeExtract`, `OpCompositeInsert`, `OpVectorExtractDynamic`, `OpVectorInsertDynamic`, `OpPhi`) works cleanly over `vtn_ssa_value::elems[0..N-1]` (or a small helper in `vtn_cvec.c`), while `OpCooperativeVector*NV` passes `nir_deref_instr`s of `glsl_array_type` to `nir_cvec_*` intrinsics (matching the proven `vtn_cmat.c` deref pattern).

---

### 2.2 NIR Representation & Validation (`src/compiler/nir/`)

#### Current State in `d3833b65`
- `src/compiler/nir/nir_intrinsics.py:1562-1576` defines 15 `cmat_*` intrinsics (`cmat_construct`, `cmat_load`, `cmat_store`, `cmat_length`, `cmat_muladd`, `cmat_convert`, `cmat_unary_op`, `cmat_binary_op`, `cmat_scalar_op`, `cmat_bitcast`, `cmat_extract`, `cmat_insert`, `cmat_copy`, `cmat_transpose`, `cmat_get_coordinate`) plus Intel-specific `dpas_intel` (`line 3105`) and `convert_cmat_intel` (`line 3109`).
- **Zero** `cvec_*` / cooperative-vector intrinsics or lowering passes exist in `src/compiler/nir/`.
- `src/compiler/shader_info.h:603` has `cs.has_cooperative_matrix`, but no `has_cooperative_vector` flag.

#### Required NIR Intrinsics & Indices (`nir_intrinsics.py`)
Following the `cmat_*` deref convention (for arbitrary component count `N` without hitting `NIR_MAX_VEC_COMPONENTS`):

1. **New indices:**
   - `index("unsigned", "cvec_m")` / `index("unsigned", "cvec_k")` (or reuse `struct glsl_cvec_description` / separate `cmat_desc`-style 2-dword metadata)
   - `index("enum glsl_base_type", "cvec_input_type")`, `index("enum glsl_base_type", "cvec_matrix_type")`, `index("enum glsl_base_type", "cvec_bias_type")` (or reuse `SRC_BASE_TYPE`, `SRC_BASE_TYPE2`, `DEST_BASE_TYPE` from lines 262-264 plus `MATRIX_LAYOUT` from line 370)
   - `index("bool", "transpose")` (or flag bit inside `flags`)
   - Note: `SpvCooperativeVectorMatrixLayout` (`RowMajor=0`, `ColumnMajor=1`, `InferencingOptimal=2`, `TrainingOptimal=3`) needs two new values in `enum glsl_matrix_layout` (or a dedicated `enum glsl_cvec_matrix_layout`), because `glsl_matrix_layout` currently only defines inherited/row/column!
2. **Required intrinsics:**
   - `cvec_load`: `src_comp=[-1, -1, 1]` -> `(dst_deref, ptr, byte_offset)`, indices `[ACCESS]` (loads `N` elements from `ptr + byte_offset`; `nir_var_mem_ssbo`, `nir_var_mem_ubo`, `nir_var_mem_shared`, or `nir_var_mem_global`/BDA). Note: `SPV_NV_cooperative_vector` `Offset` is a **byte offset** (`IdRef`), and `OpCooperativeVectorLoadNV` loads packed vector elements from `Pointer + Offset`.
   - `cvec_store`: `src_comp=[-1, 1, -1]` -> `(ptr, byte_offset, src_deref)`, indices `[ACCESS]`
   - `cvec_matvec`: `src_comp=[-1, -1, -1, 1, 1]` -> `(dst_deref, input_deref, matrix_ptr, matrix_offset, matrix_stride)`, indices `[M, K, MATRIX_LAYOUT, TRANSPOSE, SRC_BASE_TYPE (input_interp), SRC_BASE_TYPE2 (matrix_interp), DEST_BASE_TYPE, ACCESS]`
   - `cvec_matvec_add`: `src_comp=[-1, -1, -1, 1, -1, 1, 1]` -> `(dst_deref, input_deref, matrix_ptr, matrix_offset, bias_ptr, bias_offset, matrix_stride)`, indices `[M, K, MATRIX_LAYOUT, TRANSPOSE, SRC_BASE_TYPE, SRC_BASE_TYPE2, DEST_BASE_TYPE, BIAS_BASE_TYPE, ACCESS]`
   - `cvec_outer_product_accumulate`: `src_comp=[-1, 1, -1, -1, 1]` -> `(matrix_ptr, matrix_offset, a_deref, b_deref, matrix_stride)`, indices `[MATRIX_LAYOUT, SRC_BASE_TYPE, ACCESS]` (requires `CooperativeVectorTrainingNV`; subgroup-cooperative outer product `W += sum_lanes(a * b^T)`).
   - `cvec_reduce_sum_accumulate`: `src_comp=[-1, 1, -1]` -> `(ptr, byte_offset, v_deref)`, indices `[ACCESS]` (requires `CooperativeVectorTrainingNV`; subgroup-cooperative bias gradient accumulation `b += sum_lanes(v)`).

#### Required Validation Rules (`src/compiler/nir/nir_validate.c`)
- Check `dst_deref` / `input_deref` / `a_deref` / `b_deref` / `v_deref` point to `glsl_type_is_array` of a scalar numeric type (`8/16/32`-bit int/float/bf16).
- For `cvec_matvec` / `cvec_matvec_add`: verify `glsl_get_length(dst_deref->type) == M`, `glsl_get_length(input_deref->type) == K`, `M >= 1`, `K >= 1` (and `<= maxCooperativeVectorComponents`).
- Verify `matrix_layout` is in `{ROW_MAJOR, COLUMN_MAJOR, INFERENCING_OPTIMAL, TRAINING_OPTIMAL}`.
- Verify `matrix_stride` is ignored for `INFERENCING_OPTIMAL` / `TRAINING_OPTIMAL` (pass `0` in `vtn` if omitted in SPIR-V) and valid for `ROW_MAJOR` / `COLUMN_MAJOR` (`stride >= (row_major ? (transpose ? M : K) : (transpose ? K : M)) * elem_bytes` when constant).
- Verify component interpretations match `VkCooperativeVectorPropertiesNV` rules (e.g., `float16`/`bfloat16`/`float32`/`int8`/`uint8` inputs & weights; `float16`/`bfloat16`/`float32`/`int32` accumulators; `transpose` disallowed or restricted on optimal layouts per spec).
- **Uniformity distinction:** Unlike `cmat_*`, `cvec_load`, `cvec_store`, `cvec_matvec`, and `cvec_matvec_add` do **NOT** require subgroup-uniform vector data or subgroup-uniform pointers/offsets! Only `cvec_outer_product_accumulate` and `cvec_reduce_sum_accumulate` require dynamically uniform `Pointer` and `Offset` across active subgroup invocations (and uniform `MemoryLayout`/`MatrixStride`).

---

### 2.3 Intel-Specific Lowering & Jay Compiler (`src/intel/compiler/` & `src/intel/compiler/jay/`)

#### Jay vs BRW Compiler Selection
- `intel_use_jay_for_stage(devinfo, stage)` (`src/intel/dev/intel_debug.c:333-353`) selects **Jay by default** for all stages when `devinfo->ver == 20 || devinfo->ver == 30` (Xe2 BMG/LNL and Xe3 PTL), unless `INTEL_DEBUG=no-jay` is set (falling back to `brw_compile_cs` in `src/intel/compiler/brw/brw_compile_cs.cpp:118`).
- In `src/intel/vulkan/anv_shader_compile.c:2532-2553`, `use_jay` invokes `anv_shader_compile_jay` (`line 2072`) -> `jay_compile` (`src/intel/compiler/jay/jay_from_nir.c:5256`).
- Note that `anv_shader_compile.c:1485-1528` currently runs `brw_nir_lower_cmat` **before** `jay_compile` / `brw_compile` so that both backends share one NIR cooperative-matrix lowering pass.

#### Jay Pipeline Mapping for Cooperative Vector & XMX `DPAS`
1. **NIR -> Jay IR (`src/intel/compiler/jay/jay_from_nir.c`, `jay_nir.c`):**
   - `jay_process_nir` (`jay_nir.c:660`) runs stage lowering, then `jay_select_simd` (`jay_nir.c:1092`) chooses candidate SIMD widths (`16 | 32` on Xe2/Xe3, since `devinfo->ver >= 20` excludes SIMD8 at line 1100).
   - `jay_compile` (`jay_from_nir.c:5323-5360`) iterates from `largest` (`32`) down to `smallest` (`16`), cloning NIR per width and calling `jay_compile_simd` (`line 4970`) -> `jay_process_nir_for_simd` (`jay_nir.c:1203`), stopping on the first width that does not spill and (on Xe3) fits `best_vrt_size <= 96` (`line 5320`).
   - `jay_emit_dpas` (`jay_from_nir.c:2222-2248`) translates `nir_intrinsic_dpas_intel` into `jay_DPAS(b, dst, src[0], src[1], src[2], sdepth, rcount, acc_type, src_type)` and sets `nj->s->info.wg.uses_systolic = true` (`line 2247`, which drives `CFE_STATE` / `PIPELINE_SELECT` `SystolicModeEnable` in `src/intel/vulkan/genX_cmd_compute.c:111` and `genX_cmd_buffer.c:5929`).
   - **Critical Finding #1 (Jay DPAS ExecSize & SIMD32 Mismatch):**
     - `jay_to_binary.c:762` hardcodes `gen->exec_size = jc->devinfo->ver >= 20 ? 16 : 8;` (always `16` on Xe2/Xe3).
     - `jay_validate.c:118-139` enforces `get_src_words()` for `JAY_OPCODE_DPAS`:
       - `dst` / `src0`: `rcount * (8 * reg_unit) * acc_size_B / (dispatch_width * 2)` 16-bit words (`rcount * 16 * 4 / (16 * 2) = 2 * rcount` words = `rcount` 32-bit GPRs at SIMD16; `rcount / 2` GPRs at SIMD32!).
       - `src1` (B matrix): `sdepth * grf_size / (dispatch_width * 2)` (`8 * 64 / 32 = 16` words = `8` 32-bit GPRs at SIMD16; `4` GPRs at SIMD32).
       - `src2` (A matrix): `rcount * sdepth * 4 / (dispatch_width * 2)` (`rcount * 32 / (dispatch_width * 2)` words: `4` GPRs at SIMD16 for `rcount=8`; `2` GPRs at SIMD32 for `rcount=8`).
     - `jay_simd_width.c:84-93` does **NOT** split `JAY_OPCODE_DPAS` when `dispatch_width == 32` (`operand_width` returns `32`).
     - Why? Because existing `cmat` (`VK_KHR_cooperative_matrix`) forces `SIMD32` (`anv_shader_compile.c:1029-1033`) and shares **one** `8x16` matrix across all 32 lanes (total `8` GRFs for `dst`, `8` GRFs for `src1`, `4` GRFs for `src2`).
     - For **Cooperative Vector** (per-lane vectors):
       - At **`SIMD16`** (`dispatch_width == 16`, native Xe2/Xe3 width): 16 lanes = 16 columns of `DPAS` (`exec_size = 16`). Every 32-bit `GPR` is `1` physical `64 B` GRF! Each lane `n in [0..15]` packs its own `K_tile` input elements into `8` `u32`s (`8` GRFs = `src1`), loads/receives the `8 x K_tile` weight tile into `4` GRFs (`src2`), and gets its own `8` output elements in `8` GRFs (`dst`). **Everything matches `jay_validate.c:118-139` and `jay_to_binary.c:762` with zero cross-lane shuffles.**
       - At **`SIMD32`** (`dispatch_width == 32`): 32 independent per-lane vectors require **two** `exec_size = 16` `DPAS` instructions (`lanes 0..15` and `lanes 16..31`, using `16` GRFs = `8` SIMD32 GPRs for `dst` and `src1`). Emitting raw `dpas_intel` directly at SIMD32 would violate `jay_validate.c:118-139` and only execute lanes `0..15`!
       - Also note **`rcount` parity at SIMD16** (`jay_validate.c:132`): `src2` is `rcount * 32` bytes. For `rcount = 1` (`32 B`), `src2` is `1` 16-bit word (`0.5` of a 32-bit GPR), whereas `jay_from_nir.c:358` allocates `32`-bit NIR defs in multiples of `2` 16-bit words (`JAY_SIZE_32`). Thus `rcount` should be **even** (`2, 4, 6, 8`, or always `8` with zero-padded unused rows) unless `jay_validate` / `jay_from_nir` adds sub-GPR `src2` packing.

   - **Critical Finding #2 (Hardware Type Coverage in Jay & `gen_validate.cpp`):**
     - `gen_validate.cpp:1963-1973` validates DPAS on `verx10 >= 200` (Xe2/Xe3) for:
       - `dst/src0 in {F, HF}`, `src1/src2 = HF` (`opsPerChan = 2`, `K_tile = 16`)
       - `dst/src0 in {F, BF}`, `src1/src2 = BF` (`opsPerChan = 2`, `K_tile = 16`)
       - `dst = D`, `src0 in {D, UD}`, `src1/src2 in {B, UB}` (`opsPerChan = 4`, `K_tile = 32`)
       - `dst = UD`, `src0 = UD`, `src1/src2 = UB` (`opsPerChan = 4`, `K_tile = 32`)
     - `jay_ir.h:502-530` (`enum jay_type`) and `jay_from_nir.c:322-341` (`jay_type_for_glsl_base_type`) support `U8, S8, U16, S16, U32, S32, U64, S64, F16, F32, F64, BF16`.
     - **Missing:** `HF8` (`E4M3FN`) and `BF8` (`E5M2`) exist in `gen_enums.h:44,50` and `gen_encoding.cpp:1127` (gated on `devinfo->has_fp8`, which is **`false`** on `bmg`, `lnl`, and `ptl` in `intel_device_info.c`), and do **NOT** exist in `enum jay_type` (`jay_ir.h:502`) or `gen_validate.cpp:1963`. Therefore, Xe2/Xe3 (`bmg`/`lnl`/`ptl`) cannot execute native `FP8` DPAS in `d3833b65`.
     - For `BF16`, `jay_nir_algebraic.py:169-172` (`jay_nir_lower_bfloat_math`) lowers `bfmul`/`bffma` to `bfmul_mixed_intel`/`bffma_mixed_intel` (`bf2f` mixed mode), and `jay_from_nir.c:2289-2298` converts `BF16 <-> non-F32` via `F32`.

   - **Critical Finding #3 (128-GRF vs 256-GRF Register Allocation & VRT):**
     - `jay_partition.c:440-444` calls `intel_vrt_register_file_size(devinfo, hash, MAX2(uniform_grfs + estimate_nonunif_grf, 96))` (`src/intel/compiler/brw/brw_compiler.h:982`). On Xe2/Xe3 (`intel_has_vrt` true), Jay starts at `96` or `128` GRFs and dynamically scales up to `256` GRFs (`align(..., 32)` up to 192, then `256`) before spilling to `MEM` via `jay_spill.c`.
     - `jay_register_allocate.c:881-883` sets `allow_split = false` for `JAY_OPCODE_DPAS`, requiring contiguous GRF ranges for `dst`, `src0`, `src1`, and `src2`.
     - `jay_from_nir.c:5320` prefers `vrt_size <= 96` (full EU thread occupancy = 8 threads/EU); `128` GRF drops to 6-8 threads/EU, `256` GRF drops to 4 threads/EU.
     - **Design consequence:** Tiling `cvec_matvec` in `M_tile = 8` outer blocks and `K_tile = 16` (or `32` for int8) inner K-loops keeps only `8` accumulator registers + `8` input tile registers + `4` weight tile registers live (`~20` GRFs + overhead < 96 GRFs), even for `K = 128, M = 128`!

   - **Critical Finding #4 (Jay SWSB & Binary Encoding):**
     - `jay_lower_scoreboard.c:19` uses `NUM_TOKENS = 32` (`max_sbids` = 32 on Xe2/Xe3) and `max_dependence()` (`line 510`: `11` for F/I, `15` for Long, `18` for Math, `2` for Scalar).
     - `jay_lower_scoreboard.c:614-631` handles unordered `DPAS`: because `DPAS` can only combine a `RegDist` on its inferred pipe (`GEN_PIPE_FLOAT` for F/HF/BF acc, `GEN_PIPE_INT` for D/UD acc per `jay_performance.c:302`) with an `SBID` (`gen_validate.cpp:1956-1961`), Jay emits an explicit `SYNC.nop` before `DPAS` whenever a source depends on a different pipe or multiple pipes.

2. **Legacy `brw` Path (`src/intel/compiler/brw/`):**
   - `brw_nir_opt_systolic_vectorize.c:847` only pattern-matches explicit `dot` chains on `load_ssbo_intel` (`line 124`), so it does not handle general `cvec` intrinsics or non-aligned/optimal layouts.
   - However, `brw_from_nir.cpp:4302` and `brw_to_binary.cpp` already handle `nir_intrinsic_dpas_intel`! So lowering `cvec_*` in a shared Intel NIR pass (`intel_nir_lower_cooperative_vector.c`) to `dpas_intel` + standard NIR ops gives **both** Jay (`default`) and BRW (`INTEL_DEBUG=no-jay`) support for free!

---

### 2.4 Recommended Lowering Architecture (and Why)

We evaluated three candidate lowering architectures:

| Option | Design | Pros | Cons / Verdict |
|---|---|---|---|
| **A. Pure Scalar NIR Loop** | Lower `cvec_matvec` in `nir_lower_cooperative_vector` directly to element-wise `fmad`/`dp4a` loops | Works at any SIMD width and any `M, K` | Leaves 8x-16x XMX `DPAS` throughput unused; fails `shader-db` / DPAS utilization goals. |
| **B. Jay-Only `JAY_OPCODE_CVEC_MATVEC` Pseudo-Op** | Add new Jay IR opcode and expand post-RA in `jay_lower_post_ra.c` | Fine control over Jay GRFs | Duplicates logic vs `brw`; hardcodes tile sizes after NIR DCE/LICM; cannot leverage NIR copy-prop/scalarize/CSE on address math & bias. |
| **C. Hybrid Intel NIR Lowering (`intel_nir_lower_cooperative_vector.c`) + Tiled `dpas_intel` + Scalar Fallback** *(Recommended)* | Lower `cvec_*` in NIR inside `jay_process_nir_for_simd` (when `simd_width` is known!) and `brw_postprocess_nir`: (1) `8 x K_tile` tiled `dpas_intel` for aligned/padded `SIMD16` tiles, (2) two-half `dpas_intel` or `SIMD16` preference for `cvec` shaders, (3) scalar FMA/`fdot2`/`dp4a` fallback for `FP32` weights, `M, K < 4`, or unaligned tails | **1.** Works cleanly in BOTH Jay (default) and BRW (`no-jay`). **2.** Zero cross-lane shuffles at `SIMD16` (`src1` = packed per-lane `x`, `dst` = per-lane `y`, `src2` = coalesced `ROW_MAJOR` or `INFERENCING_OPTIMAL` `W` loads). **3.** `M/K` tiling keeps GRF pressure `< 96` (full EU occupancy, zero spill). **4.** NIR LICM/CSE optimizes loop-invariant matrix base addresses and uniform weight loads automatically. | Requires either forcing `SIMD16` in `jay_select_simd` when `has_cooperative_vector` (unless `api_subgroup_size == 32` is forced by app) OR supporting a `per_lane_dpas` split in `jay_simd_width.c` for `SIMD32`. |

#### Concrete Details of Recommended Option C

1. **Subgroup Width Strategy (`jay_select_simd` + `anv_shader_compile.c`):**
   - Unlike `cmat` (`anv_shader_compile.c:1029` forces `SIMD32`), `cvec` is **naturally `SIMD16`** on Xe2/Xe3:
     - When `nir->info.has_cooperative_vector` and the app does not require `subgroup_size == 32`, prefer `SIMD16` (`undesirable_modes |= 32` in `jay_select_simd` at `jay_nir.c:1165`)! At `SIMD16`, `1 GPR == 1 GRF`, `16` lanes == `1` `DPAS(16)`, and every lane's packed vector aligns 1:1 with `DPAS` `src1` and `dst`.
     - **If `SIMD32` is forced** (via `VK_EXT_subgroup_size_control` requesting 32 or `INTEL_SIMD=cs32`): either split `x` / `y` into two 16-lane halves in NIR (`nir_read_handle_intel` / lane extract + 2x `dpas_intel` + `nir_gather_lanes_intel`, OR add `bool per_lane` flag on `JAY_OPCODE_DPAS` so `jay_simd_width.c` splits it cleanly with `simd_offs = 0, 1` while keeping `src2` uniform!). The latter (`per_lane` split or `jay_select_simd` preferring `SIMD16`) should be backed by a `jay/test/` unit test for both `SIMD16` and `SIMD32`.

2. **Weight Matrix `W` (`src2`) Mapping Without SLM or Shuffles (at `SIMD16`):**
   - For a `dpas.8x8 (16)` tile of size `8 x K_tile` (`K_tile = 16` for `fp16`/`bf16`, `32` for `int8`/`uint8`), `src2` occupies `4` GRFs (`256 B` = `4` SIMD16 `u32` GPRs).
   - Hardware `A` layout (`dpas.hf_f.lua:33`, `gen_validate.cpp:1939`): GRF `g` (`0..3`) holds row `2*g` in lanes `0..7` (bytes `0..31`) and row `2*g+1` in lanes `8..15` (bytes `32..63`).
   - Thus lane `l = nir_load_subgroup_invocation` computes `row_in_tile = 2*g + (l >> 3)` and `k_dword = (l & 7)`:
     - **`INFERENCING_OPTIMAL` / `TRAINING_OPTIMAL`:** `W` is already stored as contiguous `256 B` (`8 x K_tile`) tiles, so lane `l` reads `4` dwords at `tile_base + g * 64 + l * 4` (coalesced 64-byte cacheline load!).
     - **`ROW_MAJOR` (`Transpose=false`):** Lane `l` loads `1` dword (`2` `fp16`/`bf16` or `4` `int8`) at `base + (m0 + 2*g + (l>>3)) * stride + (k0 + (l&7)*pf) * elem_bytes`. Lanes `0..7` read 32 consecutive bytes of row `2g`, and lanes `8..15` read 32 consecutive bytes of row `2g+1`: **coalesced 32 B sector loads, zero shuffles!**
     - **`COLUMN_MAJOR` or `Transpose=true`:** If `Transpose == true` on `ROW_MAJOR` (equivalent to `COLUMN_MAJOR` on `Transpose=false`), `W` is contiguous along `M` (`8` rows) instead of `K` (`16` cols). Either load `4`/`8` scalar elements per lane (or `2` `u16`s + pack for `16-bit`) or load `16 x 8` uniformly across lanes and transpose in registers via `subgroupShuffle` (since `Matrix` pointer is almost always dynamically uniform; guard or scalarize if divergent).

3. **Input Vector `x` (`src1`) & Output Vector `y` (`dst`/`src0`) Mapping (at `SIMD16`):**
   - Lane `n` holds all `K` elements of `x` in its local `nir_variable` array (already promoted to SSA scalars by `nir_lower_vars_to_ssa`!).
   - For each `K` tile `k0`, pack `x[k0 .. k0 + K_tile - 1]` into `8` `u32`s (`nir_pack_32_2x16_split` for 16-bit, `nir_pack_32_4x8_split` for 8-bit) to form `src1` (`u32vec8`). Zero cross-lane shuffles!
   - Accumulator `C` (`src0`) starts at `0` (for `MatrixMulNV`), or loads `bias[m0..m0+7]` (for `MatrixMulAddNV`, converted to accumulator type if `bias` is `f16`/`bf16` and acc is `f32`, or directly if types match).
   - Output `dst` (`u32vec8` / `f32vec8`, or `u32vec4` unpacked to `f16vec8`/`bf16vec8` if `ResultType` is 16-bit) directly updates `y[m0..m0+7]` in SSA!

4. **Tail Handling & Non-Aligned Shapes (`M`, `K` not multiples of `8`/`16`/`32`):**
   - **`K` Tail (`K_rem = K % K_tile`):**
     - On the last `K` tile (`k0 + K_tile > K`), any lane/element index `k >= K` MUST NOT read out-of-bounds memory (avoids page faults and `NaN` propagation).
     - Predicated load: `k < K ? load(...) : 0` for `W`, and `0` in `x` packing for indices `>= K`. Because `0 * 0 == 0` in `fp16`/`bf16`/`int8`, feeding the zero-padded final `K` slice into `dpas.8x8` computes the exact partial sum with zero extra ALU loop overhead!
     - Exception: if `K < 4` (e.g., `K = 1, 2, 3`), emit direct scalar FMA (`nir_ffma`/`nir_bf2f`/`nir_imul`) instead of `DPAS`, avoiding 22-33 cycle `DPAS` latency (`jay_performance.c:66-68`) for 1-3 MACs.
   - **`M` Tail (`M_rem = M % 8`):**
     - Full `8`-row tiles use `dpas.8x8`.
     - If `M_rem > 0`:
       - When `M >= 4` (or `M_rem >= 3`), pad `W` rows `m >= M` to `0` (`m < M ? load(...) : 0`), run `dpas.8x(ceil_even(M_rem))` (recall `jay_validate.c:132` requires even `rcount` for 32-bit `src2` GPR alignment, or `rcount = 8`), and copy only `0 .. M_rem - 1` into `dst`.
       - When `M < 4` (e.g., `M = 1, 2` boundary shapes), emit scalar FMA / `f16dot2_fadd` / `bfdot2_fadd` / `dp4a` loop with `K` unrolled in 2/4-element chunks.
   - **`FP32` Weights/Inputs:** Xe2/Xe3 XMX `DPAS` does not support `F32 x F32 -> F32` (`gen_validate.cpp:1966-1973`). Whenever `InputInterpretation == FLOAT32` or `MatrixInterpretation == FLOAT32`, lower directly to tiled scalar `nir_ffma` (which Jay maps to `mad.f32` and `jay_assign_accumulators.c` accelerates with `acc0`!).

---

### 2.5 ANV Vulkan Driver (`src/intel/vulkan/`)

#### Feature, Property & Extension Plumbing
| Vulkan Symbol | Exact Mesa Location | Required Behavior |
|---|---|---|
| `VK_NV_cooperative_vector` extension | `src/intel/vulkan/anv_physical_device.c:320` (`get_device_extensions`), `anv_private.h:1616` | Add `bool has_cooperative_vector` (gated `false` by default until all offline gates pass, e.g. `ANV_EXPERIMENTAL_COOPVEC` env flag during Part 2 bringup). |
| `VkPhysicalDeviceCooperativeVectorFeaturesNV` | `anv_physical_device.c:615` (`get_features`), `src/vulkan/util/vk_physical_device_features_gen.py:62-63` | Set `.cooperativeVectorNV = pdevice->has_cooperative_vector`, `.cooperativeVectorTrainingNV = false` (enable only after training ops qualify). Note exact generated field names in `vk_features`: `cooperativeVectorNV`, `cooperativeVectorTrainingNV`. |
| `VkPhysicalDeviceCooperativeVectorPropertiesNV` | `anv_physical_device.c:1540` (`get_properties`), `src/vulkan/registry/vk.xml:11059-11067` | Set `.cooperativeVectorSupportedStages = VK_SHADER_STAGE_COMPUTE_BIT`, `.cooperativeVectorTrainingFloat16Accumulation = false`, `.cooperativeVectorTrainingFloat32Accumulation = false`, `.maxCooperativeVectorComponents = 128` (or `512`). |
| `vkGetPhysicalDeviceCooperativeVectorPropertiesNV` | `src/vulkan/registry/vk.xml:19338` (`anv_GetPhysicalDeviceCooperativeVectorPropertiesNV` in `anv_physical_device.c`) | Note exact spec entrypoint name (NO `Matrix` in the function name; alias of `vkGetPhysicalDeviceCooperativeVectorPropertiesEXT`). Enumerates supported `(inputType, inputInterpretation, matrixInterpretation, biasInterpretation, resultType, transpose)` tuples. |
| `vkConvertCooperativeVectorMatrixNV` | `src/vulkan/registry/vk.xml:19344` (`anv_ConvertCooperativeVectorMatrixNV` in `anv_device.c` or `anv_coopvec.c`) | Host-to-host CPU conversion (`VkDeviceOrHostAddressKHR` `.hostAddress`). Handles `pInfo->dstData.hostAddress == NULL` size-query mode (`*pInfo->pDstSize`), odd strides, and returns error/refusal on unsupported types/layouts. |
| `vkCmdConvertCooperativeVectorMatrixNV` | `src/vulkan/registry/vk.xml:19351` (`anv_CmdConvertCooperativeVectorMatrixNV` in `anv_cmd_buffer.c` / `genX_cmd_compute.c`) | Device-to-device (`VkDeviceAddress` `.deviceAddress`) batched conversion via a new ANV internal compute kernel (`ANV_INTERNAL_KERNEL_CONVERT_COOP_VEC_COMPUTE` in `anv_private.h:2528` + `anv_internal_kernels.c:103,516` + `anv_utrace.c:267` `anv_simple_shader` pattern), synchronized with `VK_PIPELINE_STAGE_2_CONVERT_COOPERATIVE_VECTOR_MATRIX_BIT_NV`. |

#### Supported Component Types & Matrix Layouts on Xe2/Xe3
1. **Supported Component Types (`VkComponentTypeKHR`):**
   - `VK_COMPONENT_TYPE_FLOAT16_KHR`: Input/Matrix/Bias/Result (HW `DPAS` `hf` -> `hf` or `f`; Xe2/Xe3 `ver >= 20`).
   - `VK_COMPONENT_TYPE_BFLOAT16_KHR`: Input/Matrix/Bias/Result (HW `DPAS` `bf` -> `bf` or `f`, gated on `devinfo->has_bfloat16 == true` [true on `bmg`, `lnl`, `ptl`]).
   - `VK_COMPONENT_TYPE_FLOAT32_KHR`: Bias/Result (HW `DPAS` `f` accumulator) and Input/Matrix (`mad.f32` scalar FMA fallback).
   - `VK_COMPONENT_TYPE_SINT8_KHR` / `VK_COMPONENT_TYPE_UINT8_KHR`: Input/Matrix (HW `DPAS` `b`/`ub` with `K_tile = 32`).
   - `VK_COMPONENT_TYPE_SINT32_KHR`: Bias/Result (HW `DPAS` `d` accumulator for `sint8`/`uint8` inputs).
   - **Unsupported / Refused:** `FLOAT64`, `SINT64`, `UINT64`, `SINT16`, `UINT16`, and **`FLOAT_E4M3_EXT` / `FLOAT_E5M2_EXT`** (on Xe2/Xe3 `bmg`/`lnl`/`ptl`, `devinfo->has_fp8 == false` and `enum jay_type` lacks 8-bit float types; must NOT be advertised in `vkGetPhysicalDeviceCooperativeVectorPropertiesNV`, and host/device matrix conversion must refuse them cleanly).
2. **Supported Matrix Layouts (`VkCooperativeVectorMatrixLayoutNV`):**
   - `ROW_MAJOR_NV` (0): `dstSize = numRows > 0 ? (numRows - 1) * stride + numColumns * elemBytes : 0` (stride >= `numColumns * elemBytes`).
   - `COLUMN_MAJOR_NV` (1): `dstSize = numColumns > 0 ? (numColumns - 1) * stride + numRows * elemBytes : 0` (stride >= `numRows * elemBytes`).
   - `INFERENCING_OPTIMAL_NV` (2): Blocked `(8 x K_tile)` DPAS A-tile format (`K_tile = 16` for 16-bit, `32` for 8-bit, `1` for 32-bit; `M_pad = align(numRows, 8)`, `K_pad = align(numColumns, K_tile)`; `dstSize = M_pad * K_pad * elemBytes`; stride ignored). Inside each `(8 x K_tile)` tile (`256 B`), rows `0..7` are stored sequentially (exact `DPAS` `src2` GRF order). `transpose = VK_TRUE` is disallowed on optimal layouts per Vulkan spec (`VK_ERROR_VALIDATION_FAILED` / not advertised).
   - `TRAINING_OPTIMAL_NV` (3): Same `(8 x K_tile)` blocked tile format for Phase 4 Part 2 layout round-trips (with `cooperativeVectorTrainingNV = false` until training opcodes are implemented, or advertising `TRAINING_OPTIMAL` conversion support alongside `INFERENCING_OPTIMAL`).

---

## 3. Existing Mesa `aarch64` & `iga64` Interop Quirks (Verified)

All three Phase 0 observations were re-verified at exact lines in `/Users/drakestapleton/workspace/mesa`:

1. **`SUPPORT_INTEL_INTEGRATED_GPUS` on `aarch64` (`meson.build:1930-1932`, `src/intel/vulkan/anv_physical_device.c:2708-2713`):**
   - `meson.build:1930-1932`: `if with_any_intel and ['x86', 'x86_64'].contains(host_machine.cpu_family())` defines `-DSUPPORT_INTEL_INTEGRATED_GPUS`.
   - On `aarch64` (DGX Spark), `SUPPORT_INTEL_INTEGRATED_GPUS` is **not defined**. At `anv_physical_device.c:2704-2714`, any memory type with `HOST_VISIBLE` and without `HOST_COHERENT` hits `#else return vk_errorf(device, VK_ERROR_INITIALIZATION_FAILED, ...)`!
   - Consequence: `INTEL_STUB_GPU_PLATFORM=bmg` (`has_local_mem = true` at `intel_device_info.c:1233`) initializes cleanly on `aarch64`, whereas `lnl` (`line 1238`) and `ptl` (`line 1271`, `has_local_mem = false`) fail device init unless tested offline with `INTEL_STUB_GPU_JSON` overriding `has_local_mem=true` (while `intel_stub_gpu` / `shader-db` compiler checks work directly for both `bmg` and `ptl`).
2. **`intel_dev_info.c` `getopt_long` Infinite Loop on `aarch64` (`src/intel/tools/intel_dev_info.c:196,207`):**
   - Line 196 declares `char c;` and line 207 loops `while ((c = getopt_long(argc, argv, "hap:", opts, &i)) != -1)`.
   - Because `char` is unsigned on `aarch64` (`0..255`), `-1` returned by `getopt_long` is truncated to `255`, so `255 != -1` is always true and `intel_dev_info` hangs forever. Changing `char c;` to `int c;` is a trivial upstreamable fix (note: keep strictly scoped if touched).
3. **`gen_encoding.cpp` Trailing Compacted `NOP` vs `iga64 -d` (`src/intel/compiler/gen/gen_encoding.cpp:2014-2020`):**
   - `gen_scan_raw_layout` (`line 2014-2019`) explicitly ignores a trailing 8-byte compacted `NOP` (`0x60000020 00000000`, `opcode=0x60, Cmpt=1`) emitted to align odd-length compacted programs to a 16-byte boundary.
   - Intel `iga64 -p=2 -d` and `-p=3 -d` (`v2.43.9`) reject that trailing 8-byte compacted NOP with `error decoding instruction (no compacted form)`. The offline extraction bridge in `omega-mv` must detect and strip any trailing 8-byte compacted NOP after `send.gtwy {EOT}` before calling `iga64 -d`, while recording the strip byte offset in the receipt.

---

## 4. Concrete Implementation & Verification Plan (Phase 4, Part 2)

### 4.1 Exact Files to Create / Modify in `/Users/drakestapleton/workspace/mesa`

| Layer | File | Change |
|---|---|---|
| **SPIR-V** | `src/compiler/spirv/spirv_to_nir.c` | Enable `.CooperativeVectorNV` (and `.CooperativeVectorTrainingNV` when ready) in `implemented_capabilities`; dispatch `SpvOpTypeCooperativeVectorNV` and `SpvOpCooperativeVector*NV`; handle cooperative vector in `OpComposite*`/`OpVector*`/`OpSelect`/`OpBitcast`. |
| **SPIR-V** | `src/compiler/spirv/vtn_private.h`, `vtn_alu.c`, `vtn_glsl450.c`, `vtn_variables.c`, `vtn_constants.c` | Add `vtn_base_type_cooperative_vector` (`glsl_array_type`), element-wise ALU/GLSL450/phi/constant support over `ssa->elems[]`. |
| **SPIR-V** | `src/compiler/spirv/vtn_cvec.c` + `src/compiler/spirv/meson.build` | Implement `vtn_handle_cooperative_vector_type` and `vtn_handle_cooperative_vector_instruction` (`Load`, `Store`, `MatrixMul`, `MatrixMulAdd`, and training stub/refusal or ops). |
| **NIR / Types** | `src/compiler/glsl_types.h`, `src/compiler/shader_info.h` | Extend `glsl_matrix_layout` (or add `glsl_cvec_matrix_layout`) for `INFERENCING_OPTIMAL`/`TRAINING_OPTIMAL`; add `bool has_cooperative_vector:1` to `shader_info`. |
| **NIR** | `src/compiler/nir/nir_intrinsics.py`, `src/compiler/nir/nir_validate.c` | Add `cvec_load`, `cvec_store`, `cvec_matvec`, `cvec_matvec_add` (and training intrinsics if enabled) + validation rules. |
| **Intel Lowering** | `src/intel/compiler/intel_nir_lower_cooperative_vector.c` + `src/intel/compiler/meson.build` + `intel_nir.h` | Shared NIR lowering pass: `M=8, K=16/32` tiled `dpas_intel` (at `SIMD16`, plus `SIMD32` split or `SIMD16` preference), coalesced `ROW_MAJOR`/`INFERENCING_OPTIMAL` weight loads, zero-padded OOB-safe tails, `FP32`/small-shape scalar fallback. |
| **Jay** | `src/intel/compiler/jay/jay_nir.c`, `jay_from_nir.c`, `jay_simd_width.c` (if SIMD32 split), `jay/test/test-cvec.cpp` | Invoke `intel_nir_lower_cooperative_vector` in `jay_process_nir_for_simd` (and `brw_postprocess_nir` for `no-jay` parity); prefer `SIMD16` for `has_cooperative_vector` unless forced; add Jay unit tests. |
| **ANV** | `src/intel/vulkan/anv_physical_device.c`, `anv_private.h`, `anv_device.c`, `anv_cmd_buffer.c`, `anv_internal_kernels.c`, `anv_internal_kernels.h`, `src/intel/shaders/util.cl` (or NIR builder), `src/intel/vulkan/meson.build` | Add `has_cooperative_vector` (gated `false` until all checks pass!), features, properties, `vkGetPhysicalDeviceCooperativeVectorPropertiesNV`, host `vkConvertCooperativeVectorMatrixNV`, and device `vkCmdConvertCooperativeVectorMatrixNV` internal compute kernel. |

### 4.2 Pure-Omega Reference & Offline Verification Suite (`omega-mv/gpu/intel/coopvec/`)

All first-party reference models, shape generators, and verification bridges in `omega-mv` will be written in pure seeded OM-2 (`.om` compiled by pinned `omc`), paired with minimal Vulkan/Fossilize replay harnesses targeting ANV:
1. `gpu/intel/coopvec/cvec_ref.om`: Pure-Omega exact scalar reference model for `fp16` (IEEE 754 binary16), `bf16`, `fp32`, `int8`/`uint8` -> `int32`, and matrix layout packing (`ROW_MAJOR`, `COLUMN_MAJOR`, `INFERENCING_OPTIMAL`, `TRAINING_OPTIMAL`).
2. `gpu/intel/coopvec/cvec_shapes.om`: Generates boundary (`M=1, K=1`, `M=7, K=15`), aligned (`8x16`, `16x16`, `32x32`, `64x64`, `128x128`), non-aligned tail (`K=12, 13, 17, 31, 33`, `M=9, 15, 19`), odd-stride, and transpose test cases, emitting SPIR-V / GLSL + expected outputs.
3. `gpu/intel/coopvec/cvec_vk_test.cpp` (external Vulkan API caller linking system Vulkan loader against `libvulkan_intel.so` + `libintel_noop_drm_shim.so`): Exercises `vkGetPhysicalDeviceCooperativeVectorPropertiesNV`, `vkConvertCooperativeVectorMatrixNV` (host round-trips, size queries, odd strides, unsupported-type refusals), `vkCmdConvertCooperativeVectorMatrixNV`, and compute pipeline creation / Fossilize replay on `INTEL_STUB_GPU_PLATFORM=bmg` and `ptl`.
4. `gpu/intel/coopvec/verify_jay_eu.om`: Bridges `INTEL_DEBUG=cs` / Fossilize raw EU extraction -> strips any `gen_encoding.cpp:2014` trailing compact NOP -> `iga64 -p=2 / -p=3 -d` -> Phase 2 `xe_verify` (`0` architectural hazards required).

### 4.3 Mandatory Extension-Gating Checklist (Keep `false` Until All Pass)

The `NV_cooperative_vector` flag in `anv_physical_device.c:320` remains `false` (and `cooperativeVectorNV` remains `false`) until ALL 7 offline gates pass:
1. Clean `meson compile` of `/Users/drakestapleton/workspace/mesa` (`aarch64` Spark + `jay` unit tests).
2. `vkGetPhysicalDeviceCooperativeVectorPropertiesNV` matches Xe2/Xe3 DPAS-supported tuples and refuses unsupported types (`fp8`, `fp64`, `int64`).
3. `vkConvertCooperativeVectorMatrixNV` (host) and `vkCmdConvertCooperativeVectorMatrixNV` (device) pass round-trip parity against `cvec_ref.om` across aligned, boundary, tail, and odd-stride matrices.
4. Jay compiler (`INTEL_STUB_GPU_PLATFORM=bmg` and `ptl`) emits valid `DPAS` for aligned/padded tiles and safe scalar fallback for tails/`fp32`, verified against `cvec_ref.om` semantics.
5. `shader-db` before/after comparison confirms zero unexpected regressions, bounded GRF usage (`<= 128` GRF / zero spill on standard `M,K <= 128` MLP shapes), and `DPAS` instruction utilization.
6. Every compiled Jay compute shader passes `iga64 -d` (`v2.43.9`, `-p=2` and `-p=3`) AND Phase 2 `xe_verify` (`rc=0`, `0` architectural hazards).
7. Vulkan compute pipeline / Fossilize replay passes under `libintel_noop_drm_shim.so` (physical silicon execution remains explicitly marked `BLOCKED_HARDWARE`).
