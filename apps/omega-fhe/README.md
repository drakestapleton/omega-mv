<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# `apps/omega-fhe`: Pure Seeded-Omega 128-bit Security RNS/CRT-NTT Ring-LWE / Leveled BFV (`OMFHE1` v2)

> **Plain-English Summary:** Think of a locked glass glovebox where an untrusted worker can add and multiply encrypted numbers without ever opening the lock or holding the key. Wave 6 upgrades `omega-fhe` from its Wave 5 64-degree algebraic prototype to full **128-bit classical security** (`N = 4096`, `log2(Q) = 108.0 <= 109` HE Standard 128-bit bound) using a 2-prime Residue Number System (`Q = q_1 * q_2`) modulo `t = 65537` (`Delta = floor(Q / 65537)`), 4-prime auxiliary CRT-NTT tensor scaling (`P = p_1*p_2*p_3*p_4`, `240` bits `> 228` bits), centered binomial noise `Binomial(40, 1/2) - 20` (`|e_i| <= 20`), and balanced base-`2^18` relinearization (`K = 6`). An independent schoolbook verifier (`fhe_check`) and a machine-checked Lean 4.36.0 proof (`OmegaFheSoundness.lean`) verify canonical `< q_1, < q_2` bounds, 128-bit noise budget accounting, HE Standard 128-bit parameter floors (`exit 76` on weak `N` or oversized `Q`), blind subprocess isolation, and byte-exact decryption modulo `65537`.

---

## Side-by-Side Comparison

| Property | Wave 5 Prototype (algebraic, non-cryptographic) | Wave 6 128-bit Upgrade (`apps/omega-fhe/`) |
|---|---|---|
| **Classical Security** | Toy algebraic prototype (degree 64, 56-bit `q`) | **128-bit HE Standard** (`N = 4096`, `log2(Q) = 107.999998 <= 109`) |
| **Plaintext Space** | `Z_257[X]/(X^64 + 1)` | **`Z_65537[X]/(X^4096 + 1)`** (`t = 65537`, `16`-bit prime) |
| **Ciphertext Modulus** | Single 56-bit prime `q` | **2-prime RNS `Q = q_1 * q_2`** (`q_1, q_2 ≡ 1 mod 8192 * 65537`, `54`-bit primes) |
| **Tensor Scaling** | 2-prime CRT (`~123` bits) | **4-prime auxiliary CRT-NTT `P = p_1*p_2*p_3*p_4`** (`240` bits `> 228` bits), exact 256-bit Garner + div-by-`Q` |
| **Secret & Error** | Sparse `wt(s)=16`, `|e| <= 2` | **Ternary `s ∈ {-1, 0, 1}^4096`**, **`e = Binomial(40, 1/2) - 20`** (`|e_i| <= 20`, `E_FRESH = 163860`) |
| **Noise Accounting** | 64-bit `noiseBound` | **Exact 128-bit `(lo, hi)` `noise` + `budget`** (`log2(MAX_NOISE) = 91.00`, Depth-2 `~77.3b <= 91.0b`, Depth-3 `~105.3b > 91.0b`) |
| **Parameter Floor Gate** | Fixed `N=64` format check | **Fail-closed `NC-PARAM-N` & `NC-PARAM-Q` -> `exit 76` (`WEAK_PARAM`)** enforced after SHA-256 + Ed25519 |
| **Container Format** | `OMFHE1` v1 (`256 B` header) | **`OMFHE1` v2 (`288 B` header)**, `"OMEGA-FHE-BFV-RLWE-128B-V2"`, double SHA-256 + Ed25519 |

---

## Owned Files

