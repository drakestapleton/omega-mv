<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# `seed/verified/`: Formally Verified Proof-Carrying Omega Compiler (`omc_v0 .. omc_v4` + Independent `om_seal`)

This directory contains Omega's pure seeded OM-2 formally verified compiler chain (`omc_v0`, `omc_v1`, `omc_v2`, `omc_v3`, `omc_v4`), the completely independent admission sealer (`om_seal.om`), and the **18-slab zero-axiom Evidentia `OMEV02` proof chain** (`01..18`, `decls=3008`, `227/227` required headline theorems, `1,213` total proved theorems verified by `verify_proofs.sh` `a76d9b1c...`, `axiom_mask=0`, `pinned_root_18=3e63d3b3cd7d100f694f1962694e20ba92ffda7430080b495034d361f18f1c77`). Zero C, zero Python, zero Rust, zero Lean, and zero binary `.omev2` files live under `seed/verified/`.

Normative specification: [`docs/VERIFIED-COMPILER-SPEC.md`](../../docs/VERIFIED-COMPILER-SPEC.md).

## What This Unlocks for You

You get a full compiler ladder written in pure Omega where every output can be tied back to machine-checked proofs with zero axioms, checked in lockstep across two different ISAs (`a64linux` Oracle A + `x86linux` Oracle B), and bootstrapped across four independent starter seeds (`seed0.hex`, `seedB0.b0`, `seed0_x86_64.hex`, `ng`) so no single compiler or emulator can silently inject a backdoor.

