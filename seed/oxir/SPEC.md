<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega X Specification (`OXIR v1` & `OMWT0002`)

Pure seeded-Omega (`OM-2`) binary hypergraph representation, physics type contract, contract-weakness auditor, and progressive multi-tier compressed tensor container.

> Canonical `omega-mv` copy imported from `omega-x/SPEC.md`. Hardware physics columns (`l0i_kb`, `l1i_kb`, `insn_b`, `max_cryst_b`, `max_barriers`) live in the unified 20-column `seed/ng/target/chips.tsv`.

---

## 1. `OXIR v1` (`omega.x.ir.v1`) Binary Wire Format

All multi-byte integers are little-endian. Unused/padding fields MUST be zero (`OX_ERR_NONCANONICAL = 60` on any mismatch or truncation).

### 1.1 File Header (`48` bytes at offset `0`)

| Offset | Size | Field | Meaning |
|---:|---:|---|---|
| `0` | `8` | `magic` | Exact ASCII `"OXIR01\0\0"` |
| `8` | `4` | `version` | Exact `1` |
| `12` | `16` | `domain` | Exact ASCII `"omega.x.ir.v1\0\0\0"` |
| `28` | `4` | `n_regions` | Number of region/function records (`>= 1`) |
| `32` | `4` | `n_nodes` | Total dataflow hypergraph nodes (`>= 1`) |
| `36` | `4` | `n_edges` | Total explicit dependency/token edges |
| `40` | `8` | `flags` | Bit `0`: canonical unordered form; bits `1..63` must be `0` |

### 1.2 Region / Function Physics Contract (`48` bytes per region)

| Offset | Size | Field | Meaning |
|---:|---:|---|---|
| `0` | `1` | `exec_tier` | `0=RESIDENT_SRAM`, `1=RESIDENT_L2`, `2=STREAM_TILE`, `3=STREAM_HOST_IO` |
| `1` | `1` | `spill_policy` | `0=EPILOGUE_ONLY`, `1=BOUNDED` |
| `2` | `1` | `has_router` | `1` if multi-wave bank has an $O(1)$/`O(log B)` router, else `0` |
| `3` | `1` | `contract_flags` | Bit `0`: `REV` bijective core; bits `1..7` must be `0` |
| `4` | `4` | `req_smem` | Declared fast scratchpad/SMEM bytes (`+ wave codebook + rANS LUT`) |
| `8` | `4` | `req_l2` | Declared L2-pinned working set bytes |
| `12` | `4` | `req_regs` | Peak live GPRs (`<= chips.ngpr`) |
| `16` | `4` | `req_code_bytes` | Crystallized `.text` bytes for this kernel (`<= chips.max_cryst_b`) |
| `20` | `4` | `req_hotset_bytes` | Total active hot crystallized `.text` (`<= 0.50 * chips.l1i_kb * 1024`) |
| `24` | `4` | `req_stages` | Async DMA ring slots (`0` for `@resident`; `<= max_barriers - 2` on GPU) |
| `28` | `4` | `wave_d` | Holographic wave bit width (`0`, `1024`, `2048`, `4096`, or `8192`) |
| `32` | `4` | `wave_k` | Facts per wave (checked against $\epsilon = 10^{-9}$ BSC capacity bound) |
| `36` | `4` | `wave_banks` | Orthogonal wave banks (`> 1` requires `has_router == 1`) |
| `40` | `4` | `spec_flags` | Contract-strength flags for `Contract-Weakness Mutant Auditor` |
| `44` | `4` | `node_count` | Number of nodes owned by this region |

### 1.3 Non-Coercible Memory Spaces (`0..5`)

| Space ID | Name | Allowed Regions |
|---:|---|---|
| `0` | `REG` / `FRAG` | All |
| `1` | `SCRATCH` | All (GPU SMEM / CPU `<= 0.75 * l1_kb` / stage ring target) |
| `2` | `CONST_LUT` | All (`read-only` only; writes refused with `41`) |
| `3` | `L2_PIN` | `@resident(L2)` & `@stream` (forbidden in `@resident(SRAM)`) |
| `4` | `DRAM` | Forbidden in `@resident`; `@stream(TILE)` via async DMA only |
| `5` | `OMWT_STREAM` | Forbidden in `@resident`; `@stream(TILE)` via `OP_DMA_FETCH_DECODE` only (`RO`) |

