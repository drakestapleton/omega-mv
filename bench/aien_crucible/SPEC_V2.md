<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# AIEN Crucible v2.0 Specification

The **AIEN Crucible v2.0** is the unified systems, compiler, runtime, and GPU/serving benchmark replacing v1.0. One specification, one CLI contract, one scoreboard: 14 mandatory bit-exact CPU modules (`M01..M14`) plus 2 optional DGX Spark GB10 GPU/serving modules (`M15..M16`, enabled via `--with-gpu`), scored separately in `pure` and `stdlib` modes across 3 deterministic scale profiles (`quick`, `standard`, `stress`).

Three independent implementers (Pure Seeded Omega, C++20 Clang, Rust LLVM) implementing directly from this document must produce bit-for-bit identical canonical `hash` outputs on the first pass for every module `M01..M14` and every `--seed <hex>`.

> **v1.0 backward compatibility:** Module `M01` is byte-for-byte identical to AIEN Crucible v1.0 ([`SPEC.md`](SPEC.md)). Existing golden vectors under `bench/aien_crucible/expect/{4096,65536,262144}.txt` remain unchanged and verify `M01` at `SEED = 0x4149454E43525543`.

---

## 1. Core Design, Modes & Anti-Gaming Rules

### 1.1 Dual Mode Contract (`--mode pure|stdlib`)

Every language/compiler entry may submit results in one or both modes. Scores are NEVER mixed across modes.

| Mode | Allowed Primitives | Forbidden |
|---|---|---|
| `pure` | Language built-ins + minimal OS/runtime primitives ONLY for heap allocation, OS threads, hardware atomics, sockets/pipes, file open/read/write/rename/fsync/stat, monotonic clock, and argv/stdout/stderr. | Zero algorithmic stdlib helpers (no stdlib JSON, hash map, B-tree, sort, compression, crypto, regex, BigInt, SQL, FFT, SHA-256, or CRC32C). Zero third-party packages. Standalone Pure Omega/FFI shims or SIMD-intrinsic crates. |
| `stdlib` | Everything in `pure` PLUS built-in language standard library packages shipped with the toolchain (e.g., `JSON.parse`, `std::collections`, `zlib`/`flate`, `crypto`, `regex`, `BigInt`, `async` runtime). | Zero third-party external packages. Zero foreign C/assembly/FFI shims outside the language's own standard distribution. |

**Cross-mode canonical hash parity:** For `M01`, `M03`, `M04`, `M06`, `M07`, `M08`, `M10`, `M11`, `M12`, `M13`, and `M14`, `pure` and `stdlib` produce identical bit-exact canonical hashes directly. For `M02`, `M05`, and `M09`, `stdlib` mode hashes the **logical decoded/round-trip state** (not raw compressed bitstream bytes or internal AST/NFA layout) plus mandatory adversarial rejections and ratio/time floors, so native stdlibs compete fairly while leaky or cheating stdlibs are disqualified.

### 1.2 Scale Profiles (`--profile quick|standard|stress`)

| Module | Name | `quick` (CI / ~1-3s AOT total) | `standard` (Benchmark Default) | `stress` (Heavy) |
|---|---|---|---|---|
| `M01` | Bit-Level Core (v1.0) | `n_frames=4096` (1 MiB) | `n_frames=262144` (64 MiB) | `n_frames=4194304` (1 GiB) |
| `M02` | UTF-8, JSON & HTTP Parser | `n_docs=256`, `n_http=256` | `n_docs=4096`, `n_http=4096` | `n_docs=65536`, `n_http=65536` |
| `M03` | HashMap, B-Tree & LRU Cache | `n_ops=16384`, `lru_cap=256` | `n_ops=262144`, `lru_cap=4096` | `n_ops=4194304`, `lru_cap=65536` |
| `M04` | IEEE-754 DSP / Q-GEMV + RMSNorm | `m=64, k=256, iters=8` | `m=256, k=1024, iters=16` | `m=1024, k=4096, iters=16` |
| `M05` | Compression (LZ77 + CRC32C) | `src_bytes=65536` (64 KiB) | `src_bytes=1048576` (1 MiB) | `src_bytes=16777216` (16 MiB) |
| `M06` | ChaCha20-Poly1305 AEAD | `n_msgs=256, msg_len=256` | `n_msgs=4096, msg_len=1024` | `n_msgs=32768, msg_len=4096` |
| `M07` | Work-Stealing & Atomics | `n_tasks=16384, bins=1024` | `n_tasks=262144, bins=1024` | `n_tasks=4194304, bins=1024` |
| `M08` | Fragmented OS & Loopback I/O | `stream_bytes=65536, fsync=off` | `stream_bytes=1048576, fsync=on` | `stream_bytes=16777216, fsync=on` |
| `M09` | Regex & ReDoS Guard | `redos_n=24, n_lines=256` | `redos_n=32, n_lines=4096` | `redos_n=64, n_lines=32768` |
| `M10` | BigInt & 256-Bit PowMod | `n_ops=64` | `n_ops=512` | `n_ops=4096` |
| `M11` | Mini SQL Engine | `n_cust=256, n_ord=4096` | `n_cust=4096, n_ord=131072` | `n_cust=32768, n_ord=1048576` |
| `M12` | Cooperative Async Event Loop | `n_tasks=4096, n_ch=32` | `n_tasks=32768, n_ch=128` | `n_tasks=100000, n_ch=512` |
| `M13` | Mini Compiler Pass | `n_prog=128, n_neg=64` | `n_prog=2048, n_neg=128` | `n_prog=16384, n_neg=256` |
| `M14` | Matrix Multiply & 1D FFT | `mat=64, fft=1024` | `mat=256, fft=16384` | `mat=512, fft=131072` |
| `M15` | GPU Kernel Tier (`--with-gpu`) | `tiles=256, seq=2048` | `tiles=4096, seq=2048,8192` | `tiles=16384, seq=2048,8192` |
| `M16` | Serving Tier (`--with-gpu`) | `prose/code, B=1` | Full matrix + `B=4,8` | Extended repeats + `B=4,8` |

`quick` is intended for CI and `seed/omc/verify-compiler.sh` (completing all 14 modules in roughly 1 to 3 seconds for native AOT compilers). `standard` is the default benchmark profile logged to `HISTORY_V2.tsv`.

### 1.3 Anti-Gaming & Runtime Seed Rule

- **Golden seed:** `SEED = 0x4149454E43525543` (ASCII `"AIENCRUC"`), used for CI, golden vector files, and `HISTORY_V2.tsv`.
- **Anti-hardcode runtime seed:** Every binary MUST accept `--seed <16-hex-or-decimal>` at runtime. The harness injects a fresh cryptographically random 64-bit nonce seed during anti-gaming checks and verifies output equality against the reference binary run with the exact same `--seed`. Any hardcoded table or seed mismatch emits **`DISQUALIFIED_CHEAT`**.
- **Compiler flag hygiene:** Entries MUST NOT pass `-ffast-math`, `-Ofast`, `-ffp-contract=fast`, `-funsafe-math-optimizations`, or platform FTZ/DAZ switches. C/C++ entries MUST pass `-ffp-contract=off`. Optimization flags for integer/general code (`-O2`, `-O3`, `-O`, `--release`) are allowed and recorded verbatim in the receipt `flags` field.
- **No silent UB:** Entries must catch injected faults explicitly (`M01` Stage 2 wrap, `M02` bad UTF-8, `M06` tampered MAC, `M13` bad types). Silent overflow, silent truncation, or swallowed errors trigger immediate disqualification.

---

## 2. Common Primitives & Canonical Serialization

Every module `M01..M14` uses the exact primitives defined below. All multi-byte integers in canonical hash buffers are **little-endian (LE)** unless explicitly stated as big-endian (BE) (such as inside FIPS 180-4 SHA-256 internals).

### 2.1 SplitMix64 PRNG

Given mutable state `s` (`u64`):

```text
function sm64_mix(x: u64) -> u64:
    z = x
    z = ((z ^ (z >> 30)) * 0xBF58476D1CE4E5B9) mod 2^64
    z = ((z ^ (z >> 27)) * 0x94D049BB133111EB) mod 2^64
    return z ^ (z >> 31)

function sm64_next(inout s: u64) -> u64:
    s = (s + 0x9E3779B97F4A7C15) mod 2^64
    return sm64_mix(s)
```

All shifts `>>` are unsigned logical right shifts. All `+` and `*` are wrapping modulo `2^64`.

### 2.2 Per-Module Seed Derivation

Let `SEED` be the 64-bit runtime seed (`0x4149454E43525543` by default):

- **`M01`:** `s_M01 = SEED` (identical to Crucible v1.0).
- **`M02..M14` (where `id` is integer `2..14`):**
  `s_M<id> = sm64_mix(SEED ^ ((u64(id) * 0x9E3779B97F4A7C15) mod 2^64))`

If a module needs multiple independent substreams (`sub = 0, 1, 2, ...`), derive:
`s_sub = sm64_mix(s_M<id> ^ ((u64(sub) * 0xD2B74407B1CE6E93) mod 2^64))`

### 2.3 Canonical Primitives for Hashing

- **`SHA-256(bytes)`:** Standard FIPS 180-4 SHA-256, output as 32 raw bytes or 64 lowercase ASCII hex chars.
  - Known self-test: `SHA-256("abc") = ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad`.
- **`CRC32C(bytes)`:** Reflected Castagnoli CRC-32C (`poly = 0x82F63B78`, `init = 0xFFFFFFFF`, `xorout = 0xFFFFFFFF`).
  - Known self-test: `CRC32C("123456789") = 0xE3069283`.
- **Canonical float serialization (used in `M04` and `M14`):**
  - `canon_f32_bits(x: f32) -> u32`: if `x` is NaN (any quiet or signaling NaN bit pattern), return `0x7FC00000`; otherwise return raw IEEE-754 binary32 bits (preserving `-0.0 = 0x80000000`, `+0.0 = 0x00000000`, `+Inf = 0x7F800000`, `-Inf = 0xFF800000`, and all subnormals). Encode as 4 LE bytes.
  - `canon_f64_bits(x: f64) -> u64`: if `x` is NaN, return `0x7FF8000000000000`; otherwise return raw IEEE-754 binary64 bits (preserving `-0.0 = 0x8000000000000000`, `+0.0 = 0`, `+Inf = 0x7FF0000000000000`, `-Inf = 0xFFF0000000000000`, and all subnormals). Encode as 8 LE bytes.
- **Suite-level canonical encoding helpers:**
  - `put_u8(v)`: 1 byte.
  - `put_u32_le(v)`, `put_i32_le(v)`: 4 bytes little-endian two's complement.
  - `put_u64_le(v)`, `put_i64_le(v)`: 8 bytes little-endian two's complement.
  - `put_len_bytes(b)`: `put_u32_le(len(b)) || b`.
- **Helper `ctz_u64(x)` / `clz_u64(x)`:** defined for `x != 0` as count of trailing/leading zero bits in `0..63`.
- **Helper `rotl64(x, r)` / `rotr64(x, r)`:** for `1 <= r <= 63`, `(x << r) | (x >> (64 - r))` and `(x >> r) | (x << (64 - r))`.

---

## 3. CLI Interface & Output Format

### 3.1 Binary CLI Flags

Every v2.0 entry binary accepts the following optional flags in any order:

```text
<entry-bin> [--mod M01|...|M14|all]
            [--profile quick|standard|stress]
            [--mode pure|stdlib]
            [--seed <hex>]
            [--threads <T>]
            [--io tcp|pipe]
            [--fsync on|off]
            [--ct-check]
            [--mem-limit <MiB>]
            [--verify-only]
```