**Current honest limits:**
- `Strand 3` (`seed0_x86_64.hex`) and Spark `x86linux` oracle / `omc_v3` `x86linux` executions run under **`QEMU_USER_EMULATION`** (`qemu-x86_64`), never claimed as native x86-64 hardware.
- `a64macos` execution, physical RISC-V execution, physical GB10 GPU execution, and Lean 4 compiler replay are **`NOT_RUN`** on this host.
- `Strand 4 (ng)` builds `omc_v4.om` directly (4-of-4 DDC closure on `omc_v4`), but `ng a64` cannot compile `evidentia_kernel_v2.om` directly yet due to unsupported IR opcode `110` (`host` words).
- `Strand 2 (omB2)` hits `rc=16` on current `ng.src`, so Strand 2 closes via `omB2 -> omc_stage1_B -> omc_stage2_B`.
- `evidentia_store.om` hits `rc=13` on `omc_v4` (beyond `omc_v4`'s minimal `evidentia_kernel_v2.om` subset).
- Irreducible mathematical floor: **Gödel's Second Incompleteness Theorem** plus the explicit **`CollisionResistant` SHA-256 assumption** (`forall` hypothesis in `V4DDC.cakeml_v4_ddc_closure`, never an `axiom`).

---

## Compilers, Sealers, and Suites

| File | Lines | `omega-inspector scan --strict --json` | Role & Verified Status |
|---|---:|---|---|
| `om_seal.om` | `1,822` | `rc=0 CLEAN` (`59` fns, `decl_after_fn=0`, `unbounded_while=0`, `call_cycles=0`) | Independent admission sealer (zero shared source with `omc_v0..v4.om`, only `fn main` shared): FIPS 180-4 SHA-256, `check-base` (`rc=20`), `check-policy` (`rc=73`), `verify-src` (`rc=15`), `verify-elf` (`rc=16`), `check-goals` (`rc=18`), `19/19` selftest |
| `omc_v0.om` / `test_v0.om` | `4,582` / `689` | `rc=4 ZEON_RETRY_TRAP` baseline (`call_cycles=18`/`3`, `zeon_retry_trap=0`, `decl_after_fn=0`, `unbounded_while=0`, `reg_over=0`) | Phase 0/1/2 `CoreOM-0` untrusted self-certifying compiler (`14/14` selftest, `1,236/1,236` 3-way, `626,501/626,501` codec, `100/100` `rv64_sim`, `5/5` raw-`.core`-to-ELF sealed, `9/9` cert attack refusals) |
| `omc_v1.om` / `test_v1.om` / `run_v1.sh` | `7,456` / `1,121` / `381` | `rc=0 CLEAN` (`203` / `39` fns, `decl_after_fn=0`, `unbounded_while=0`, `call_cycles=0`) | Full scalar OM-1 (all 9 types + `void`, traps `1,2,4,5,6,7,14`), multi-fn calls, `OSC1IR v1` wire parity (`106/106` 3-way, `8/8` refusals `20..27`), cross-bound `verify-cert` (`rc=16`), `6/6` mutants caught (`omc_v1=6881f30c...`) |
| `omc_v2.om` / `test_v2.om` / `run_v2.sh` | `8,460` / `828` / `532` | `rc=0 CLEAN` (`207` / `20` fns, `decl_after_fn=0`, `unbounded_while=0`, `call_cycles=0`) | Memory safety (`new`, `global`, `text`, `view`/`edit` non-aliasing slots `0..5`, `layout`, trap `3`), SSA `ΩIR` + `ngcheck_core.oir` (`03e622a7...`), `53/0` `test_v2`, `16/16` fresh-CLI regressions + `7/7` probes, `8/8` mutants (`omc_v2=27cd0f39...`). Honest note: `view <layout>` uses `ac=1` in IR (`IR.md` v9 lacks `REF(STRUCT,1)->REF(STRUCT,0)`) with strict RO `rc=20` in front-end and `slice ac=0` array reads |
| `omc_v3.om` / `test_v3.om` / `run_v3.sh` | `4,650` / `562` / `259` | `rc=0 CLEAN` (`103` / `16` fns, `decl_after_fn=0`, `unbounded_while=0`, `call_cycles=0`) | 5 optimizer passes (const-fold, DCE, tok-epoch CSE, BCE `origin=1`, regalloc+spill), 4-target matrix `28/28` (`a64linux=NATIVE`, `x86linux=QEMU_USER_EMULATION`, `rv64=rv64_sim`, `a64macos=SHA256-CD exec=NOT_RUN`), `oob_vreg`/`no_term` `rc=12` & Mach-O tail/`codeLimit` `rc=16`, `9/9` mutants (`omc_v3=1615b46c...`) |
| `omc_v4.om` / `test_v4.om` / `run_v4.sh` | `3,962` / `261` / `619` | `rc=0 CLEAN` (`134` / `8` fns, `decl_after_fn=0`, `unbounded_while=0`, `call_cycles=0`) | Self-hosting 4-of-4 strand DDC (`omc_v4.om=317eccaa...`, `run_v4.sh=eab57158...`, `s1==s2=b3760da5...`), compiles 12,475-line `evidentia_kernel_v2.om` -> `ev_k2_by_v4` (`c66978da...`, `--selftest` `12/6`, `10/10`, `36/36`, `18/18` slabs), `81/81` independent probes (cross-namespace disjointness, `w`-bit `rotr`, `const` immutability, neg unsigned lit `rc=8`, strict W^X `mapnew` `rc=9`/`55`), `10/10` mutants |
| `seal_v0.sh` / `run_v0.sh` | - | POSIX `sh` | Fail-closed independent sealing & `omc_v0` runner (never runs `omc_v0` to verify its own outputs) |
| `audit_repo_proofs.sh` / `REPO-PROOFS-AUDIT.md` | - | POSIX `sh` (`6b448b28...`) | Dual-ISA audit of all `54/54` tracked repo `.evp` files (`35/35` pos `axiom_mask=0`, `19/19` neg `rc=76`, `27/27` `.omev2` `EXACT_BYTES`, `1/1` tamper `rc=74`) + `90` `.evp` / `49` `.lean` static scan |
| `PROVER.md` | - | Markdown | Dual-ISA `evidentia_kernel_v2_dual` setup (Oracle A `b3f97317...`, Oracle B `c084dad8...`, `evidentia_store` `4cfff47b...`, Spark wrapper `ffa19406...`) |
| `verify_all.sh` | - | POSIX `sh` (`593e9bbb...`) | One-command cold-seeded master gate (`seed0` -> `omc_uni` -> dual-ISA prover -> `01..18` slabs via `SLABS.tsv=2c905f5c...` & `verify_proofs.sh=a76d9b1c...` -> `om_seal` + `v0..v4` -> `54/54` audit -> hygiene) |

---

## Chained Zero-Axiom Evidentia `OMEV02` Proof Slabs (`01..18`)

All 36 `.evp` files (`18` positive + `18` `*-broken.evp`) live under `seed/verified/proofs/` as pure text. Binary `.omev2` slabs (`~250 MiB` total) are generated deterministically into gitignored `build/verified/proofs/`. Every positive slab verifies with `axiom_mask=0` and `declared_axioms=NONE`; every `*-broken.evp` encodes `goals=0` and fails semantically with `rc=76`; 1-byte tamper fails with `rc=74`. Note: `evidentia_store` returns `ST_ERR_INTERNAL=86` if the output `.omev2` already exists, so remove the target path before re-authoring.

| # | Slab | Decls | Own Thms | `omev2_sha256` | `slab_merkle_root` | Key Scope / Red-Team Note |
|---:|---|---:|---:|---|---|---|
| 01 | `01_core_semantics` | 535 | 139 | `79a72d6e...` | `97ee1a82...` | Concrete 64-bit `Word64` `WordOps.inhabited`, `Core.core_deterministic` |
| 02 | `02_lower_sound` | 574 | 5 | `0792ff1a...` | `17087f16...` | `Lower.lower_sound` |
| 03 | `03_codegen_sound` | 777 | 109 | `fa09f4f7...` | `d42545a8...` | `Codegen.codegen_sound` |
| 04 | `04_enc_roundtrip` | 835 | 5 | `91d8b513...` | `236a1f4c...` | `RvCodec.enc_dec_roundtrip` (16 RV64IM-0 insns) |
| 05 | `05_end_to_end_cakeml` | 856 | 14 | `fc470f2d...` | `9837e087...` | `Compiler.compile_end_to_end`, `CakeML.cakeml_ddc_closure`, `thompson_fixpoint_insufficient` |
| 06 | `06_isa_bytes_elf` | 1287 | 210 | `f6f14440...` | `fc98d189...` | `Bytes.compile_words_end_to_end`, 120 B W^X ELF64, `cakeml_elf_ddc_closure` |
| 07 | `07_parser_roundtrip` | 1368 | 33 | `42248978...` | `c201dc54...` | Canonical `CoreTok` round-trip, `Front.full_pipeline_end_to_end` |
| 08 | `08_ascii_lexer_parser` | 1679 | 94 | `8b81ae7b...` | `d6bbeb33...` | Raw ASCII `ByteFront.parseSrc_printSrc_roundtrip`, `Cert.certify_src_to_elf` |
| 09 | `09_word64_ring_euclid` | 1895 | 189 | `a928a6a6...` | `85c09e3b...` | Full `Z/2^64Z` ring + Euclidean `divu`/`remu` |
| 10 | `10_cakeml_sealer_bft` | 2059 | 79 | `de3ce2d2...` | `5cb3679f...` | `concrete_unconditional_elf_soundness`, `bft4_quorum_elf_soundness`, `dual_isa_single_fault_eliminated` |
| 11 | `11_kernel_metatheory` | 2182 | 46 | `2f94d1c0...` | `88eb08f8...` | Internal `CoreTT` safety + `corett_consistent`, `axiom_mask_zero_iff`, `merkle_binds_chain` (honest Gödel boundary) |
| 12 | `12_v1_scalars_arith` | 2419 | 113 | `1a6a55ab...` | `fd193bbf...` | 9 scalar types, signed overflow/div0/shift/cast traps, `lowerSExpr_sound` (`cast_roundtrip` takes both `inRange` hyps) |
| 13 | `13_v1_calls_osc1ir` | 2555 | 37 | `cd2b6097...` | `76f42a40...` | Acyclic calls, stack guard (`trap 6`), `JAL`/`JALR`, `OSC1IR v1` wire parity (`v1_end_to_end_soundness` bundles 8 lemmas; `rv64_lib.om:1463` omits stack guard) |
| 14 | `14_v2_mem_ssa` | 2661 | 34 | `40a9ea05...` | `376ea00c...` | Non-wrapping `chkBounds`/`chkSlice`, `text`/`view` RO (`20`), linear `tok` (`28`), `origin=0/1` (`29`), `bce_elim_preserves_semantics` |
| 15 | `15_v2_ngcheck_core` | 2696 | 19 | `c07ae55b...` | `ae3cb7e4...` | Exact `ngcheck_core.oir` digest `03e622a7...` + pure functional spec matching `NgcheckCoreTheorems.lean` |
| 16 | `16_v3_opts_multiisa` | 2902 | 57 | `5bf4b3d0...` | `3fab2fed...` | 5 opt passes, A64/Mach-O 64 PIE/x86-64 codecs & W^X (`3/3` individual broken `rc=76`; `rv64` branch is literal `5 == 5`, `tamper_invalidates_cd` wraps `natEqb`, `A64.Word`/`X86.Enc` abstract tuples, `adds` `imm=1` sentinel, `bce_*` omit `tok` eq) |
| 17 | `17_v3_translator_extract` | 2952 | 10 | `f44375a4...` | `b6cc937a...` | Universal `translate_sound`, `parse_emit_roundtrip_fuel`, `H_src_correct_discharged`, bundled conjunction `end_to_end_v3_theorem`, `badTranslate_fails_soundness` (`isPow2Nz` checks `mod 2 == 0`; `natAnd`/`natXor` are abstract `Nat` placeholders `a mod (b+1)` / `(a+b) - 2*(a mod (b+1))`) |
| 18 | `18_v4_ddc_closure` | 3008 | 20 | `e6c493fe...` | `3e63d3b3...` | 4-strand DDC, `cakeml_v4_ddc_closure`, `cakeml_v4_ddc_closure_with_extract` (`3/3` individual broken `rc=76`; `CollisionResistant` is injectivity `forall` hyp, `H_acc_step` explicit, `Elf64.emit` over abstract `Word32`, `strandSeedBytes Strand4_Ng = 15` units, inherits Slab `17` placeholder helpers) |

Full 64-hex digests live in [`docs/VERIFIED-COMPILER-SPEC.md`](../../docs/VERIFIED-COMPILER-SPEC.md) §5.1 and `seed/verified/proofs/SLABS.tsv`.

### Documentation Lint Note (`omega-receipt-lint`)

Running `node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js check` across `docs/VERIFIED-COMPILER-SPEC.md`, `seed/verified/README.md`, `seed/verified/REPO-PROOFS-AUDIT.md`, `FOLDERS.md`, and `CONTRIBUTORS.md` returns `LINT_RC=1` (`errors=31 warnings=1`) solely because the schema linter classifies any prose mentioning `"Lean 4"`, `"sorry"`, `"STARK"`, `"BFV"`, or `"GB10"` as a receipt of that domain (zero new external URLs were introduced). We intentionally did **not** fabricate `sorry_count: 0` or `#print axioms []` metadata for historical Lean 4 replay (`NOT_RUN` on this pure-Omega host).

---

## Quick Start

```sh
# Run individual Phase 3 compiler gates:
sh seed/verified/run_v1.sh
sh seed/verified/run_v2.sh
sh seed/verified/run_v3.sh
sh seed/verified/run_v4.sh

# Verify all 18/18 Evidentia OMEV02 slabs (227/227 headline, 1213 total, 18/18 rc=76, 1/1 rc=74):
sh seed/verified/proofs/verify_proofs.sh

# Audit all 54/54 tracked repo .evp files + static zero-axiom scan across 90 .evp + 49 .lean:
sh seed/verified/audit_repo_proofs.sh

# Run full cold-seeded master gate:
sh seed/verified/verify_all.sh

# Seal a single CoreOM-0 program from raw .core bytes (independent om_seal + dual-ISA kernel):
sh seed/verified/seal_v0.sh program.core build/verified/v0/program.sealed.elf
```
