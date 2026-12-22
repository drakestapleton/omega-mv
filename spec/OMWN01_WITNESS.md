<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# OMWN01 & OMWD01 Binary Specification: Unified OM-3 Witness Arithmetic (v1.3)

Status: `ACTIVE` (Registered in `aien-architecture-mv/registry/MAGIC_REGISTRY.tsv` commit `33b9ff964a25af47395a61e2154f2df8bb196b0b`)
Date: 2026-12-13
Owning Repository: `omega-mv`
License: `Apache-2.0 WITH LLVM-exception` (see `LICENSE` and `NOTICE`)

## What This Unlocks

Every OM-3 arithmetic engine across `omega-mv`, `omega-loom`, `cortex`, and `omega-immortal` can now exchange four-channel Witness values and algebraic law descriptors in one canonical binary wire format without silent truncation, observer conflation, or cross-repo exit-code drift. Any single-bit corruption in a Witness record or descriptor fails closed with exit code `61`.

---

## 1. Checksum Algorithm (FNV-1a 64-Bit)

Both `OMWN01` and `OMWD01` end with an 8-byte little-endian FNV-1a 64-bit checksum computed over all preceding bytes `[0 .. total_len - 8)`:

- Initial basis: `h = 0xcbf29ce484222325` (`14695981039346656037`)
- Prime: `P = 0x100000001b3` (`1099511628211`)
- Step for each byte `b` in `[0 .. total_len - 8)`:
  `h = ((h XOR uint64(b)) * P) mod 2^64`

All multi-byte integers in `OMWN01` and `OMWD01` are **little-endian**.

---

## 2. `OMWN01` Wire Layout (`OMWN01-WITNESS-V1`)

Magic: ASCII `"OMWN01"` (`0x4f, 0x4d, 0x57, 0x4e, 0x30, 0x31`)
Total size: `96 + payload_len` bytes (`96` bytes when `payload_len == 0`).

| Offset | Size | Type | Field | Normative Meaning |
|---:|---:|---|---|---|
| `0` | `6` | `[u8; 6]` | `magic` | Exact ASCII `"OMWN01"` |
| `6` | `1` | `u8` | `version` | Must be `1` |
| `7` | `1` | `u8` | `observer_mask` | 8-bit `ObserverMask` (Section 3) |
| `8` | `2` | `u16` | `algebra_id` | `0=W4_SCALAR`, `1=W6_EXTERIOR`, `2=SEDENION_WITNESS`, `3=WITNESS_RATIONAL`, `4=WITNESS_INTERVAL`, `5=RNS17_EXACT`, `6=CELL_GAUGE` |
| `10` | `2` | `u16` | `unit_code` | `0=DIMENSIONLESS`, `1=COUNT`, `2=TENTHS_INTERVAL`, `3=Q32_32`, `4=LOGIT_HIDDEN`, `5=LOGIT_CENTERED`, `6=FISHER_COORD` |
| `12` | `4` | `u32` | `flags` | `bit0=EXACT_3CH` (`r_trunc==0`), `bit1=SIGNED_NEG_SCALE`, `bit2=ENCLOSURE_CERTIFIED`, `bit3=HAS_DESCRIPTOR_PAYLOAD`, `bits4..31=0` |
| `16` | `8` | `u64` | `p` | Positive surviving channel $P \in \mathbb{N}$ |
| `24` | `8` | `u64` | `n` | Negative surviving channel $N \in \mathbb{N}$ |
| `32` | `8` | `u64` | `r_alg` | Algebraic rejection channel $R_{\text{alg}} \in \mathbb{N}$ |
| `40` | `8` | `u64` | `r_trunc` | Analytic uncertainty / truncation error mass $R_{\text{trunc}} \in \mathbb{N}$ |
| `48` | `8` | `u64` | `scale_num` | Rational scale numerator $s_{\text{num}} \ge 1$ |
| `56` | `8` | `u64` | `scale_den` | Rational scale denominator $s_{\text{den}} \ge 1$ (`0` invalid) |
| `64` | `8` | `u64` | `source_commit` | 64-bit provenance / `H_morphism` commitment |
| `72` | `8` | `u64` | `gauge_id` | Coordinate frame / `Gamma_gauge` ID (`0=CANONICAL`, `1=HIDDEN_BASIS`, `2=CENTERED_LOGIT`, `3=FISHER_BASIS`, `4=MOBIUS_LIFTED`) |
| `80` | `4` | `u32` | `payload_len` | Byte length of `payload` (`0` for standalone 96-byte record; `48` when carrying an embedded v1 `OMWD01` descriptor) |
| `84` | `4` | `u32` | `reserved` | Must be `0` in v1 |
| `88` | `payload_len` | `[u8]` | `payload` | Optional trailing payload (`OMWD01` descriptor when `flags & 8 != 0`) |
| `88 + payload_len` | `8` | `u64` | `fnv64_checksum` | FNV-1a 64-bit over bytes `[0 .. 88 + payload_len)` |