- [`apps/omega-fhe/fhe_rlwe.om`](fhe_rlwe.om): Pure seeded OM-2 128-bit RNS/CRT-NTT BFV evaluator, keygen, encryptor, decryptor, `OMFHE1` v2 signer/inspector (`selftest`, `keygen`, `encrypt`, `add`, `sub`, `const-mul`, `mul`, `eval-poly`, `decrypt`, `inspect`).
- [`apps/omega-fhe/fhe_check.om`](fhe_check.om): Independent verifier (zero shared NTT, Montgomery, or eval code) using schoolbook `O(N^2)` cyclotomic decryption over `q_1, q_2`, 2-limb CRT to `Z_Q`, and 128-bit long-division BFV decode (`selftest`, `verify-ct`, `verify-op`, `audit-blind`).
- [`apps/omega-fhe/gate_fhe.om`](gate_fhe.om): Pure seeded OM-2 verification gate checking `omc` SHA-256 pin (`exit 69`), `2x` deterministic Spark `omc` builds (`cmp -s`, zero stderr, static ELF64 with zero `PT_DYNAMIC`), positive cross-binary evaluations, `31` adversarial negative control assertions across `20` scenarios (including `NC-PARAM-N`, `NC-PARAM-Q`, `NC-9b` 128-bit wraparound, `NC-7` natural Depth-3 overflow), and `6` live `omc`-recompiled source mutants.
- [`seed/helix/proofs/OmegaFheSoundness.lean`](../../seed/helix/proofs/OmegaFheSoundness.lean): Machine-checked Lean 4.36.0 soundness proof (`-DwarningAsError=true`, `0` warnings, `0 sorry`, `0 native_decide`, standard core axioms only) with binary `modPow` + proved `modPow_eq_pow_mod`, 2-prime RNS/CRT bijection & roundtrip, 4-prime CRT uniqueness & headroom, `heStd128Valid` parameter-floor theorems, `bfvDecodeCoeff_exact`, `BFVInv` preservation for all BFV ops, and end-to-end Depth-1/Depth-2 exactness + Depth-3 overflow witnesses.
- [`evidence/WAVE6-FHE-RLWE-128B-20261128/`](../../evidence/WAVE6-FHE-RLWE-128B-20261128/RECEIPT.txt): Content-addressed verification receipt (`RECEIPT.txt` and `SHA256SUMS.txt`).

---

## Algebraic Parameters & `OMFHE1` v2 Layout

- **Ring & Plaintext Modulus:** `N = 4096` (`LOG_N = 12`), `t = 65537` (`HALF_T = 32768`), `Delta = floor(Q / 65537)` (`delta_hi = 268431039`, `delta_lo = 17295561747850788864`, `Delta mod q_1 = 274873573376`, `Delta mod q_2 = 274873524224`).
- **2-Prime RNS Modulus Chain (`Q = q_1 * q_2`, `log2(Q) = 107.999998 <= 109`):**
  - `q_1 = 18014389378342913` (`q_1 ≡ 1 mod 8192 * 65537`, `q_1' = 7217667567232344063`)
  - `q_2 = 18014386157068289` (`q_2 ≡ 1 mod 8192 * 65537`, `q_2' = 1001104258444894207`)
  - `inv(q_1) mod q_2 = 15011988458631258`, `Q_hi = 17592165064390`, `Q_lo = 2147171666331631617`.
- **4-Prime Auxiliary CRT-NTT Basis (`P = p_1 * p_2 * p_3 * p_4`, `log2(P) = 240.0 > 228`):**
  - `p_1 = 1152921504606830593`, `p_2 = 1152921504606748673`, `p_3 = 1152921504606683137`, `p_4 = 1152921504606601217`.
- **Noise & Relinearization:** `E_FRESH = 163860`, base `B = 2^18 = 262144`, `RELIN_K = 6`, `MAX_NOISE` (`maxNoise_hi = 134215519`, `maxNoise_lo = 17871152910780170239`, `91.00` bits). Depth-1 `~47.32b`, Depth-2 `~77.32b` (`~13.68b` margin), Depth-3 `~105.32b > 91.00b` (`NC-7` natural overflow -> `exit 75`).
- **`OMFHE1` v2 Fixed Container (`288 B` header + 2-prime RNS payload):**
  - `[0..6)` magic `"OMFHE1"`, `[6..8)` `version = 2`, `[8..12)` `kind` (`1=SK`, `2=EVK`, `3=CT`), `[12..16)` `N = 4096`
  - `[16..24)` `q_1`, `[24..32)` `q_2`, `[32..40)` `t = 65537`
  - `[40..48)` `noise_lo`, `[48..56)` `noise_hi`, `[56..64)` `budget_lo`, `[64..72)` `budget_hi`
  - `[72..76)` `depth`, `[76..80)` `relin_k = 6`, `[80..88)` `pay_bytes` (`SK=65536 B`, `EVK=917504 B`, `CT=131072 B`), `[88..96)` `rns_limbs = 2`
  - `[96..128)` `domain = "OMEGA-FHE-BFV-RLWE-128B-V2"`, `[128..160)` `sha256(payload)`, `[160..192)` `sha256(hdr[0..160) || payload)`
  - `[192..224)` `ed25519_pk`, `[224..288)` `ed25519_sig` over `hdr[0..192)`