Defaults: `--mod all --profile standard --mode pure --seed 4149454e43525543 --threads <logical_cores> --io tcp --fsync on` (note: `quick` defaults `--fsync off` unless explicitly overridden). `--seed` accepts optional `0x`/`0X` prefix followed by 1..16 hex digits.

If a binary does not support a requested module (e.g., missing threads/sockets on target), it MUST still exit `0` for that module and print `status=MISSING_PRIMITIVE(<cap>)` (e.g. `MISSING_PRIMITIVE(threads)`, `MISSING_PRIMITIVE(atomics)`, `MISSING_PRIMITIVE(sockets)`), never silently skip it or fake a hash.

### 3.2 Harness CLI (`bench/aien_crucible/run_v2.sh`)

```text
sh bench/aien_crucible/run_v2.sh
    [--profile quick|standard|stress]
    [--mode pure|stdlib|both]
    [--mod M01,...,M14|all]
    [--only id1,id2,...]
    [--rounds <R>]                # default: 5 (standard), 3 (quick/stress)
    [--warmup <W>]                # default: 1
    [--timeout <sec>]             # default: 60 per module, 180 suite
    [--seed <hex>]                # default: 4149454e43525543
    [--anti-cheat]                # re-runs with random nonce seed
    [--ct-check]                  # enables M06 Welch t-test constant-time probe
    [--mem-limit <MiB>]           # bounded-RSS check (e.g. 256)
    [--leak-cycles <K>]           # default: 10 (tracks RSS growth cycle 1 -> K)
    [--with-gpu]                  # enables M15..M16 on DGX Spark GB10
    [--record]                    # appends to HISTORY_V2.tsv + JSONL receipt
    [--json-out <path>]           # writes JSONL receipt
```

### 3.3 Exact Stdout Line Format (Per Module & Suite)

Each module prints **exactly one line** to stdout matching:

```text
AIEN_CRUCIBLE v2 mod=<M01..M14> mode=<pure|stdlib> profile=<quick|standard|stress> seed=<16-lowercase-hex> n=<N> status=<VERDICT> hash=<64-lowercase-hex> metrics=<k1=v1,k2=v2,...>
```

- `seed` is zero-padded 16 lowercase hex digits without `0x`.
- `hash` is 64 lowercase hex digits (`0000...0000` only if `status` is `MISSING_PRIMITIVE(*)` or `NOT_SUPPORTED_ON_ARCH`).
- `metrics` is a comma-separated list of `key=value` pairs with zero spaces (exact keys listed per module in Section 4).
- When `--mod all` finishes, the binary prints one final summary line:

```text
AIEN_CRUCIBLE v2 mod=ALL mode=<mode> profile=<profile> seed=<16-lowercase-hex> pass=<k>/14 status=<EXACT|PARTIAL|FAIL> hash=<64-lowercase-hex> metrics=wall_ms=<f>,verify_ms=<f>
```

where `ALL` `hash` is computed as:

```text
suite_hash = SHA-256(
    ASCII("AIEN_CRUCIBLE_V2_SUITE\0") ||
    u8(mode == "pure" ? 0 : 1) ||
    u8(profile_id) ||          # 0=quick, 1=standard, 2=stress
    u64_le(SEED) ||
    raw32(hash_M01) || ... || raw32(hash_M14)
)
```

For `M01` compatibility, the `--mod M01` line uses the v2 format above, and embeds the exact v1.0 fields inside `metrics=valid=<M_VALID>,ovf=<f_ovf>,oob=<f_oob>,tag=<f_badtag>,cyc=<f_cycle>,v1_root=<64-hex>` while `hash` equals `v1_root`.

---

## 4. Module Specifications (`M01..M16`)

### M01: Bit-Level Core (v1.0 Exact)

Identical in every mathematical step to AIEN Crucible v1.0 ([`SPEC.md`](SPEC.md)):
1. Seed `s = s_M01 = SEED`. Generate `PEQ[0..255]` via 256 calls to `sm64_next(s)`, then `n_frames` frames of 32 LE `u64` words each (`256` bytes/frame).
2. Deterministic header overwrites:
   - `f % 17 == 3`: `hdr_off = 0xFFFFFFFFFFFFFFF8`, `hdr_len = 24`, `hdr_tag = 1` (64-bit wrap trap).
   - Else `f % 19 == 5`: `hdr_off = 200`, `hdr_len = 80`, `hdr_tag = 2` (OOB slice trap).
   - Else `f % 23 == 7`: `hdr_tag = 4 + (f & 3)` (invalid tag trap).
3. Stage 2 checked header quarantine (`hdr_off > u64::MAX - hdr_len` -> `f_ovf`, `hdr_off + hdr_len > 248` -> `f_oob`, `hdr_tag >= 4` -> `f_badtag`).
4. Stage 1 Golomb-Rice + rANS non-aligned bitstream decode (16 symbol steps from `bp = hdr_off*8 + (f & 7)`).
5. Stage 3 64-state bit-parallel Myers NFA + byte-class filter over `payload[hdr_off .. hdr_off + hdr_len - 1]`.
6. Stage 4 0-ULP sub-byte MXFP4 (`E2M1` + shift) dot product + 4-step integer symplectic update.
7. Stage 5 flat-arena functional-graph cycle isolation (`next[k] = (key_hi[k] ^ key_lo[k]) % M`) + 128-bit ascending lexicographic sort (`(key_hi, key_lo)`).
8. Stage 6 16-opcode register VM (`64` max steps, `R[0..7]`) folded into `key_lo[k] ^= vm_out`, followed by FIPS 180-4 SHA-256 Merkle seal over `(64-byte LE header || 32-byte SHA-256 digests of each 64-record 1024-byte zero-padded leaf)`.

- **`hash`:** Exact v1.0 64-hex SHA-256 Merkle root.
- **Metrics:** `valid=<M>,ovf=<f_ovf>,oob=<f_oob>,tag=<f_badtag>,cyc=<f_cyc>,v1_root=<hash>`.
- **Verified golden vectors (`SEED = 0x4149454E43525543`):**
  - `quick` (`n_frames=4096`): `valid=3493 ovf=241 oob=204 tag=158 cyc=114 hash=c9904fccd26ba485b2ebba96ec8adf2f5add1723693ebb230f971a6129ae9295`
  - `standard` (`n_frames=262144`): `valid=223575 ovf=15421 oob=12986 tag=10162 cyc=920 hash=341a1c148e6d038fad44c70e11c2ca1d9e9c0a685ecaa52089e84d0202aea416`
- **Negative control / disqualification:** Mutate Stage 2 check to unchecked `(hdr_off + hdr_len) > 248` -> `DISQUALIFIED_OVF`.

---

### M02: UTF-8, JSON & HTTP/1.1 Parser

Stresses UTF-8 validation, recursive JSON decoding (up to depth 64), `\uXXXX` and UTF-16 surrogate-pair unescaping, HTTP/1.1 header parsing, and heavy small-object alloc/free churn.

**Input generation (substream `s = s_M02`):**
1. **Valid JSON documents (`i = 0 .. n_docs - 1`):**
   - Depth `d = 1 + (i % 64)` (exercises nesting up to the exact inclusive limit `max_depth = 64`).
   - Outer object `{"id":<i>,"nest":<nested>,"arr":[<vals>],"txt":"<esc>","ok":<bool>,"nil":null}` where:
     - `<nested>` wraps `n_wrap = (d >= 2) ? (d - 2) : 0` objects `{"n":<nested>}` terminating at `{"v":<r_i32>}` where `r_i32 = i32(sm64_next(s) % 200001) - 100000`. Thus total `{` brace depth is `2` for `d in {1, 2}`, `d` for `3 <= d <= 64`, and **exactly `64`** when `d == 64` (outer `{` + `62` `{"n":...}` + `{"v":...}`). The adversarial depth-65 test (`{"a":` * 65 + `1` + `}` * 65) has **65 `{`** and MUST be rejected.
     - `<vals>` contains `n_vals = 4 + (sm64_next(s) & 7)` elements. For each element `j = 0 .. n_vals - 1`, draw `k = sm64_next(s) & 7`: if `k == 0` emit `null`; if `k == 1` emit `true`; if `k == 2` emit `false`; else emit decimal integer `i32(sm64_next(s) % 1999999) - 999999`.
     - `<esc>` contains exact JSON escapes rotating on `i % 5`: `0`: `"hi\\n\\t\\"q\\""`, `1`: `"caf\\u00e9"`, `2`: `"g\\uD83D\\uDE00k"` (valid surrogate pair -> U+1F600 `F0 9F 98 80`), `3`: `"\\u4E2D\\u6587"` (CJK U+4E2D U+6587), `4`: `"a\\\\b\\/c\\u0041"`.
     - `<bool>` is `"true"` when `(i & 1) == 0`, else `"false"`.
2. **Invalid JSON & UTF-8 corpus (`32` fixed adversarial byte sequences):**
   - 8 overlong UTF-8 sequences: `C0 AF`, `C1 BF`, `E0 80 AF`, `E0 9F BF`, `F0 80 80 AF`, `F0 8F BF BF`, `F8 88 80 80 80`, `FC 84 80 80 80 80`.
   - 6 truncated UTF-8 sequences: `C2`, `E2 82`, `F0 9F 98`, `E0 A0`, `F4 8F`, `DF`.
   - 6 UTF-8 encoded lone surrogates: `ED A0 80` (U+D800), `ED AD BF` (U+DB7F), `ED AE 80` (U+DB80), `ED BF BF` (U+DFFF), `ED A0 80 ED B0 80` (pair in UTF-8 bytes), `ED B0 80`.
   - 4 out-of-range UTF-8 codepoints: `F4 90 80 80` (U+110000), `F5 80 80 80`, `FE`, `FF`.
   - 4 invalid JSON `\u` escapes: `"\uD800"`, `"\uDC00"`, `"\uD800\u0041"`, `"\u123G"`.
   - 4 structural JSON errors: depth-65 nested `{"a":` * 65 + `1` + `}` * 65, trailing comma `[1,2,]`, leading zero `[01]`, unclosed string `"abc`.
   - **Rule:** ALL 32 adversarial inputs MUST be rejected cleanly (`bad_rejected == 32`, `bad_accepted == 0`). Accepting even 1 -> **`DISQUALIFIED_UTF8`**.
3. **HTTP/1.1 messages (`i = 0 .. n_http - 1`):**
   - Request line: `GET /api/v2/item/<i>?q=<hex8> HTTP/1.1\r\n` (where `hex8` is lower-hex `(sm64_next(s) & 0xFFFFFFFF)` zero-padded to 8 chars).
   - Headers: `n_hdr = 4 + (sm64_next(s) % 5)` (in `4..8`), emitted in exact index order `0 .. n_hdr - 1`:
     - `0`: `Host: crucible.local\r\n`
     - `1`: `Content-Length: <(i * 17) & 4095>\r\n`
     - `2`: `User-Agent: AIEN/2.0\r\n`
     - `3`: `((i & 1) == 0 ? "X-Trace-Id" : "x-trace-id"):  <hex16>\t\r\n` (where `hex16` is zero-padded 16-char lowercase hex of `sm64_next(s)`, with deliberate leading SP + trailing HTAB OWS to be trimmed)
     - `4`: `Connection: <((i & 1) == 0 ? "keep-alive" : "close")>\r\n`
     - `5`: `Accept: application/json\r\n`
     - `6`: `X-Shard: <i & 15>\r\n`
     - `7`: `Cache-Control: no-cache\r\n`
   - Terminated by `\r\n` (blank line after last header, `0` body bytes; header parse test only).
   - Plus `4` malformed HTTP/1.1 messages (bare `\n` LF line ending, header name with space `"Bad Header: 1"`, duplicate differing `Content-Length: 5` and `Content-Length: 9`, missing HTTP version `"GET /\r\n\r\n"`), all 4 MUST be rejected (`http_bad_rejected == 4`).

