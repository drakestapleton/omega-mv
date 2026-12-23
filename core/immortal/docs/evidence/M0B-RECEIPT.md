# Milestone 0B (`omega-immortal`) Formal Verification, OSC1IR Lifting, and Binary IR Mutant Receipt

**Verdict:** `PASS`
**Effect:** `100% (4 of 4 formal verification and lifting stages PASS; 51/51 runtime tests PASS)`
**Date (UTC):** `2026-12-12`
**GPU Scope:** `NOT_RUN` (all Lean 4.36.0 formal proofs, canonical `OSC1IR` lifts, native `@ng a64` mutant collider executions, and `om_kernel`/`crumb_ledger`/`rns17_reflect` tests run deterministically on DGX Spark Grace ARMv9 CPU).
**Reproduce:** `timeout 120s bash scripts/lift_0b.sh && timeout 120s sh tests/test_0b.sh`

## What This Unlocks

Milestone 0B locks down the frozen mathematical trust anchor of Immortal Omega so no downstream AI system, compiler optimization, or floating-point accelerator has to be taken on faith. Instead of trusting a large language model or a raw bytecode hash to certify safety, every proof, 17-prime exact near-tie margin check, and failed attempt is bounded by a 1,450-line zero-heap Pure Seeded Omega kernel (`om/om_kernel.om`) backed by machine-checked Lean 4.36.0 proofs (`61` total theorems across standalone specs and mechanically lifted `OSC1IR` bytecode, `sorry_count: 0`, `native_decide_count: 0`, `0` warnings, `14` non-vacuous broken-model negative controls) and a live Grace ARMv9 binary IR mutant collider (`41/45` raw mutants killed, `100.0%` of all `41` non-equivalent mutants). In particular, Amendment #4 is both machine-proved and runtime-enforced: proving bytecode hash identity alone is formally refuted (`neg_ctrl_hash_without_soundness` derives `Form.bot`), while requiring hash identity plus a verified `SOUNDNESS_CERT` crumb in the append-only SHA-256 ledger enforces semantic soundness and consistency (`¬ Derivable L Form.bot`).

---

## Summary Table

| Stage | Scope | Verdict | Verified Key Metrics |
|---|---|---|---|
| Stage 1A | `proofs/RnsSoundness.lean` (`773` lines) | `PASS` | `31` theorems (`25` main + `6` `neg_ctrl_*`), `sorry_count: 0`, `native_decide_count: 0`, `0` warnings |
| Stage 1B | `proofs/OmKernelLaw.lean` (`809` lines) | `PASS` | `22` theorems (`16` main + `6` `neg_ctrl_*`), `sorry_count: 0`, `native_decide_count: 0`, `0` warnings |
| Stage 2 | Production `.om` strict scan & full-module `OSC1IR` | `PASS` | `3/3` `omega-inspector --strict CLEAN`; `om_kernel.om` `1,450 LOC < 1,500`; canonical `OSC1IR` SHA-256 exact parity; honest fail-closed full-CLI `ir-lift` (`rc=4`, `op=80`) and `@ng a64` (`rc=5`, `op=110`) |
| Stage 3 | Verbatim pure safety-core `OSC1IR -> Lean 4.36.0` | `PASS` | `2/2` verbatim slices mechanically lifted via `omega-proc ir-lift`; `8` bytecode theorems (`6` main + `2` `neg_ctrl_*`), `sorry_count: 0`, `native_decide_count: 0`, `0` warnings |
| Stage 4 | Live Grace ARMv9 `@ng a64` Binary IR Mutant Collider | `PASS` | `om_kernel_pure`: `17/17` (`100.0%`); `rns17_pure`: `24/28` (`100.0%` of non-equivalent, `4` mathematically equivalent verified by lifted-IR diff); total `41/45` |
| Runtime | `tests/test_0b.sh` (`om_kernel`, `crumb_ledger`, `rns17_reflect`) | `PASS` | `M0B_TESTS_SUMMARY pass=51 fail=0`, pinned `omc` (`6ac2b1e7...`), `192 KiB` peak RSS on `K=4096` reflection |

---

## Stage 1: Standalone Lean 4.36.0 Formal Verification

Compiler: `/home/drakestapleton/.elan/bin/lean` (`Lean version 4.36.0`, commit `611c117bfaf7b7ae1cfcf246ce6fba31e8f509e9`, standalone zero-Mathlib).
Commands:
- `timeout 120s ~/.elan/bin/lean -DwarningAsError=true proofs/RnsSoundness.lean` -> `exit 0`, `0` errors, `0` warnings
- `timeout 120s ~/.elan/bin/lean -DwarningAsError=true proofs/OmKernelLaw.lean` -> `exit 0`, `0` errors, `0` warnings

