<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# `apps/omega-zk`: Pure Seeded-Omega Goldilocks $F_{p^2}$ 128-Bit STARK / FRI (`OMZK01` v2)

> **Plain-English Summary:** Imagine checking a 32-step math ledger without re-running all 32 steps from scratch: or letting someone hide a bogus step or brute-force a lucky spot check. `omega-zk` acts like a tamper-evident sealed receipt for an entire calculation: it encodes the 32-step cubic MiMC-Fibonacci trace over the 64-bit Goldilocks prime field (`p = 2^64 - 2^32 + 1`), lifts all verifier randomness, out-of-domain checks, composition polynomials, and 6-round FRI folding into the **128-bit quadratic extension field `F_{p^2} = F_p[x]/(x^2 - 7)`**, stamps a **20-bit Proof-of-Work (`pow_nonce`)** before sampling query positions, and opens **`36` queries** by default (`128`-bit conjectured soundness) or **`67` queries** under `--johnson-120` (`120.5`-bit proven Johnson-bound soundness). An independent verifier binary with zero prover state rejects any non-canonical field element (`>= p`), weak security parameter (`76`), failed PoW (`77`), base-field challenge downgrade (`77`), domain mismatch (`77`), forged Merkle sibling (`64`), OOD mismatch (`63`), or FRI degree cheat (`65`) fail-closed.

---

## Side-by-Side Comparison

| Property | Wave 4 (`OMZK01` v1) | Wave 6 (`OMZK01` v2, 128-bit security) |
|---|---|---|
| **Base & Challenge Field** | `F_p` (`p = 2^64 - 2^32 + 1`, ~64-bit challenges) | **`F_{p^2} = F_p[x]/(x^2 - 7)`** (`ext_deg = 2`, `log2(p^2) = 127.9999999993`, `c1 != 0` strictly enforced on all challenges `alpha_0..5`, `zeta`, `gamma_0..4`, `beta_0..5`) |
| **Domain Separation** | `"OMEGA-ZK-STARK-GL64-V1"` | **`"OMEGA-ZK-STARK-GL64-EXT2-X1"`** stored in header (`48..79`) and absorbed via `FS_TAG_DOMAIN = 0` |
| **PoW Grinding** | None | **20-bit Proof-of-Work** (`SHA256("OMEGA-ZK-POW-V2" \|\| fs_state[32] \|\| le64(pow_nonce))` with `>= 20` leading zero bits) absorbed via `FS_TAG_POW = 21` before query sampling |
| **Soundness Modes** | Fixed `16` queries | **Default (`36` queries, `103,128 B`):** `128`-bit conjectured (`74.0`-bit proven Johnson); **`--johnson-120` (`67` queries, `191,416 B`):** `221`-bit conjectured (`120.5`-bit proven Johnson) |
| **Timing & Purity** | Zero floats | Integer `monons` timing (`prove_ms`, `verify_ms`), **100% pure seeded OM-2** (zero C, zero libc, zero floats) + **Lean 4.36.0** |
| **Attack & Mutant Gate** | `18` attack controls (`ATK1..ATK7`), `5` mutants | **`32` attack controls (`ATK1..ATK10`)** + **`8` live OMC mutants** (`exit 76` `WEAK_PARAM`, `exit 77` `POW_FAIL` / `TRANSCRIPT_TAMPER`) |

---

## Files Owned by `omega-zk`

- [`apps/omega-zk/goldilocks_stark.om`](goldilocks_stark.om): Standalone pure-OM-2 Goldilocks `F_{p^2}` STARK/FRI prover, fail-closed verifier, container inspector, and field/NTT/PoW self-test (`selftest`, `prove`, `verify`, `inspect`, `--johnson-120`).
- [`apps/omega-zk/gate_zk.om`](gate_zk.om): Pure-OM-2 verification harness checking `omc` SHA-256 pin (`exit 69` on mismatch), `2x` deterministic `omc` builds, static ELF64 verification (zero `PT_DYNAMIC`), cross-run verification across `stark_1` / `stark_2` in both default (36-query) and `--johnson-120` (67-query) modes, `32` attack controls across `ATK1..ATK10`, and `8` live `omc`-recompiled mutants.
- [`seed/helix/proofs/ZkTranscriptSoundness.lean`](../../seed/helix/proofs/ZkTranscriptSoundness.lean): Machine-checked Lean 4.36.0 proof (`-DwarningAsError=true`, `0` warnings, `0 sorry`, `0 native_decide`, standard axioms only) with structural-fuel `modPow` + proved `modPow_eq_pow_mod`, `by decide` Euler witness `7^((GL_P-1)/2) ≡ -1 (mod GL_P)`, `Fp2` canonicality and ring/inverse identities, `fp2_fri_fold_preserves_eval_pair`, `FS_TAG_DOMAIN` + `FS_TAG_POW` transcript injectivity, `verifyStarkModel` with `NC-1..NC-10`, and broken-model controls.
- [`evidence/WAVE6-ZK-STARK-128B-20261128/`](../../evidence/WAVE6-ZK-STARK-128B-20261128/RECEIPT.txt): Content-addressed verification receipt (`RECEIPT.txt` and `SHA256SUMS.txt`).

---

## `OMZK01` v2 Wire Layout & Exit Codes