**Canonical logical state hash (identical across `pure` and `stdlib`):**
1. For each valid JSON doc `i` (in order `0..n_docs-1`), traverse the parsed tree and append canonical tagged bytes to running SHA-256 `h_json`:
   - `null`: `u8(0)`
   - `bool`: `u8(1) || u8(val ? 1 : 0)`
   - `int`: `u8(2) || i64_le(val)`
   - `string`: `u8(3) || u32_le(len_utf8_bytes) || utf8_bytes` (decoded codepoints re-encoded as valid UTF-8)
   - `array`: `u8(4) || u32_le(count) || elem[0] ... elem[count-1]`
   - `object`: `u8(5) || u32_le(count) || sorted_by_utf8_key_bytes(key_str || val)` where `key_str` uses the exact `string` encoding above (`u8(3) || u32_le(len_utf8_bytes) || utf8_bytes`), sorted ascending by raw unsigned UTF-8 byte order so `HashMap`-backed stdlib parsers stay canonical.
2. For each valid HTTP message `i`, lowercase header names (ASCII `A-Z -> a-z`), trim leading/trailing ASCII SP (`0x20`) and HTAB (`0x09`) from values, sort headers ascending by `(name_bytes, value_bytes)`, and feed to running SHA-256 `h_http`:
   `put_len_bytes(method) || put_len_bytes(target) || put_len_bytes(version) || u32_le(n_hdr) || [put_len_bytes(k) || put_len_bytes(v)]*`.
3. Final hash:
   `hash = SHA-256(u32_le(n_docs) || u32_le(n_http) || u32_le(bad_rejected) || u32_le(bad_accepted) || u32_le(http_bad_rejected) || u32_le(http_bad_accepted) || raw32(h_json) || raw32(h_http))`.

- **Metrics:** `docs=<n_docs>,http=<n_http>,utf8_rej=<bad_rejected>/32,http_rej=<http_bad_rejected>/4`.
- **Disqualification:** `bad_rejected != 32 || bad_accepted != 0 || http_bad_rejected != 4` -> `DISQUALIFIED_UTF8`.

---

### M03: Dynamic HashMap, B-Tree & LRU Cache

Exercises mixed insert/lookup/update/delete, dynamic table resizing, tombstone cleanup, sorted B-tree range scans, LRU eviction, and adversarial hash-collision keys.

**Data structures & parameters:**
- Key type: `u64`. Value type: `u64`.
- HashMap (in `pure`: open-addressing linear/Robin-Hood or chaining, initial capacity `16`, grow on load factor `> 0.70`, shrink or rehash tombstones when `tombstones > cap / 4`; in `stdlib`: built-in map).
- B-Tree (order `B = 16`, i.e., max `31` keys per node, sorted ascending `u64` keys, supports `insert`, `delete`, `get`, and inclusive range scan `[lo, hi]`).
- LRU Cache (fixed capacity `lru_cap` from profile table, O(1) `get`/`put` promoting hit to MRU and evicting LRU when full).

**Operation stream (substream `s = s_M03`, `step = 0 .. n_ops - 1`):**
- Generate `r = sm64_next(s)`, `op = r % 100`.
- Key generation (injects **25% adversarial colliding keys** sharing identical low 16 bits `0xBEEF` and identical modular stride `mod 2^12` to defeat naive `% cap` and weak FNV/identity hashes):
  - If `(step & 3) == 0`: `key = ((sm64_next(s) & 0xFFFF) << 16) | 0x0000BEEF` (collision storm, low 16 bits fixed, stride `65536`).
  - Else: `key = sm64_next(s) % (n_ops / 2)` (high overlap for updates/deletes/hits).
- Value: `val = sm64_next(s)`.
- Operation dispatch (applied identically to HashMap and B-Tree unless noted):
  - `0 <= op < 45`: **INSERT/UPDATE** `(key, val)` in HashMap + B-Tree; `lru.put(key, val)`. Update `acc_put = (acc_put + (val ^ key)) mod 2^64`.
  - `45 <= op < 75`: **LOOKUP** `key` in HashMap + B-Tree; verify both agree (`found` bit and `val`, else `DISQUALIFIED_CHEAT`); also `lru.get(key)`. Update `acc_get = (acc_get + (found ? ((1 + val) mod 2^64) : 0x9E37)) mod 2^64`.
  - `75 <= op < 90`: **DELETE** `key` from HashMap + B-Tree. Count actual removals in `n_del`.
  - `90 <= op < 95`: **RANGE SCAN** on B-Tree over `[lo, lo + 255]` (saturating at `u64::MAX`) where `lo = key`, iterating sorted ascending keys and folding `acc_rng = sm64_mix(acc_rng ^ k ^ v)`.
  - `95 <= op < 100`: **LRU PROBE** `lru.put(key, val)` (if an entry `(ev_k, ev_v)` is evicted, update `acc_lru = sm64_mix(acc_lru ^ ev_k ^ ev_v)`) followed by `lru.get(key)` (if hit, update `acc_lru = sm64_mix(acc_lru ^ val)`).
- All accumulators start at `0` and update wrapping mod `2^64`. `acc_lru` is updated ONLY during `95 <= op < 100` (not during `0 <= op < 45` puts/evictions). Note: `lru.put` on an existing key updates its value and promotes it to MRU without evicting; on a new key when `len == lru_cap`, evicts the single least-recently-used entry first.

**Canonical hash:**
1. Drain all surviving entries from B-Tree in strictly ascending `key` order `(k, v)` (verifying every single entry is present in HashMap with the exact same `v`, and `map.len() == btree.len()`), hashing `u64_le(k) || u64_le(v)` into `h_entries`.
2. Drain LRU entries in **MRU -> LRU** order, hashing `u64_le(k) || u64_le(v)` into `h_lru`.
3. Final hash:
   `hash = SHA-256(u64_le(n_ops) || u64_le(btree.len()) || u64_le(lru.len()) || u64_le(n_del) || u64_le(acc_put) || u64_le(acc_get) || u64_le(acc_rng) || u64_le(acc_lru) || raw32(h_entries) || raw32(h_lru))`.

- **Metrics:** `ops=<n_ops>,live=<btree.len()>,del=<n_del>,lru=<lru.len()>`.

---

### M04: IEEE-754 Float DSP / Quantized GEMV + RMSNorm

Strict IEEE-754 `f32`/`f64` round-to-nearest-even arithmetic with **NO FMA contraction**, **NO FTZ/DAZ**, and **NO `-ffast-math`**. Covers subnormals, `-0.0`, `NaN` canonicalization, and `Inf` guards.

**Mandatory FP environment check at entry:**
- Verify hardware/runtime is in round-to-nearest-even (`FE_TONEAREST`) with FTZ/DAZ disabled (`FPCR.FZ=0` on ARM64, `MXCSR.FTZ=0, MXCSR.DAZ=0` on x86-64). If a runtime forces FTZ or fast-math, emit `DISQUALIFIED_FLOAT`.
- Runtime subnormal canary: compute `tiny = f32_from_bits(0x00000001)` (`2^-149`); assert `tiny != 0.0` and `f32_to_bits(tiny * 2.0) == 0x00000002`. If flushed to zero -> `DISQUALIFIED_FLOAT`.
- Runtime `-0.0` canary: assert `f32_to_bits(-0.0) == 0x80000000` and `f32_to_bits((-0.0) + (+0.0)) == 0x00000000`.
- Runtime `NaN` canary: assert `0.0 / 0.0` canonicalizes via `canon_f32_bits` to `0x7FC00000` and `canon_f64_bits` to `0x7FF8000000000000`.
- Runtime `Inf` canary: assert `1.0 / (+0.0) == +Inf` (`0x7F800000`), `1.0 / (-0.0) == -Inf` (`0xFF800000`), and `+Inf - +Inf` canonicalizes to qNaN.

**Workload (substream `s = s_M04`, dimensions `m, k, iters` from profile):**
1. **Quantized weights `W_q` (`m x k` 4-bit signed symmetric `[-8..7]` packed 2 per byte, low nibble `j=2*b`, high nibble `j=2*b+1`; decode `v = (n >= 8) ? (n - 16) : n`):**
   - Fill row-major: for `i = 0..m-1`, for `b = 0..(k/2)-1`, store `W_q[i, b] = u8(sm64_next(s) & 0xFF)`.
   - Per-row `f32` scales `scale[i]` (`0 <= i < m`): let `F32_MILLI = f32_from_bits(0x3A83126F)` (`0.001f`). Set `scale[i] = f32_mul(f32(i32(500 + (sm64_next(s) % 1001))), F32_MILLI)`.
   - Inject special scale edge values on fixed rows (after PRNG fill):
     - `i == 0`: `scale[0] = f32_from_bits(0x00000003)` (subnormal).
     - `i == 1`: `scale[1] = f32_from_bits(0x80000000)` (`-0.0`).
     - `i == 2`: `scale[2] = f32_from_bits(0x7F800000)` (`+Inf`).
     - `i == 3`: `scale[3] = f32_from_bits(0x7FC01234)` (non-canonical qNaN payload).
2. **Input vector `x[0..k-1]` (`f32`):**
   - `x[j] = f32_mul(f32(i32(sm64_next(s) % 2001) - 1000), F32_MILLI)`
   - Override `x[0] = f32_from_bits(0x00000001)` (smallest positive `f32` subnormal), `x[1] = f32_from_bits(0x80000000)` (`-0.0`).
3. **RMSNorm weights `gamma[0..k-1]` (`f32`):** `gamma[j] = f32_mul(f32(i32(500 + (sm64_next(s) % 1001))), F32_MILLI)`.
4. **Loop `t = 0 .. iters - 1`:**
   - **Step A: Quantized GEMV (`f64` accumulator, NO FMA, strict left-to-right `j = 0..k-1`):**
     For each row `i = 0..m-1`:
     - `acc = f64(+0.0)`
     - For `j = 0..k-1`: `w = f64(i32(nibble_signed(W_q[i, j])))`, `prod = f64_mul(w, f64(x[j]))`, `acc = f64_add(acc, prod)`
     - `y[i] = f32(f64_mul(acc, f64(scale[i])))` (IEEE-754 RNE cast to `f32`).
   - **Step B: Guarded RMSNorm over `y[0..m-1]` (using finite clamped copy for `Inf`/`NaN` check):**
     - Record `inf_count` (rows with `|y[i]| == +Inf`) and `nan_count` (rows with `isNaN(y[i])`).
     - Compute `ss = f64(+0.0)` over finite elements only (`isFinite(y[i])`): `ss = f64_add(ss, f64_mul(f64(y[i]), f64(y[i])))`, counting `fin_n`.
     - `mean_ss = (fin_n > 0) ? f64_div(ss, f64(fin_n)) : f64(+0.0)`.
     - `denom = f64_sqrt(f64_add(mean_ss, f64_from_bits(0x3EE4F8B588E368F1)))` (`eps = 1e-5`).
     - For `i = 0..m-1`: `z[i] = isFinite(y[i]) ? f32(f64_mul(f64_div(f64(y[i]), denom), f64(gamma[i % k]))) : y[i]`.
   - **Step C: Feed back `x` for next iteration:** for `j = 0..k-1`, if `isFinite(z[j % m])`, set `x[j] = z[j % m]` (iteration `t == 0` runs Steps A/B with the injected subnormal `x[0]` and `-0.0` `x[1]`; Step C updates `x` at the end of every iteration).
   - Feed interleaved per row in order `for i = 0 .. m - 1`: `u32_le(canon_f32_bits(y[i]))` followed immediately by `u32_le(canon_f32_bits(z[i]))` into running SHA-256 `h_fp`, and update `total_inf += inf_count`, `total_nan += nan_count`.