### Mandatory Fail-Closed Validation Rules (`rc=61` on any violation)
1. Byte length `>= 96` and `byte_len == 96 + payload_len`.
2. `magic == "OMWN01"` and `version == 1`.
3. `algebra_id <= 6`, `unit_code <= 6`, `reserved == 0`, `(flags & 0xfffffff0) == 0`.
4. `scale_num >= 1` and `scale_den >= 1`.
5. If `(flags & 1) != 0` (`EXACT_3CH`), then `r_trunc == 0`.
6. Computed FNV-1a 64-bit over `[0 .. 88 + payload_len)` equals stored `fnv64_checksum`.
7. If `(flags & 8) != 0` (`HAS_DESCRIPTOR_PAYLOAD`), then `payload_len >= 48` and `payload` MUST satisfy all `OMWD01` validation rules (Section 4).

---

## 3. 8-Bit `ObserverMask` Contract

| Bit | Mask | Name | Observed Quantity |
|---:|---|---|---|
| `0` | `0x01` | `OBS_NET` | $\mathrm{Net}(W) = P - N$ |
| `1` | `0x02` | `OBS_LIVE` | $\mathrm{Live}(W) = P + N$ |
| `2` | `0x04` | `OBS_TOTAL` | $\mathrm{Total}(W) = P + N + R_{\text{alg}} + R_{\text{trunc}}$ |
| `3` | `0x08` | `OBS_TENSION` | $\mathrm{Tension}(W) = \min(P, N)$ |
| `4` | `0x10` | `OBS_REJECTION` | Algebraic rejection $R_{\text{alg}}$ |
| `5` | `0x20` | `OBS_UNCERTAINTY` | Analytic uncertainty $R_{\text{trunc}}$ |
| `6` | `0x40` | `OBS_HISTORY` | Provenance / morphism commitment `source_commit` |
| `7` | `0x80` | `OBS_BOUNDS` | Certified enclosure bounds $[D - R_{\text{trunc}}, D + R_{\text{trunc}}]$ |

**Non-bypassable safety invariant:** Overflow checks, division-by-zero checks, RNS range certification, and `OMWN01`/`OMWD01` integrity verification are **never** maskable by `observer_mask`. Any transformation or sign-certification query that conflates $A=(1,0,2,0)$ with $B=(1,0,0,2)$ by dropping `OBS_REJECTION` (`0x10`), `OBS_UNCERTAINTY` (`0x20`), or `OBS_BOUNDS` (`0x80`) MUST refuse with `ERR_OBSERVER_MISMATCH` (`rc=76`).

---

## 4. `OMWD01` Typed Algebraic Law Descriptor (`OMWD01-DESC-V1`)

Magic: ASCII `"OMWD01"` (`0x4f, 0x4d, 0x57, 0x44, 0x30, 0x31`)
Total size: `48 + ext_len` bytes (`48` bytes when `ext_len == 0`).