### Lean 4 Audit Metadata (Combined Standalone + Lifted Bytecode)

- `sorry_count: 0` (verified both by source scan and `#print axioms`)
- `native_decide_count: 0` (verified both by source scan and `#print axioms`; zero compiler-trust axioms)
- `axioms: [propext, Classical.choice, Quot.sound]` (all `61` `#print axioms` checks across `RnsSoundness.lean` (`31`), `OmKernelLaw.lean` (`22`), `OmKernelPureLifted.lean` (`4`), and `Rns17PureLifted.lean` (`4`) fall strictly within standard Lean core axioms; zero custom `axiom`, `unsafe`, `@[implemented_by]`, or `@[extern]`)
- `broken_model_controls: 14` (all `14` deliberately defective models refuted/verified in the Lean 4.36.0 kernel, proving non-vacuity)
- `negative_controls: 14`

### 1A. `proofs/RnsSoundness.lean` (SHA-256 `3a513b95c65f23c5dfc160629c6bc098f6b9929b6415b8cf20ca4d0d0a9ad54b`)

Model-to-system link: locked to `spec/OMCR01.md` Section 5 and `om/rns17_reflect.om` (`7cdd7a47...`), matching Omega Principia Paper #300 (`FP64_17P`, `doi:10.5281/zenodo.24807457`).