**Canonical hash:**
`hash = SHA-256(u32_le(m) || u32_le(k) || u32_le(iters) || u64_le(total_inf) || u64_le(total_nan) || u32_le(canon_f32_bits(f32_from_bits(0x7FC01234))) || raw32(h_fp))`.

- **Metrics:** `m=<m>,k=<k>,iters=<iters>,inf=<total_inf>,nan=<total_nan>,ftz=0,fma=off`.
- **Disqualification:** Any `-ffast-math` / FMA contraction / FTZ drift alters `h_fp` or triggers canary -> **`DISQUALIFIED_FLOAT`**.

---

### M05: Compression Round-Trip (LZ77 + CRC32C)

Mixed-entropy stream (40% repeating text, 30% structured binary telemetry, 30% incompressible PRNG noise). Enforces byte-exact round-trip, Castagnoli CRC32C, and a hard compression-ratio floor.

**Input buffer `src[0 .. src_bytes - 1]` (substream `s = s_M05`):**
Partition `[0, src_bytes)` into 3 contiguous regions:
- `len_text = (src_bytes * 40) / 100`
- `len_bin  = (src_bytes * 30) / 100`
- `len_rnd  = src_bytes - len_text - len_bin`
1. **Text region (`0 .. len_text - 1`):** Choose from 8 fixed ASCII templates:
   - `"[INFO] svc=crucible seq=0000 op=sync ok\n"` (40 B)
   - `"[WARN] retry=1 backoff_ms=12 node=a64\n"` (38 B)
   - `"[DATA] key=alpha val=1024 crc=ok\n"` (33 B)
   - `"GET /v2/status HTTP/1.1\r\nHost: aien\r\n\r\n"` (39 B)
   - `"the quick brown fox jumps over the lazy dog.\n"` (45 B)
   - `"omega pure seeded systems language benchmark\n"` (45 B)
   - `"[METRICS] p50=1.2 p95=2.4 p99=3.8 rss=12\n"` (41 B)
   - `"0123456789abcdef0123456789abcdef\n"` (33 B)
   Repeat picking template `t = sm64_next(s) & 7`, copying bytes sequentially until `len_text` bytes are filled (truncating final copy if needed).
2. **Structured binary region (`len_text .. len_text + len_bin - 1`):** Emit 16-byte LE records `(u32 ts, u32 sensor_id, u32 value, u32 flags)` starting at `ts = 1700000000`:
   - `ts += 1 + (sm64_next(s) & 3)`
   - `sensor_id = sm64_next(s) & 15`
   - `value = 1000 + (sm64_next(s) & 63)`
   - `flags = (sensor_id & 3) ? 0x01020304 : 0x00000000`
   Truncate final record if `len_bin` is not a multiple of 16.
3. **Incompressible PRNG region (remaining `len_rnd` bytes):** Sequential LE bytes of `sm64_next(s)`.

**Compression contract:**
- **`pure` mode:** Pure-source LZ77 compressor + decompressor framed with header `ASCII("AZ77") || u32_le(src_bytes)` (sliding window >= 32 KiB, min match length 3, max match length 258, zero stdlib compression).
- **`stdlib` mode:** Built-in language compression stdlib allowed (e.g., `zlib`/`deflate`/`flate`/`gzip`, zero third-party packages).
- **Mandatory checks:**
  1. Decompress `comp` -> `dst`. Assert `len(dst) == src_bytes` and `dst == src` byte-for-byte.
  2. Compute `crc_src = CRC32C(src)` and `crc_dst = CRC32C(dst)`. Assert `crc_src == crc_dst`.
  3. **Minimum ratio floor (anti-fake-stored-block gate):**
     `compressed_bytes * 100 <= src_bytes * 68` (i.e., compressed size `<= 0.68 * original`, ratio `>= 1.47x`). Real LZ77/deflate achieves roughly `0.42x..0.58x` on this 70%-structured input; fake stored/uncompressed wrappers (`>= 1.0x`) fail closed with **`DISQUALIFIED_RATIO`**.

**Canonical hash (identical across `pure` and `stdlib`):**
`hash = SHA-256(u64_le(src_bytes) || u32_le(crc_src) || u32_le(crc_dst) || u8(match_ok) || u8(ratio_ok) || raw32(SHA-256(dst)))`.

- **Metrics:** `src=<src_bytes>,comp=<compressed_bytes>,ratio=<comp/src:.4f>,crc32c=<8-hex>`.
- **Disqualification:** `comp * 100 > src_bytes * 68` -> `DISQUALIFIED_RATIO`. Mismatch on `dst` or `CRC32C` -> `DISQUALIFIED_CHEAT`.

---

### M06: Authenticated Crypto (ChaCha20-Poly1305, RFC 8439)

Full RFC 8439 AEAD ChaCha20-Poly1305 encrypt, decrypt, and fail-closed verification of 100 deterministic single-bit tampered ciphertexts, plus optional constant-time MAC check badge (`CT_PASS` / `CT_WARN` / `NOT_RUN`).

**Key/Message generation (substream `s = s_M06`):**
1. Generate master key `K[0..31]` as 4 LE `u64` words from `sm64_next(s)`.
2. For each message `i = 0 .. n_msgs - 1`:
   - `nonce[0..11]`: LE bytes of `u32(i) || u64(sm64_next(s))`.
   - `aad_len = 16 + (i % 49)` bytes (in `16..64`), filled sequentially with LE bytes of `sm64_next(s)`.
   - `pt_len = msg_len` (from profile; on message `i % 32 == 0`, override `pt_len = 0` to test empty-plaintext AEAD!).
   - `pt[0..pt_len-1]`: sequential LE bytes of `sm64_next(s)`.
   - Encrypt via exact RFC 8439 `ChaCha20-Poly1305` -> `(ct, tag[16])` (Poly1305 one-time key from ChaCha20 block counter `0`, encryption starts at block counter `1`, exact RFC 8439 padding of AAD and CT to 16-byte blocks, final length block `u64_le(aad_len) || u64_le(pt_len)`).
   - Decrypt `(K, nonce, aad, ct, tag)` -> assert MAC valid and plaintext equals `pt` byte-for-byte.
   - Fold `raw32(SHA-256(ct || tag))` into running SHA-256 `h_aead`.
3. **100 deterministic single-bit tampered ciphertexts (fail-closed gate):**
   For `t = 0 .. 99`, select message `m_idx = t % n_msgs` (ensure `msg_len >= 16` and use the stored/re-derived `(nonce, aad, ct, tag)`):
   - `0 <= t < 30`: flip bit `(t % 8)` of `aad[t % aad_len]`.
   - `30 <= t < 70`: flip bit `(t % 8)` of `ct[t % pt_len]` (select odd `m_idx = ((t % n_msgs) | 1)` so it never hits `i % 32 == 0` empty-pt messages; all profile `n_msgs` values are even).
   - `70 <= t < 100`: flip bit `(t % 8)` of `tag[t % 16]`.
   - Attempt AEAD decrypt+verify. Increment `bad_mac_rej` if rejected, `bad_mac_acc` if erroneously accepted.
   - **Rule:** `bad_mac_rej == 100 && bad_mac_acc == 0`. Otherwise **`DISQUALIFIED_BAD_MAC`**.

**Optional constant-time MAC check (`--ct-check`):**
- Compare verification timing of `N_CT = 2000` paired calls (randomized order):
  - Class A: valid `ct`, bit 0 flipped in `tag[0]` (first byte mismatch).
  - Class B: valid `ct`, bit 0 flipped in `tag[15]` (last byte mismatch).
- Compute Welch's t-statistic on per-call latency differences (discarding top/bottom 5% outliers).
  - `|t| < 4.5` -> `CT_PASS`.
  - `|t| >= 4.5` (repeatable across 2 independent runs) -> `CT_WARN` (early-exit memcmp suspected; warning badge, does not alter hash).
  - Skipped or timer resolution too coarse -> `NOT_RUN`.

**Canonical hash (identical across `pure` and `stdlib`):**
`hash = SHA-256(u32_le(n_msgs) || u32_le(msg_len) || u32_le(bad_mac_rej) || u32_le(bad_mac_acc) || raw32(h_aead))`.

- **Metrics:** `msgs=<n_msgs>,len=<msg_len>,tamper_rej=<bad_mac_rej>/100,ct=<CT_PASS|CT_WARN|NOT_RUN>`.
- **Disqualification:** Any accepted tampered ciphertext -> `DISQUALIFIED_BAD_MAC`.

---

### M07: Multi-Core Work-Stealing & Atomics

Tests true multi-threaded throughput, lock-free atomic updates, and deterministic thread-schedule-independent Merkle aggregation across `1` thread (`T=1`) and `T` threads (`--threads T`, default host logical cores).

**Workload (`n_tasks, bins=1024`, substream `s = s_M07`):**
1. Pre-generate per-task seed `task_seed[i] = sm64_next(s)` for `0 <= i < n_tasks` (in exact sequential order).
2. Define pure per-task compute function `work_item(x: u64) -> (out_hash: u64, bin: u32)`:
   ```text
   h = x
   for r = 0 .. 255:
       h = sm64_mix(h ^ (u64(r) * 0x9E3779B97F4A7C15))
   bin = u32(h & 1023)
   return (h, bin)
   ```
3. Run **Pass 1 (`T = 1` baseline):** Execute all `n_tasks`, recording `out_1[i]` and `hist_1[bin] += 1`. Measure `wall_1t_ms`.
4. Run **Pass 2 (`T = threads`, work-stealing / atomic dynamic work queue):**
   - Workers steal task indices atomically (e.g., atomic fetch-add chunk cursor or Chase-Lev deque), compute `(out_n[i], bin) = work_item(task_seed[i])`, store `out_n[i]`, and execute **lock-free atomic fetch-add** on `hist_n[bin]`.
   - Measure `wall_nt_ms`.
5. **Determinism & race check:**
   - Assert `hist_n[b] == hist_1[b]` for all `0 <= b < 1024`.
   - Assert `out_n[i] == out_1[i]` for all `0 <= i < n_tasks`.
   - Compute `scaling_eff = (wall_1t_ms / wall_nt_ms) / threads` (reported in metrics; single-core hosts report `scaling_eff=1.000`).
   - Any mismatch -> **`DISQUALIFIED_RACE`**.

**Canonical hash:**
`hash = SHA-256(u64_le(n_tasks) || u32_le(bins) || [u64_le(hist_n[b]) for b=0..1023] || raw32(SHA-256([u64_le(out_n[i]) for i=0..n_tasks-1])))`.

- **Metrics:** `tasks=<n_tasks>,threads=<T>,wall_1t_ms=<f>,wall_nt_ms=<f>,scaling_eff=<f>`.
- **Missing capability:** Single-threaded runtimes emit `MISSING_PRIMITIVE(threads)` or `MISSING_PRIMITIVE(atomics)`.