- **Exit Codes:** `0=OK`, `1=IO`, `70=FORMAT`, `71=DOMAIN`, `72=SHA`, `73=ED25519`, `74=NONCANON`, `75=NOISE_BUDGET`, `76=WEAK_PARAM`, `77=KIND`, `78=PLAINTEXT`, `80=KEY_LEAK`, `81=MISMATCH`, `82=BLIND_RUN`.

---

## Build & Verify (DGX Spark Linux AArch64)

```bash
# 1. Extract omc (historical landing snapshot sha256: 85b84c6de85083e4d9d2368015c1ddcab3d863aada922be0e63d774dddf23134; current HEAD uses seed/out/omc.sha256)
git -C ~/git/omega-mv.git show main:seed/out/omc > /tmp/fhe-omc && chmod +x /tmp/fhe-omc

# 2. Compile fhe_rlwe, fhe_check, and gate_fhe deterministically
cat si/directives/om2.om seed/ng/sha256.om protocol/omnet/om/sha512/sha512.om \
  protocol/omnet/om/ed25519/ed25519.om protocol/uor-gpu/ed_sign.om \
  apps/omega-fhe/fhe_rlwe.om | /tmp/fhe-omc > /tmp/fhe_rlwe && chmod +x /tmp/fhe_rlwe

cat si/directives/om2.om seed/ng/sha256.om protocol/omnet/om/sha512/sha512.om \
  protocol/omnet/om/ed25519/ed25519.om apps/omega-fhe/fhe_check.om \
  | /tmp/fhe-omc > /tmp/fhe_check && chmod +x /tmp/fhe_check

cat si/directives/om2.om seed/ng/sha256.om protocol/omnet/om/sha512/sha512.om \
  protocol/omnet/om/ed25519/ed25519.om protocol/uor-gpu/ed_sign.om \
  apps/omega-fhe/gate_fhe.om | /tmp/fhe-omc > /tmp/gate_fhe && chmod +x /tmp/gate_fhe

# 3. Run full pure-OM-2 gate (pin + 2x det builds + static ELF + blind audit + 31 attack assertions + 6 OMC mutants)
/tmp/gate_fhe /tmp/fhe-omc . /tmp/fhe-gate-scratch

# 4. Run machine-checked Lean 4.36.0 proof
~/.elan/bin/lean -DwarningAsError=true seed/helix/proofs/OmegaFheSoundness.lean
```

---

## Verification Scope & Honest Status

| Target / Check | Verdict | Scope / Notes |
|---|---|---|
| `seed/out/omc` 2x deterministic build (`fhe_rlwe`, `fhe_check`, `gate_fhe`) | **HOST-VERIFIED (Spark AArch64)** | `cmp -s` exit `0`, zero stderr, `readelf -d` reports `no dynamic section`, historical snapshot pin `85b84c6d...` |
| `gate_fhe` full suite (`OMC_BIN REPO_ROOT SCRATCH`) | **HOST-VERIFIED (Spark AArch64)** | `checks=23`, `attack_controls=31`, `caught=31`, `mutants_killed=6`, `cmp_eq=1`, `hw_writes=0` |
| `seed/helix/proofs/OmegaFheSoundness.lean` | **LEAN-VERIFIED (Lean 4.36.0)** | `-DwarningAsError=true` exit `0`, `0` warnings, `0 sorry`, `0 native_decide`, `axioms: [propext, Classical.choice, Quot.sound]`, `broken_model_controls: neg_ctrl_1..3 & nc_param_* rejected` |
| `tests/gates/run.sh zero-disk-secrets` | **HOST-VERIFIED** | `0` plaintext `.env` findings across `32391` paths |
| GB10 Physical GPU Silicon | **`NOT_RUN`** | Zero GPU device writes (`hw_writes=0`); no UEFI/SPI/driver changes |
