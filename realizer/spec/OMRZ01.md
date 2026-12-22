<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# `OMRZ01`: Omega Realizer Unified Strand Capsule (`V1`)

- **Magic:** `OMRZ01\0\0` (8 bytes, ASCII `4f 4d 52 5a 30 31 00 00`)
- **Endianness:** Little-endian for all integers.
- **Status:** Active (`omega-mv/realizer/`, zero collision verified against `MAGIC_REGISTRY.tsv`).
- **Role:** Single content-addressed medium uniting code, language strands, lowerer strands, laws, proofs, semantic witnesses, physical neuron bindings (`CXNEUR01`), and lineage (`parent_id` / `supersedes_id`). Envelopes existing canonical formats without inventing competing proofs or capsules.

## Binary Layout

### Fixed Header (256 bytes)

| Offset | Size | Field | Description |
|---:|---:|---|---|
| `0` | `8` | `magic` | Exact ASCII `"OMRZ01\0\0"` |
| `8` | `4` | `version` | `1` |
| `12` | `4` | `kind` | `1=PROGRAM`, `2=LANG`, `3=LOWERER`, `4=LAW`, `5=PROOF`, `6=NEURAL`, `7=MODEL`, `8=LESSON`, `9=WITNESS`, `10=SOURCE` |
| `16` | `4` | `flags` | Bit 0: requires `omc`; Bit 1: requires `inspector`; Bit 2: requires `physis`; Bit 3: requires `mind4d`; Bit 4: requires `evidentia` (default `0x1f`, all 5 mandatory) |
| `20` | `4` | `verdict_mask` | Gate pass mask (`0x1f` = all 5 `ADMIT` gates passed) |
| `24` | `32` | `strand_id` | SHA-256 of bytes `[56 .. total_len)` (canonical content address computed strictly over header tail `[56..256)` + all payload sections so header metadata and payload are bound immutably) |
| `56` | `32` | `parent_id` | Immutable `omega-immortal` parent `strand_id` (all-zero for root seed strand) |
| `88` | `32` | `supersedes_id` | Optional superseded `strand_id` (all-zero if none) |
| `120` | `32` | `semantic_id` | `OMUM01` / Astra Cortex semantic identity digest |
| `152` | `32` | `slab_merkle_root` | `OMEV02` proof slab Merkle root (must match `evidentia_kernel_v2` replay output) |
| `184` | `32` | `src_sha256` | SHA-256 of `om_source` section |
| `216` | `4` | `name_len` | Byte length of UTF-8 strand name |
| `220` | `4` | `src_len` | Byte length of `.om` / strand source payload |
| `224` | `4` | `omsc_len` | Byte length of `OMSC01` inspector capsule (`0` or `672`) |
| `228` | `4` | `physis_len` | Byte length of `physis` dimensional/barrier contract (`0` or fixed binary record) |
| `232` | `4` | `mind4d_len` | Byte length of `mind4d` positive + mutant replay fixture |
| `236` | `4` | `omev2_len` | Byte length of `.omev2` proof slab |
| `240` | `4` | `cxneur_len` | Byte length of optional `CXNEUR01` neuron binding payload |
| `244` | `4` | `witness_len` | Byte length of optional distinguishing witness text/TSV |
| `248` | `8` | `total_len` | Exact total capsule byte length (`256 + sum(all *_len)`) |

### Variable Sections (contiguous, in exact order)
1. `name` (`name_len` bytes)
2. `om_source` (`src_len` bytes)
3. `omsc01` (`omsc_len` bytes, Goldilocks `F_p` 672-byte `omega-inspector` capsule)
4. `physis_contract` (`physis_len` bytes):
   - `u32 magic` (`0x3148504f` `"OPH1"`)
   - `u32 op_kind` (`1=ADD_UNITS`, `2=BARRIER_CHECK`, `3=WITNESS_CHECK`)
   - `i32 u1[7]`, `i32 u2[7]` (7-base SI unit vectors: `L, M, T, I, Theta, N_mol, Info_bits`)
   - `u8 affine1`, `u8 affine2`, `u8 ext_val1`, `u8 ext_val2` (`KelvinAbs` affine guard + `Joule` vs `MicroUSD` barrier)
   - `i64 w4_passive`, `i64 w4_active`, `i64 limit_val`, `i64 cur_val`
5. `mind4d_fixture` (`mind4d_len` bytes):
   - `u32 magic` (`0x3244344d` `"M4D2"`)
   - `u32 flags` (`bit 0`: positive replay enabled, `bit 1`: negative-control mutant included)
   - `u32 pos_len`, `u32 mut_len`
   - `u8 expect_sha256[32]`
   - `pos_bytes[pos_len]`, `mut_bytes[mut_len]`
   - Contract: `SHA-256(pos_bytes) == expect_sha256` AND `SHA-256(mut_bytes) != expect_sha256` (fail closed if mutant matches or is missing when bit 1 is required).
6. `omev2_slab` (`omev2_len` bytes, verified directly by embedded `evidentia_kernel_v2`)
7. `cxneur01` (`cxneur_len` bytes, optional physical neuron binding)
8. `witness` (`witness_len` bytes, optional scope-contrast distinguishing witness)

## Refusal Codes
- `61`: Tamper / SHA-256 / magic / length mismatch
- `62`: Gate 1 (`omc`) compilation refusal (returns exact `omc` error code in diag)
- `63`: Gate 2 (`omega-inspector`) static hazard or `OMSC01` verification failure
- `64`: Gate 3 (`physis`) dimensional / affine / valuation / barrier / witness refusal
- `65`: Gate 4 (`mind4d`) replay mismatch or unrefuted negative-control mutant
- `66`: Gate 5 (`evidentia_kernel_v2`) `.omev2` verification / axiom / root mismatch