- **17-Prime Eisenstein Bank & Dynamic Range (`rns17_*`):** Proves all 17 primes `[241, 229, 223, 211, 199, 193, 181, 163, 157, 151, 139, 127, 109, 103, 97, 79, 73]` are prime, odd, `p = 1 mod 3`, `gcd(p, 147) = 1`, pairwise coprime, have explicit cube roots of unity `w^2 + w + 1 = 0 mod p`, and multiply to exact `M_17 = 7,733,871,238,033,694,865,888,826,928,552,006,131 = 0x05d17d4aa6b2f448 * 2^64 + 0x0b644b272ec8d1f3 > 2^122.5 > 2^122` (with exact symmetric half-range `0x02e8bea553597a24 * 2^64 + 0x05b22593976468f9`).
- **Wraparound-Free FFN/Logit-Margin Dominance:** Proves per-prime inner-product homomorphism (`dotModP_eq_dotZ_mod`), generalized signed CRT uniqueness (`crt_signed_unique`), end-to-end exact margin reconstruction without wraparound (`rns17_margin_recon_exact_no_wraparound`), and concrete FFN dominance across three regimes: `INT32 x INT32` up to `K = 1,048,576`, `INT48 x INT48` up to `K = 65,536`, and 53-bit `FP64` significands up to `K = 2,912` margin / `5 * 1,165` `st_5` FMM.
- **IEEE-754 / Quantized Inference Error Enclosure (Amendment #4):** Proves exact integer grids (`bf16_exact_256`, `fp32_exact_2pow24`, `fp64_exact_2pow53`), dyadic exponent sign invariance (`dyadicScaleToInt_preserves_sign`), recursive finite-precision rounding enclosure (`fpDotPerturbed_error_enclosure`), input quantization perturbation enclosure (`quant_dot_error_enclosure`), end-to-end RNS-to-IEEE-754 margin sign certification (`rns17_certifies_ieee754_margin_sign`, including `0-ULP` special case), ternary reflector verdict soundness (`reflectMarginVerdict_sound`), and exact `spec/OMCR01.md` Section 5 `mode = 1` (`STRICT_SAFE_MARGIN`) / `mode = 2` (`NEAR_TIE_RNS_OVERRIDE`) soundness (`omcr01_reflect_modes_sound`).
- **6 Broken-Model Negative Controls (`RnsSoundness.lean`):**
  1. `neg_ctrl_underranged_rns3_flips_sign`: under-ranged 3-prime bank (`M_3 = 12,307,147`) silently aliases `x = +10,000,000` to `y = -2,307,147` across all 3 primes while `M_17` separates them.
  2. `neg_ctrl_underranged_rns15_aliases_sign`: dropping `{79, 73}` (`M_15`) fails `K = 64` 52-bit dynamic range and aliases `x = +1` to `y = 1 - M_15 < 0` across all 15 primes.
  3. `neg_ctrl_unguarded_rounding_margin_flips_sign`: omitting the `|recon| > eTot` guard lets a valid IEEE-754 perturbation (`eTot = 5`) flip positive RNS margin `recon = +3` to `mFp = -2 < 0`, while `reflectMarginVerdict` refuses (`indeterminateNearTie`).
  4. `neg_ctrl_ieee_bf16_fp64_lsb_collapses_margin`: concrete IEEE-754 RNE collapse of strict positive margins (`257 > 256` in BF16 and `2^53 + 1 > 2^53` in FP64) to `0`.
  5. `neg_ctrl_noncoprime_moduli_break_crt`: non-coprime moduli `[6, 10]` alias `x = +1` and `y = -29` inside `(-M/2, M/2)`.
  6. `neg_ctrl_quant_noise_flips_margin`: quantization error `etaX = 1` within the proved budget (`<= 40`) flips exact margin `+5` to quantized margin `-14`.

### 1B. `proofs/OmKernelLaw.lean` (SHA-256 `a079b406464c99d8f155e79cf032dbbcfad9fbf6641cdb0a36738bb2711a301c`)

Model-to-system link: locked to `spec/OMCR01.md` Sections 2-4, `om/om_kernel.om` (`8f9583d7...`), and `om/crumb_ledger.om` (`778b2bf9...`).

- **Frozen Logical Core & Packed 64-Bit Terms:** Proves capture-avoiding substitution soundness (`substTerm_eval`, `substForm_holds`), exact 64-bit packed term roundtrip and injectivity (`packTerm64_roundtrip`, `packTerm64_injective` for `[tag:4 | aux:8 | arg0:26 | arg1:26]`), `CrumbKind` code injectivity (`1..5`), layout constant identities (`288 B` header, `1024 * 8 = 8192 B` static VM arena), Amendment #4 positive reflection soundness (`reflect_hash_plus_soundness_cert_sound`), master kernel soundness (`om_kernel_sound` over Hilbert K/S, Modus Ponens, Substitution, Equality Congruence, Peano Structural Induction, and gated `REFLECT_STATIC_VM`), and consistency (`om_kernel_consistent`: `¬ Derivable hashFn certs Form.bot`).
- **Content-Addressed Crumb Ledger & Concrete FIPS 180-4 SHA-256:** Proves append-only chain validity (`ledger_append_preserves_valid`), permanent `REFUSAL_TUPLE` retention (`refusal_tuple_permanent_under_extensions`), full history immutability under collision-resistant chaining (`ledger_history_immutable`), arbitrary 1-bit payload tamper rejection (`flipBitAt_ne`, `crumb_1bit_tamper_rejected`), and exact NIST FIPS 180-4 SHA-256 `"abc"` digest in the Lean 4 kernel (`sha256_nist_abc_exact`).
- **6 Broken-Model Negative Controls (`OmKernelLaw.lean`):**
  1. `neg_ctrl_hash_without_soundness`: concrete malicious reflector passing real FIPS 180-4 SHA-256 hash-identity causes a hash-only kernel (`DerivableHashOnly`) to derive `Form.bot`, whereas guarded `om_kernel` refuses admission and stays consistent.
  2. `neg_ctrl_refusal_and_unverified_cert_rejected`: a `REFUSAL_TUPLE` and an unverified `SOUNDNESS_CERT` (`verified = false`) matching the reflector hash are both rejected by `admitReflectStaticVM`.
  3. `neg_ctrl_arena_overflow_and_trap_refused`: static-arena overflow (`4097 > 4096`) and VM trap (`none`) are rejected even when hash-identity and a verified `SOUNDNESS_CERT` exist.
  4. `neg_ctrl_sha256_omcr01_1bit_tamper`: flipping 1 bit in an `OMCR01` header (`byte 0 bit 0`) or payload (`byte 10 bit 3`) strictly changes its real FIPS 180-4 SHA-256 digest in the Lean 4 kernel.
  5. `neg_ctrl_unchained_ledger_allows_history_rewrite`: dropping `prevHash` chaining lets two ledgers with different histories produce identical tip digests.
  6. `neg_ctrl_broken_mp_derives_bot`: dropping Modus Ponens antecedent verification makes the core calculus inconsistent (`DerivableBrokenMP .bot`).

---

## Stage 2: Full-Module `OSC1IR` Emission, `omega-proc ir-lift`, and `ir-mutate` Audit

Tools: `~/workspace/p2126/bin/ng`, `~/workspace/p2126/bin/ngcheck`, `~/.local/bin/omega-proc`, `~/.local/bin/omega-inspector`.

| Production Unit | LOC | `omega-inspector --strict` | Canonical `OSC1IR` SHA-256 (`ngcheck` == `ir-canon`) | Shape | Direct Full-CLI `omega-proc ir-lift` | Direct Full-CLI `omega-proc ir-mutate` |
|---|---:|---|---|---|---|---|
| `om/om_kernel.om` | `1,450` | `CLEAN` (`rc=0`) | `2b245787ef1bf9f99b4ac5a667a8f53108ffb27b5b7924793cf463b3194b8f17` | `67` fns, `909` blks, `4,437` ops | Fail-closed `rc=4` (`IR_LIFT_UNSUPPORTED op=80`, `chk.slice`) | `105/105` `ngcheck`-valid mutants across `fn 44,48,54,55` (`rule_mp`, `sc_find_verified`, `reflect_commit`, `rule_reflect_vm`) |
| `om/rns17_reflect.om` | `1,028` | `CLEAN` (`rc=0`) | `54dec3c720452beab4e6b89a81a470de043cf2b3b06b2d1ff7ce0a00d1cd4cb0` | `54` fns, `361` blks, `3,437` ops | Fail-closed `rc=4` (`IR_LIFT_UNSUPPORTED op=80`, `chk.slice`) | `38/38` `ngcheck`-valid mutants across `fn 9,10,18,44` (`u128_gt`, `u128_ge`, `mod_inv`, `oracle_matches_crt`) |
| `om/crumb_ledger.om` | `1,111` | `CLEAN` (`rc=0`) | `54be69d6fc611273f3b49a83e659aabe8c58fba98c2ede6d2bc0be85252d508f` | `47` fns, `668` blks, `3,655` ops | Fail-closed `rc=4` (`IR_LIFT_UNSUPPORTED op=80`, `chk.slice`) | Supported (`rc=0`); CLI host I/O blocks `@ng a64` (`rc=5`, `op=110`) |

**Honest Tool Boundary on Full Monolithic CLIs:**
- All three unmodified production `.om` modules emit valid canonical `OSC1IR` (`version=9`, `ngcheck ACCEPT` matching `omega-proc ir-canon` bit-exact) and generate `ngcheck`-valid binary IR mutants via `omega-proc ir-mutate`.
- Because these full CLI executables perform host file/CLI I/O (`op=110 host`) and bounded byte-slice views (`op=80 chk.slice`), `omega-proc ir-lift` fails closed (`rc=4`, `IR_LIFT_UNSUPPORTED op=80`) and `@ng a64` fails closed (`rc=5`, `a64: unsupported 110`) on the monolithic modules. Native production binaries are compiled via pinned `omc` (`6ac2b1e7...`) and verified by `tests/test_0b.sh` (`51/51 PASS`).

---

## Stages 3 & 4: Verbatim Pure Safety-Core `OSC1IR -> Lean 4.36.0` Lifting & Live AArch64 Mutant Collider

To obtain live machine-checked bytecode-to-Lean proofs and live Grace ARMv9 `@ng a64` mutant extinction without editing `om/*.om`, `scripts/lift_0b.sh` slices pure scalar functions verbatim (via read-only `sed`) directly from `om/om_kernel.om` and `om/rns17_reflect.om`:

| Verbatim Pure Slice | Source Lines (Read-Only) | Canonical `OSC1IR` SHA-256 | `omega-proc ir-lift` + Lean 4.36.0 | Live Grace ARMv9 `@ng a64` Mutant Collider |
|---|---|---|---|---|
| `om_kernel_pure` (`pack_term`, `t_tag`, `t_a0`, `t_a1`, `k_hash64`) | `om/om_kernel.om` `L562-576, L592-599` | `c465e175c95b9aab7372f023231dce6e50d8d088176082a282146fca59246dda` (`6` fns, `48` blks, `165` ops) | `PASS` (`4` lifted bytecode theorems incl. `neg_ctrl_lifted_pack_term_overflow_wraps`, `sorry_count: 0`, `native_decide_count: 0`, `0` warnings) | **`17 / 17` killed (`100.0%`, `0` survived)** (`fn 0`: `7/7`, `fn 1`: `1/1`, `fn 2`: `2/2`, `fn 3`: `1/1`, `fn 4`: `6/6`) |
| `rns17_pure` (`u128_gt`, `u128_ge`, `mod_inv`) | `om/rns17_reflect.om` `L206-217, L314-324` | `abae99f7f2798e3e8d926dcfcb3227181e3342e5361ed5ca9a7505e05770e9db` (`4` fns, `95` blks, `278` ops) | `PASS` (`4` lifted bytecode theorems incl. `neg_ctrl_lifted_u128_gt_rejects_equal`, `sorry_count: 0`, `native_decide_count: 0`, `0` warnings) | **`24 / 28` killed (`100.0%` of all `24` non-equivalent; `4` equivalent)** (`fn 0`: `5/6`, `fn 1`: `5/6`, `fn 2`: `14/16`) |

**Classification of the `4` Surviving `rns17_pure` Mutants (Verified by Lifted-IR Diff):**
1. `fn=0` (`u128_gt`) `m_2_c0`: `ahi > bhi` mutated to `ahi >= bhi` inside the guarded `if ahi != bhi` branch (mathematically equivalent: `ahi != bhi -> (ahi > bhi <-> ahi >= bhi)`).
2. `fn=1` (`u128_ge`) `m_2_c0`: `ahi > bhi` mutated to `ahi >= bhi` inside the guarded `if ahi != bhi` branch (mathematically equivalent).
3. `fn=2` (`mod_inv`) `m_0_c1`: loop variable initialization `b = 0` mutated to `b = 1` (mathematically equivalent: `b = 0` is skipped by `if gt b 0`).
4. `fn=2` (`mod_inv`) `m_7_c0`: guard `b > 0` mutated to `b >= 0` (mathematically equivalent for all `p >= 2`: `(x * 0) % p = 0 != 1`).

---

## Verified File Digests (Milestone 0B Formal Verification & Runtime Closure)

| File | SHA-256 | Role |
|---|---|---|
| `proofs/RnsSoundness.lean` | `3a513b95c65f23c5dfc160629c6bc098f6b9929b6415b8cf20ca4d0d0a9ad54b` | Standalone Lean 4.36.0 17-prime RNS + IEEE-754 bridge (`31` theorems, `6` `neg_ctrl_*`) |
| `proofs/OmKernelLaw.lean` | `a079b406464c99d8f155e79cf032dbbcfad9fbf6641cdb0a36738bb2711a301c` | Standalone Lean 4.36.0 frozen `om-kernel` + Amendment #4 + SHA-256 ledger (`22` theorems, `6` `neg_ctrl_*`) |
| `scripts/lift_0b.sh` | `d852d8e8a811aad29403bb4ac4f16b89ea261a4e52ab06e1c6d3f94ca2e2304f` | Reproducible 4-stage Lean + `OSC1IR` lifting + live Grace ARMv9 mutant collider gate |
| `om/om_kernel.om` | `8f9583d7d13c5d1e7df7ad82af742382bc6a2f7df2d4aec1d93b7b44149b5724` | Frozen Pure-OM-2 logical checker + `REFLECT_STATIC_VM` (`1,450 LOC < 1,500`, read-only audited) |
| `om/crumb_ledger.om` | `778b2bf92daf9b248857c0766de5552d098178bdbb1bfbd4515f6923181ebb15` | Pure-OM-2 content-addressed `OMCR01` ledger (`1,111 LOC`, read-only audited) |
| `om/rns17_reflect.om` | `7cdd7a4701d6fa96394664f733736db46a19db5b53df7bdda5cc30cd1a2ab00a` | Pure-OM-2 17-prime RNS static-arena reflector (`1,028 LOC`, read-only audited) |
| `spec/OMCR01.md` | `185a43eab3eebf235b04b1536f4ab45f7d817339a3847196c691ec7a77eadace` | Locked `OMCR01` / `OMPF01` / `RNS17` binary specification (read-only audited) |
| `tests/test_0b.sh` | `66b1a0ee7d17dc78bd50098ca5cb4a8b226fd907fb67a01d5223844a546a269e` | Milestone 0B runtime & negative-control test suite (`51/51 PASS`) |

## Honest Scope Boundary

- Standalone Lean 4.36.0 proofs (`proofs/RnsSoundness.lean`, `proofs/OmKernelLaw.lean`) verify the formal mathematical models anchored to the exact constants, prime bank, packed bitfields, and reflection rules of `spec/OMCR01.md`, `om/om_kernel.om`, `om/crumb_ledger.om`, and `om/rns17_reflect.om`.
- Direct `omega-proc ir-lift` and `@ng a64` bytecode verification covers the verbatim pure scalar cores (`pack_term`, `t_tag`, `t_a0`, `t_a1`, `k_hash64`, `u128_gt`, `u128_ge`, `mod_inv`). Full monolithic CLI modules fail closed in `ir-lift` (`op=80 chk.slice`) and `@ng a64` (`op=110 host`) and are qualified end-to-end as pinned-`omc` native AArch64 binaries via `tests/test_0b.sh` (`51/51 PASS`).
- No GPU workloads were executed (`GPU Scope: NOT_RUN`), and no files outside Milestone 0B formal verification (`proofs/`, `scripts/lift_0b.sh`, `docs/evidence/M0B-RECEIPT.md`) were modified.