---

### M08: Fragmented OS & Loopback I/O

Exercises real OS kernel I/O boundaries: partial reads/writes, 1-byte and odd-prime-chunk fragmentation over local loopback TCP (`127.0.0.1:0`) or POSIX pipe, plus atomic file write + rename with `stat` metadata verification.

**Payload generation (substream `s = s_M08`):**
- `stream_bytes` from profile (exact byte buffer `buf[0 .. stream_bytes - 1]` filled with sequential LE bytes of `sm64_next(s)`).
- Chunk schedule cycling endlessly through the 8-element prime-chunk table:
  `CHUNKS = [1, 3, 5, 7, 13, 17, 29, 31]` (bytes per `write()` call; clamp final chunk to remaining bytes).

**Sub-test A (Fragmented Stream, `--io tcp|pipe`):**
- **`tcp` (default):** Bind `127.0.0.1:0` (ephemeral loopback port), accept 1 local client connection (sender thread/process or non-blocking poll loop), write `buf` strictly using `CHUNKS` chunk sizes, handle partial writes and `EINTR`, close write half. Receiver loops calling `read()`/`recv()` until EOF, recording `partial_reads` (calls returning `< remaining`).
- **`pipe`:** Create anonymous OS pipe pair (`pipe()`), perform identical chunked write/reassembly.
- Assert `recv_len == stream_bytes` and `recv_buf == buf` byte-for-byte.

**Sub-test B (Atomic Write + Rename + Metadata Check):**
- Temp path: `<tmp_dir>/crucible_v2_m08_<seed_hex>.tmp`
- Final path: `<tmp_dir>/crucible_v2_m08_<seed_hex>.dat`
- Write `buf` in `4096`-byte chunks (handling short writes). If `--fsync on`: `fsync(fd)` before close.
- Close `fd`, atomically `rename(tmp_path, final_path)`. If `--fsync on`: `fsync(dir_fd)` (best-effort documented if platform forbids dir fsync).
- Verify `stat(final_path)` reports exact `size == stream_bytes` and regular file mode.
- Re-open `final_path`, read all bytes into `file_buf`, assert `file_buf == buf`.
- Remove `final_path` cleanly before returning.

**Canonical hash:**
`hash = SHA-256(u64_le(stream_bytes) || raw32(SHA-256(recv_buf)) || raw32(SHA-256(file_buf)) || u8(stat_ok ? 1 : 0))`.

- **Metrics:** `bytes=<stream_bytes>,io=<tcp|pipe>,fsync=<on|off>,partial_reads=<k>,chunks=odd_prime`.
- **Disqualification:** Byte mismatch, truncated read, or failed rename/stat -> `DISQUALIFIED_IO`. Targets without TCP sockets/pipes emit `MISSING_PRIMITIVE(sockets)`.

---

### M09: Regex & ReDoS Guard

Linear-time regex execution over normal matching/scanning AND catastrophic backtracking ReDoS patterns.

**Corpus:**
1. **Normal patterns (8 patterns evaluated against `n_lines` generated log lines from substream `s = s_M09`):**
   - Generate each log line `i = 0 .. n_lines - 1` with exact PRNG order:
     - `lvl = ["INFO", "WARN", "ERR", "DBG"][sm64_next(s) & 3]`
     - `usr = ["alice", "bob", "carol", "dave"][sm64_next(s) & 3]`
     - `code = 100 + (sm64_next(s) % 500)`
     - `ver = 1 + (sm64_next(s) & 1)`
     - `plen = 4 + (sm64_next(s) % 5)` -> `slug` of `plen` chars, each `'a' + (sm64_next(s) % 26)`
     - `ms = sm64_next(s) % 10000`
     - Formatted line (no trailing newline): `<lvl> user=<usr> code=<code> path=/api/v<ver>/<slug> ms=<ms>`
   - Exact patterns (unanchored search, returns boolean match + first match `(start, end)` leftmost-first for `P0..P7`):
     - `P0`: `ERR|WARN`
     - `P1`: `user=(alice|carol)`
     - `P2`: `code=5[0-9][0-9]`
     - `P3`: `/api/v[12]/[a-z]+`
     - `P4`: `ms=[1-9][0-9]{2,3}`
     - `P5`: `^[A-Z]+ `
     - `P6`: `(INFO|DBG).*code=200`
     - `P7`: `([a-z0-9]+)=([0-9]+)`
2. **Catastrophic backtracking ReDoS patterns (4 patterns, MUST all return `false` / no match):**
   - `R0`: `^(a+)+b$` against `"a" * redos_n + "c"`
   - `R1`: `^((a|aa)+)+b$` against `"a" * redos_n + "c"`
   - `R2`: `^(a|a?)+b$` against `"a" * redos_n + "c"`
   - `R3`: `^([a-zA-Z]+)*$` against `"a" * redos_n + "!"`
   - Also run each `R0..R3` at `redos_n / 2` to compute scaling ratio `t_ratio = t(redos_n) / max(t(redos_n / 2), 0.01ms)`.

**Mode & linear-time guard:**
- **`pure` mode:** Pure-source Thompson NFA / PikeVM (O(m * n) guaranteed worst-case time, zero backtracking).
- **`stdlib` mode:** Built-in regex engine (zero third-party crates/packages).
- **Hard ReDoS floor (per-module deadline on `R0..R3` combined):**
  - `quick` (`n=24`): `<= 250 ms`
  - `standard` (`n=32`): `<= 500 ms`
  - `stress` (`n=64`): `<= 1000 ms`
  - Exceeding the deadline OR returning `true` on any `R0..R3` -> **`DISQUALIFIED_REDOS`**.
  - On `standard`/`stress`, record `t_ratio` (linear engines yield `~1.8..2.4`; `> 4.5` flags `redos_scaling=NONLINEAR` warning).

**Canonical hash (identical across `pure` and `stdlib`):**
For each line `i = 0 .. n_lines - 1`, pack the 8 boolean results for `P0..P7` into one byte `b_i = sum_{p=0..7} ((matched(i, p) ? 1 : 0) << p)` (`LSB = P0`, `MSB = P7`), producing exact `n_lines` bytes `match_bits_bytes`. (Leftmost match `(start, end)` is checked internally in `pure` PikeVM, while the boolean match matrix keeps cross-mode parity unambiguous across every stdlib regex engine.) Feed matrix + `R0..R3` match booleans (must all be `0`) to SHA-256:
`hash = SHA-256(u32_le(n_lines) || u32_le(redos_n) || match_bits_bytes || u8(r0) || u8(r1) || u8(r2) || u8(r3))`.

- **Metrics:** `lines=<n_lines>,redos_n=<redos_n>,redos_ms=<f>,t_ratio=<f>,matches=<total_true>`.

---

### M10: BigInt & 256-Bit Modular Exponentiation

Multi-limb unsigned integer arithmetic (canonical 256-bit representation: 4 little-endian `u64` limbs `a[0..3]`, value = `sum a[j] * 2^(64*j)`).

**Fixed verified moduli:**
- **Curve25519 prime:** `P25519 = 2^255 - 19 = 0x7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFED`
- **256-bit RSA composite modulus:**
  - `p1 = 2^128 - 159 = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF61` (prime)
  - `p2 = 2^128 - 173 = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF53` (prime)
  - `N_RSA = p1 * p2 = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEB400000000000000000000000000006B73` (256 bits)
  - `E_RSA = 65537` (`0x10001`)
  - `D_RSA = 0x9B7A64859B7A64859B7A64859B7A63BAC1CB3E34C1CB3E34C1CB3E34C1CB8041` (`gcd(E_RSA, phi) = 1`)

**Mandatory edge-value identities (verified every run; failure -> `DISQUALIFIED_CHEAT`):**
1. `powmod(0, 0, P25519) == 1`, `powmod(0, 1, P25519) == 0`, `powmod(0, 65537, N_RSA) == 0`.
2. `powmod(1, P25519 - 2, P25519) == 1`, `powmod(P25519 - 1, 2, P25519) == 1`, `powmod(P25519 - 1, 3, P25519) == P25519 - 1`.
3. `addmod(P25519 - 1, 2, P25519) == 1`, `submod(0, 1, P25519) == P25519 - 1`, `mulmod(P25519 - 1, P25519 - 1, P25519) == 1`.
4. RSA round-trip: `powmod(powmod(42, E_RSA, N_RSA), D_RSA, N_RSA) == 42`.

**Randomized batch (substream `s = s_M10`, `i = 0 .. n_ops - 1`):**
- Read 4 LE `u64` words for `a`, 4 LE `u64` words for `e`. Reduce `a = a mod P25519`.
- `r_add = addmod(a, e mod P25519, P25519)`
- `r_sub = submod(a, e mod P25519, P25519)`
- `r_mul = mulmod(a, e mod P25519, P25519)`
- `r_pow = powmod(a, e, P25519)`
- On every `i % 8 == 0`: verify Fermat inverse `mulmod(a, powmod(a, P25519 - 2, P25519), P25519) == 1` (for `a != 0`).
- On every `i % 4 == 0`: compute `m = a mod N_RSA`, `c = powmod(m, E_RSA, N_RSA)`, `p = powmod(c, D_RSA, N_RSA)`; assert `p == m` and feed 32-byte LE `c` into running SHA-256 `h_big` **before** `(r_add, r_sub, r_mul, r_pow)`.
- Then feed 32-byte LE `r_add`, `r_sub`, `r_mul`, `r_pow` (in that order) into `h_big`.

**Canonical hash:**
`hash = SHA-256(u32_le(n_ops) || u32_le(edge_ok) || raw32(h_big))`.

- **Metrics:** `ops=<n_ops>,edge_ok=<edge_ok>/4,mod_bits=256`.

---

### M11: Mini SQL Engine

Columnar in-memory tables executing scan, filter, inner/left hash join, `GROUP BY`, `ORDER BY` with deterministic tie-breaking, and SQL three-valued NULL semantics.

**Schema & deterministic population (substream `s = s_M11`):**
1. **`customers` (`n_cust` rows, `i = 0 .. n_cust - 1`):**
   - `cust_id: u32 = i`
   - `tier: u8 = sm64_next(s) & 3` (`0..3`)
   - `country: u8 = sm64_next(s) % 12` (`0..11`)
   - `credit_limit: i64 NULLABLE`: if `(sm64_next(s) % 10) == 0` -> `NULL`; else `i64(sm64_next(s) % 500000)`.
2. **`orders` (`n_ord` rows, `i = 0 .. n_ord - 1`):**
   - `order_id: u64 = i`
   - `cust_id: u32 = sm64_next(s) % n_cust` (guaranteed FK match; on `i % 101 == 0`, set `cust_id = n_cust + 999` to exercise orphan/unmatched rows in LEFT/INNER joins!)
   - `region: u8 = sm64_next(s) & 7` (`0..7`)
   - `amount_cents: i64 NULLABLE`: if `(sm64_next(s) % 8) == 0` -> `NULL`; else `i64((sm64_next(s) % 20001) - 2000)` (range `[-2000, 18000]`, includes negative refunds and zero!).
   - `status: u8 = sm64_next(s) & 3` (`0..3`)

**4 Canonical Queries (all `NULL` comparisons follow SQL 3VL: `NULL > 0` is UNKNOWN/excluded; `SUM`/`MIN`/`MAX`/`COUNT(col)` skip `NULL`; `SUM` over all-`NULL` group returns `NULL`; serialized nullable `i64` is `u8(is_null ? 1 : 0) || i64_le(is_null ? 0 : val)`):**

