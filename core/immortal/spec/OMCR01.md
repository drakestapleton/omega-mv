# OMCR01: Content-Addressed Crumb Ledger, om-kernel Proof Format, and Static-Arena Reflection Specification

## What This Unlocks

OMCR01 gives Immortal Omega a small, frozen, auditable mathematical trust boundary that fits in under 1,500 lines of Pure Seeded Omega (`OM-2`) with zero heap allocation and zero garbage collection. Instead of trusting a large language model, a floating-point accelerator, or an external compiler to claim a theorem or safety margin, every theorem, formal soundness link, reflection execution, mechanism artifact, and failed attempt is sealed into a fixed-header, SHA-256 content-addressed binary certificate (`.omb`) and chained into an immutable append-only crumb ledger (`.oml`).

Two hard safety rules anchor the protocol:

1. **Identity Is Not Soundness (Amendment #4):** A reflector bytecode SHA-256 hash proves only which bytes ran, never that those bytes are mathematically sound. `REFLECT_STATIC_VM` inside `om/om_kernel.om` MUST refuse every reflection step unless the verified crumb ledger ALSO contains an active, integrity-checked `SOUNDNESS_CERT` record linking that exact `reflector_sha256` to its formal `predicate_id`, packed predicate head `goal_term_id`, and static gas ceiling `vm_steps`.
2. **Failed Attempts Stay Visible:** Rejected proofs, tampered certificates, uncertified reflectors, and out-of-range arithmetic attempts are permanently appended as signed `REFUSAL_TUPLE` records (aligned with Bazinga `OMZA01` / `OMRC01` lineage), preventing silent retry amnesia.

---

## 1. Lineage and Pinning

- Compiler: Pure Seeded Omega (`OM-2`), pinned in [`PIN`](../PIN) (`OMC_SHA256=6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`).
- Cryptographic primitives: FIPS 180-4 SHA-256 (content addressing and causal chain linking) and RFC 2104 HMAC-SHA256 over a 32-byte signing key (record and refusal authentication), both executed strictly on static arenas.
- Bazinga lineage binding: Each `OMCR01` header carries a 32-byte `lineage_sha256` field binding the record to a pinned `omc` binary hash or a Bazinga `OMZA01` / `OMRC01` Ed25519 proof capsule.
- Endianness: All multi-byte integer fields (`u16`, `u32`, `u64`) are little-endian unsigned integers unless noted otherwise.

---

## 2. Binary Certificate Format (`OMCR01`, `.omb`)

Every `.omb` certificate consists of a fixed **288-byte header** immediately followed by **`payload_len` bytes** (`0 <= payload_len <= 65536`).

| Offset | Size (B) | Field | Type | Meaning |
|---:|---:|---|---|---|
| `0` | 6 | `magic` | bytes | Literal ASCII `"OMCR01"` (`4f 4d 43 52 30 31`) |
| `6` | 2 | `version` | `u16` | Protocol version, MUST equal `1` |
| `8` | 2 | `record_kind` | `u16` | `1=THEOREM_CERT`, `2=SOUNDNESS_CERT`, `3=REFLECT_CERT`, `4=MECHANISM_CERT`, `5=REFUSAL_TUPLE` |
| `10` | 2 | `flags` | `u16` | Bit flags (Section 2.1) |
| `12` | 4 | `payload_len` | `u32` | Exact payload byte length (`<= 65536`) |
| `16` | 8 | `seq_no` | `u64` | `0` for standalone `.omb`; strictly monotonic `1, 2, ...` inside a `.oml` ledger |
| `24` | 8 | `goal_term_id` | `u64` | Packed 64-bit HOL/MM0 term word (proven goal or predicate head) |
| `32` | 8 | `refusal_code` | `u64` | `0` for accepted records; non-zero refusal code (`1..12`) for `REFUSAL_TUPLE` |
| `40` | 8 | `vm_steps` | `u64` | Certified max VM steps (`SOUNDNESS_CERT`) or steps executed (`REFLECT_CERT`) |
| `48` | 8 | `predicate_id` | `u64` | Formal predicate semantics ID (e.g. `0x524e533137000001` for `RNS17_NEARTIE_MARGIN_EXACT`) |
| `56` | 8 | `arena_bytes_cap` | `u64` | Static arena ceiling in bytes (`8192` for VM memory) |
| `64` | 32 | `prev_chain_sha256` | bytes | Previous ledger record's `cert_sha256` (32 zero bytes for genesis or standalone `.omb`) |
| `96` | 32 | `reflector_sha256` | bytes | SHA-256 of reflector static-arena bytecode (zeros if N/A) |
| `128` | 32 | `soundness_cert_sha256` | bytes | `cert_sha256` of the verified `SOUNDNESS_CERT` ledger record (mandatory non-zero for `REFLECT_CERT`) |
| `160` | 32 | `lineage_sha256` | bytes | SHA-256 binding `PIN` `omc` or Bazinga `OMZA01`/`OMRC01` parent capsule |
| `192` | 32 | `payload_sha256` | bytes | `SHA-256(payload[0..payload_len])` |
| `224` | 32 | `record_sig` | bytes | `HMAC-SHA256(key, "OMCR01_SIG_V1" \|\| header[0..224])` |
| `256` | 32 | `cert_sha256` | bytes | Content address `SHA-256("OMCR01_SEAL_V1" \|\| header[0..256])` |
| `288` | `payload_len` | `payload` | bytes | Canonical payload bytes |

### 2.1 Flags Bitmask

| Bit | Hex | Name | Meaning |
|---:|---|---|---|
| 0 | `0x0001` | `FLAG_ZERO_HEAP_STATIC_ARENA` | Verified inside bounded static arenas with zero heap and zero GC |
| 1 | `0x0002` | `FLAG_RNS17_RANGE_CERTIFIED` | 17-prime RNS dynamic range dominance (`2 * B_worst < M_17`) certified |
| 2 | `0x0004` | `FLAG_IEEE_ERROR_ENCLOSED` | Exact IEEE-754 binary64 / BF16 rounding error enclosure certified |
| 3 | `0x0008` | `FLAG_SIGNED_REFUSAL` | Signed immutable `REFUSAL_TUPLE` record |
| 4 | `0x0010` | `FLAG_OMRC01_LINEAGE` | `lineage_sha256` bound to pinned `omc` or Bazinga `OMZA01`/`OMRC01` receipt |

### 2.2 Refusal Codes (`REFUSAL_TUPLE` and Exit Statuses)

| Code | Name | Condition |
|---:|---|---|
| `1` | `REFUSAL_BAD_MAGIC_OR_TAMPER` | Bad magic, bad version, truncated bytes, `payload_sha256`, `record_sig`, or `cert_sha256` mismatch |
| `2` | `REFUSAL_UNSOUND_PROOF_STEP` | Invalid logical rule precondition (Modus Ponens, Substitution, Congruence, Induction, invalid term ID) |
| `3` | `REFUSAL_MISSING_SOUNDNESS_CERT` | Amendment #4 violation: reflector hash has no verified `SOUNDNESS_CERT` in crumb ledger |
| `4` | `REFUSAL_REFLECTOR_HASH_MISMATCH` | Reflector bytecode SHA-256 does not match `SOUNDNESS_CERT.reflector_sha256` |
| `5` | `REFUSAL_VM_EXEC_FAIL_OR_GAS` | `REFLECT_STATIC_VM` halted with `r0 != 1`, bad opcode, divide-by-zero, OOB arena access, or gas overrun |
| `6` | `REFUSAL_RNS_RANGE_OVERFLOW` | `2 * B_worst >= M_17` (dynamic range does not strictly exceed worst-case dot-product magnitude) |
| `7` | `REFUSAL_IEEE_ENCLOSURE_BREACH` | Measured float error exceeds mathematical enclosure or unsafe near-tie claimed as float-sign-stable |
| `8` | `REFUSAL_ARENA_OVERFLOW` | Term table, theorem table, slot table, or payload exceeded static arena capacity |
| `9` | `REFUSAL_PREDICATE_MISMATCH` | `predicate_id` or packed `goal_term_id` predicate head does not match verified `SOUNDNESS_CERT` |
| `10` | `REFUSAL_CHAIN_LINK_BROKEN` | Ledger `seq_no` non-monotonic or `prev_chain_sha256 != prev.cert_sha256` |

---

## 3. Append-Only Crumb Ledger Format (`.oml`)

A crumb ledger file (`.oml`) is a sequential concatenation of zero or more `OMCR01` records:

1. Record 1 MUST have `seq_no == 1` and `prev_chain_sha256 == 0^32`.
2. Record `k > 1` MUST have `seq_no == k` and `prev_chain_sha256 == record[k-1].cert_sha256`.
3. Every record MUST pass `payload_sha256`, `record_sig` (under the ledger signing key), and `cert_sha256` verification.
4. Every `REFLECT_CERT` (`record_kind == 3`) MUST reference a `soundness_cert_sha256` belonging to an earlier verified `SOUNDNESS_CERT` (`record_kind == 2`) in the same ledger whose `reflector_sha256` and `predicate_id` match identically.
5. Any 1-bit flip anywhere in any header, signature, seal, or payload MUST fail closed during both `crumb_ledger verify` and `om_kernel` ledger ingestion.

---

## 4. `om_kernel` Packed 64-Bit Logical Core and `OMPF01` Proof Script

### 4.1 64-Bit Packed Term Layout (`u64`)

Every logical term is interned in a static open-addressed hash-consing table (`4,096` terms, `8,192` hash buckets, zero heap) as one 64-bit word:

- Bits `63..60` (4 bits): `tag` (`0=VAR`, `1=CONST`, `2=IMP`, `3=EQ`, `4=APP`, `5=ZERO`, `6=SUCC`, `7=PRED`, `8=FORALL_NAT`)
- Bits `59..52` (8 bits): `aux` (sort or operator tag `0..255`)
- Bits `51..26` (26 bits): `arg0` (canonical child `term_id` or immediate 26-bit value)
- Bits `25..0` (26 bits): `arg1` (canonical child `term_id` or immediate 26-bit value)

Syntactic equality of arbitrarily deep DAG terms is a single `u64` equality check (`eq id1 id2`) guaranteed by maximal sharing.

### 4.2 Binary Proof Script (`OMPF01`, `.omp`)

- **32-byte header:** `magic="OMPF01"` (6 B), `version=1` (`u16`), `n_steps` (`u32`, `<= 2048`), `blob_len` (`u32`, `<= 16384`), `goal_thm_idx` (`u64`, `0` means last proven theorem), `flags` (`u64`).
- **`n_steps` fixed 40-byte instructions:** five little-endian `u64` words `(op, a0, a1, a2, a3)`:
  - `1 = OP_MK_TERM`: intern packed term into hash-consed arena and bind to next slot `1..2048`.
  - `2 = OP_AXIOM_K`: `A -> (B -> A)`.
  - `3 = OP_AXIOM_S`: `(A -> (B -> C)) -> ((A -> B) -> (A -> C))`.
  - `4 = OP_MODUS_PONENS`: from `A -> B` and `A`, derive `B`.
  - `5 = OP_SUBST`: capture-avoiding iterative explicit substitution `thm[var := repl]`.
  - `6 = OP_EQ_REFL`: `t = t`.
  - `7 = OP_EQ_SYM`: from `a = b`, derive `b = a`.
  - `8 = OP_EQ_TRANS`: from `a = b` and `b = c`, derive `a = c`.
  - `9 = OP_EQ_CONG`: equality congruence for `SUCC` (`kind=0`), `APP` (`kind=1`), `IMP` (`kind=2`), and `EQ` (`kind=3`).
  - `10 = OP_NAT_IND`: bounded structural induction over Peano naturals (`bound_n == 0` derives `FORALL_NAT(v, body)`; `1 <= bound_n <= 1024` derives `body[v := S^{bound_n}(0)]`) after checking both base case `body[v := 0]` and inductive step `body -> body[v := S(v)]`.
  - `11 = OP_REFLECT_STATIC_VM`: verifies `SOUNDNESS_CERT` in the loaded crumb ledger matching `(SHA-256(bytecode), predicate_id, pred_head)`, runs the static-arena bytecode VM with `gas <= SOUNDNESS_CERT.vm_steps`, and derives `pred_term` iff the VM halts cleanly with `r0 == 1`.
- **Trailing `blob` (`blob_len` bytes):** raw bytecode and `u64` witness words sliced by `OP_REFLECT_STATIC_VM`.

### 4.3 `REFLECT_STATIC_VM` Bytecode ISA

Fixed 8-byte instructions (`op:u8`, `dst:u8`, `s1:u8`, `s2:u8`, `imm32:u32`), 16 64-bit registers (`r0..r15`), 1,024 64-bit static arena words (`vm_mem[0..1023]`, 8 KiB), max `65,536` steps per invocation:

| Opcode | Mnemonic | Semantics |
|---:|---|---|
| `0x00` | `HALT` | Terminate cleanly; reflection passes iff `r0 == 1` |
| `0x01` | `MOVI` | `r[dst] = imm32` |
| `0x02` | `ADD` | `r[dst] = r[s1] + r[s2]` (mod `2^64`) |
| `0x03` | `SUB` | `r[dst] = r[s1] - r[s2]` (mod `2^64`) |
| `0x04` | `MUL` | `r[dst] = r[s1] * r[s2]` (mod `2^64`) |
| `0x05` | `REM` | `r[dst] = r[s1] % r[s2]` (refuse if `r[s2] == 0`) |
| `0x06` | `DIV` | `r[dst] = r[s1] / r[s2]` (refuse if `r[s2] == 0`) |
| `0x07` | `XOR` | `r[dst] = r[s1] ^ r[s2]` |
| `0x08` | `AND` | `r[dst] = r[s1] & r[s2]` |
| `0x09` | `SHL` | `r[dst] = r[s1] << imm32` (refuse if `imm32 >= 64`) |
| `0x0A` | `SHR` | `r[dst] = r[s1] >> imm32` (refuse if `imm32 >= 64`) |
| `0x0B` | `CMPLT` | `r[dst] = (r[s1] < r[s2]) ? 1 : 0` |
| `0x0C` | `CMPEQ` | `r[dst] = (r[s1] == r[s2]) ? 1 : 0` |
| `0x0D` | `LOAD` | `idx = r[s1] + imm32`; refuse if `idx >= 1024`; `r[dst] = vm_mem[idx]` |
| `0x0E` | `STORE` | `idx = r[s1] + imm32`; refuse if `idx >= 1024`; `vm_mem[idx] = r[s2]` |
| `0x0F` | `JNZ` | If `r[s1] != 0`, set `pc = imm32` (refuse if `>= n_insns`) |
| `0x10` | `JZ` | If `r[s1] == 0`, set `pc = imm32` (refuse if `>= n_insns`) |
| `0x11` | `ADDI` | `r[dst] = r[s1] + imm32` |
| `0x12` | `CMPGE` | `r[dst] = (r[s1] >= r[s2]) ? 1 : 0` |

---

## 5. 17-Prime RNS Near-Tie Margin Reflector (`RNS17_NEARTIE_MARGIN_EXACT`)

Aligned with Omega Principia Paper #300 (`FP64_17P`), `om/rns17_reflect.om` uses the 17 Eisenstein-splitting primes (`p <= 241`, `p == 1 mod 3`, `gcd(p, 147) == 1`):

`P_17 = {241, 229, 223, 211, 199, 193, 181, 163, 157, 151, 139, 127, 109, 103, 97, 79, 73}`

- Exact 128-bit product:
  `M_17 = 7,733,871,238,033,694,865,888,826,928,552,006,131`
  `     = 0x05d17d4aa6b2f448_0b644b272ec8d1f3 > 2^122.5 > 2^122`.
- Signed symmetric half-range: `floor((M_17 - 1) / 2) = 0x02e8bea553597a24_05b22593976468f9`.
- Formal predicate identifier: `PRED_RNS17_MARGIN = 0x524e533137000001` (`pred_lo = 0x170001`).
- Witness memory layout (`vm_mem[0..30]`, 31 `u64` words):
  - `0`: word count (`31`)
  - `1..17`: residues `r_0 .. r_16` modulo `P_17[0..16]`
  - `18..19`: `(B_hi, B_lo)` worst-case accumulated dot-product magnitude bound `B_worst`
  - `20..22`: `(C_sg, C_hi, C_lo)` exact 128-bit signed margin `Delta_exact` reconstructed via Garner CRT
  - `23..24`: `(E_f64_hi, E_f64_lo)` conservative IEEE-754 `binary64` forward rounding error enclosure `E_f64 >= ceil(2 * N * S_abs / 2^53) + 1`
  - `25..26`: `(E_bf16_hi, E_bf16_lo)` conservative `BF16` forward rounding error enclosure `E_bf16 >= ceil((2*K + 2) * S_abs / 2^7) + 1`
  - `27..28`: `(D_f64_hi, D_f64_lo)` measured discrepancy `|hat_Delta_f64 - Delta_exact|`
  - `29`: `k_len` dot-product length `K >= 1`
  - `30`: `mode` (`1 = STRICT_SAFE_MARGIN` requiring `|Delta_exact| > E_f64` and `D_f64 <= E_f64`; `2 = NEAR_TIE_RNS_OVERRIDE` requiring `D_f64 <= E_f64` and exact nonzero RNS margin `|Delta_exact| >= 1`)
- The static-arena VM reflector bytecode independently recomputes `M_17` from the 17 primes, enforces `M_17 > 2^122`, enforces `2 * B_worst < M_17` (zero wraparound), enforces `|Delta_exact| <= B_worst`, checks all 17 prime congruences `Delta_exact mod p_i == r_i`, and checks the exact IEEE-754 `binary64` / `BF16` error enclosure before halting with `r0 = 1`.