### 1.4 Node Record (`48` bytes per node)

| Offset | Size | Field | Meaning |
|---:|---:|---|---|
| `0` | `2` | `region_id` | Owning region index (`0 .. n_regions - 1`) |
| `2` | `1` | `opcode` | Operation code (see below) |
| `3` | `1` | `space` | Memory space ID (`0..5`) |
| `4` | `1` | `access` | `0=RO`, `1=RW` |
| `5` | `1` | `in_loop` | `1` if inside natural loop body, `0` if prologue/epilogue |
| `6` | `1` | `hop_depth` | Holographic unbind noise hop (`0` clean, `>= 1` noisy) |
| `7` | `1` | `origin` | Fact origin (`0=checked`, `>0` requires signed pass proof) |
| `8` | `4` | `slot_id` | Stage ring slot `0 .. req_stages - 1` or node domain slot |
| `12` | `4` | `bit_width` | Arbitrary bit width (`1..64`) |
| `16` | `32` | `aux_sha256` | Proof digest (`OXCERT1` for `OP_CHOICE`, pass sig for `OP_FACT`, or zero) |

**Opcodes:**
- Pure bijective/dataflow: `1=OP_CONST`, `2=OP_ADD`, `3=OP_SUB`, `4=OP_XOR`, `5=OP_ROTL`, `6=OP_FEISTEL`, `7=OP_RNS_COUPLE`
- Non-bijective (forbidden in `REV`): `10=OP_DIV`, `11=OP_RELU`, `12=OP_SHR`
- Direct memory: `20=OP_LOAD`, `21=OP_STORE`, `22=OP_SPACE_CAST`
- Linear async DMA stage-lease (`dtok`): `30=OP_DMA_ISSUE`, `31=OP_DMA_WAIT_RD`, `32=OP_DMA_RELEASE_RD`, `33=OP_DMA_COMMIT_WR`, `34=OP_DMA_WAIT_WR`, `35=OP_DMA_FETCH_DECODE`
- Holographic wave: `40=OP_WAVE_UNBIND`, `41=OP_WAVE_CLEANUP`
- Superposition & facts: `50=OP_CHOICE`, `51=OP_FACT`
- Inter-region call: `60=OP_CALL_TIER`

### 1.5 Edge Record (`16` bytes per edge)

`[u32 src_node][u32 dst_node][u8 edge_kind (0=data, 1=tok)][u8 pad0][u16 pad1][u32 slot_tag]`

### 1.6 Fail-Closed Refusal Exit Codes (`41..61`)