| Offset | Size | Type | Field | Normative Meaning |
|---:|---:|---|---|---|
| `0` | `6` | `[u8; 6]` | `magic` | Exact ASCII `"OMWD01"` |
| `6` | `1` | `u8` | `version` | Must be `1` |
| `7` | `1` | `u8` | `rev_mode` | `REV_MODE`: `0=IRREVERSIBLE`, `1=LOG_REVERSIBLE`, `2=ALGEBRAICALLY_INVERTIBLE` |
| `8` | `2` | `u16` | `algebra_id` | Algebra type ID (`0..6`) |
| `10` | `2` | `u16` | `law_flags` | `bit0=ASSOC_MATH`, `bit1=ASSOC_REP`, `bit2=COMM`, `bit3=DIST`, `bit4=ENCLOSURE_PRESERVING`, `bit5=CANCELLATION_PRESERVING`, `bit6=OVERFLOW_CHECKED`, `bit7=ZERO_DIVISOR_FREE`, `bits8..15=0` |
| `12` | `1` | `u8` | `required_observer_mask` | Minimum `ObserverMask` required for sound rewrites |
| `13` | `1` | `u8` | `adapter_id` | `0=ADAPTER_OM3_NATIVE`, `1=ADAPTER_CORTEX_V1`, `2=ADAPTER_LOOM_V1` |
| `14` | `2` | `u16` | `ext_len` | Optional extension byte length (`0` in v1) |
| `16` | `8` | `u64` | `domain_max_p` | Representation cap on `P`/`N` (`511` for 32-bit packed `9/9/11/3`; `0` for `u64` checked) |
| `24` | `8` | `u64` | `domain_max_r` | Representation cap on `R_alg` (`2047` for 32-bit packed `9/9/11/3`; `0` for `u64` checked) |
| `32` | `8` | `u64` | `rns_modulus_hi` | High 64 bits of certified RNS modulus (`0x05d17d4aa6b2f448` for `RNS17_EXACT`, else `0`) |
| `40` | `ext_len` | `[u8]` | `ext_bytes` | Extension payload (empty when `ext_len == 0`) |
| `40 + ext_len` | `8` | `u64` | `fnv64_checksum` | FNV-1a 64-bit over bytes `[0 .. 40 + ext_len)` |

### Built-In `OMWD01` Law Table

| `algebra_id` | Name | `ASSOC_MATH` | `ASSOC_REP` | `COMM` | `DIST` | `ENCLOSURE_PRESERVING` | `REV_MODE` | `law_flags` hex |
|---:|---|---:|---:|---:|---:|---:|---:|---|
| `0` | `W4_SCALAR` | `1` | `1` | `1` | `1` | `1` | `1` | `0x00ff` |
| `1` | `W6_EXTERIOR` | `1` | `1` | `0` | `1` | `1` | `0` | `0x007b` |
| `2` | `SEDENION_WITNESS` | `0` | `0` | `0` | `1` | `1` | `0` | `0x0078` |
| `3` | `WITNESS_RATIONAL` | `1` | `1` | `1` | `1` | `1` | `2` | `0x00ff` |
| `4` | `WITNESS_INTERVAL` | `1` | `0` | `1` | `0` | `1` | `0` | `0x0075` |
| `5` | `RNS17_EXACT` | `1` | `1` | `1` | `1` | `1` | `1` | `0x00ff` |
| `6` | `CELL_GAUGE` | `1` | `1` | `0` | `0` | `1` | `1` | `0x0073` |

Note on `WITNESS_INTERVAL` (`algebra_id=4`): Doctrine v1.3 Check D proved outward rounding to tenths is **not** endpoint-associative (`(0.5*0.5)*2 = [0.4, 0.6] != [0.5, 0.5] = 0.5*(0.5*2)`), so `ASSOC_REP` MUST be `0` while `ASSOC_MATH=1` and `ENCLOSURE_PRESERVING=1`. Reassociating any descriptor with `ASSOC_REP=0` MUST fail closed with `ERR_ILLEGAL_REASSOC` (`rc=78`).

