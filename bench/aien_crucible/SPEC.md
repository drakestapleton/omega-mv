<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# AIEN Crucible v1.0 Specification

The **AIEN Crucible** is a zero-dependency, 0-ULP, bit-for-bit systems and general-purpose language benchmark designed to stress-test compilers and runtimes across six tightly coupled bit-level stages in RAM, sealed by a single 256-bit FIPS 180-4 SHA-256 Merkle root.

## Core Rules (Zero Escape Hatches)

1. **Zero external libraries or FFI:** No `libcrypto`, `zlib`, OpenSSL, SIMD-intrinsic crates, C extensions, or external hash/sort/compression packages. Every stage (including FIPS 180-4 SHA-256 and 128-bit sorting) must be implemented in pure source code compiled/run by the language's own toolchain.
2. **Zero floating-point drift:** All arithmetic is exact 64-bit unsigned (`u64`) or 32-bit unsigned (`u32`) integer arithmetic (zero `f32`/`f64`, zero `-ffast-math` reassociation).
3. **Deterministic in-memory input:** Every entry generates the exact same `N_FRAMES * 256`-byte adversarial stream from seed `0x4149454E43525543` (`"AIENCRUC"`). Default full run: `N_FRAMES = 262144` (`64 MiB` raw bitstream, ~128M VM dispatches, ~48M Myers byte steps, ~240k 128-bit sorted keys); medium run: `N_FRAMES = 65536` (`16 MiB`); quick self-test: `N_FRAMES = 4096` (`1 MiB`).
4. **Fail-closed adversarial fault quarantine (Stage 2):** Malformed headers injected into the stream (`0xFFFFFFFFFFFFFFF8 + 24` 64-bit addition wrap, out-of-bounds slice lengths, and invalid tags) MUST be caught and tallied exactly. Any entry that relies on unchecked integer wraparound or undefined behavior misclassifies Stage 2 faults, alters the Merkle root, and is marked **`DISQUALIFIED`**.
5. **Single-bit sensitivity:** Flipping a single bit in any of Stages 1 through 6 alters the final 256-bit SHA-256 Merkle root.

- **Standardized Output Format**
  Every entry takes one optional CLI integer argument `N_FRAMES` (default `262144` for full `64 MiB`, or `4096` for `1 MiB` quick test, `65536` for `16 MiB`) and must print exactly one line to stdout:

```text
AIEN_CRUCIBLE v1 n=<N_FRAMES> valid=<M_VALID> ovf=<f_ovf> oob=<f_oob> tag=<f_badtag> cyc=<f_cycle> root=<64-lowercase-hex>
```

### Golden Verified Reference Vectors (Bit-Identical Across Apple M2 `a64macos`, DGX Spark `a64linux`, and `qemu-x86_64`)

- `n=4096` (`1 MiB`):
  `AIEN_CRUCIBLE v1 n=4096 valid=3493 ovf=241 oob=204 tag=158 cyc=114 root=c9904fccd26ba485b2ebba96ec8adf2f5add1723693ebb230f971a6129ae9295`
- `n=65536` (`16 MiB`):
  `AIEN_CRUCIBLE v1 n=65536 valid=55894 ovf=3855 oob=3247 tag=2540 cyc=129 root=a41cf257a28ca8bfbc53983c612dafc9f79c0e623e30901dccbda30b3caa8a01`
- `n=262144` (`64 MiB`, full benchmark):
  `AIEN_CRUCIBLE v1 n=262144 valid=223575 ovf=15421 oob=12986 tag=10162 cyc=920 root=341a1c148e6d038fad44c70e11c2ca1d9e9c0a685ecaa52089e84d0202aea416`

## Exact Mathematical Specification

### PRNG (`SplitMix64`)
Given state `s` (`u64`):
```text
s = (s + 0x9E3779B97F4A7C15) mod 2^64
z = s
z = ((z ^ (z >> 30)) * 0xBF58476D1CE4E5B9) mod 2^64
z = ((z ^ (z >> 27)) * 0x94D049BB133111EB) mod 2^64
out = z ^ (z >> 31)
```