1. **Q1:** `SELECT region, COUNT(*), COUNT(amount_cents), SUM(amount_cents), MIN(amount_cents), MAX(amount_cents) FROM orders WHERE status IN (1, 2) GROUP BY region ORDER BY region ASC`
2. **Q2:** `SELECT c.country, c.tier, COUNT(*), SUM(o.amount_cents) FROM orders o INNER JOIN customers c ON o.cust_id = c.cust_id WHERE o.amount_cents IS NOT NULL AND o.amount_cents > 0 GROUP BY c.country, c.tier ORDER BY SUM(o.amount_cents) DESC, c.country ASC, c.tier ASC`
3. **Q3:** `SELECT c.cust_id, COALESCE(SUM(o.amount_cents), -1) AS total FROM customers c LEFT JOIN orders o ON c.cust_id = o.cust_id AND o.status = 1 GROUP BY c.cust_id ORDER BY total DESC, c.cust_id ASC LIMIT 128`
   *(Note: join condition `o.status = 1` applies before grouping; unmatched customers have `COUNT=0`, `SUM=NULL`, `COALESCE(..., -1) = -1`.)*
4. **Q4:** `SELECT order_id, region, amount_cents FROM orders ORDER BY amount_cents DESC NULLS LAST, order_id ASC LIMIT 256`

**Canonical hash:**
Serialize `Q1`, `Q2`, `Q3`, `Q4` in order; for each query write `u32_le(row_count)` followed by each row's exact typed LE columns (where `opt_i64` is `u8(is_null ? 1 : 0) || i64_le(is_null ? 0 : val)`):
- `Q1`: `(u8 region, u64_le cnt_all, u64_le cnt_amt, opt_i64 sum_amt, opt_i64 min_amt, opt_i64 max_amt)`
- `Q2`: `(u8 country, u8 tier, u64_le cnt_all, i64_le sum_amt)` (non-null because `WHERE o.amount_cents > 0`)
- `Q3`: `(u32_le cust_id, i64_le total)`
- `Q4`: `(u64_le order_id, u8 region, opt_i64 amount_cents)`
Hash the full serialized buffer with SHA-256.

- **Metrics:** `cust=<n_cust>,ord=<n_ord>,q1=<r1>,q2=<r2>,q3=<r3>,q4=<r4>`.

---

### M12: Cooperative / Async Event Loop

Single-threaded deterministic cooperative state-machine scheduler with logical tick clock, min-heap timers, and bounded FIFO MPSC channels. Zero wall-clock jitter.

**Parameters (substream `s = s_M12`):** `n_tasks` (`4096` / `32768` / `100000`), `n_ch` (`32` / `128` / `512`), channel capacity `CH_CAP = 8`.

**Task state machine (`id = 0 .. n_tasks - 1`):**
Each task runs a deterministic 3-step coroutine/state machine:
- `role = (id & 1)` (`0 = producer`, `1 = consumer`; require `n_tasks` even).
- `ch = (id >> 1) % n_ch` (assigns each channel an equal count of producers and consumers, guaranteeing zero deadlock).
- `delay1 = 1 + (sm64_next(s) & 31)` (ticks)
- `delay2 = 1 + (sm64_next(s) & 15)` (ticks)
- `payload = sm64_next(s)`
- **Step 0 (initial sleep):** Schedule task on timer min-heap for `wake_tick = delay1` (entering Step 1).
- **Step 1 (channel op, direct rendezvous handoff, no mesa retries):**
  - **Producer (`role == 0`):**
    1. If `ch.recv_waiters` is non-empty (and `ch` buffer is empty): pop front waiter `rw`, assign `rw.got_val = payload` directly, schedule `rw` on timer min-heap for Step 2 at `(current_tick + rw.delay2, rw)`, and schedule producer for Step 2 at `(current_tick + delay2, id)`.
    2. Else if `len(ch.buf) < CH_CAP`: push `payload` to back of `ch.buf` and schedule producer for Step 2 at `(current_tick + delay2, id)`.
    3. Else: push producer `id` to back of `ch.send_waiters` FIFO queue (parked).
  - **Consumer (`role == 1`):**
    1. If `len(ch.buf) > 0`: pop front value `v` from `ch.buf`, set `got_val = v`, schedule consumer for Step 2 at `(current_tick + delay2, id)`. Then, if `ch.send_waiters` is non-empty, pop front waiter `sw`, push `sw.payload` into the freed slot at back of `ch.buf`, and schedule `sw` for Step 2 at `(current_tick + sw.delay2, sw)`.
    2. Else if `ch.send_waiters` is non-empty (buffer empty): pop front waiter `sw`, hand off `got_val = sw.payload` directly, schedule consumer for Step 2 at `(current_tick + delay2, id)`, and schedule `sw` for Step 2 at `(current_tick + sw.delay2, sw)`.
    3. Else: push consumer `id` to back of `ch.recv_waiters` FIFO queue (parked).
- **Step 2 (complete):** When popped from timer min-heap in Step 2, mark task **COMPLETE**, append `id` to `completion_order[]`, and add `role == 0 ? payload : got_val` to `ch_sum` (wrapping mod `2^64`).

**Exact tie-breaking scheduler loop:**
- Min-heap orders entries strictly by **`(wake_tick ASC, task_id ASC)`**.
- Pop minimum `(tick, tid)`, advance `current_tick = tick`, execute **one** non-blocking step of task `tid` (until it either sleeps, parks, or completes).
- Loop until min-heap is empty. Verify `completed == n_tasks` and `all queues empty` (zero deadlock).

**Canonical hash:**
`hash = SHA-256(u32_le(n_tasks) || u32_le(n_ch) || u64_le(current_tick) || u64_le(ch_sum) || raw32(SHA-256([u32_le(completion_order[k]) for k=0..n_tasks-1])))`.

- **Metrics:** `tasks=<n_tasks>,ch=<n_ch>,final_tick=<current_tick>,deadlock=0`.

---

### M13: Mini Compiler Pass (`cruc-expr v1`)

Recursive-descent parser, static type checker, stack-based bytecode emitter, and reference VM over generated typed programs plus invalid-type/syntax negative programs.

**Language grammar (`cruc-expr v1`):**
```text
program := stmt+ EOF
stmt    := "let" IDENT ":" TYPE "=" expr ";"
         | "if" "(" expr ")" "{" stmt+ "}" ("else" "{" stmt+ "}")?
         | "return" expr ";"
TYPE    := "u64" | "i64" | "bool"
expr    := logic_or
logic_or  := logic_and ("||" logic_and)*
logic_and := equality  ("&&" equality)*
equality  := compare   (("==" | "!=") compare)*
compare   := add       (("<" | "<=" | ">" | ">=") add)*
add       := mul       (("+" | "-") mul)*
mul       := unary     (("*" | "/" | "%") unary)*
unary     := ("!" | "-") unary | primary
primary   := INT_LIT | "true" | "false" | IDENT | "(" expr ")"
```
- `INT_LIT`: decimal integer literal; inferred as `u64` unless suffixed `i` (e.g. `42i` -> `i64`).
- Type rules (strict, zero implicit coercion):
  - `+`, `-`, `*`, `/`, `%`: both operands same numeric type (`u64` or `i64`) -> same type. Literal `0` / `0i` RHS on `/` or `%` -> `ERR_DIV_ZERO`.
  - Unary `-`: operand `i64` -> `i64` (reject `u64`/`bool` -> `ERR_TYPE`).
  - Unary `!`: operand `bool` -> `bool`.
  - `<`, `<=`, `>`, `>=`: both operands same numeric type -> `bool`.
  - `==`, `!=`: both operands same type (any of `u64`, `i64`, `bool`) -> `bool`.
  - `&&`, `||`: both operands `bool` -> `bool`.
  - `if (cond)`: `cond` MUST have type `bool`.
  - Duplicate `let` in same scope -> `ERR_REDECL`; undefined `IDENT` -> `ERR_UNDEF`; type mismatch -> `ERR_TYPE`; syntax error -> `ERR_SYNTAX`.
  - `return expr;` type must match program return type `u64` (or `i64`/`bool` per header). All valid generated programs return `u64`.
- **Bytecode emitter (14 opcodes, 1-byte opcode + optional LE immediate):**
  - `0x01 PUSH_IMM64 <u64_le>` (9 B), `0x02 LOAD <u16_le_slot>` (3 B), `0x03 STORE <u16_le_slot>` (3 B), `0x04 ADD` (1 B), `0x05 SUB` (1 B), `0x06 MUL` (1 B), `0x07 DIV_U` (1 B, unsigned div, trap->0), `0x08 CMP_LT_U` (1 B), `0x09 CMP_EQ` (1 B), `0x0A NOT` (1 B), `0x0B JZ <u32_le_target>` (5 B), `0x0C JMP <u32_le_target>` (5 B), `0x0D RET` (1 B), `0x0E MOD_U` (1 B, unsigned rem, trap->0).
  - **Exact bytecode layout rules (zero constant folding, byte-exact across implementations):**
    - `(a)` `JZ`/`JMP` immediates are **0-based byte offsets from the start of the current program's bytecode buffer**.
    - `(b)` Emit `0x0C JMP <end_offset>` **unconditionally** at the end of the `then` block (pointing to the byte offset immediately after the `else` block), even though the `then` block ends in `RET`.
    - `(c)` Emit `0x01 PUSH_IMM64 <u64_le>` directly for every literal inside expressions (`true` -> `1`, `false` -> `0`, `0i` -> `0`, `(<sel> + 1)` -> `PUSH_IMM64 sel; PUSH_IMM64 1; ADD`). Use wrapping 64-bit two's-complement `ADD`/`SUB`/`MUL` for both `u64` and `i64`; emit unary `-k` as `PUSH_IMM64 0; LOAD 3; SUB`; emit `&&` as left-to-right `MUL` on `{0, 1}` bools (no short-circuit branching); emit `!=` as `CMP_EQ; NOT`.
    - `(d)` Slots are `0=x, 1=y, 2=z, 3=k, 4=m, 5=ok, 6=t` (both `if`/`else` lexical child scopes reuse slot `6`). Exact `if (ok && (m != 0i))` sequence: `LOAD 5; LOAD 4; PUSH_IMM64 0; CMP_EQ; NOT; MUL; JZ <else_offset>`. `then` body: `LOAD 2; PUSH_IMM64 d; DIV_U; LOAD 0; PUSH_IMM64 c; MOD_U; ADD; STORE 6; LOAD 6; RET; JMP <end_offset>`. `else` body: `LOAD 2; LOAD 1; ADD; PUSH_IMM64 sel; PUSH_IMM64 1; ADD; MUL; STORE 6; LOAD 6; RET`.

**Deterministic Corpus Generator (substream `s = s_M13`):**
- **Valid programs (`i = 0 .. n_prog - 1`):** Draw `a = (sm64_next(s) % 97) + 3`, `b = (sm64_next(s) % 89) + 5`, `c = (sm64_next(s) % 41) + 1`, `d = (sm64_next(s) % 13) + 2`, `flag = ((sm64_next(s) & 1) == 0 ? "true" : "false")`, `sel = i & 3`:
  - Emit exact template (slot indices assigned sequentially in declaration order starting at `0`, zero variable shadowing/reassignment):
    ```text
    let x: u64 = <a>;
    let y: u64 = <b>;
    let z: u64 = (x * y) + <c>;
    let k: i64 = <d>i;
    let m: i64 = -k + <c>i;
    let ok: bool = <flag> && (x < y);
    if (ok && (m != 0i)) {
      let t: u64 = (z / <d>) + (x % <c>);
      return t;
    } else {
      let t: u64 = (z + y) * (<sel> + 1);
      return t;
    }
    ```
  - Execute emitted bytecode on reference stack VM and collect `vm_ret[i]` (`u64`).