---

## 5. Packed 32-Bit Register Format (`9/9/11/3`)

Matches `omega-loom` W1 (`src/loom_witness_num.om`) and `cortex` (`6ebfaf8`):
- Bits `0..8` (`9` bits): `P` (`0..511`)
- Bits `9..17` (`9` bits): `N` (`0..511`)
- Bits `18..28` (`11` bits): `R_alg` (`0..2047`)
- Bits `29..31` (`3` bits): reserved (`0`; nonzero is invalid)
- Packing requires `R_trunc == 0`, `P <= 511`, `N <= 511`, `R_alg <= 2047`. Any violation fails closed with `ERR_WITNESS_OVERFLOW` (`75` under `ADAPTER_OM3_NATIVE` / `ADAPTER_CORTEX_V1`, `66` under `ADAPTER_LOOM_V1`).

---

## 6. Versioned Exit-Code Adapters

| Canonical Error | `ADAPTER_OM3_NATIVE` (`0`) | `ADAPTER_CORTEX_V1` (`1`) | `ADAPTER_LOOM_V1` (`2`) |
|---|---:|---:|---:|
| `ERR_OK` | `0` | `0` | `0` |
| `ERR_IO` | `11` | `11` | `11` |
| `ERR_TAMPER_OR_FORMAT` | `61` | `61` | `61` |
| `ERR_WITNESS_OVERFLOW` | `75` | `75` | `66` |
| `ERR_OBSERVER_MISMATCH` | `76` | `76` | `76` |
| `ERR_RNS_OR_RESOURCE_BOUND` | `77` | `77` | `77` |
| `ERR_ILLEGAL_REASSOC` | `78` | `78` | `78` |

---

## 7. Cross-Repo Canonical Parity Vector (`--emit-omwn` / `--verify-omwn`)

Both `omega-mv` (`seed/ng/om3/witness.om`) and `omega-loom` (`src/loom_witness_v13.om`) MUST accept `--emit-omwn <path>` and `--verify-omwn <path>` using this exact specification so files emitted by either binary verify cleanly (`rc=0`) in the other, and any 1-byte mutation fails with `rc=61`.

Recommended default emitted record for `--emit-omwn <path>` (`96` bytes, `payload_len=0`, or `144` bytes with embedded `48`-byte `OMWD01` when `flags & 8 != 0`):
- `magic="OMWN01"`, `version=1`, `observer_mask=0xff`
- `algebra_id=0` (`W4_SCALAR`), `unit_code=0` (`DIMENSIONLESS`), `flags=0x0c` (`ENCLOSURE_CERTIFIED | HAS_DESCRIPTOR_PAYLOAD`)
- `p=7`, `n=3`, `r_alg=2`, `r_trunc=5` (`Net=4`, `Live=10`, `ExactMass=12`, `Total=17`)
- `scale_num=1`, `scale_den=1`, `source_commit=0x4f4d574e30315631`, `gauge_id=0`
- `payload_len=48`, `reserved=0`, followed by `48`-byte `OMWD01` for `W4_SCALAR` (`rev_mode=1`, `law_flags=0x00ff`, `required_observer_mask=0x3f`, `adapter_id=0`, `ext_len=0`, `domain_max_p=0`, `domain_max_r=0`, `rns_modulus_hi=0`, plus its own FNV-1a 64-bit checksum), followed by outer 8-byte FNV-1a 64-bit checksum (total `144` bytes).
- Note: `--verify-omwn <path>` MUST accept ANY valid `OMWN01` record (both `payload_len=0` 96-byte records and `payload_len=48` 144-byte records with embedded `OMWD01` descriptor) across all `algebra_id` `0..6` and `adapter_id` `0..2`.