### Frame Layout & Adversarial Injection (`0 <= f < N_FRAMES`)
Each frame `f` has `256` bytes (`32` little-endian `u64` words `w[0..31]` generated sequentially from `SEED = 0x4149454E43525543`, after first generating the `256`-entry Myers pattern mask table `PEQ[0..255]` from `SEED` via 256 calls to `sm64`):
- Raw header fields from `w[0]`:
  - `hdr_off = w[0] & 15`
  - `hdr_len = 64 + ((w[0] >> 4) & 127)` (in `[64, 191]`)
  - `hdr_tag = (w[0] >> 12) & 3`
- Deterministic adversarial overwrites:
  - If `f % 17 == 3`: `hdr_off = 0xFFFFFFFFFFFFFFF8`, `hdr_len = 24`, `hdr_tag = 1` (**64-bit overflow wrap trap!** Note `(0xFFFFFFFFFFFFFFF8 + 24) mod 2^64 == 16 <= 248`, catching unchecked wrapping additions!).
  - Else if `f % 19 == 5`: `hdr_off = 200`, `hdr_len = 80`, `hdr_tag = 2` (**OOB slice trap!** `200 + 80 = 280 > 248`).
  - Else if `f % 23 == 7`: `hdr_tag = 4 + (f & 3)` (**invalid tag trap!** `hdr_tag >= 4`).
- Payload bytes are the remaining `248` bytes of frame `f` (`bytes[8..255]`, indexed `0..247`).

### Stage 2: Checked Header Quarantine
For each frame `f`:
1. If `hdr_off > 0xFFFFFFFFFFFFFFFF - hdr_len`: increment `f_ovf`, skip frame.
2. If `hdr_off + hdr_len > 248`: increment `f_oob`, skip frame.
3. If `hdr_tag >= 4`: increment `f_badtag`, skip frame.
4. Otherwise frame `f` is valid (assigned dense index `k = M_VALID`, then `M_VALID += 1`).

### Stage 1: Non-Aligned Bitstream (`Golomb-Rice` + `rANS`) Decode
On valid frame `k`, starting at non-byte-aligned bit position `bp = (hdr_off * 8) + (f & 7)` inside the 248-byte payload:
- Helper `get_bits(bp, n)` reads `n` LSB-first bits (`1 <= n <= 16`) spanning across byte boundaries `payload[bp >> 3]` .. `payload[(bp >> 3) + 2]`, advancing `bp += n`.
- Initialize `rans = 0x10000 | (payload[hdr_off] | (payload[hdr_off + 1] << 8))`, `rpos = hdr_off + 2`, `s1_acc = hdr_tag`.
- Run `16` symbol steps (`i = 0..15`):
  - Read `1`-bit `flg = get_bits(bp, 1)`.
  - Read `4`-bit nibble `nib = get_bits(bp, 4)`, compute `q = ctz_u64(nib | 16)` (0..4) and `rem4 = get_bits(bp, 4)`, `rice = (q << 4) | rem4`.
  - `rANS` decode over 16 uniform-shifted cumulative frequencies (`M = 4096`, `sym = (rans & 4095) >> 8`, `freq = 256`, `start = sym << 8`):
    `rans = (freq * (rans >> 12)) + ((rans & 4095) - start)`.
    While `rans < 0x10000` (at most 2 byte pulls, wrapping `rpos` within `[hdr_off, hdr_off + hdr_len)`): `rans = (rans << 8) | payload[rpos]`, `rpos += 1` (if `rpos >= hdr_off + hdr_len`, `rpos = hdr_off`).
  - `dec_byte = (rice ^ (sym << 4) ^ (flg * 0x5A)) & 255`.
  - Store `dec[i] = dec_byte`, update `s1_acc = ((s1_acc * 1315423911) ^ dec_byte ^ (rans & 255)) mod 2^64`.