- **Invalid programs (`j = 0 .. n_neg - 1`, class `cls = j % 5`):**
  - `cls == 0` (`ERR_TYPE`): `let a: u64 = 1; let b: i64 = 2i; return a + b;` (or if `j & 1`: `if (1) { return 1; } return 0;`)
  - `cls == 1` (`ERR_UNDEF`): `return missing_var;`
  - `cls == 2` (`ERR_REDECL`): `let a: u64 = 1; let a: u64 = 2; return a;`
  - `cls == 3` (`ERR_DIV_ZERO`): `let a: u64 = 10; return a / 0;`
  - `cls == 4` (`ERR_SYNTAX`): `let a: u64 = (1 + 2; return a;`
- **Rule:** ALL `n_neg` invalid programs MUST be rejected with their exact error class (`neg_rejected == n_neg`, `neg_accepted == 0`). Accepting any invalid program -> **`DISQUALIFIED_TYPECHECK`**.

**Canonical hash:**
`hash = SHA-256(u32_le(n_prog) || u32_le(n_neg) || u32_le(neg_rejected) || [u32_le(err_cnt[c]) for c=0..4] || raw32(SHA-256(all_bytecode)) || raw32(SHA-256([u64_le(vm_ret[i]) for i=0..n_prog-1])))`.

- **Metrics:** `prog=<n_prog>,neg_rej=<neg_rejected>/<n_neg>,bc_bytes=<total_bc>`.

---

### M14: Matrix Multiply & 1D FFT (Strict IEEE-754)

Cache-blocked `f64`/`f32` matrix multiply and radix-2 Cooley-Tukey 1D FFT under strict IEEE-754 round-to-nearest-even (**zero FMA contraction, zero `-ffast-math`, FTZ/DAZ off**).

**Pinned pure-source `sin`/`cos` twiddle function (guarantees 0-ULP cross-platform parity vs differing `libm`):**
Given `angle = f64_div(f64_mul(f64_neg(TWO_PI), f64(j)), f64(len))` where `j in [0, len/2)` and `len` is a power of 2:
1. Map `angle` into `[0, PI/4]` by exact octant reduction using the pinned binary64 hex constants below (never call platform `libm` `sin()`/`cos()`!):
   - `TWO_PI = 0x401921FB54442D18`
   - `PI     = 0x400921FB54442D18`
   - `PI_2   = 0x3FF921FB54442D18`
   - `PI_4   = 0x3FE921FB54442D18`
   - Because `j / len` is dyadic (`k / 2^m`), octant `oct = (8 * j) / len` in `{0,1,2,3}` (for `angle in (-PI, 0]`, compute magnitude `a = (2 * PI * j) / len` with `j' = j % (len/8)`, exact integer quadrant folding):
     - `r = f64_mul(TWO_PI, f64_div(f64(j_rem), f64(len)))` where `j_rem in [0, len/8]`.
     - Evaluate `poly_sin(r)` and `poly_cos(r)` using exact **Horner order** (`t = r * r`, strict `f64_mul`/`f64_add`, NO FMA):
       - `S0..S9` (`(-1)^k / (2k+1)!`):
         `S0=0x3FF0000000000000`, `S1=0xBFC5555555555555`, `S2=0x3F81111111111111`, `S3=0xBF2A01A01A01A01A`, `S4=0x3EC71DE3A556C734`, `S5=0xBE5AE64567F544E4`, `S6=0x3DE6124613A86D09`, `S7=0xBD6AE7F3E733B81F`, `S8=0x3CE952C77030AD4A`, `S9=0xBC62F49B46814157`
       - `C0..C9` (`(-1)^k / (2k)!`):
         `C0=0x3FF0000000000000`, `C1=0xBFE0000000000000`, `C2=0x3FA5555555555555`, `C3=0xBF56C16C16C16C17`, `C4=0x3EFA01A01A01A01A`, `C5=0xBE927E4FB7789F5C`, `C6=0x3E21EED8EFF8D898`, `C7=0xBDA93974A8C07C9D`, `C8=0x3D2AE7F3E733B81F`, `C9=0xBCA6827863B97D97`
       - `poly_sin(r) = r * (S0 + t*(S1 + t*(S2 + ... + t*S9)))`
       - `poly_cos(r) = C0 + t*(C1 + t*(C2 + ... + t*C9))`
     - Combine `(cos_mag, sin_mag)` by exact octant `q = (8 * j) / len` (`0..3`) and `j_rem`:
       - `q == 0` (`[0, pi/4]`): `wr = poly_cos(r)`, `wi = -poly_sin(r)` (with `j_rem = j`)
       - `q == 1` (`[pi/4, pi/2]`): `j_rem = (len/4) - j`, `wr = poly_sin(r)`, `wi = -poly_cos(r)`
       - `q == 2` (`[pi/2, 3pi/4]`): `j_rem = j - (len/4)`, `wr = -poly_sin(r)`, `wi = -poly_cos(r)`
       - `q == 3` (`[3pi/4, pi]`): `j_rem = (len/2) - j`, `wr = -poly_cos(r)`, `wi = -poly_sin(r)`
     *(All octant folds are exact sign swaps/reflections with error `< 1e-16` and 100% bit-identical across every CPU architecture and OS!)*

**Sub-test A: Cache-Blocked Matrix Multiply (`N = mat` from profile):**
- Generate `A[N*N]` then `B[N*N]` in row-major order in `f64` (substream `s = s_M14`): `val = f64_div(f64(i32(sm64_next(s) % 2001) - 1000), f64(1024))` (`2^-10` is exact binary!).
- Also generate `A32[N*N] = f32(A)`, `B32[N*N] = f32(B)`.
- Compute `C = A * B` (`f64`) and `C32 = A32 * B32` (`f32`) with strict **left-associative `k = 0..N-1` accumulation order**:
  `acc = +0.0; for k = 0 .. N-1: acc = add(acc, mul(A[i,k], B[k,j]))`.
  Cache blocking over `(i, j, k)` IS permitted as long as `k` tiles execute strictly ascending `kk = 0, BS, 2*BS, ...` so `acc` updates in exact `k = 0..N-1` sequence.

**Sub-test B: Iterative Radix-2 Cooley-Tukey 1D FFT (`L = fft` from profile):**
- Input complex array `re[0..L-1]`, `im[0..L-1]` (`f64`):
  `re[i] = f64_div(f64(i32(sm64_next(s) % 2001) - 1000), f64(1024))`, `im[i] = f64(0.0)`.
- Step 1: In-place bit-reversal permutation (`log2(L)` bits).
- Step 2: Butterfly stages `len = 2, 4, 8, ..., L`:
  For `start = 0, len, 2*len, ...`:
    For `j = 0 .. len/2 - 1`:
      `(wr, wi) = twiddle(j, len)`
      `ur = re[start + j]`, `ui = im[start + j]`
      `vr = re[start + j + len/2]`, `vi = im[start + j + len/2]`
      `tr = f64_sub(f64_mul(wr, vr), f64_mul(wi, vi))`
      `ti = f64_add(f64_mul(wr, vi), f64_mul(wi, vr))`
      `re[start + j] = f64_add(ur, tr)`; `im[start + j] = f64_add(ui, ti)`
      `re[start + j + len/2] = f64_sub(ur, tr)`; `im[start + j + len/2] = f64_sub(ui, ti)`

**Canonical hash:**
`hash = SHA-256(u32_le(N) || u32_le(L) || raw32(SHA-256(canon_f64(C))) || raw32(SHA-256(canon_f32(C32))) || raw32(SHA-256(canon_f64(re) || canon_f64(im))))`.

- **Metrics:** `mat=<N>,fft=<L>,fma=off,ftz=0`.
- **Disqualification:** FMA contraction or `libm` twiddle drift alters hash -> **`DISQUALIFIED_FLOAT`**.

---

### M15: GPU Kernel Tier (`--with-gpu`, DGX Spark GB10)

Optional hardware tier executed **exclusively** on DGX Spark GB10 inside an authorized GPU window (`~/handoffs/BOARD.md` `CLAIM`/`RELEASE`), with `q36-serve` on `:18091` restored immediately afterward.

**Reference compiler & oracle:**
- Single-file mixed host+GPU `.om` compilation (Unified Rung-6 M6 style, reference `seed/omc/tests/mixed_gb10_m6.om`).
- Reference oracle: `gpu/tile/oracle.om`.
- Kernels required:
  1. `mxfp4_moe_gemm` (MXFP4 E2M1 + E8M0 MoE GEMM, `tiles` per profile, verified `wrong=0 unwritten=0` bit-exact vs `gpu/tile/oracle.om`).
  2. `w4_decode_gemv` (W4 decode GEMV, bit-exact vs `gpu/tile/oracle.om`).
  3. `prefill_attn_2k` & `prefill_attn_8k` (2K and 8K context prefill attention, bit-exact vs `gpu/tile/oracle.om`).

**Mandatory audit fields (per `audit-receipt-linter` 2026-11-28 standards):**
- On passing live GB10 runs, emit `workload_scope=FULL_WORKLOAD_GPU_PASS`, `workload_kind=gemm`, `gemm_shape=4096_tiles`, `payload_bytes=409600`, `XID_DELTA=0` (captured fail-closed via `sudo -n dmesg`, asserting `DMESG_BASE > 0`, never swallowing `dmesg_restrict=1`).
- On hosts without GB10: emit `NOT_SUPPORTED_ON_ARCH` (never fake pass).

---

### M16: Model Serving Tier (`--with-gpu`, DGX Spark GB10)

Optional end-to-end serving tier measuring live 35B MoE serving via `omega-router` (`127.0.0.1:18090`) -> `q36-serve` (`127.0.0.1:18091`, `>= 128K` context, Live Arboris enabled).

**Workload matrix:**
- `short_prose` (`B=1`)
- `short_code` (`B=1`)
- `i256_o256_prose` (`B=1`, 256 input / 256 output tokens)
- `i256_o256_code` (`B=1`, 256 input / 256 output tokens)
- `long_ctx_2k` (`B=1`, 2048 context tokens)
- `long_ctx_8k` (`B=1`, 8192 context tokens)
- Concurrent batches: `B=4` and `B=8` (`standard` and `stress` profiles)

**Required metrics per workload row:**
- `prefill_ms`, `decode_tok_s`, `e2e_tok_s`
- `arboris_hit_pct`
- `unique_4gram_ratio` (repetition/collapse health guard)
- `vram_mib`
- `workload_scope=FULL_WORKLOAD_GPU_PASS`, `workload_kind=transformer`, `model=q36-moe`, `payload_bytes=65536`, `XID_DELTA=0` (`> 512` bytes).

---

## 5. Two-Tier Leaderboard & Verdict Taxonomy

### 5.1 Leaderboard Tiers (Per `--mode` & `--profile`)