- **Header (`600` bytes):** `magic="OMZK01"` (`0..5`), `version=2` (`6..7`), `steps=32` (`8..11`), `domain=256` (`12..15`), `fri_rounds=6` (`16..19`), `queries` (`36`/`67`, `20..23`), `ext_deg=2` (`24..27`), `pow_bits=20` (`28..31`), `mode_flags` (`0`/`1`, `32..35`), `reserved=0` (`36..39`), `coset_s=7` (`40..47`), `domain_sep[32]` (`48..79`), `pow_nonce` (`80..87`), `stmt[6]` (`88..135`), `roots[7*32]` (`136..359`), `ood[5*2]` in `F_{p^2}` (`360..439`), `fri_betas[6*2]` in `F_{p^2}` (`440..535`), `fri_final[4*2]` in `F_{p^2}` (`536..599`).
- **Query Openings (`2,848` bytes/query):** Round-0 trace/comp leaves (`64 B`) + 4 Merkle depth-8 paths (`1,024 B`) + Rounds `1..5` `F_{p^2}` FRI pairs (`160 B`) + 10 Merkle paths of depths `7..3` (`1,600 B`). Total: `103,128 B` (36 queries) or `191,416 B` (67 queries).
- **Exit Codes:** `0` PASS, `1` I/O/CLI, `60` `FORMAT`, `61` `NONCANON`, `62` `STMT`, `63` `OOD`, `64` `MERKLE`, `65` `FRI`, `66` `PROVE`, `76` `WEAK_PARAM`, `77` `POW_FAIL` / `TRANSCRIPT_TAMPER` (prints `reason=POW_FAIL` or `reason=TRANSCRIPT_TAMPER`).

---

## Build & Verify (DGX Spark AArch64 Linux, Pinned `seed/out/omc`)

```bash
# 1. Extract omc (historical landing snapshot sha256: 85b84c6de85083e4d9d2368015c1ddcab3d863aada922be0e63d774dddf23134; current HEAD uses seed/out/omc.sha256)
git -C ~/git/omega-mv.git show main:seed/out/omc > /tmp/zk-omc && chmod +x /tmp/zk-omc

# 2. Build goldilocks_stark and gate_zk deterministically
cat si/directives/om2.om seed/ng/sha256.om apps/omega-zk/goldilocks_stark.om | /tmp/zk-omc > /tmp/zk-stark && chmod +x /tmp/zk-stark
cat si/directives/om2.om seed/ng/sha256.om apps/omega-zk/gate_zk.om | /tmp/zk-omc > /tmp/zk-gate && chmod +x /tmp/zk-gate

# 3. Run standalone prover, verifier, and container inspector (default 128-bit & --johnson-120)
/tmp/zk-stark selftest
/tmp/zk-stark prove --out /tmp/proof36.omzk
/tmp/zk-stark verify --in /tmp/proof36.omzk --x0 3 --y0 5 --c0 11 --delta 7 \
  --out-x 11405389917247412905 --out-y 13819602497355422025
/tmp/zk-stark prove --johnson-120 --out /tmp/proof67.omzk
/tmp/zk-stark verify --johnson-120 --in /tmp/proof67.omzk --x0 3 --y0 5 --c0 11 --delta 7 \
  --out-x 11405389917247412905 --out-y 13819602497355422025
/tmp/zk-stark inspect --in /tmp/proof67.omzk

# 4. Run full pure-OM-2 gate (2x deterministic omc build + 32 attack controls + 8 OMC mutants)
/tmp/zk-gate /tmp/zk-omc . /tmp/zk-gate-scratch

# 5. Machine-checked Lean 4.36.0 proof verification
~/.elan/bin/lean -DwarningAsError=true seed/helix/proofs/ZkTranscriptSoundness.lean
```

---

## Verification Scope & Honest Status

| Target / Check | Verdict | Scope / Notes |
|---|---|---|
| `seed/out/omc` 2x deterministic build (`goldilocks_stark`, `gate_zk`) | **HOST-VERIFIED (Spark AArch64)** | `cmp -s` exit `0`, `0 B` stderr, `readelf -d` reports `no dynamic section`, historical snapshot pin `85b84c6d...` |
| Strict Johnson-120 mode (`--johnson-120`, `fri_queries=67`, `blowup_factor=8`, `pow_grinding_bits=20`) | **HOST-VERIFIED (Spark AArch64)** | `conjectured_soundness_bits=128` (field-capped `F_{p^2}`, raw query+PoW `221`), `proven_johnson_bits=120.5`, `prove_ms=1808`, `verify_ms=27`, `bytes=191416` |
| Fast default mode (`36` queries, `pow_bits=20`) | **HOST-VERIFIED (Spark AArch64)** | `128`-bit conjectured / `74.0`-bit proven Johnson (`prove_ms=127`, `verify_ms=8`, `bytes=103128`; use `--johnson-120` for `>= 100`-bit proven Johnson soundness) |
| `gate_zk` full suite (`OMC_BIN REPO_ROOT SCRATCH`) | **HOST-VERIFIED (Spark AArch64)** | `checks=45`, `attack_controls=32`, `caught=32`, `mutants_killed=8`, `cmp_eq=1`, `hw_writes=0` |
| `seed/helix/proofs/ZkTranscriptSoundness.lean` | **LEAN-VERIFIED (Lean 4.36.0)** | `-DwarningAsError=true` exit `0`, `0` warnings, `0 sorry`, `0 native_decide`, `axioms: [propext, Classical.choice, Quot.sound]`, `broken_model_controls: neg_ctrl_1..10 & broken_models_fail_closed_comparison rejected` |
| GB10 Physical GPU Silicon | GPU Verdict: NOT_RUN | Zero GPU device writes (`hw_writes=0`); no UEFI/SPI/driver changes |