### Stage 3: 64-State Bit-Parallel Myers NFA + Byte-Class Filter
Over `p = hdr_off .. hdr_off + hdr_len - 1`:
- Initialize `pv = 0xFFFFFFFFFFFFFFFF`, `mv = 0`, `score = 64`, `cls = 0`.
- For each byte `b = payload[p]`:
  - `eq = PEQ[b]`
  - `xv = eq | mv`
  - `xh = (((eq & pv) + pv) ^ pv) | eq` (mod 2^64)
  - `ph = mv | ~(xh | pv)`
  - `mh = pv & xh`
  - If `(ph >> 63) & 1 != 0`: `score += 1`; else if `(mh >> 63) & 1 != 0`: `score -= 1`.
  - `ph = (ph << 1) | 1`; `mh = mh << 1`
  - `pv = mh | ~(xv | ph)`; `mv = ph & xv`
  - `cls = ((cls << 5) ^ cls ^ b ^ (b >> 4)) mod 2^64`.
- `s3_h = (pv ^ mv ^ (score * 0x9E3779B97F4A7C15) ^ cls) mod 2^64`.

### Stage 4: 0-ULP Sub-Byte 4-Bit `MXFP4` (`E2M1` + `E8M0`) Fixed-Point Tensor & Conservation Step
- Signed 4-bit `E2M1` LUT scaled by `4`:
  `E2M1[16] = [0, 2, 4, 6, 8, 12, 16, 24, 0, -2, -4, -6, -8, -12, -16, -24]` (stored as signed `i64` / two's complement `u64`).
- Shared scale shift `sc = payload[hdr_off] & 7` (`0..7`).
- Dot product over `16` packed bytes (`32` nibbles) at `payload[hdr_off + 2 .. hdr_off + 17]` against `32` signed activations `act[j] = ((dec[j & 15] ^ ((j * 17) & 255)) - 128)`:
  `dot = sum_{j=0..31} (E2M1[nibble_j] << sc) * act[j]` (wrapping 64-bit two's-complement).
- 4-step exact integer symplectic update starting from `q = (dot ^ s1_acc) & 0xFFFF`, `p = (s3_h ^ hdr_len) & 0xFFFF`:
  For `step = 0..3`: `p = (p - (q >> 2)) mod 2^64`, `q = (q + (p >> 1) + (dot & 63)) mod 2^64`.
- `s4_h = (dot ^ (q * 0xBF58476D1CE4E5B9) ^ (p * 0x94D049BB133111EB)) mod 2^64`.
- Emit valid record `k`:
  - `key_hi[k] = (s1_acc ^ s3_h) mod 2^64`
  - `key_lo[k] = (s4_h ^ ((f << 32) | hdr_len)) mod 2^64`

### Stage 5: Flat-Arena Directed Graph Cycle Isolation + 128-Bit Canonical Sort
After all `N_FRAMES` frames are processed (`M = M_VALID` surviving records):
1. **Graph Cycle Isolation (functional graph `next[k] = (key_hi[k] ^ key_lo[k]) % M`):**
   - `state[0..M-1]` initialized to `0` (`0 = unvisited`, `1 = on current path`, `2 = done`).
   - For `u = 0 .. M - 1`: if `state[u] == 0`, walk `cur = u` marking `state[cur] = 1` and pushing onto a flat stack `stk` until hitting `state[cur] != 0`. If `state[cur] == 1`, walk the cycle starting at `cur` once to count every node on the cycle (`f_cycle += cycle_len`) and accumulate `s5_gh = (s5_gh + cur * 0x9E3779B97F4A7C15) mod 2^64`. Pop all visited stack nodes marking `state[node] = 2`.
2. **128-Bit Canonical Sort:**
   - Sort `(key_hi[0..M-1], key_lo[0..M-1])` ascending lexicographically (`a < b` iff `a.hi < b.hi || (a.hi == b.hi && a.lo < b.lo)`).
   - Verify strictly non-decreasing order (`i = 1 .. M - 1`).

### Stage 6: 16-Opcode Register VM + Pure-Source FIPS 180-4 SHA-256 Merkle Seal
1. **16-Opcode Register VM (`R[0..7]`):**
   - For every `k = 0 .. M - 1`:
     - Build 16-instruction bytecode stream `op[0..15]` and `im[0..15]` deterministically from `key_hi[k]` and `key_lo[k]` (`op[i] = ((i < 8 ? key_hi[k] : key_lo[k]) >> ((i & 7) * 8)) & 15`, `im[i] = ((key_hi[k] ^ key_lo[k]) >> ((i & 7) * 4)) & 255`), except `op[15] = 15` (`HALT`).
     - Initialize `R[0] = key_hi[k]`, `R[1] = key_lo[k]`, `R[2..7] = R[i-2] ^ (i * 0x9E3779B97F4A7C15)`, `ip = 0`, `steps = 0`, `max_steps = 64`.
     - Loop while `steps < 64`: dispatch `op[ip & 15]` across all 16 opcodes `0..15`:
       - `0`: `R[0] = (R[0] + R[1] + im) mod 2^64; ip += 1`
       - `1`: `R[1] = ((R[1] - R[2]) ^ im) mod 2^64; ip += 1`
       - `2`: `R[2] = rotl64(R[2] ^ R[3], (im & 31) + 1); ip += 1`
       - `3`: `R[3] = rotr64(R[3] + R[4], (im & 31) + 1); ip += 1`
       - `4`: `R[4] = (R[4] * (R[5] | 1)) mod 2^64; ip += 1`
       - `5`: `R[5] = ((R[5] ^ (R[6] >> (im & 7))) + im) mod 2^64; ip += 1`
       - `6`: `R[6] = (R[6] + (R[7] & 0xFFFF) + im) mod 2^64; ip += 1`
       - `7`: `R[7] = ((R[7] ^ R[0]) + clz_u64(R[1] | 1)) mod 2^64; ip += 1`
       - `8`: `R[0] = ((R[0] ^ R[4]) + ctz_u64(R[2] | 1)) mod 2^64; ip += 1`
       - `9`: `R[1] = (R[1] + (R[3] ^ R[6])) mod 2^64; ip += 1`
       - `10`: `t = R[0]; R[0] = R[2]; R[2] = R[4]; R[4] = R[6]; R[6] = t ^ im; ip += 1`
       - `11`: `t = R[1]; R[1] = R[3]; R[3] = R[5]; R[5] = R[7]; R[7] = t + im; ip += 1`
       - `12`: `R[2] = (R[0] < R[1]) ? (R[2] + im) : (R[2] ^ im); ip += 1`
       - `13`: `R[3] = ((R[3] ^ (R[3] >> 17)) * 0xBF58476D1CE4E5B9) mod 2^64; ip += 1`
       - `14`: `ip = ((R[0] & 3) != 0) ? ((ip + 1 + (im & 3)) & 15) : ((ip + 1) & 15)`
       - `15`: `break` (`HALT`)
       - `steps += 1`
     - Fold VM output `vm_out = R[0] ^ R[1] ^ R[2] ^ R[3] ^ R[4] ^ R[5] ^ R[6] ^ R[7]` into `key_lo[k] ^= vm_out`, and accumulate `s6_vm_xor ^= vm_out`.
2. **Pure-Source FIPS 180-4 SHA-256 Merkle Seal:**
   - Hash a single canonical byte buffer consisting of:
     - 8-word little-endian header: `(N_FRAMES, M_VALID, f_ovf, f_oob, f_badtag, f_cycle, s5_gh, s6_vm_xor)` (`64` bytes)
     - Followed by 64-byte leaf hashes: partition the sorted+VM-folded `(key_hi[k], key_lo[k])` into blocks of 64 records (1024 bytes per block, zero-padded if last block is partial), hash each block with FIPS 180-4 SHA-256 into a 32-byte leaf digest, and finally compute FIPS 180-4 SHA-256 over `(64-byte header || all 32-byte leaf digests)`!
   - The resulting 32 bytes printed as 64 lowercase hex characters is the **AIEN Crucible Merkle Root**.