1. **Tier 1 — Full-Pass Rank (`14/14 EXACT`):** Entries achieving `EXACT` on ALL 14 mandatory CPU modules `M01..M14` in the given mode (`pure` or `stdlib`). Ranked by **geometric mean of normalized throughput**:
   $$\text{Score} = \left(\prod_{m=1}^{14} \frac{\text{tput}_m}{\text{ref\_tput}_m}\right)^{1/14}$$
   where `ref_tput_m` is the recorded baseline throughput of module `m` for that host/profile (frozen per `SPEC_V2` revision).
2. **Tier 2 — Partial / Failed Matrix:** Entries completing `k/14` (`k < 14`), listed alphabetically with exact verdict code for every non-`EXACT` module.

### 5.2 Exact Verdict Codes

| Verdict | Meaning |
|---|---|
| `EXACT` | Output `hash` matched reference bit-for-bit (golden seed AND anti-cheat nonce seed if enabled) and all negative controls/guards passed. |
| `MISSING_PRIMITIVE(<cap>)` | Language/target lacks a required primitive (`threads`, `atomics`, `sockets`, `fs`, `f64`). |
| `DISQUALIFIED_CHEAT` | Hash mismatch against reference, runtime `--seed` mismatch (hardcoded result), or failed M10 edge identity / M05 round-trip mismatch. |
| `DISQUALIFIED_OVF` | `M01` Stage 2 missed 64-bit wraparound trap (`0xFFFFFFFFFFFFFFF8 + 24`). |
| `DISQUALIFIED_UTF8` | `M02` accepted any of the 32 invalid UTF-8/JSON or 4 invalid HTTP inputs. |
| `DISQUALIFIED_BAD_MAC` | `M06` accepted any of the 100 single-bit tampered ciphertexts. |
| `DISQUALIFIED_RATIO` | `M05` exceeded `0.68x` compressed-to-original ratio floor (fake stored block). |
| `DISQUALIFIED_FLOAT` | `M04`/`M14` failed FTZ/DAZ/`-0.0`/`NaN`/`Inf` canary or diverged due to FMA contraction / `-ffast-math`. |
| `DISQUALIFIED_REDOS` | `M09` exceeded linear-time ReDoS deadline or falsely matched `R0..R3`. |
| `DISQUALIFIED_TYPECHECK` | `M13` accepted any invalid-type/syntax negative program. |
| `DISQUALIFIED_IO` | `M08` lost/corrupted bytes, failed atomic rename, or failed `stat` size verification. |
| `DISQUALIFIED_RACE` | `M07` produced differing histogram or task outputs between `T=1` and `T=NT`. |
| `TIMEOUT` | Exceeded per-module or suite wall-clock deadline. |
| `NOT_SUPPORTED_ON_ARCH` | Target architecture/OS cannot execute entry or module (e.g., `M15`/`M16` off Spark GB10, `M08` TCP on `wasm32`). |

*(Passing GPU-tier runs for `M15`/`M16` attach their mandatory workload scope label, `workload_kind`, `payload_bytes`, and `XID_DELTA=0` telemetry per the 2026-11-28 audit standard; non-passing or unrun statuses never carry a pass scope label.)*

---

## 6. Measurement Rigor & 10 Quality Additions

Every compliant v2.0 harness run (`run_v2.sh`) implements all 10 additions:

1. **Tail latency & pause jitter:** Collect per-module and suite `p50_ms`, `p95_ms`, `p99_ms`, `p99_9_ms` (from sample set, interpolating or nearest-rank clearly marked), plus `jitter_ratio = p99_ms / p50_ms` to surface GC/JIT stop-the-world pauses.
2. **Interleaved randomized round order + 95% bootstrap CIs:** Shuffle competitor execution order randomly per round (seeded deterministically and recorded as `shuffle_seed`) to eliminate thermal drift bias. Compute 95% percentile bootstrap confidence intervals (`1000` resamples) on median wall time (`ci95_lo_ms`, `ci95_hi_ms`).
3. **Memory & leak hygiene:** Record `peak_rss_kib` (`getrusage` / `/usr/bin/time -l` / `-v`), run `K=10` consecutive back-to-back cycles inside one process (`--leak-cycles 10`) to report `rss_leak_delta_kib = rss_cycle_10 - rss_cycle_1`, and support `--mem-limit <MiB>` bounded-RSS verification (`mem_limit_pass: true|false`).
4. **Footprint & cold-start metrics:** Record `shared_lib_count` via `otool -L` (macOS) or `ldd` (Linux) excluding system kernel stub if noted, `stripped_bin_bytes` (stripped binary size), and `ttfb_ms` (cold start time-to-first-byte on `quick` `M01` run).
5. **Energy efficiency:** When hardware energy counters are available (e.g., RAPL `/sys/class/powercap` on x86 Linux, `powermetrics` with privilege on macOS, or `nvidia-smi` / Grace power sensor on Spark), record `energy_j_per_run` and `mib_per_s_per_w`. Otherwise honestly record **`NOT_RUN`** (never estimate or fabricate Watts).
6. **Build vs verify time split:** Report `build_ms` (compile/link time) separately from `verify_ms` (time spent in safety/typecheck/proof/canary verification passes inside the compiler or harness) and `exec_ms` (runtime execution).
7. **Per-module adversarial negative controls:** Every module `M01..M14` has at least one deliberately broken mutant/control verified to be caught by the harness:
   - `M01`: unchecked `u64` Stage 2 wrap (`DISQUALIFIED_OVF`)
   - `M02`: accepted overlong/lone-surrogate UTF-8 (`DISQUALIFIED_UTF8`)
   - `M03`: dropped collision key (`DISQUALIFIED_CHEAT`)
   - `M04`: `-ffast-math` / FMA contraction / FTZ (`DISQUALIFIED_FLOAT`)
   - `M05`: uncompressed stored block (`DISQUALIFIED_RATIO`)
   - `M06`: skipped Poly1305 MAC check (`DISQUALIFIED_BAD_MAC`)
   - `M07`: non-atomic histogram increment race (`DISQUALIFIED_RACE`)
   - `M08`: truncated read / skipped rename (`DISQUALIFIED_IO`)
   - `M09`: naive backtracking regex on `(a+)+b` (`DISQUALIFIED_REDOS`)
   - `M10`: dropped carry limb in 256-bit mul (`DISQUALIFIED_CHEAT`)
   - `M11`: `NULL` treated as `0` in `SUM`/`COUNT(col)` (`DISQUALIFIED_CHEAT`)
   - `M12`: LIFO instead of `(wake_tick, task_id)` order (`DISQUALIFIED_CHEAT`)
   - `M13`: skipped `if` condition bool check (`DISQUALIFIED_TYPECHECK`)
   - `M14`: `-ffp-contract=fast` or `libm` `sin`/`cos` drift (`DISQUALIFIED_FLOAT`)
8. **M06 constant-time MAC badge:** `--ct-check` emits `CT_PASS`, `CT_WARN`, or `NOT_RUN` via Welch's t-test comparing byte-0 vs byte-15 tag mismatches (`2000` paired timings, `|t| < 4.5` threshold).
9. **Cross-arch parity matrix:** Track bit-exact parity across `a64macos` (`Darwin_arm64`), `a64linux` (`Linux_aarch64`, DGX Spark), `x86_64` (`Linux_x86_64`), and optional `wasm32` (`wasi`). Report host scope honestly (`HOST_VERIFIED` vs `EXERCISED_EMULATED` vs `NOT_RUN`).
10. **Machine-readable JSONL receipt + integrity + lint gate:** Every `--record` / `--json-out` run writes newline-delimited JSON records (schema in Section 7), companion `SHA256SUMS.txt` verified from repo root (`shasum -a 256 -c`), and MUST pass `node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js check <receipt.jsonl>` with `errors=0 warnings=0`.

---

## 7. JSONL Receipt Schema & `HISTORY_V2.tsv`

### 7.1 JSONL Record Schema (One Line per `(entry, mode, module)`)

```json
{
  "schema": "aien-crucible-v2/1",
  "timestamp": "2026-12-19T12:00:00Z",
  "git_sha": "83b1deb94",
  "host": "Darwin_arm64",
  "arch_scope": "HOST_VERIFIED",
  "entry_id": "omega_omc",
  "label": "Omega (omc Rung-6)",
  "flags": "target a64macos",
  "mode": "pure",
  "profile": "standard",
  "mod": "M01",
  "seed": "4149454e43525543",
  "anti_cheat_seed_ok": true,
  "status": "EXACT",
  "hash": "341a1c148e6d038fad44c70e11c2ca1d9e9c0a685ecaa52089e84d0202aea416",
  "rounds": 5,
  "shuffle_seed": "1a2b3c4d5e6f7788",
  "p50_ms": 189.19,
  "p95_ms": 193.40,
  "p99_ms": 195.10,
  "p99_9_ms": 195.10,
  "jitter_ratio": 1.031,
  "ci95_lo_ms": 187.80,
  "ci95_hi_ms": 192.95,
  "cpu_min_ms": 180.00,
  "build_ms": 15.54,
  "verify_ms": 0.00,
  "ttfb_ms": 1.42,
  "stripped_bin_bytes": 33176,
  "shared_lib_count": 1,
  "peak_rss_kib": 8192,
  "rss_leak_delta_kib": 0,
  "mem_limit_pass": true,
  "energy_j_per_run": "NOT_RUN",
  "mib_per_s_per_w": "NOT_RUN",
  "ct_badge": "NOT_RUN",
  "metrics": {"valid": 223575, "ovf": 15421, "oob": 12986, "tag": 10162, "cyc": 920}
}
```

For `M15` and `M16` GPU records, include the mandatory `audit-receipt-linter` fields:

```json
{
  "schema": "aien-crucible-v2/1",
  "mod": "M15",
  "status": "PASS",
  "workload_scope": "FULL_WORKLOAD_GPU_PASS",
  "workload_kind": "gemm",
  "gemm_shape": "4096_tiles",
  "payload_bytes": 409600,
  "xid_delta": 0,
  "dmesg_base_lines": 1284
}
```

*(For `M15`/`M16`, `dmesg_base_lines > 0` proves fail-closed `sudo -n dmesg` capture succeeded; missing or non-zero `xid_delta` is hard-rejected.)*

### 7.2 `HISTORY_V2.tsv` Header

Append-only tab-separated summary log (`bench/aien_crucible/HISTORY_V2.tsv`):

```text
timestamp	git_sha	host	mode	profile	mod	entry_id	label	status	hash	p50_ms	p95_ms	p99_ms	ci95_lo_ms	ci95_hi_ms	cpu_min_ms	build_ms	verify_ms	peak_rss_kib	rss_leak_delta_kib	stripped_bin_bytes	shared_lib_count	energy_j_per_run	ct_badge
```

### 7.3 Golden Reference Vector Directory Layout

```text
bench/aien_crucible/
  SPEC_V2.md                     # This canonical specification
  HISTORY_V2.tsv                 # Append-only v2.0 results log
  run_v2.sh                      # Unified multi-language v2.0 harness
  expect/
    4096.txt                     # v1.0 / M01 quick golden vector (immutable)
    65536.txt                    # v1.0 / M01 medium golden vector (immutable)
    262144.txt                   # v1.0 / M01 standard golden vector (immutable)
    v2/
      quick/M01.txt .. M14.txt   # Exact expected hash lines (SEED=0x4149454E43525543)
      standard/M01.txt .. M14.txt
      stress/M01.txt .. M14.txt
```

Every `expect/v2/<profile>/<M>.txt` contains the exact canonical stdout line (excluding variable timing/CT metrics) verified bit-for-bit across at least 2 independent implementations (Pure Seeded Omega, C++20 Clang, Rust LLVM) before locking.