| Code | Constant | Refusal Condition |
|---:|---|---|
| `41` | `OX_ERR_SPACE_COERCE` | `OP_SPACE_CAST` or RW write to `CONST_LUT` / `OMWT_STREAM` |
| `42` | `OX_ERR_DRAM_IN_RESIDENT` | `OP_LOAD`/`OP_STORE` touching `DRAM`/`OMWT_STREAM` (or `L2_PIN` in `SRAM`) inside `@resident` |
| `43` | `OX_ERR_TIER_ESCAPE` | `@resident` calling a `@stream` or wider-tier callee |
| `44` | `OX_ERR_ICACHE_KERNEL` | `req_code_bytes > chips.max_cryst_b` |
| `45` | `OX_ERR_ICACHE_HOTSET` | `req_hotset_bytes > 0.50 * chips.l1i_kb * 1024` |
| `46` | `OX_ERR_RESIDENT_BUDGET` | `req_smem + wave_codebook + lut > cap` (`smem` or `0.75*l1d`), `req_l2 > 0.75*l2_kb*1024`, or `req_regs > ngpr` |
| `47` | `OX_ERR_RAW_DRAM_OP` | Raw `OP_LOAD`/`OP_STORE` on `DRAM`/`OMWT_STREAM` inside `@stream(TILE)` |
| `48` | `OX_ERR_RACE_INFLIGHT` | Accessing `SCRATCH` slot while `dtok` is `IN_FLIGHT_RD` or `IN_FLIGHT_WR` |
| `49` | `OX_ERR_STAGE_LEAK` | Loop-back / double-issue `dtok` state tuple mismatch |
| `50` | `OX_ERR_DANGLING_DMA` | Region exit while any `dtok` slot is non-`EMPTY` |
| `51` | `OX_ERR_BARRIER_CAP` | GPU `req_stages > chips.max_barriers - 2` (or missing barriers) |
| `52` | `OX_ERR_LOOP_SPILL` | `OP_DMA_COMMIT_WR` inside loop body when `spill_policy == EPILOGUE_ONLY` |
| `53` | `OX_ERR_WAVE_OVERCAPACITY` | Unsupported `wave_d` or `wave_k > max_k(wave_d, eps=1e-9)` |
| `54` | `OX_ERR_UNROUTED_BANK` | `wave_banks > 1` without router (`has_router == 0`) |
| `55` | `OX_ERR_UNCLEANED_HOP` | `OP_WAVE_UNBIND` with noisy `hop >= 1` input without `OP_WAVE_CLEANUP` |
| `56` | `OX_ERR_NON_BIJECTIVE_IN_REV` | Non-bijective op inside `REV` bijective region |
| `57` | `OX_ERR_UNCERTIFIED_CHOICE` | `OP_CHOICE` whose `aux_sha256` fails `OXCERT1\0` proof verification |
| `58` | `OX_ERR_FORGED_FACT` | `OP_FACT` with `origin > 0` without valid signed verifier digest |
| `59` | `OX_ERR_DATAFLOW_CYCLE` | Cycle in dataflow/token dependency graph |
| `60` | `OX_ERR_NONCANONICAL` | Invalid header, domain tag, non-zero reserved bits, truncation, or bad `chips.tsv` |
| `61` | `OX_ERR_SPEC_TOO_WEAK` | Contract-Weakness Mutant Auditor passed degenerate `ret 0` / `ret arg0` / no-trap mutant |

---

## 2. `OMWT0002` Progressive MSDF 32-Way Interleaved Container Format

Upgrades `OMWT0001` for GPU warp-parallel / CPU SIMD in-flight decompression and certified progressive plane pruning:

- **Coarse-to-Fine Plane Splitting (`PLANE4_ILV32`):**
  - Plane `3` (`b[3::4]`) + Plane `2` (`b[2::4]`): **Exact IEEE `BF16`** (`sign:1 + exp:8 + mant_hi:7`), giving worst-case element error `<= 2^-7 * |w| + min_normal` with zero quantization ambiguity.
  - Plane `1` (`b[1::4]`) + Plane `0` (`b[0::4]`): Exact additive lower mantissa refinement (`w_f32 == w_bf16 + delta_p10`).
- **32-Row Micro-Tiles & `K = 32` Interleaved 12-Bit rANS (`M = 4096`, `L = 1 << 23`):**
  - Matrix weights are partitioned into `32`-row micro-tiles (`1` micro-tile per plane fits inside `<= 16 KiB` SMEM).
  - Each micro-tile stores a shared `5 KiB` frequency/LUT table (`sym[4096]` + `freq[256]` + `cum[256]` when decoded; `<= 513 B` sparse/dense wire table) and **`32` independent rANS streams** (`lane = 0..31`, 4-byte `x_0` state + length each) so all `32` warp lanes decode in lockstep with zero cross-lane state dependencies.
- **Two-Pass Certified Progressive Pruning:**
  1. **Pass 1 (Coarse):** Stream & decode **ONLY Planes `[3,2]`** for all micro-tiles, compute coarse score `y_coarse[r]` and exact upward-safe error bound `delta[r] = 1.0001 * eps_max_p10[r] * ||x||_1`. Compute 8th-largest lower bound `cut = kth_largest(y_coarse - delta)`.
  2. **Prune:** Every micro-tile whose rows all satisfy `y_coarse[r] + delta[r] < cut` is mathematically proven outside Top-K; **skip Planes `[1,0]` completely**.
  3. **Pass 2 (Refine):** Seek via O(1) micro-tile offset directory to **surviving micro-tiles only**, decode Planes `[1,0]`, reconstruct exact `f32`, and emit **100% bit-exact Top-K indices & values**.
