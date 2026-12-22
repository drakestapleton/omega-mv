<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# OMGS01: Canonical Unified `.omg` Strand Format (`v1`)

`OMGS01` is the single content-addressed binary strand container unifying Omega programs (`OMGC` V=256 AST), Tile IR kernels (`gpu/tile/`), model weight tensors (`NVFP4`, `PTQ1_0`, `W4`, `FP32`, `BF16`, `.sp2`), and RSI schedules.

## 1. Binary Layout (Little-Endian)

### 1.1 Header (64 bytes, offset `0..63`)

| Offset | Size | Type | Field | Description |
|---|---|---|---|---|
| `0` | `8` | `u8[8]` | `magic` | `"OMGS01\0\0"` (`4f 4d 47 53 30 31 00 00`) |
| `8` | `4` | `u32` | `version` | `1` |
| `12` | `4` | `u32` | `kind` | `1=PROGRAM`, `2=TILE_KERNEL`, `3=WEIGHT_TENSOR`, `4=MODEL_BUNDLE`, `5=RSI_SCHEDULE` |
| `16` | `4` | `u32` | `n_sections` | Number of 16-byte section table entries (`>= 1`) |
| `20` | `4` | `u32` | `payload_bytes` | Total byte length of all section payloads |
| `24` | `4` | `u32` | `crc32c` | Castagnoli CRC32C (`0x82f63b78`) over bytes `64 .. 64 + n_sections*16 + payload_bytes` |
| `28` | `4` | `u32` | `reserved` | Must be `0` |
| `32` | `32` | `u8[32]` | `semantic_id` | FIPS 180-4 SHA-256 over bytes `64 .. 64 + n_sections*16 + payload_bytes` |

Total canonical strand size = `64 + n_sections * 16 + payload_bytes`.

### 1.2 Section Table (`n_sections * 16` bytes, starting at offset `64`)

| Offset | Size | Type | Field | Description |
|---|---|---|---|---|
| `0` | `4` | `u32` | `sec_type` | `1=SEC_OMG_AST`, `2=SEC_TILE_IR`, `3=SEC_TENSOR_BLOB`, `4=SEC_PROOF_SEAL`, `5=SEC_FORGE_META`, `6=SEC_OM2_SOURCE` |
| `4` | `4` | `u32` | `codec` | `0=RAW`, `1=NVFP4`, `2=PTQ1_0`, `3=W4`, `4=FP32`, `5=BF16`, `6=SP2`, `7=FP8_E4M3`, `8=FP8_E5M2`, `9=OLLMCK03` |
| `8` | `4` | `u32` | `offset` | Byte offset relative to payload base (`64 + n_sections * 16`) |
| `12` | `4` | `u32` | `length` | Byte length of section payload |

### 1.3 Tensor Payload Framing (`SEC_TENSOR_BLOB`)

Each `SEC_TENSOR_BLOB` section begins with a 16-byte descriptor followed immediately by packed tensor bytes:

- `0..4`: `rows (u32)`
- `4..8`: `cols (u32)`
- `8..12`: `block_size (u32)` (e.g., `16` for `NVFP4`, `128` for `PTQ1_0`, `32` for `W4`)
- `12..16`: `flags (u32)`

### 1.4 Tile IR Payload Framing (`SEC_TILE_IR`)

`SEC_TILE_IR` stores canonical little-endian `u64` words:
- `0..8`: `op_id (u64)`
- `8..16`: `n_nodes (u64)`
- `16..24`: `req_smem (u64)`
- `24..32`: `req_l2kb (u64)`
- `32..40`: `req_subg (u64)`
- `40..48`: `req_mma (u64)`
- `48..56`: `req_cryst (u64)`
- Followed by `n_nodes * 9` `u64` words (`prim, stage, m, n, k, regs, smem, flags, dep`).

### 1.5 Native program source

The `omgc --native` profile uses `kind=1` (PROGRAM) and a single
`SEC_OM2_SOURCE` section (type 6, codec 0, offset 0, length equal to
`payload_bytes`). The payload contains the original OM-2 source bytes,
including the target directive when present. It has no extra framing or terminator.
`SEC_OMG_AST` remains reserved for the existing AST representation.
For native hosts the first line after any target directive must be exactly
`om2` or `om2 stack256 oom`, terminated by LF. The latter is the compiler
profile with a larger parser stack and a startup allocation failure handler.
The native reader checks the envelope, kind, exact section layout and
source header before compilation. Explicit target conflicts fail with 61.
The unified compiler accepts the same section through `omc` input detection
and `omgc --native`. An RV64 section begins with the literal bytes
`target rv64\nom2\n`, followed by at most 1 MiB of source. Its three
environments use one payload. The integrity check does not grant execution
authority. See [omgc](../../gpu/tile/OMGC.md) for command examples.

## 2. Fail-Closed Verification (`omgsVerify`)

`omgsVerify` returns `0` if and only if:
1. Total length `>= 64`, `magic == "OMGS01\0\0"`, `version == 1`, `kind in 1..5`, `n_sections >= 1`, `reserved == 0`.
2. Total length equals `64 + n_sections * 16 + payload_bytes`.
3. Every section satisfies `offset + length <= payload_bytes` without overflow.
4. `crc32c` matches Castagnoli CRC32C over bytes `64 .. total_len`.
5. `semantic_id` matches SHA-256 over bytes `64 .. total_len`.

Any failure (including any 1-bit tamper, truncation, or trailing garbage) returns exit/status code `61`.
