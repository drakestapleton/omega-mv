<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Verified Compiler Specification (`omc_v0` .. `omc_v4` + Independent `om_seal`)

```text
Document:   docs/VERIFIED-COMPILER-SPEC.md
Status:     Phase 0 + Phase 1 Seam Closure + Phase 2 Premise Elimination + Phase 3 Full Pipeline (v1..v4, Slabs 01..18)
            (Raw ASCII .core Bytes -> CoreOM-0 -> omc_v1..omc_v4 -> 18 Zero-Axiom OMEV02 Slabs -> 4-Strand DDC Closure)
Language:   Pure Seeded OM-2 (zero C, zero Python, zero Rust, zero Lean under seed/verified/)
Prover:     Dual-ISA Evidentia OMEV02 (evidentia_kernel_v2_dual: unmodified a64linux + x86linux in lockstep; --no-axioms, zero axioms)
Sealer:     Independent pure seeded OM-2 om_seal.om (ZERO shared code with omc_v0..v4.om) + seal_v0.sh
Targets:    RV64IM (W^X ELF64 EM_RISCV=243, p_flags=5, 120 B), a64linux (EM_AARCH64=183, 176 B),
            x86linux (EM_X86_64=62, 176 B), a64macos (Mach-O 64 PIE + CS_CodeDirectory SHA-256; exec=NOT_RUN)
MasterGate: sh seed/verified/verify_all.sh (cold seed0 -> omc_uni -> dual-ISA prover -> 18 slabs -> om_seal + v0..v4 -> 54-repo-.evp audit)
```

---

## 0. What This Unlocks for You

You can compile real programs (not just toy calculators) from plain source bytes to native machine code without trusting the compiler that built them, and without trusting a single CPU or emulator to check the math. Think of it like a shipping dock where every crate carries its own sealed manifest, two independent inspectors on different hardware designs verify the seal with zero shortcuts, and even the compiler itself is cross-built from four independent minimal starter seeds so a single hidden backdoor cannot survive unnoticed.

Concrete outcomes on this branch:
- **Five pure-Omega compilers (`omc_v0` .. `omc_v4`) plus one completely independent sealer (`om_seal.om`)**: `36,184` total lines under `seed/verified/` (zero C, Python, Rust, or Lean), covering full scalar arithmetic and calls (`omc_v1`), memory safety and SSA `ΩIR` (`omc_v2`), 5 optimizer passes and 4-target code emission (`omc_v3`), and self-hosting 4-strand compilation of the real 12,475-line `evidentia_kernel_v2.om` proof checker (`omc_v4`).
- **18 chained zero-axiom Evidentia `OMEV02` slabs (`01..18`)**: `3,008` kernel declarations, `227/227` required headline theorems (`1,213` total proved theorems in the `verify_proofs.sh` goals catalog; `1,247` `.evp` `theorem` lines), `axiom_mask=0` (`declared_axioms=NONE`), `18/18` broken-proof controls rejected with `rc=76`, and 1-byte certificate tamper rejected with `rc=74` (`final_root=3e63d3b3cd7d100f694f1962694e20ba92ffda7430080b495034d361f18f1c77`).
- **Repository-wide zero-axiom proof audit (`audit_repo_proofs.sh`)**: `54/54` tracked repo `.evp` files outside `evidence/` and `seed/verified/` verified live (`35/35` positive `axiom_mask=0`, `19/19` negative `rc=76`, `27/27` committed `.omev2` byte-exact, `1/1` tamper `rc=74`), plus `0` forbidden keywords across `90` `.evp` files (`54` repo + `36` `seed/verified/proofs/` + `2` upstream native bases) and `49` historical `.lean` files (Lean 4 replay is `NOT_RUN`).
- **Honest limits up front**: `Strand 3` and Spark `x86` checks run under `QEMU_USER_EMULATION`; macOS binary execution, physical RISC-V, physical GB10 GPU, and Lean 4 replay are `NOT_RUN`; `Strand 4 (ng)` compiles `omc_v4.om` directly but cannot yet compile `evidentia_kernel_v2.om` directly due to unsupported IR opcode `110` (`host` words); `Strand 2 (omB2)` cannot parse current `ng.src` directly; `evidentia_store.om` is beyond `omc_v4`'s minimal subset; and Gödel's Second Incompleteness Theorem plus SHA-256 `CollisionResistant` (kept as an explicit `forall` hypothesis, never an `axiom`) remain the irreducible floor.

---

## 1. Purpose, Design Principles, and Honest TCB Disclosure

This specification covers the **Phase 0 vertical slice + Phase 1 seam closure + Phase 2 premise elimination (`omc_v0` + `om_seal`) + Phase 3 full compiler & 18-slab proof chain (`omc_v1 .. omc_v4`, slabs `12..18`)** of a CompCert/CakeML-style formally verified, proof-carrying Omega compiler:

```text
Raw ASCII .core Source Bytes on Disk (Core.List@1 Byte)
   │  ByteFront.parseSrcBytes  [proved: 08 - ByteFront.parseSrc_printSrc_roundtrip, printSrc_injective, bytes_to_elf_end_to_end]
   │  (independent om_seal verify-src asserts Cert.srcBytes == raw <in.core> bytes, rc=15)
   ▼
CoreOM-0 (deterministic u64 integer language + WfStmtFull; full Z/2^64Z ring & Euclidean divu)
   │  Lower.lowerStmt          [proved: 01, 02, 09 - Lower.lower_sound, Arith64.{add,sub,mul,cmp,divu_euclid_*}]
   ▼
ΩIR-0 (total-ALU stack IR + explicit CHK_DIVZ / CHK_FUEL traps)
   │  Codegen.codegenProg      [proved: 03 - Codegen.codegen_sound]
   ▼
RV64IM-0 (16-insn RISC-V 64IM subset, exact 32-bit codec)
   │  Bytes.compileToWords     [proved: 04, 06 - RvCodec.enc_dec_roundtrip, Bytes.compile_words_end_to_end]
   ▼
Raw 32-Bit Machine Words (fetched + decoded via RvCodec.decode on every step)
   │  Elf64.emit               [proved: 06 - Elf64.emit_is_wx, Elf64.rwx_rejected, Elf64.compile_elf_end_to_end]
   ▼
Static 120-Byte W^X Linux ELF64 (EM_RISCV=243, p_flags=5, RWX p_flags=7 rejected)
   │  omc_v0 cert (untrusted producer) -> independent om_seal.om + seal_v0.sh + evidentia_kernel_v2_dual --no-axioms
   │  [proved: 10, 11 - Sealer.dual_isa_single_fault_eliminated, Sealer.admit_src_to_elf_sound, KernelMeta.corett_consistent]
   ▼
Sealed 0500 Proof-Carrying RV64IM ELF64 Binary executed on unmodified seed/rv64/rv64_sim.om
```

Every architectural choice aligns directly with Omega's normative contracts:
- **Language semantics & traps:** `docs/one_layer/OMEGESE.md` (§3, §4, §9.1, §9.3): deterministic evaluation, wrapping unsigned `ulong` arithmetic, explicit trap codes `1..7` (`div` by zero -> trap `2`; `while ... bound N` overrun -> trap `4`; exit status `100 + code`).
- **IR principles:** `seed/ng/IR.md` (§1, §7.9): arithmetic ops are total and never trap; traps originate exclusively from explicit check operations (`IR_CHK_DIVZ`, `IR_CHK_FUEL`, `IR_TRAP`).
- **RV64IM ISA & simulator:** `seed/rv64/rv64_lib.om` and `seed/rv64/rv64_sim.om`: identical 32-bit bitfields, register conventions, strict W^X ELF64 header (`p_flags = 5`), stack window `[0x7ff00000, 0x7ff10000)`, and `ecall a7=93` halt protocol.
- **Proof discipline (`AGENTS.md`):** 100% pure **Evidentia `OMEV02`** (`.evp` -> `.omev2` checked by `evidentia_kernel_v2_dual --verify-v2 --no-axioms`, empty initial environment, **zero axioms**, **zero `sorry`**, **zero `opaque`**, **zero new Lean kernels**), with mandatory broken negative controls (`*-broken.evp`, rejected `rc=76`) for every proof module plus 1-byte certificate tamper detection (`rc=74`).

### 1.1 Honest Scope, Phase 2 Premise Elimination (A-E), Phase 3 (`omc_v1..v4`), & Irreducible TCB Boundary

Per Omega's verification discipline, we state explicitly every theorem **mechanically proved** (including all five Phase 2 premises eliminated across Modules `08..11`, independent `om_seal.om`, Phase 3 Modules `12..18`, and the `54`-`.evp` repository audit) alongside the **irreducible mathematical and physical TCB boundary** that honestly remains:

| Layer | Verification Status | Mechanism & Honest Boundary |
|---|---|---|
| Core semantics, `lower`, `codegen`, `encode`/`decode`, and `compile` (`01`..`05.evp`) | **PROVED (zero-axiom `OMEV02`)** | Universal structural induction over all `CoreOM-0` ASTs, `ΩIR-0` IRs, environments, loop bounds, and all 16 RV64IM-0 instructions/bitfields (`axiom_mask=0`, concrete `Word64` witness). |
| Concrete `RvInsn -> Word32 -> W^X ELF64` byte semantics & ELF-level DDC (`06_isa_bytes_elf.evp`) | **PROVED (zero-axiom `OMEV02`)** | Seam 1 closure: `Bytes.stepWord` fetches raw `Word32` + calls `RvCodec.decode`; general 6-bit `shamt6` `SLLI` + exact `ECALL` `a0 = 100 + code` trap check; byte-for-byte 120-byte strict W^X ELF64 header (`p_flags=5`, `EM_RISCV=243`, `entry=0x400078`, RWX `p_flags=7` rejected); universal `Bytes.compile_words_end_to_end`, `Elf64.compile_elf_end_to_end`, and `CakeML.cakeml_elf_ddc_closure`. |
| Canonical token parser/printer round-trip & full pipeline (`07_parser_roundtrip.evp`) | **PROVED (zero-axiom `OMEV02`)** | Seam 2 closure: universal `Front.parseExpr_printExpr`, `Front.parseStmt_printStmt`, `Front.parseProg_printStmt`, `Front.printStmt_injective`, `Front.full_pipeline_end_to_end`, and per-binary `Cert.certify_elf*`. |
| **Premise A eliminated:** Raw ASCII `.core` Byte Lexer/Parser (`08_ascii_lexer_parser.evp`) | **PROVED (zero-axiom `OMEV02`)** | Universal byte-level lexer/parser (`ByteFront.lexBytes`, `ByteFront.parseSrcBytes`, `ByteFront.printSrcBytes`, `ByteFront.compileSrcBytes`) operating directly on `Core.List@1 Byte` ASCII bytes (`0x0a`/`0x20`/`0x09`/`0x0d`, `note` comments, decimal `u64` with `0x1999999999999999` overflow guard, `0x<16hex>`, right-nested `SSeq`, `begin..end`). Proves unconditional `ByteFront.parseSrc_printSrc_roundtrip` (`forall s : CoreStmt Word64`), `ByteFront.printSrc_injective`, `ByteFront.bytes_to_elf_end_to_end`, `Cert.certify_src_to_elf`, `5/5` live `rfl` raw-ASCII witnesses matching the real `.core` files (`gcd`, `arith_branch`, `wrap64`, `divz`, `loop_overrun`), and `7/7` fail-closed malformed-ASCII refusals. |
| **Premise B eliminated:** Complete 64-Bit Ring & Euclidean Division (`09_word64_ring_euclid.evp`) | **PROVED (zero-axiom `OMEV02`)** | `+189` universal theorems in `Arith64.*` over `01`'s exact `Word64.{add,sub,mul,divu,cmp,ltu,divByte}`: complete Abelian group & commutative ring $\mathbb{Z}/2^{64}\mathbb{Z}$ (`add_comm/assoc`, `sub_self`, `sub_add_cancel`, `add_sub_cancel`, `mul_zero/one/comm/assoc/add_dist_l/r`), strict total order (`cmp`/`ltu`), AND exact 64-bit restoring Euclidean division (`Arith64.divStep_euclid_inv`, `Arith64.divu_euclid_rem_lt`, `Arith64.divu_euclid_eq`, `divu_euclid_unique_q/r`) for ALL `a, b : Word64` (`b != 0`, including `b >= 2^63`). |
| **Premise C eliminated:** Unconditional CakeML/DDC Model, `N=4, f=1` BFT Quorum, & Formal Sealer Admission (`10_cakeml_sealer_bft.evp`) | **PROVED (zero-axiom `OMEV02`)** | Proves `CakeML.concrete_H_{src_correct,T_accurate,ddc_eq}` on an explicit concrete compiler model and instantiates `CakeML.cakeml_elf_ddc_closure` with zero open hypotheses (`CakeML.concrete_unconditional_elf_soundness`); proves `N=4, f=1` 3-of-4 BFT quorum ELF soundness (`CakeML.bft4_quorum_elf_soundness`); proves dual-ISA single-fault elimination (`Sealer.dual_isa_single_fault_eliminated`), end-to-end admission soundness (`Sealer.admit_src_to_elf_sound` invoking `Cert.certify_src_to_elf` on `diskSrc`/`diskElf`), universal attack-refusal theorems (`Sealer.reject_*`), and necessity refutations (`Sealer.no_goal_pin_insufficient`, `Sealer.single_oracle_insufficient`). |
| **Premise D formalized internally:** `OMEV02` Kernel Meta-Theory (`11_kernel_metatheory.evp`) | **PROVED INTERNALLY (MetaCoq/Candle-style, zero-axiom `OMEV02`)** | Proves universe stratification (`KernelMeta.univ_irrefl`, `univ_trans`), `CoreTT` type safety (`corett_renaming`, `corett_weakening`, `corett_subst_pres`, `corett_subject_reduction`, `corett_progress`), denotational soundness & empty-context consistency (`corett_soundness_model`, `corett_consistent : forall t, HasType Nil t TBot -> Core.Void`), `axiom_mask = 0` iff no axioms (`axiom_mask_zero_iff`, `unchecked_axiom_inconsistent`), and Merkle-DAG binding (`merkle_binds_chain` under explicit `CollisionResistant h`). **Honest Gödel boundary below.** |
| **Premise E eliminated:** Independent Sealer & Raw-`.core`-to-ELF Bridge (`om_seal.om` + `omc_v0 cert` + `seal_v0.sh`) | **PROVED PER-BINARY (zero-axiom `OMEV02`, `omc_v0` fully outside TCB)** | `omc_v0.om` is strictly an untrusted producer emitting raw `Cert.srcBytes`, `Cert.src_parse_exact`, `Cert.wf`, `Cert.words_exact`, `Cert.elf_exact`, `Cert.is_wx`, and `Cert.soundness` (derived from `Cert.certify_src_to_elf`) extending `11_kernel_metatheory.omev2`. A completely independent `1,822`-line pure seeded OM-2 admission binary **`seed/verified/om_seal.om`** (ZERO shared source code with `omc_v0.om`) checks base slab SHA-256 (`rc=20`), zero-axiom policy (`rc=73`), exact byte equality `Cert.srcBytes == <in.core>` (`rc=15`), exact byte equality `Cert.elfBytes == <staging.elf>` (`rc=16`), and all 7 canonical goal type SHA-256s (`rc=18`), followed by dual-ISA `evidentia_kernel_v2_dual --no-axioms` (`axiom_mask=0`) before `chmod 0500` atomic sealing. **Removes ALL of `omc_v0.om` (lexer, parser, lowering, codegen, encoder, ELF framing, and cert generator) from the TCB of every sealed output.** `om_seal.om` itself remains a small, independently audited admission binary in the TCB. |
| **Phase 3 Slabs `12..13`:** Full Scalar OM-1 + Calls + OSC1IR v1 (`omc_v1.om`) | **PROVED (zero-axiom `OMEV02`) & VERIFIED** | `omc_v1.om` (`7,456` lines, inspector `CLEAN`, `6/6` mutants incl. `verify-cert` cross-swap binding `rc=16`). Slabs `12` (`2,419` decls, `113` thms) and `13` (`2,555` decls, `37` thms) prove all 9 scalar types, signed overflow/div0/shift/cast traps, acyclic calls, `ra`/`s0`/`sp` preservation, `JAL`/`JALR`, stack-limit guard (`trap 6`), and `OSC1IR v1` wire parity (`20..27`). Honest notes: `13`'s `v1_end_to_end_soundness` is a conjunction of 8 proved lemmas; `decU16LE`/`readU8` omit `< 256` bounds and `decOscInsn` omits `nargs <= 6` / `1 <= trap_code <= 14` (enforced in `rv_dec_insn`); `rv64_lib.om:1463` omits runtime stack guard `trap 6` modeled by `execPrologueGuard`. |
| **Phase 3 Slabs `14..15`:** Memory Safety + SSA `ΩIR` + `ngcheck_core` (`omc_v2.om`) | **PROVED (zero-axiom `OMEV02`) & VERIFIED** | `omc_v2.om` (`8,460` lines, inspector `CLEAN`, `8/8` mutants, `16/16` fresh-CLI red-team regressions + `7/7` extra probes PASS). Slabs `14` (`2,661` decls, `34` thms) and `15` (`2,696` decls, `19` thms) prove block/offset memory safety (`new`/`global`/`text`/`view`/`edit`, non-aliasing, `tok` ordering `28`, `origin=0/1` facts `29`, `chk.bounds` without wrap bug) and `ngcheck_core.oir` (`03e622a7...`) functional spec matching `NgcheckCoreTheorems.lean`. Honest notes: `IR.md` v9 lacks `REF(STRUCT,1)->REF(STRUCT,0)` narrowing, so `view <layout>` uses `ac=1` in IR while enforcing strict RO (`rc=20`) in the front-end and narrowing array reads via `slice ac=0`; `14`'s `v2_end_to_end_soundness` bundles 6 refusal lemmas and `stepTok` models a linear single-path counter; `15` proves the pure functional spec (`Word64` for `pow2_nz`, exact `Nat` for the rest) rather than lifting `.oir` bytecode. |
| **Phase 3 Slabs `16..17`:** Verified Optimizations, Multi-ISA Codecs & Proof-Producing Extractor (`omc_v3.om`) | **PROVED (zero-axiom `OMEV02`) & VERIFIED** | `omc_v3.om` (`4,650` lines, inspector `CLEAN`, `28/28` multi-ISA matrix, `9/9` mutants incl. red-team regressions `oob_vreg`, `no_term`, `macho trailing`, `bad codeLimit`). Slabs `16` (`2,902` decls, `57` thms, `3/3` individual broken `rc=76`) and `17` (`2,952` decls, `10` thms, broken `rc=76`) prove all 5 optimizer passes, AArch64/Mach-O 64 PIE (`0xFEEDFACF`, `0xFADE0CC0`, `0xFADE0C02`, `svc #0x80`)/x86-64 codecs & W^X headers, universal `Extract.translate_sound`, `parse_emit_roundtrip_fuel`, `H_src_correct_discharged`, `end_to_end_v3_theorem`, and `badTranslate_fails_soundness`. Honest red-team notes (`#77`): in Slab `16`, `Opt.targetPolicyOk Opt.Target.rv64` is a literal `5 == 5` placeholder (does not call `Elf64.emit_is_wx` / `EM_RISCV=243`), `MachO.tamper_invalidates_cd` is an identity wrapper around `natEqb`, `A64.Word`/`X86.Enc` are abstract opcode-header tuples (not packed bitfields), `adds` overflow uses an `imm=1` sentinel, and `bce_sound_guarded` vs `bce_guard_no_trap3` prove trap-3 absence without equating `tok` epoch. In Slab `17`, `Extract.isPow2Nz` currently checks non-zero evenness (`mod 2 == 0`), `Extract.natAnd`/`Extract.natXor` are abstract `Nat` placeholder ops (`a mod (b+1)` and `(a+b) - 2*(a mod (b+1))`) rather than bitwise `AND`/`XOR`, and `end_to_end_v3_theorem` is a bundled conjunction of `translate_sound` and `Opt.multi_isa_soundness`. `a64macos` execution is `NOT_RUN`; `x86linux` runs under `QEMU_USER_EMULATION` on `aarch64`. |
| **Phase 3 Slab `18`:** Self-Hosting `omc_v4.om` & 4-Strand Helix DDC Closure | **PROVED (zero-axiom `OMEV02`) & VERIFIED** | `omc_v4.om` (`3,962` lines, `317eccaa...`, inspector `CLEAN`, `81/81` independent adversarial probes, `10/10` mutants). 4-of-4 strands (`seed0.hex`, `seedB0.b0`, `seed0_x86_64.hex`, `ng`) build bit-exact `omc_v4_s1 == omc_v4_s2` (`b3760da5...`), which compiles the real 12,475-line `evidentia_kernel_v2.om` 2x bit-exact into `ev_k2_by_v4` (`c66978da...`, `--selftest` `12/6`, `10/10`, `36/36`). Slab `18` (`3,008` decls, `20` thms, `3/3` individual broken `rc=76`) proves `V4DDC.cakeml_v4_ddc_closure` and `cakeml_v4_ddc_closure_with_extract` (composing Slab `17`'s `Extract.H_src_correct_discharged`) plus 5 negative meta-theorems. Honest red-team notes (`#78`): `V4DDC.CollisionResistant` is formalized as mathematical injectivity (`h(a)=h(b) -> a=b`, stronger than computational collision resistance) and passed solely as an explicit `forall` hypothesis (never an axiom); `cakeml_v4_ddc_closure_with_extract` keeps `H_acc_step` as an explicit `forall` hypothesis and ranges `Elf64.emit ws` over abstract `Word32` lists (not `c1`'s raw ELF bytes); `strandSeedBytes Strand4_Ng = 15` stores the `ng.units` file count (`15` units), not byte size; Slab `17`'s placeholder `isPow2Nz`/`natAnd`/`natXor` flow into `with_extract`. Additional limits: `Strand 4 (ng)` lacks IR opcode `110` (`host` words) so it cannot compile `evidentia_kernel_v2.om` directly; `Strand 2 (omB2)` fails `rc=16` on current `ng.src`; `evidentia_store.om` hits `rc=13` (beyond `omc_v4`'s minimal subset); `rotr_lit_to_signed` defaults untyped literal `4` to `ulong` before casting; dynamic `mapnew` `add 4 3` fails safely at runtime (`run=55`) rather than compile-time folding. |
| Repository-wide Evidentia `OMEV02` & zero-axiom audit (`audit_repo_proofs.sh`, `REPO-PROOFS-AUDIT.md`) | **VERIFIED LIVE (`54/54` `.evp`) + STATIC SCAN (`90` `.evp` + `49` `.lean`)** | Dual-ISA live verification of all `54/54` tracked repo `.evp` files outside `evidence/` and `seed/verified/`: `35/35` positive proofs `PASS` (`axiom_mask=0`, `580` own theorems, `863` cumulative slab goals, incl. `aienux/aienos/proofs/admission.evp` + chained `voice.evp`), `19/19` negative controls `rc=76`, `27/27` committed `.omev2` `EXACT_BYTES`, `6/6` non-committed documented pins exact, `8/8` `proofs/flow/*.goals` + `7/7` `addresses.goals` + `state.omev2.sha256` exact, `1/1` tamper `rc=74`. Static zero-axiom/zero-`sorry`/zero-`admit`-tactic scan passes (`0` violations) across all `90` `.evp` (`54` repo + `36` `seed/verified/proofs/`, + `2` native bases) and `49` historical `.lean` files (`6/6` scanner self-tests caught; Lean 4 compiler replay is **`NOT_RUN`** on this host). |
| Proof checker (`evidentia_kernel_v2_dual`) & independent sealer (`om_seal`) | **IN TCB (Minimal, Redundant, Cold-Seeded)** | `evidentia_kernel_v2_dual` executes unmodified upstream `a64linux` Oracle A (`b3f97317...`) and `x86linux` Oracle B (`c084dad8...`, minimal 8-site mechanical split `minimal_x86_split.patch`, native zero-QEMU on x86-64 hosts, `QEMU_USER_EMULATION` on Spark `aarch64`) in lockstep, eliminating single-oracle backend/QEMU faults (`Sealer.dual_isa_single_fault_eliminated`). Both prover binaries and `om_seal` are rebuilt cold from `seed0` in `verify_all.sh`. |
| Bootstrap compiler (`omc_uni`) & hand-written seed (`seed0`) | **IN TCB (Cold-Seeded, Zero Prebuilt Trust)** | `seed/verified/verify_all.sh` rebuilds `omc_uni` cold from the 328-byte hand-written `seed0_x86_64.hex` (or 408-byte `seed0.hex` on AArch64), verifies byte-identity to `seed/out/omc*`, and uses that freshly cold-bootstrapped compiler to rebuild the dual-ISA prover, `om_seal`, `omc_v0`, `test_v0`, and `rv64_sim`. |
| **Irreducible Mathematical & Physical Boundary** | **IN TCB (Irreducible by Gödel & Physics)** | **1. Gödel's Second Incompleteness Theorem:** No consistent formal system strong enough to encode arithmetic (including CIC / Evidentia `OMEV02`) can prove its own consistency without a strictly stronger meta-theory. Module 11 proves the meta-theory of `CoreTT` and `OMEV02`'s universe/axiom/Merkle policies *inside* `OMEV02` (as in MetaCoq and Candle); it does not claim to defeat Gödel, nor does it formally verify the OM-2 implementation of `evidentia_kernel_v2.om` itself.<br>**2. Cryptographic assumption:** `KernelMeta.merkle_binds_chain` and `V4DDC.cakeml_v4_ddc_closure` explicitly expose `CollisionResistant` as a `forall` hypothesis (never an `axiom`); SHA-256 collision resistance is an unproved computational assumption.<br>**3. Abstracted AST vs. full host runtime:** Module `17` discharges `Extract.H_src_correct_discharged` universally over the `V3_SP_*` expression AST; per-binary `om_seal` + `evidentia_kernel_v2_dual` certifies `omc_v0` ELFs without trusting `omc_v0.om`, while `omc_v4.om` closes 4-strand DDC and compiles `evidentia_kernel_v2.om` directly (`evidentia_store.om` stays outside `omc_v4`'s minimal subset).<br>**4. Physical silicon, host OS, simulator, & spec faithfulness:** Proofs establish equivalence to formalized AST/IR/machine models, not physical RISC-V/x86-64/AArch64/GB10 transistors, host Linux kernel execution, macOS execution (`NOT_RUN`), or `seed/rv64/rv64_sim.om`. `QEMU_USER_EMULATION` runs are labeled explicitly, never reported as physical hardware qualification. |

---

## 2. Source Language: `CoreOM-0`

### 2.1 Value Domain & Word Algebra

`CoreOM-0` operates on **64-bit unsigned integers (`Val` = `u64` / Omega `ulong`, range $0 \dots 2^{64}-1$)** with wrapping modulo-$2^{64}$ arithmetic (`OMEGESE.md` §9.3):

| Operation | Mathematical Meaning on `u64` | Traps? |
|---|---|---|
| `wadd a b` | $(a + b) \bmod 2^{64}$ | Never |
| `wsub a b` | $(a - b) \bmod 2^{64}$ | Never |
| `wmul a b` | $(a \cdot b) \bmod 2^{64}$ | Never |
| `wdivu a b` | $\lfloor a / b \rfloor$ for $b \neq 0$; `2^64 - 1` (all ones) when $b = 0$ (total RV64IM `DIVU`) | Never (caller guards `b == 0`) |
| `wltu a b` | `1` if $a < b$ (unsigned), else `0` | Never |
| `weq a b` | `1` if $a = b$, else `0` | Never |
| `wxor a b` | Bitwise XOR $a \oplus b$ | Never |
| `wor a b` | Bitwise OR $a \mid b$ | Never |
| `wslli8 a` | $(a \ll 8) \bmod 2^{64}$ | Never |
| `wisZero a` | `Bool.true` iff $a = 0$, else `Bool.false` | Never |

**Formalization in Evidentia `OMEV02` (`WordOps V`):**
To keep `02_lower_sound.evp` and `03_codegen_sound.evp` concise while preserving 100% fidelity to wrapping 64-bit `u64` (never substituting saturating Peano subtraction!), the formal development parameterizes over an explicit algebraic bundle `WordOps (V : Type)` carrying the operations above plus 5 exact RV64IM laws:
1. `w_add_zero_l`: $\forall x,\ \mathrm{wadd}\ 0\ x = x$.
2. `w_eq_via_xor_sltiu`: $\forall a\ b,\ \mathrm{wltu}\ (\mathrm{wxor}\ a\ b)\ 1 = \mathrm{weq}\ a\ b$.
3. `w_li_reconstruct`: $\forall v,\ \mathrm{recombine8}\ (\mathrm{byte7}\ v)\ \dots\ (\mathrm{byte0}\ v) = v$ (where `recombine8` applies `ADDI b7` followed by 7 steps of `SLLI 8; ORI b_i`).
4. `w_loop_fuel`: `wisZero (ofNat 0) = true`, and for every `n` with `BoundOk (succ n)`:
   - `wisZero (ofNat (succ n)) = false`
   - `wadd (ofNat (succ n)) wneg1 = ofNat n`
   - `BoundOk n`
5. `w_frame_addr`: `s0` frame base (`0x7ff0ff00`) and stack push/pop (`±8`) satisfy:
   - `wadd (stkAddr d) wneg8 = stkAddr (succ d)` and `wadd (stkAddr (succ d)) w8 = stkAddr d`
   - Variable slots `varAddr v = wadd s0 (8*v)` (`v : VarId`, `0..15`) are mutually distinct, stack slots `stkAddr d` (`1 <= d <= STACK_CAP`) are mutually distinct, and every `varAddr v` is disjoint from every `stkAddr d`.

To guarantee **zero vacuity**, `01_core_semantics.evp` constructs a **concrete zero-axiom bit-vector witness** proving `WordOps` is inhabited by exact two's-complement bit-vector arithmetic (proved by structural induction over bits, zero axioms).

### 2.2 Variables, Environments, and Trap Codes

- **Variables (`VarId`):** Exactly **16** local variables `v0 .. v15`, represented formally as a 4-bit type `VarId = B4` (0..15) so out-of-range variable indices are unrepresentable by construction. In `omc_v0.om`, any variable index $\ge 16$ is refused fail-closed.
- **Environment (`Env`):** Total function `VarId -> Val`. Initial environment `env0` maps every `v : VarId` to `0` (matching `rv64_sim.om`'s zero-initialized `sim_stack`).
- **Trap Codes (`TrapCode`):** Exact 7-constructor inductive matching `docs/one_layer/OMEGESE.md` §9.3:

| Tag | Constructor | Numeric Code | Exit Status (`100 + code`) | Raised in `CoreOM-0` by |
|---:|---|---:|---:|---|
| 0 | `TrapCode.overflow` | `1` | `101` | Explicit `STrap` (reserved for Phase 1 signed arith) |
| 1 | `TrapCode.divZero` | `2` | `102` | `EDiv` with divisor `0`, or explicit `STrap` |
| 2 | `TrapCode.bounds` | `3` | `103` | Explicit `STrap` (reserved for Phase 2 arrays) |
| 3 | `TrapCode.loopBound` | `4` | `104` | `SWhile` condition still true after `bound` passes, or explicit `STrap` |
| 4 | `TrapCode.conv` | `5` | `105` | Explicit `STrap` (reserved for Phase 1 casts) |
| 5 | `TrapCode.stack` | `6` | `106` | Explicit `STrap` / IR stack underflow guard |
| 6 | `TrapCode.shift` | `7` | `107` | Explicit `STrap` (reserved for Phase 1 shifts) |

### 2.3 Stratified Abstract Syntax (No Mutual Inductive Blocks)

Because Evidentia `OMEV02` `.evp` declares one inductive family at a time (no mutual blocks; see `seed/verified/PROVER.md` §4.3), `CoreOM-0` stratifies strictly into `CoreExpr` followed by `CoreStmt`:

```text
recursive CoreExpr:
  | EConst (v : Val)
  | EVar   (x : VarId)
  | EAdd   (a : CoreExpr) (b : CoreExpr)
  | ESub   (a : CoreExpr) (b : CoreExpr)
  | EMul   (a : CoreExpr) (b : CoreExpr)
  | EDiv   (a : CoreExpr) (b : CoreExpr)
  | ELt    (a : CoreExpr) (b : CoreExpr)
  | EEq    (a : CoreExpr) (b : CoreExpr)

recursive CoreStmt:
  | SSkip
  | SSet   (x : VarId) (e : CoreExpr)
  | SSeq   (s1 : CoreStmt) (s2 : CoreStmt)
  | SIf    (c : CoreExpr) (st : CoreStmt) (sf : CoreStmt)
  | SWhile (c : CoreExpr) (bound : Nat) (body : CoreStmt)
  | SRet   (e : CoreExpr)
  | STrap  (code : TrapCode)
```

### 2.4 Operational Semantics (`eval_core`)

Result types:
- `ExprRes = EOk (v : Val) | ETrap (code : TrapCode)`
- `StmtRes = SCont (env : Env) | SRetVal (v : Val) (env : Env) | STrapped (code : TrapCode)`
- `Res     = ROk (v : Val) (env : Env) | RTrap (code : TrapCode)`

**Expression evaluation `Core.evalExpr (e : CoreExpr) (env : Env) : ExprRes`** (strict left-to-right operand evaluation):
- `EConst v` $\mapsto$ `EOk v`
- `EVar x` $\mapsto$ `EOk (env x)`
- `EAdd a b`, `ESub a b`, `EMul a b`, `ELt a b`, `EEq a b`:
  1. Evaluate `Core.evalExpr a env`: if `ETrap k` return `ETrap k`; else `EOk va`.
  2. Evaluate `Core.evalExpr b env`: if `ETrap k` return `ETrap k`; else `EOk vb`.
  3. Return `EOk (op va vb)`.
- `EDiv a b`:
  1. Evaluate `Core.evalExpr a env`: if `ETrap k` return `ETrap k`; else `EOk va`.
  2. Evaluate `Core.evalExpr b env`: if `ETrap k` return `ETrap k`; else `EOk vb`.
  3. If `wisZero vb = true`, return `ETrap TrapCode.divZero` (trap `2`).
  4. Else return `EOk (wdivu va vb)`.

**Statement evaluation `Core.evalStmt (s : CoreStmt) (env : Env) : StmtRes`**:
- `SSkip` $\mapsto$ `SCont env`
- `SSet x e`:
  - `Core.evalExpr e env`: `ETrap k` $\mapsto$ `STrapped k`; `EOk v` $\mapsto$ `SCont (env_set env x v)`.
- `SSeq s1 s2`:
  - `Core.evalStmt s1 env`:
    - `SCont env1` $\mapsto$ `Core.evalStmt s2 env1`
    - `SRetVal v env1` $\mapsto$ `SRetVal v env1` (early return skips `s2`)
    - `STrapped k` $\mapsto$ `STrapped k` (trap skips `s2`)
- `SIf c st sf`:
  - `Core.evalExpr c env`:
    - `ETrap k` $\mapsto$ `STrapped k`
    - `EOk v` $\mapsto$ if `wisZero v = false` then `Core.evalStmt st env` else `Core.evalStmt sf env`
- `SWhile c bound body`:
  Exact Omega `chk.fuel` order (`docs/one_layer/OMEGESE.md` §4, `seed/ng/IR.md` §7.9) defined structurally by `Nat.rec` on `rem` (initialized to `bound`):
  - **At `rem = 0`:**
    - Evaluate `Core.evalExpr c env`:
      - `ETrap k` $\mapsto$ `STrapped k`
      - `EOk v` $\mapsto$ if `wisZero v = true` then `SCont env` (clean exit, zero fuel check!) else `STrapped TrapCode.loopBound` (trap `4`!).
  - **At `rem = succ r` (with IH `loop_r : Env -> StmtRes`):**
    - Evaluate `Core.evalExpr c env`:
      - `ETrap k` $\mapsto$ `STrapped k`
      - `EOk v` $\mapsto$ if `wisZero v = true` then `SCont env` else run `Core.evalStmt body env`:
        - `SCont env'` $\mapsto$ `loop_r env'`
        - `SRetVal rv env'` $\mapsto$ `SRetVal rv env'`
        - `STrapped k` $\mapsto$ `STrapped k`
- `SRet e`:
  - `Core.evalExpr e env`: `ETrap k` $\mapsto$ `STrapped k`; `EOk v` $\mapsto$ `SRetVal v env`.
- `STrap k` $\mapsto$ `STrapped k`.

**Top-level program evaluation `Core.evalProg (p : CoreStmt) (env : Env) : Res`**:
- `Core.evalStmt p env`:
  - `SCont env'` $\mapsto$ `ROk 0 env'` (default fallthrough exit value `0`)
  - `SRetVal v env'` $\mapsto$ `ROk v env'`
  - `STrapped k` $\mapsto$ `RTrap k`

### 2.5 Textual Surface Syntax (Omegese Subset for `omc_v0.om`)

`omc_v0.om` accepts both direct in-memory AST construction (for randomized fuzzing in `test_v0.om`) and a line-oriented prefix grammar identical to Omegese (`docs/one_layer/OMEGESE.md` §3):

```text
<expr> ::= <decimal u64 0..18446744073709551615>
         | v0 | v1 | ... | v15
         | add <expr> <expr>
         | sub <expr> <expr>
         | mul <expr> <expr>
         | div <expr> <expr>
         | lt  <expr> <expr>
         | eq  <expr> <expr>

<stmt> ::= skip
         | v<i> = <expr>
         | if <expr> \n <block> [else \n <block>] end
         | while <expr> bound <N 0..1000000> \n <block> end
         | ret <expr>
         | trap <1..7>
         | note <ignored to end of line>
```

Empty blocks parse as `SSkip`; multi-line blocks fold right-nested into `SSeq`. Any out-of-range literal, unknown variable (`>= 16`), missing/oversized `bound` (`> 1000000`), invalid trap code (`not in 1..7`), or malformed syntax is refused fail-closed with a nonzero exit code and empty output.

### 2.6 Hardware Well-Formedness Bounds (`WfStmt`)

Matching Omega's fail-closed capacity discipline (`OMEGESE.md` §3, §9.6; `rv64_lib.om` line 989) and CompCert's stack/code size bounds:
1. Every `SWhile c bound body` satisfies `BoundOk bound` (`0 <= bound <= 1,000,000`).
2. Static stack requirement `stack_need p <= STACK_CAP` (`4096` 64-bit slots = 32 KiB, fitting comfortably within `rv64_sim.om`'s 64 KiB `sim_stack` below `s0 = 0x7ff0ff00`).
3. Emitted code length `len (compile p) <= MAX_JMP_WORDS` (`262143` words = `1,048,572` bytes, ensuring every signed 21-bit `JAL` byte offset lies in `[-1,048,576, +1,048,574]`).

---

## 3. Intermediate Representation: `ΩIR-0`

`ΩIR-0` embodies the two core invariants of `seed/ng/IR.md`:
1. **Arithmetic ops are total** (`IR_ADD`, `IR_SUB`, `IR_MUL`, `IR_DIVU`, `IR_LT`, `IR_EQ` never trap on valid stacks).
2. **Traps come strictly from explicit checks** (`IR_CHK_DIVZ`, `IS_LOOP`'s explicit `CHK_FUEL`, and `IS_TRAP`).

### 3.1 `ΩIR-0` Instruction & Statement Definitions

```text
inductive IrOp:
  | IR_PUSH     (v : Val)      ; opcode 1: push constant v
  | IR_LOAD     (x : VarId)    ; opcode 2: push env(x)
  | IR_ADD                     ; opcode 3: pop b, pop a, push wadd a b
  | IR_SUB                     ; opcode 4: pop b, pop a, push wsub a b
  | IR_MUL                     ; opcode 5: pop b, pop a, push wmul a b
  | IR_CHK_DIVZ                ; opcode 6: peek top b; if wisZero b -> Trap 2; stack unchanged
  | IR_DIVU                    ; opcode 7: pop b, pop a, push wdivu a b (total!)
  | IR_LT                      ; opcode 8: pop b, pop a, push wltu a b
  | IR_EQ                      ; opcode 9: pop b, pop a, push weq a b

recursive IrStmt:
  | IS_NOP
  | IS_STORE (x : VarId) (ops : List IrOp)
  | IS_SEQ   (s1 : IrStmt) (s2 : IrStmt)
  | IS_IF    (cond : List IrOp) (st : IrStmt) (sf : IrStmt)
  | IS_LOOP  (cond : List IrOp) (bound : Nat) (body : IrStmt)
  | IS_RET   (ops : List IrOp)
  | IS_TRAP  (code : TrapCode)
```

### 3.2 `ΩIR-0` Semantics (`eval_ir`)

- **Stack-op evaluator `IR.evalOps (ops : List IrOp) (env : Env) (stk : List Val) : StackRes`** (where `StackRes = StkOk (stk' : List Val) | StkTrap (code : TrapCode)`):
  - `[]` $\mapsto$ `StkOk stk`
  - `IR_PUSH v :: rest` $\mapsto$ `IR.evalOps rest env (v :: stk)`
  - `IR_LOAD x :: rest` $\mapsto$ `IR.evalOps rest env (env x :: stk)`
  - `IR_ADD :: rest` on `b :: a :: s` $\mapsto$ `IR.evalOps rest env (wadd a b :: s)` (on `< 2` elements: `StkTrap TrapCode.stack`)
  - `IR_SUB :: rest` on `b :: a :: s` $\mapsto$ `IR.evalOps rest env (wsub a b :: s)`
  - `IR_MUL :: rest` on `b :: a :: s` $\mapsto$ `IR.evalOps rest env (wmul a b :: s)`
  - `IR_CHK_DIVZ :: rest` on `b :: s` $\mapsto$ if `wisZero b = true` then `StkTrap TrapCode.divZero` else `IR.evalOps rest env (b :: s)` (on empty stack: `StkTrap TrapCode.stack`)
  - `IR_DIVU :: rest` on `b :: a :: s` $\mapsto$ `IR.evalOps rest env (wdivu a b :: s)`
  - `IR_LT :: rest` on `b :: a :: s` $\mapsto$ `IR.evalOps rest env (wltu a b :: s)`
  - `IR_EQ :: rest` on `b :: a :: s` $\mapsto$ `IR.evalOps rest env (weq a b :: s)`
- **Statement evaluator `IR.evalStmt (s : IrStmt) (env : Env) : StmtRes`**:
  - Runs expression op lists on the empty stack `[]`; expects singleton `StkOk (v :: [])` (else `STrapped TrapCode.stack`); `IS_LOOP` checks condition first, then `rem == 0 -> STrapped TrapCode.loopBound`, then decrements `rem` and runs `body`, structurally mirroring `Core.evalStmt`.
- **Program evaluator `IR.evalProg (s : IrStmt) (env : Env) : Res`**: maps `SCont env'` -> `ROk 0 env'`, `SRetVal v env'` -> `ROk v env'`, `STrapped k` -> `RTrap k`.

### 3.3 Lowering Pass (`Lower.lowerExpr`, `Lower.lowerStmt`)

```text
lowerExpr (EConst v)   = [IR_PUSH v]
lowerExpr (EVar x)     = [IR_LOAD x]
lowerExpr (EAdd a b)   = lowerExpr a ++ lowerExpr b ++ [IR_ADD]
lowerExpr (ESub a b)   = lowerExpr a ++ lowerExpr b ++ [IR_SUB]
lowerExpr (EMul a b)   = lowerExpr a ++ lowerExpr b ++ [IR_MUL]
lowerExpr (EDiv a b)   = lowerExpr a ++ lowerExpr b ++ [IR_CHK_DIVZ, IR_DIVU]
lowerExpr (ELt a b)    = lowerExpr a ++ lowerExpr b ++ [IR_LT]
lowerExpr (EEq a b)    = lowerExpr a ++ lowerExpr b ++ [IR_EQ]

lowerStmt SSkip            = IS_NOP
lowerStmt (SSet x e)       = IS_STORE x (lowerExpr e)
lowerStmt (SSeq s1 s2)     = IS_SEQ (lowerStmt s1) (lowerStmt s2)
lowerStmt (SIf c st sf)    = IS_IF (lowerExpr c) (lowerStmt st) (lowerStmt sf)
lowerStmt (SWhile c n b)   = IS_LOOP (lowerExpr c) n (lowerStmt b)
lowerStmt (SRet e)         = IS_RET (lowerExpr e)
lowerStmt (STrap k)        = IS_TRAP k
```

---

## 4. Target Architecture: `RV64IM-0` & Code Generation

### 4.1 Register ABI & Stack Frame Layout (Aligned with `seed/rv64/rv64_{lib,sim}.om`)

| Reg | ABI | Role in `omc_v0` |
|---:|---|---|
| `x0` | `zero` | Hardwired zero (all writes discarded) |
| `x2` | `sp` | Operand & loop-fuel stack pointer (grows downward from `0x7ff0ff00`) |
| `x5` | `t0` | Scratch operand 0 / LHS / condition / fuel counter |
| `x6` | `t1` | Scratch operand 1 / RHS / divisor |
| `x7` | `t2` | Scratch ALU output |
| `x8` | `s0` | Fixed local variable frame base (`0x7ff0ff00`; `v0..v15` at `[s0 + 8*v]`) |
| `x10` | `a0` | `ECALL` value / Linux exit status (`v` on `Ret`, `100 + code` on `Trap`) |
| `x11` | `a1` | `ECALL` halt tag (`0` = normal `ROk`, `code in 1..7` = `RTrap code`) |
| `x17` | `a7` | Linux RISC-V syscall number (`93` = `SYS_exit`) |

**Memory & Stack Disjointness Layout (Exact `rv64_sim.om` Invariant):**
- `rv64_sim.om` maps strict W^X code (`p_flags = 5`) at `RV_VADDR_BASE = 0x400000` (`RV_ELF_HDR_BYTES = 120`, entry PC `0x400078`) and zero-initialized RW stack at `[0x7ff00000, 0x7ff10000)` with initial `sp = 0x7ff0fff0`.
- Prologue executes `ADDI sp, sp, -240` (`0x7ff0fff0 - 0xf0 = 0x7ff0ff00`) and `ADDI s0, sp, 0`.
- **Variable frame:** `[0x7ff0ff00 .. 0x7ff0ff78]` (`s0 + 8*v`, `v in 0..15`). **Byte 1 is always `0xff`**.
- **Operand & loop-fuel stack:** `[0x7ff07f00 .. 0x7ff0fef8]` (`s0 - 8*d`, `d in 1..4096`). **Byte 1 is always in `0x7f .. 0xfe` (never `0xff`)**, guaranteeing structural disjointness from all variable slots.

**`ECALL` Halt Convention:**
- On `ECALL` with `x17 == 93`:
  - Full RV64IM-0 machine semantics (`Rv.execProg`): halts immediately with `ROk x10` if `x11 == 0`, else `RTrap (code_of x11)`.
  - Standalone `seed/rv64/rv64_sim.om` (and Linux kernel `SYS_exit`): ignores `x11` and exits with `x10 & 255` (`v mod 256` on `Ret`, `100 + code` on `Trap`).

### 4.2 Exact RV64IM-0 16-Instruction Subset & 32-Bit Encodings

Every encoding below matches `seed/rv64/rv64_lib.om` (`rv_enc_r/i/s/b/j`, lines 937-982) and `seed/rv64/rv64_sim.om` (lines 312-756) bit-for-bit:

| # | Mnemonic | Fmt | `opcode` `[6:0]` | `funct3` `[14:12]` | `funct7` / Upper Fields | Exact Bit Layout `[31..0]` | Semantics |
|---:|---|---|---|---|---|---|---|
| 1 | `ADD rd, rs1, rs2` | R | `0x33` (`0110011`) | `0` (`000`) | `0x00` (`0000000`) | `f7[6:0]\|rs2[4:0]\|rs1[4:0]\|f3[2:0]\|rd[4:0]\|op[6:0]` | `x[rd] := wadd x[rs1] x[rs2]` |
| 2 | `SUB rd, rs1, rs2` | R | `0x33` (`0110011`) | `0` (`000`) | `0x20` (`0100000`) | R-type | `x[rd] := wsub x[rs1] x[rs2]` |
| 3 | `MUL rd, rs1, rs2` | R | `0x33` (`0110011`) | `0` (`000`) | `0x01` (`0000001`) | R-type | `x[rd] := wmul x[rs1] x[rs2]` |
| 4 | `DIVU rd, rs1, rs2` | R | `0x33` (`0110011`) | `5` (`101`) | `0x01` (`0000001`) | R-type | `x[rd] := wdivu x[rs1] x[rs2]` |
| 5 | `SLTU rd, rs1, rs2` | R | `0x33` (`0110011`) | `3` (`011`) | `0x00` (`0000000`) | R-type | `x[rd] := wltu x[rs1] x[rs2]` |
| 6 | `XOR rd, rs1, rs2` | R | `0x33` (`0110011`) | `4` (`100`) | `0x00` (`0000000`) | R-type | `x[rd] := wxor x[rs1] x[rs2]` |
| 7 | `ADDI rd, rs1, imm12` | I | `0x13` (`0010011`) | `0` (`000`) | `imm[11:0]` in `[31:20]` | `imm[11:0]\|rs1[4:0]\|f3\|rd[4:0]\|op` | `x[rd] := wadd x[rs1] (sext12 imm12)` |
| 8 | `SLTIU rd, rs1, imm12` | I | `0x13` (`0010011`) | `3` (`011`) | `imm[11:0]` in `[31:20]` | I-type | `x[rd] := wltu x[rs1] (sext12 imm12)` |
| 9 | `ORI rd, rs1, imm12` | I | `0x13` (`0010011`) | `6` (`110`) | `imm[11:0]` in `[31:20]` | I-type | `x[rd] := wor x[rs1] (sext12 imm12)` |
| 10 | `SLLI rd, rs1, shamt6` | I-sh | `0x13` (`0010011`) | `1` (`001`) | `000000` in `[31:26]`, `shamt[5:0]` in `[25:20]` | `000000\|shamt[5:0]\|rs1\|001\|rd\|0010011` | `x[rd] := wslli x[rs1] shamt6` |
| 11 | `LD rd, imm12(rs1)` | I | `0x03` (`0000011`) | `3` (`011`) | `imm[11:0]` in `[31:20]` | I-type | `x[rd] := mem64[wadd x[rs1] (sext12 imm12)]` |
| 12 | `SD rs2, imm12(rs1)` | S | `0x23` (`0100011`) | `3` (`011`) | `imm[11:5]` in `[31:25]`, `imm[4:0]` in `[11:7]` | `imm[11:5]\|rs2\|rs1\|011\|imm[4:0]\|0100011` | `mem64[wadd x[rs1] (sext12 imm12)] := x[rs2]` |
| 13 | `BEQ rs1, rs2, off13` | B | `0x63` (`1100011`) | `0` (`000`) | `off[12\|10:5]` in `[31:25]`, `off[4:1\|11]` in `[11:7]` | `off[12]\|off[10:5]\|rs2\|rs1\|000\|off[4:1]\|off[11]\|1100011` | `if x[rs1]==x[rs2] then pc := pc + sext13(off13)` |
| 14 | `BNE rs1, rs2, off13` | B | `0x63` (`1100011`) | `1` (`001`) | `off[12\|10:5]` in `[31:25]`, `off[4:1\|11]` in `[11:7]` | B-type (`funct3=001`) | `if x[rs1]!=x[rs2] then pc := pc + sext13(off13)` |
| 15 | `JAL rd, off21` | J | `0x6f` (`1101111`) | - | `off[20\|10:1\|11\|19:12]` in `[31:12]` | `off[20]\|off[10:1]\|off[11]\|off[19:12]\|rd\|1101111` | `x[rd] := pc + 4; pc := pc + sext21(off21)` |
| 16 | `ECALL` | Sys | `0x73` (`1110011`) | `0` (`000`) | all upper bits `0` | exact word `0x00000073` | halt if `x[17]==93` (else fault) |

Note on `x0`: after every instruction step, `x[0]` remains `0` (matching `rv64_sim.om` line 754 `put sim_x 0 0`).
Note on signed 12-bit encodings used in codegen: `-1` = `0xfff`, `-8` = `0xff8`, `-240` = `0xf10`.
Note on PC stepping: every RV64IM-0 instruction is 4 bytes (`1` word); byte offset `imm_bytes = 4 * word_offset`.

### 4.3 Exact Code Generation Rules (`Codegen.codegenProg`, Word-for-Word Frozen)

Both `seed/verified/omc_v0.om` and `seed/verified/proofs/03_codegen_sound.evp` MUST emit these exact instruction sequences:

#### 4.3.1 Fixed-Length 64-Bit Immediate Materializer (`emit_li rd v` - 15 words)

Let `b7 = (v >> 56) & 0xff`, ..., `b0 = v & 0xff`. Every `b_i in [0, 255]` is non-negative as a signed 12-bit immediate (zero sign-extension carry hazards):

```asm
ADDI rd, x0, b7
SLLI rd, rd, 8   ; ORI rd, rd, b6
SLLI rd, rd, 8   ; ORI rd, rd, b5
SLLI rd, rd, 8   ; ORI rd, rd, b4
SLLI rd, rd, 8   ; ORI rd, rd, b3
SLLI rd, rd, 8   ; ORI rd, rd, b2
SLLI rd, rd, 8   ; ORI rd, rd, b1
SLLI rd, rd, 8   ; ORI rd, rd, b0
```

#### 4.3.2 Inline Trap Stub (`emit_trap code` - 4 words, `code in 1..7`)

```asm
ADDI a0, x0, 100 + code
ADDI a1, x0, code
ADDI a7, x0, 93
ECALL
```

#### 4.3.3 Expression Ops (`codegen_op : IrOp -> List RvInsn`)

| `IrOp` | Words | Exact RV64IM-0 Instruction Sequence |
|---|---:|---|
| `IR_PUSH v` | `17` | `emit_li t0, v` ; `ADDI sp, sp, -8` ; `SD t0, 0(sp)` |
| `IR_LOAD x` | `3` | `LD t0, (8*x)(s0)` ; `ADDI sp, sp, -8` ; `SD t0, 0(sp)` |
| `IR_ADD` | `5` | `LD t1, 0(sp)` ; `LD t0, 8(sp)` ; `ADD t2, t0, t1` ; `ADDI sp, sp, 8` ; `SD t2, 0(sp)` |
| `IR_SUB` | `5` | `LD t1, 0(sp)` ; `LD t0, 8(sp)` ; `SUB t2, t0, t1` ; `ADDI sp, sp, 8` ; `SD t2, 0(sp)` |
| `IR_MUL` | `5` | `LD t1, 0(sp)` ; `LD t0, 8(sp)` ; `MUL t2, t0, t1` ; `ADDI sp, sp, 8` ; `SD t2, 0(sp)` |
| `IR_CHK_DIVZ` | `6` | `LD t1, 0(sp)` ; `BNE t1, x0, +20` ; `emit_trap 2` |
| `IR_DIVU` | `5` | `LD t1, 0(sp)` ; `LD t0, 8(sp)` ; `DIVU t2, t0, t1` ; `ADDI sp, sp, 8` ; `SD t2, 0(sp)` |
| `IR_LT` | `5` | `LD t1, 0(sp)` ; `LD t0, 8(sp)` ; `SLTU t2, t0, t1` ; `ADDI sp, sp, 8` ; `SD t2, 0(sp)` |
| `IR_EQ` | `6` | `LD t1, 0(sp)` ; `LD t0, 8(sp)` ; `XOR t2, t0, t1` ; `SLTIU t2, t2, 1` ; `ADDI sp, sp, 8` ; `SD t2, 0(sp)` |

#### 4.3.4 Statements (`codegen_stmt : IrStmt -> List RvInsn`)

- `IS_NOP` (`0` words): `[]`
- `IS_STORE x ops` (`len(cc) + 3` words): `cc` ; `LD t0, 0(sp)` ; `ADDI sp, sp, 8` ; `SD t0, (8*x)(s0)`
- `IS_SEQ s1 s2` (`len(c1) + len(c2)` words): `codegen_stmt s1 ++ codegen_stmt s2`
- `IS_RET ops` (`len(cc) + 5` words): `cc` ; `LD a0, 0(sp)` ; `ADDI sp, sp, 8` ; `ADDI a1, x0, 0` ; `ADDI a7, x0, 93` ; `ECALL`
- `IS_TRAP code` (`4` words): `emit_trap code`
- `IS_IF cond st sf` (`nc + 5 + nt + nf` words, where `cc = codegen_ops cond`, `tc = codegen_stmt st`, `fc = codegen_stmt sf`, `nt = len tc`, `nf = len fc`):
  ```asm
  cc
  LD   t0, 0(sp)
  ADDI sp, sp, 8
  BNE  t0, x0, +8               ; if cond != 0 -> tc[0] (+2 words)
  JAL  x0, +4 * (nt + 2)        ; else -> fc[0] (skips tc + trailing JAL)
  tc
  JAL  x0, +4 * (nf + 1)        ; join (skips fc)
  fc
  ```
- `IS_LOOP cond bound body` (`31 + nc + nb` words, where `cc = codegen_ops cond`, `bc = codegen_stmt body`, `nc = len cc`, `nb = len bc`):
  ```asm
  emit_li t0, bound             ; words 0..14: load initial fuel rem = bound
  ADDI sp, sp, -8               ; word 15
  SD   t0, 0(sp)                ; word 16: fuel slot at 0(sp)
  ; --- L_head = word 17 ---
  cc                            ; words 17 .. 16+nc
  LD   t0, 0(sp)                ; word 17+nc: pop cond result
  ADDI sp, sp, 8                ; word 18+nc: 0(sp) is fuel slot again
  BNE  t0, x0, +8               ; word 19+nc: if cond != 0 -> word 21+nc (CHK_FUEL)
  JAL  x0, +4 * (nb + 10)       ; word 20+nc: if cond == 0 -> L_exit = word 30+nc+nb
  ; --- CHK_FUEL = word 21+nc ---
  LD   t0, 0(sp)                ; word 21+nc: load remaining fuel rem
  BNE  t0, x0, +20              ; word 22+nc: if rem != 0 -> word 27+nc (skip 4-word trap 4)
  emit_trap 4                   ; words 23+nc .. 26+nc
  ADDI t0, t0, -1               ; word 27+nc: rem := rem - 1
  SD   t0, 0(sp)                ; word 28+nc: save decremented rem
  bc                            ; words 29+nc .. 28+nc+nb: loop body
  JAL  x0, -4 * (nc + nb + 12)  ; word 29+nc+nb: backward jump to L_head = word 17
  ; --- L_exit = word 30+nc+nb ---
  ADDI sp, sp, 8                ; word 30+nc+nb: pop fuel slot
  ```

#### 4.3.5 Complete Program Image (`Codegen.codegenProg ir` / `Compiler.compile p`)

```asm
; Prologue (2 words)
ADDI sp, sp, -240               ; sp := 0x7ff0ff00
ADDI s0, sp, 0                  ; s0 := 0x7ff0ff00
; Body
codegen_stmt ir
; Epilogue (4 words, default fallthrough return 0)
ADDI a0, x0, 0
ADDI a1, x0, 0
ADDI a7, x0, 93
ECALL
```

Wrapped in the exact 120-byte static Linux ELF64 header (`e_machine = 243`, `PT_LOAD` `p_flags = 5`, `p_vaddr = 0x400000`, `e_entry = 0x400078`) identical to `seed/rv64/rv64_lib.om` (`rv_build_elf`, lines 1503-1538).

---

## 5. Formal Verification Contract (Pure Evidentia `OMEV02`, Zero Axioms)

All proof sources live under `seed/verified/proofs/` (pure text only; zero binary `.omev2` files are tracked in git) and form an **18-module linear Merkle-DAG slab chain** (`3,008` declarations, `227/227` required headline theorems, `1,213` total proved theorems verified by `verify_proofs.sh` `a76d9b1c...`, `~250 MiB` generated deterministically into gitignored `build/verified/proofs/`) pinned by `seed/verified/proofs/SLABS.tsv` (`2c905f5c31379fb1a3bcf2372d69ec1115810a671110c7be1440a2831bb6ebe5`), authored via `evidentia_store author <src.evp> <out.omev2> [base.omev2]` (note: `evidentia_store` returns `ST_ERR_INTERNAL=86` if `<out.omev2>` already exists; remove output path first), and machine-checked in dual-ISA lockstep by `evidentia_kernel_v2_dual --verify-v2 <out.omev2> --no-axioms --require-root <root>` (see `seed/verified/PROVER.md`).

### 5.1 Complete 18-Module Proof Chain (`01..18`) & Required Theorems

| # | Module (`seed/verified/proofs/`) | Base Slab | Decls / Pinned `slab_merkle_root` | Frozen Theorem Contract | Mandatory Negative Control (`rc=76`) |
|---:|---|---|---|---|---|
| 1 | `01_core_semantics.evp` | *(empty)* | `535` / `97ee1a82...` | `WordOps.inhabited` (concrete zero-axiom 64-bit `Word64` bit-vector model); **`Core.core_deterministic`** (`forall p e1 e2, e1 = e2 -> evalProg p e1 = evalProg p e2`); `Core.divZero_traps`; `Core.whileBoundZero_traps`; `Core.whileFalse_noTrap` | `01_core_semantics-broken.evp`: falsely claims `EDiv x 0` returns `EOk 0` instead of `ETrap divZero` |
| 2 | `02_lower_sound.evp` | `01_core_semantics.omev2` | `574` / `17087f16...` | `Lower.lowerExpr_sound` (structural induction over `CoreExpr` with arbitrary continuation `ops` & stack `stk`); `Lower.lowerStmt_sound` (structural induction over `CoreStmt` + `Nat.rec` on loop `bound`); **`Lower.lower_sound`** (`forall p env, IR.evalProg (Lower.lowerStmt p) env = Core.evalProg p env`) | `02_lower_sound-broken.evp`: broken lowering omitting `IR_CHK_DIVZ` attempting to prove `lower_sound` |
| 3 | `03_codegen_sound.evp` | `02_lower_sound.omev2` | `777` / `d42545a8...` | `Codegen.fetch_append`, `Codegen.run_compose`, `Codegen.emitLi_sound`, `Codegen.codegenOps_sound`, `Codegen.codegenStmt_sound`, **`Codegen.codegen_sound`** (`forall ir wf env, Rv.execProg (Codegen.codegenProg ir) env = IR.evalProg ir env`, preserving `s0`/`sp` frame & stack invariants and exact `ROk`/`RTrap` outcomes) | `03_codegen_sound-broken.evp`: broken codegen attempting to prove `codegen_sound` |
| 4 | `04_enc_roundtrip.evp` | `03_codegen_sound.omev2` | `835` / `236a1f4c...` | Exact 32-bit bit-level `Word32` (`32` bits), `Reg5`, `Imm12`, `Shamt6`, `BOff12`, `JOff20`, `RvEncInsn` (all 16 RV64IM-0 instructions); **`RvCodec.enc_dec_roundtrip`** (`forall ins : RvEncInsn, RvCodec.decode (RvCodec.encode ins) = Option.some ins`); `RvCodec.illegal_zero_none`; `RvCodec.bad_slli_hi6_none` | `04_enc_roundtrip-broken.evp`: broken B-type encoder corrupting immediate bitfields attempting to prove `enc_dec_roundtrip` |
| 5 | `05_end_to_end_cakeml.evp` | `04_enc_roundtrip.omev2` | `856` / `9837e087...` | **`Compiler.compile_end_to_end`** (`forall p wf env, Rv.execProg (Compiler.compile p) env = Core.evalProg p env`); **`CakeML.cakeml_ddc_closure`** (Wheeler 2-strand DDC + CakeML binary correspondence); **`CakeML.thompson_fixpoint_insufficient`** (formal counterexample proving single-strand fixpoint alone admits a Ken Thompson trojan) | `05_end_to_end_cakeml-broken.evp`: falsely claims single-strand self-reproducing trojan satisfies compiler soundness without DDC |
| 6 | `06_isa_bytes_elf.evp` | `05_end_to_end_cakeml.omev2` | `1287` / `fc98d189...` | **Seam 1 closure:** `Nibble.xc`/`xe`; `Bytes.FitsCodeLen` (`n <= 262143` = `2^18 - 1`), `Bytes.WfStmtFull`, decidable `Bytes.wfStmtFullB` + `Bytes.wfStmtFullB_sound`; `Bytes.lowerReg`/`lowerInsn`/`encodeInsns`/`compileToWords`/`compileToWords_ok`; general 6-bit `shamt6` `SLLI` (`Bytes.shl64`) & exact `a7==93 /\ a1==trapTag(c) /\ a0==100+c` `ECALL` in `RvEnc.stepEncInsn`; `Bytes.stepWord` genuinely fetching `Word32` + calling `RvCodec.decode`; `Bytes.stepWord_refines_stepInsn`, **`Bytes.compile_words_end_to_end`**; little-endian `Elf64.word32_bytes_roundtrip`, exact 120-byte strict W^X ELF64 header (`EM_RISCV=243`, `e_entry=0x400078`, `p_flags=5`), `Elf64.emit_parse_roundtrip`, `Elf64.emit_is_wx`, `Elf64.rwx_rejected` (`p_flags=7` refused), **`Elf64.compileToElf_fromWords`**, **`Elf64.compile_elf_end_to_end`**, **`CakeML.cakeml_elf_ddc_closure`** | `06_isa_bytes_elf-broken.evp` (`Elf64Broken.rwxPassesWX`): falsely claims an RWX (`p_flags=7`) ELF64 binary passes `Elf64.isWX = Bool.true` |
| 7 | `07_parser_roundtrip.evp` | `06_isa_bytes_elf.omev2` | `1368` / `c201dc54...` | **Seam 2 closure:** canonical 18-constructor `CoreTok` stream (`TK_CONST`, `TK_VAR`, `TK_ADD`..`TK_EQ`, `TK_SKIP`, `TK_SET`, `TK_SEQ`, `TK_IF`, `TK_ELSE`, `TK_WHILE`, `TK_BOUND`, `TK_END`, `TK_RET`, `TK_TRAP`); `Front.{printExpr,printStmt,parseExpr,parseStmt,parseProg,compileFromToks}`; universal `Front.parseExpr_printExpr`, `Front.printExpr_injective`, `Front.parseStmt_printStmt`, `Front.parseProg_printStmt`, **`Front.printStmt_injective`**, `Front.printStmt_prefix_free`, `Front.parseProg_rejects_trailing`; **`Front.full_pipeline_parse_sound`**, **`Front.full_pipeline_end_to_end`**; per-binary `Cert.certify_elf*` | `07_parser_roundtrip-broken.evp` (`FrontBroken.roundtrip_without_else`): broken printer omitting `TK_ELSE` delimiter attempting to prove round-trip/injectivity |
| 8 | `08_ascii_lexer_parser.evp` | `07_parser_roundtrip.omev2` | `1679` / `d6bbeb33...` | **Premise A closure (`+94` theorems):** raw-ASCII `ByteFront.{lexBytes,parseSrcBytes,printSrcBytes,compileSrcBytes}` over `Core.List@1 Byte` (`0x0a`/`0x20`/`0x09`/`0x0d`, `note` comments, `u64` decimal parser with `0x1999999999999999` overflow check, `0x<16hex>`, right-nested `SSeq`, `begin..end`); universal `ByteFront.decToNat_natToDigits`, `ByteFront.parseHex16_printWord64HexDigits`, `ByteFront.lex_printToks_roundtrip`, unconditional **`ByteFront.parseSrc_printSrc_roundtrip`** (`forall s : CoreStmt Word64`), **`ByteFront.printSrc_injective`**, `ByteFront.bytes_to_elf_parse_sound`, **`ByteFront.bytes_to_elf_end_to_end`**, **`Cert.certify_src_to_elf`**, `Cert.certify_src_to_elf_wf`, `Cert.certify_src_sound`; `5/5` live `rfl` witnesses on all real `.core` files (`gcd`, `arith_branch`, `wrap64`, `divz`, `loop_overrun`) + `7/7` malformed-ASCII refusal witnesses | `08_ascii_lexer_parser-broken.evp` (`ByteFrontBroken.roundtrip_without_space`): broken printer omitting mandatory `0x20` ASCII space separator attempting to prove round-trip |
| 9 | `09_word64_ring_euclid.evp` | `08_ascii_lexer_parser.omev2` | `1895` / `85c09e3b...` | **Premise B closure (`+189` theorems in `Arith64.*` over `01`'s exact `Word64` ops):** complete Abelian group & commutative ring $\mathbb{Z}/2^{64}\mathbb{Z}$ (`Arith64.add_comm`, `add_assoc`, `add_zero_l/r`, `sub_self`, `sub_add_cancel`, `add_sub_cancel`, `sub_zero_r`, `sub_not_comm`, `mul_step_spec`, `mul_toNat_mod`, `mul_zero_l/r`, `mul_one_l/r`, `mul_comm`, `mul_assoc`, `mul_add_dist_r/l`); strict total order (`cmp_refl`, `cmp_eq_iff`, `cmp_antisym`, `cmp_trans`, `ltu_irrefl`, `ltu_asymm`, `ltu_trans`, `toNat_inj`); exact 64-bit restoring Euclidean division (`Arith64.remu` sharing `01`'s exact `divByte` loop, `Arith64.divStep_euclid_inv`, `Arith64.divu_euclid_nat`, **`Arith64.divu_euclid_rem_lt`**, **`Arith64.divu_euclid_eq`**, `divu_one`, `divu_self`, `divu_euclid_unique_q/r`, `remu_ne_divisor`) | `09_word64_ring_euclid-broken.evp` (`Arith64.brokenSubComm`, `Arith64.brokenRemEqDiv`): falsely claims `Word64.sub` is commutative (`0 - 1 = 1 - 0`) and `remu 1 1` equals divisor `1` |
| 10 | `10_cakeml_sealer_bft.evp` | `09_word64_ring_euclid.omev2` | `2059` / `5cb3679f...` | **Premise C closure (`+79` theorems):** concrete compiler model (`CakeML.{ConcreteSrc,ConcreteBin,concrete_s_C,concrete_T,concrete_c_cand,concrete_run_src,concrete_run_prog,concrete_Accurate}`) proving `CakeML.concrete_H_{src_correct,T_accurate,ddc_eq}` and instantiating `CakeML.cakeml_elf_ddc_closure` with zero open hypotheses (**`CakeML.concrete_unconditional_elf_soundness`**); `N=4, f=1` 3-of-4 BFT bootstrap quorum (**`CakeML.bft4_quorum_elf_soundness`**, `bft4_quorum_hits_honest`, `bft4_quorum_equivocation_safety`, `bft4_quorum_liveness`); formal sealer admission & dual-ISA BFT lockstep (`Sealer.*`): **`Sealer.dual_isa_single_fault_eliminated`**, **`Sealer.admit_src_to_elf_sound`**, `Sealer.admitRc_zero_sound`, universal attack refusals (`Sealer.reject_{bad_base,forged_goal,nonzero_axiom_mask,policy_violation,src_mismatch,elf_mismatch,oracle_divergence}`), necessity refutations (`Sealer.no_goal_pin_insufficient`, `Sealer.single_oracle_insufficient`), and completeness (`Sealer.admit_complete_for_wellformed`) | `10_cakeml_sealer_bft-broken.evp`: proves `admitNoGoalPin` and `admitSingleOracleA` admit RWX `Elf64.rwxSample` while real `Sealer.admit` rejects both, then falsely claims `Elf64.isWX` holds |
| 11 | `11_kernel_metatheory.evp` | `10_cakeml_sealer_bft.omev2` | `2182` / `88eb08f8...` | **Premise D internal meta-theory (`+46` theorems; MetaCoq/Candle-style, honest Gödel boundary):** universe stratification (`KernelMeta.Univ.{lt,ltb}`, `univ_ltb_iff`, **`univ_irrefl`**, **`univ_trans`**, `univ_asymm`); `CoreTT` type safety (`CoreTT.{Ty,Tm,Ctx,HasType,Step,Steps}`, `corett_renaming`, **`corett_weakening`**, **`corett_subst_pres`**, **`corett_subject_reduction`**, `corett_multi_step_pres`, **`corett_progress`**), explicit realizability model `CoreTT.semTy` -> **`corett_soundness_model`** -> **`corett_consistent`** (`forall t, HasType Nil t TBot -> Core.Void`) + live witnesses; `axiom_mask = 0` policy (**`axiom_mask_zero_iff`**, `zero_axiom_env_consistent`, **`unchecked_axiom_inconsistent`**, `unchecked_axiom_breaks_consistency`); Merkle-DAG commitment integrity (**`merkle_binds_chain`**, `merkle_binds_chain_eq`, `merkle_tamper_changes_root` under explicit `CollisionResistant h`) | `11_kernel_metatheory-broken.evp` (`KernelMetaBroken.unchecked_axiom_still_consistent`): falsely claims `CoreTT` extended with an unchecked `DAxiom TBot` remains consistent |
| 12 | `12_v1_scalars_arith.evp` | `11_kernel_metatheory.omev2` | `2419` / `fd193bbf...` | **Phase 3 `omc_v1` scalar semantics (`+113` theorems in `V1Scalar.*`):** all 9 scalar types (`bool`, `u8..u64`, `i8..i64`, `void`), wrapping unsigned vs checked signed overflow, `div(MIN,-1)` trap `1`, `rem(MIN,-1)=0`, `div/rem` by `0` trap `2`, exact `[0, bits t)` shift bounds trap `7`, checked casts trap `5`, loop bound `0` trap `4`, and structural `lowerSExpr_sound` | `12_v1_scalars_arith-broken.evp`: `remMinNeg1Traps`, `oobShiftSucceeds` (combined + individual `rc=76`) |
| 13 | `13_v1_calls_osc1ir.evp` | `12_v1_scalars_arith.omev2` | `2555` / `76f42a40...` | **Phase 3 `omc_v1` calls & `OSC1IR v1` wire parity (`+37` theorems in `V1Call.*`):** acyclic call DAG, 16B-aligned frames, stack-limit guard before write (`trap 6`), `call_preserves_sp_s0_ra_locals`, `JAL`/`JALR` round-trips, `"OSC1IR\0"` ver `1` / `1..32` nfuncs / opcodes `1..6,11..15` / refusals `20..27`, and `v1_end_to_end_soundness` (8-lemma bundle) | `13_v1_calls_osc1ir-broken.evp`: `badMagicAccepted`, `badVersionAccepted`, `stackGuardOmitted` (combined + individual `rc=76`) |
| 14 | `14_v2_mem_ssa.evp` | `13_v1_calls_osc1ir.omev2` | `2661` / `376ea00c...` | **Phase 3 `omc_v2` memory safety & SSA `ΩIR` (`+34` theorems in `V2Mem.*`):** monotonic `alloc`, `nested_new_refused`, `text`/`view` write refusal (`20`), non-aliasing `setBlock` preservation, exact non-wrapping `chkBounds` (`i < ln && e <= ln - i`, `e != 0`) and `chkSlice`, linear `tok` ordering (`28`), `origin=0/1` fact provenance (`29`), `bce_elim_preserves_semantics`, and `v2_end_to_end_soundness` | `14_v2_mem_ssa-broken.evp`: `textWriteAccepted`, `consumedTokReused`, `boundsEZeroAccepted` (combined + individual `rc=76`) |
| 15 | `15_v2_ngcheck_core.evp` | `14_v2_mem_ssa.omev2` | `2696` / `ae3cb7e4...` | **Phase 3 `omc_v2` `ngcheck_core.oir` obligations (`+19` theorems in `V2Ngc.*`):** pins 32-byte SHA-256 `03e622a7...` of `seed/ng/artifacts/ngcheck_core.oir` and proves `ngc_pow2_nz_exact` (full 64-bit `Word64`), `ngc_vec_size_ok_exact`, `ngc_ref_ac_sp_exact`, `ngc_frg_dims_exact`, `ngc_dom_ok_exact`, `ngc_ccode_exact`, `ngc_fuel_bounds_exact`, and 3 negative controls matching `NgcheckCoreTheorems.lean` | `15_v2_ngcheck_core-broken.evp`: `constSpaceMutAccepted`, `vec65bAccepted`, `ccodeBoundsWrong` (combined + individual `rc=76`) |
| 16 | `16_v3_opts_multiisa.evp` | `15_v2_ngcheck_core.omev2` | `2902` / `3fab2fed...` | **Phase 3 `omc_v3` optimizer passes & multi-ISA codecs/W^X (`+57` theorems in `Opt.*`, `A64.*`, `MachO.*`, `X86.*`):** `cfold` preserving `divu`/`rem` `0`, `shl`/`shr >= 64`, `adds` (`imm=1` sentinel); `DCE` preserving `chkBounds`/`store`/`call`/`trap`/`ret` (`obsEq`); `CSE` `tok`-epoch invalidated (`load` never cached); `BCE` guarded `chkBounds -> factInb origin 1` (without equating `tok`); linear-scan regalloc + spilling; AArch64 (`EM_AARCH64=183`), Mach-O 64 PIE (`0xFEEDFACF`/`0xFADE0CC0`/`0xFADE0C02`/`svc #0x80`/`page_slots_cover_sigOff`; `tamper_invalidates_cd` identity wrapper around `natEqb`), x86-64 (`EM_X86_64=62`), and `Opt.multi_isa_soundness` (`rv64` branch is literal `5 == 5` placeholder) | `16_v3_opts_multiisa-broken.evp`: `broken_fold_div_zero`, `broken_dce_drops_chk`, `broken_rwx_accepted` (combined + `3/3` individual `rc=76`) |
| 17 | `17_v3_translator_extract.evp` | `16_v3_opts_multiisa.omev2` | `2952` / `b6cc937a...` | **Phase 3 `omc_v3` CakeML-style proof-producing translator (`+10` theorems in `Extract.*`):** `V3_SP_*` AST, universal `translate_expr_sound`, `translate_sound`, `parse_emit_roundtrip_fuel`, universal `H_src_correct_discharged`, bundled conjunction `end_to_end_v3_theorem`, and `badTranslate_fails_soundness` (honest note `#77`: `isPow2Nz` checks non-zero evenness `mod 2 == 0`; `natAnd`/`natXor` are abstract `Nat` placeholders `a mod (b+1)` / `(a+b) - 2*(a mod (b+1))`) | `17_v3_translator_extract-broken.evp`: falsely claims `Extract.badTranslate` preserves `omEval` (`rc=76`) |
| 18 | `18_v4_ddc_closure.evp` | `17_v3_translator_extract.omev2` | `3008` / `3e63d3b3...` | **Phase 3 `omc_v4` 4-strand Helix DDC closure (`+20` theorems in `V4DDC.*`):** `all_four_strands_build_omc_v4`, `strand4_direct_kernel_lacks_op110`, `strand2_direct_omb2_gap_recorded`, `strand3_emulated_not_native`, `fixpoint2x_implies_self_host`, `four_strand_ddc_transfer`, `cakeml_v4_ddc_closure`, `cakeml_v4_ddc_closure_with_extract` (keeps `H_acc_step` explicit, `Elf64.emit ws` over abstract `Word32` lists, inherits Slab `17` placeholder helpers), explicit `forall CollisionResistant` (formalized as injectivity `h(a)=h(b) -> a=b`), `strandSeedBytes Strand4_Ng = 15` (unit count), and 5 negative meta-theorems | `18_v4_ddc_closure-broken.evp`: `singleTrojanSelfReproIsClean`, `collidingHashImpliesEqual`, `strand4DirectKernelHasOp110` (combined + `3/3` individual `rc=76`) |

Full pinned canonical `slab_merkle_root` and `.omev2` SHA-256 digests (all `01..18` pinned in `seed/verified/proofs/SLABS.tsv`, `sha256=2c905f5c31379fb1a3bcf2372d69ec1115810a671110c7be1440a2831bb6ebe5`; all verified `axiom_mask=0 declared_axioms=NONE` in dual-ISA lockstep by `verify_proofs.sh` `a76d9b1c...`):
- `01_core_semantics`: `sha256=79a72d6e8cdd2729e11dcd36221d8596ff2adb792be3076135440a642882c020` | `root=97ee1a827de3c6a130a03e1aed4ee13deaddfd7da958d8a93b503c8d26e048aa`
- `02_lower_sound`: `sha256=0792ff1a882f36fe3d0c7699d920338820862bb7f4db045eb8c0c36b9c4fb0e3` | `root=17087f1661e757b90b63530c59209e067a78dabdac30c60aaabaa673595ebe44`
- `03_codegen_sound`: `sha256=fa09f4f725bbe5f3a610fca813fb5adb02a81c6b60bee98f91ce2e8d64996d0a` | `root=d42545a8e6e7b8ad61e3c321d20eeb4adb27cdf7b848a788ddd8e79878bfb3ec`
- `04_enc_roundtrip`: `sha256=91d8b513f64aa163f09df6326b91c33d4ee04c274c0d3b3994d0c4f07b6f0c2e` | `root=236a1f4cf48abb0acdc736fa3fc83541bbeb07bcead9f31664ce3de7499bb29b`
- `05_end_to_end_cakeml`: `sha256=fc470f2d6bcf9eb75213cd44a290bd33098614eea593020bbfdde7ea3871df53` | `root=9837e087b0549feee98d6499cc880e6fc72e49cfc78c46c1c8743f530e5dd80b`
- `06_isa_bytes_elf`: `sha256=f6f14440274f62ee675ce7d38cef0b31d496f2ef14d319575c0e4094faf15d11` | `root=fc98d189a161c654c7289b30ab1c11208c70f87563590cf68d543266d67c8689`
- `07_parser_roundtrip`: `sha256=42248978c9a6b2816aac94763cc5f5878d368b8658d8289dae49a7613f88c5a6` | `root=c201dc545c1d87d708bef3c4a73d13f7903e7ad80895c486f1cfa9f0566328ed`
- `08_ascii_lexer_parser`: `sha256=8b81ae7b5975916e875273b34db60bbd32134ec11a1ae7bad48ff5002e18ca6b` | `root=d6bbeb331b45043faaea2e1d9c342b06ce0efa22c278e95bfe6b2e1f7f4c607a`
- `09_word64_ring_euclid`: `sha256=a928a6a6280b78bb35a33c490d96bc76882f436d9086e5ef8a73a228ab97382c` | `root=85c09e3b67df5d42cb755efed7c15885062810c609760ccb04d7a6abd592cc70`
- `10_cakeml_sealer_bft`: `sha256=de3ce2d276b8f25799ff8254fcf71df2347b63b9a1a2399e0e719673b68fd647` | `root=5cb3679ff752e29e85fdb35cc45c3ef78eee7f3962cba11ece2fa62ded1af9fd`
- `11_kernel_metatheory`: `sha256=2f94d1c0134e25654f3888c30b6abdb67fb063041bb2cdffdbfca62366c47f89` | `root=88eb08f88a6ef41c6527114a9828e5459563f50c6d68b5722e4fef7b71d569f5`
- `12_v1_scalars_arith`: `sha256=1a6a55ab76d12ea579759f8281f457d5d380611c07fa2a2fb97b90f9df3de198` | `root=fd193bbf830af0da5cc6d558410fb84a656a8d7221f7cc48a008e4feaa38d575`
- `13_v1_calls_osc1ir`: `sha256=cd2b6097f7cca63cf92004f802ae2a815fd36d8438cdc1342128c1e9d0685792` | `root=76f42a402ecd8008a0c0c242336160ae51ab2a8e351d589dba28d21c63612d37`
- `14_v2_mem_ssa`: `sha256=40a9ea055bcaf0f9afbd073f2a3cddf56a5dd5b49c077fafb2d572f197e348c5` | `root=376ea00ca85aa579cef3c5bb9378068ae8e88a0e1852a6206cc3539a2f52f775`
- `15_v2_ngcheck_core`: `sha256=c07ae55b8a0472e3dca889fd13c06ad5adc6943116d5e9360624510a57ef6815` | `root=ae3cb7e4ff75b70583b10bebaa31f2a749eba029b6e283ac0a79147d954b1bd2`
- `16_v3_opts_multiisa`: `sha256=5bf4b3d038f5ee101367bda227862b8099c52eea25a0e00d673623494ef3ca85` | `root=3fab2fedbb53c36738224f3afd1716fcd528b8dfc267d33ad2fad7d58591500b`
- `17_v3_translator_extract`: `sha256=f44375a4f804682bb4ae63786a44d86507c719b59ad432a76a2309e441404752` | `root=b6cc937a87e7816bf58b93edaf011f238ffb1f3415a8c7a2cc88dbc9cf7cb0e2`
- `18_v4_ddc_closure`: `sha256=e6c493fe533f70fbeb5a998ee28e69eea264afd694bbe36c76a5827bca38d62f` | `root=3e63d3b3cd7d100f694f1962694e20ba92ffda7430080b495034d361f18f1c77`

### 5.2 Headline Theorems Across Modules `06..11`

1. **ELF-Level DDC & Concrete Unconditional Discharge (Modules `06` & `10`):**
   Let `Prog = CoreStmt Word64`, `Bin` be compiler/target binaries, `Src` be compiler source text, `s_C : Src` be the audited compiler source, and `run_on_src : Bin -> Src -> Bin`, `run_on_prog : Bin -> Prog -> Core.Option@1 (Core.List@1 Byte)` model compiler execution. Given `H_src_correct`, `H_T_accurate`, and `H_ddc_eq` (`c_cand = run_on_src (run_on_src T s_C) s_C`), Module `06` proves `CakeML.cakeml_elf_ddc_closure`:
   ```text
   theorem CakeML.cakeml_elf_ddc_closure:
     forall (p : CoreStmt Word64),
       Bytes.WfStmtFull p Nat.zero ->
       exists (bytes : Core.List@1 Byte),
         run_on_prog c_cand p = Some bytes /\
         Elf64.isWX bytes = Bool.true /\
         forall (env : Env Word64),
           Elf64.execElf (Compiler.maxSteps Word64 p) bytes env
             = Some (Core.evalProg Word64 Word64Ops p env)
   ```
   Module `10` constructs an explicit concrete self-hosting compiler model (`CakeML.ConcreteBin`), **proves** `CakeML.concrete_H_src_correct`, `CakeML.concrete_H_T_accurate`, and `CakeML.concrete_H_ddc_eq`, instantiates `CakeML.cakeml_elf_ddc_closure` to yield zero-hypothesis **`CakeML.concrete_unconditional_elf_soundness`**, and proves `N=4, f=1` 3-of-4 BFT quorum ELF soundness (**`CakeML.bft4_quorum_elf_soundness`**). Companion negative theorem **`CakeML.thompson_fixpoint_insufficient`** (Module `05`) proves single-strand self-reproduction alone admits a Ken Thompson trojan.

2. **Raw ASCII Bytes -> W^X ELF64 Bytes -> Execution Equivalence (Module `08`):**
   Extending Module `07`'s token-stream `Front.full_pipeline_end_to_end`, Module `08` proves unconditional byte-level parser round-trip (**`ByteFront.parseSrc_printSrc_roundtrip`**) and the raw-ASCII end-to-end theorem:
   ```text
   theorem ByteFront.bytes_to_elf_end_to_end:
     forall (s : CoreStmt Word64),
       Bytes.WfStmtFull s Nat.zero ->
       exists (bytes : Core.List@1 Byte),
         ByteFront.compileSrcBytes (ByteFront.printSrcBytes s) = Some bytes /\
         Elf64.isWX bytes = Bool.true /\
         forall (env : Env Word64),
           Elf64.execElf (Compiler.maxSteps Word64 s) bytes env
             = Some (Core.evalProg Word64 Word64Ops s env)
   ```
   Plus **`Cert.certify_src_to_elf`**, binding arbitrary raw `.core` bytes `srcBytes`, parsed AST `p`, `words`, and `elfBytes` to `ByteFront.compileSrcBytes srcBytes = Some elfBytes`, `Elf64.isWX elfBytes = Bool.true`, and universal `Elf64.execElf = Some (Core.evalProg ...)`.

3. **Full 64-Bit Commutative Ring & Restoring Euclidean Division (Module `09`):**
   Over `01`'s exact `Word64` operations, Module `09` proves $\mathbb{Z}/2^{64}\mathbb{Z}$ ring laws (`Arith64.add_comm/assoc`, `sub_add_cancel`, `add_sub_cancel`, `mul_comm/assoc/add_dist_r/l`), strict total order (`Arith64.cmp_*`, `ltu_*`), and exact Euclidean division for all `a, b : Word64` (`Word64.isZero b = Bool.false`):
   ```text
   theorem Arith64.divu_euclid_rem_lt:
     forall a b, Word64.isZero b = Bool.false ->
       Word64.cmp (Arith64.remu a b) b = Cmp.LT
   theorem Arith64.divu_euclid_eq:
     forall a b, Word64.isZero b = Bool.false ->
       Word64.add (Word64.mul (Word64.divu a b) b) (Arith64.remu a b) = a
   ```

4. **Formal Sealer Admission & Dual-ISA Single-Fault Elimination (Module `10`):**
   `Sealer.dual_isa_single_fault_eliminated` proves that if either Oracle A (`a64linux`) OR Oracle B (`x86linux`) is sound (even if the other is arbitrarily Byzantine), `Sealer.dualVerify` never admits an invalid certificate; **`Sealer.admit_src_to_elf_sound`** composes exact base-slab pinning, `diskSrc == Cert.srcBytes`, `diskElf == Cert.elfBytes`, 7 pinned goal digests, `axiomMask = 0`, and `Sealer.dualVerify` via `Cert.certify_src_to_elf` to guarantee strict W^X and semantic equivalence from raw `.core` disk bytes to sealed ELF bytes.

5. **Internal Evidentia Kernel Meta-Theory (Module `11`, Honest Gödel Boundary):**
   Proves `KernelMeta.univ_irrefl` / `univ_trans` (ruling out `Type : Type` cycles), `KernelMeta.corett_subject_reduction` / `corett_progress` / `corett_soundness_model` / **`KernelMeta.corett_consistent`** (`forall t, HasType Nil t TBot -> Core.Void`), **`KernelMeta.axiom_mask_zero_iff`** (`axiomMask env = 0 <-> hasNoAxiom env`), `KernelMeta.unchecked_axiom_inconsistent`, and **`KernelMeta.merkle_binds_chain`** (under explicit `CollisionResistant h`). By Gödel's Second Incompleteness Theorem, this internal meta-theory (analogous to MetaCoq/Candle) strengthens confidence in the kernel's rules without claiming to prove `OMEV02`'s own global consistency from within `OMEV02`.

### 5.3 Reserved Primitive Guard (`seed/verified/PROVER.md` §4.5)

No `.evp` module may redefine reserved kernel-pinned names (`Nat.add`, `Nat.sub`, `Nat.mul`, `Nat.pow`, `Nat.div`, `Nat.mod`, `Nat.beq`, `Nat.ble`, `Nat.gcd`). Only canonical `Nat`, `Bool`, and `Eq` declarations may use those exact names; all compiler, arithmetic, sealer, and kernel-metatheory definitions reside in dedicated namespaces (`Count.*`, `Core.*`, `IR.*`, `Lower.*`, `Rv.*`, `Codegen.*`, `RvCodec.*`, `Compiler.*`, `CakeML.*`, `Bytes.*`, `RvEnc.*`, `Elf64.*`, `Front.*`, `ByteFront.*`, `Arith64.*`, `Sealer.*`, `CoreTT.*`, `KernelMeta.*`, `Cert.*`, `V1Scalar.*`, `V1Call.*`, `V2Mem.*`, `V2Ngc.*`, `Opt.*`, `A64.*`, `MachO.*`, `X86.*`, `Extract.*`, `V4DDC.*`).

### 5.4 Independent Proof-Carrying Sealing (`om_seal.om` + `omc_v0 cert` + `seed/verified/seal_v0.sh`)

To eliminate Unproved Premise E (removing ALL of `omc_v0.om`, including its lexer, parser, lowering, codegen, encoder, ELF emitter, and certificate emitter, from the TCB of every sealed output), compilation and admission are strictly separated across two disjoint pure seeded OM-2 binaries:

1. **Untrusted Producer (`omc_v0 cert <in.core> <out.elf> <out.evp>`):**
   Preserves the exact unmodified raw bytes of `<in.core>`, compiles `<out.elf>`, and writes a standalone zero-axiom Evidentia `.evp` certificate extending `build/verified/proofs/11_kernel_metatheory.omev2` containing:
   - `Cert.srcBytes : Core.List@1 Byte` (exact raw bytes of `<in.core>` on disk, 64-byte chunks),
   - `Cert.prog : CoreStmt Word64` (parsed AST),
   - `Cert.words : Core.List@1 Word32` (emitted 32-bit machine words),
   - `Cert.elfBytes : Core.List@1 Byte` (emitted W^X ELF64 bytes matching `<out.elf>` byte-for-byte),
   - Six machine-checked zero-axiom theorems derived via Module `08`'s `Cert.certify_src_to_elf`:
     1. `Cert.src_parse_exact`: `ByteFront.parseSrcBytes Cert.srcBytes = Some Cert.prog`,
     2. `Cert.wf`: `Bytes.WfStmtFull Cert.prog Nat.zero`,
     3. `Cert.words_exact`: `Bytes.compileToWords Cert.prog = Some Cert.words`,
     4. `Cert.elf_exact`: `Elf64.emit Cert.words = Cert.elfBytes`,
     5. `Cert.is_wx`: `Elf64.isWX Cert.elfBytes = Bool.true`,
     6. `Cert.soundness`: `forall env, Elf64.execElf (Compiler.maxSteps Word64 Cert.prog) Cert.elfBytes env = Some (Core.evalProg Word64 Word64Ops Cert.prog env)`.
2. **Independent Admission Gate (`seed/verified/om_seal.om`, `1,822` lines, ZERO shared source code with `omc_v0.om`, plus `seed/verified/seal_v0.sh`):**
   `seal_v0.sh <in.core> <out.elf> [work_dir]` (and `--seal-staged <in.core> <in.elf> <in.evp> <out.elf> [work_dir]`, which does not even require `omc_v0` to exist) NEVER invokes `omc_v0` to check its own outputs. Instead, independent `om_seal` + `evidentia_kernel_v2_dual` enforce all 7 admission gates fail-closed:
   - `om_seal check-base`: pure-OM FIPS 180-4 SHA-256 verification of `build/verified/proofs/11_kernel_metatheory.omev2` (`2f94d1c0134e25654f3888c30b6abdb67fb063041bb2cdffdbfca62366c47f89`; refuses spoofed base slabs with **`rc=20`**).
   - Stage unexecutable (`chmod 0600`) `<out.elf>.staging.$$` and `cert.evp`.
   - `om_seal check-policy`: independently rejects any `axiom`/`quot`/`opaque`/`sorry`/`admit` declaration line (**`rc=73`**).
   - `om_seal verify-src`: independently parses `Cert.srcBytes` (define-before-use FNV-1a `.evp` byte-list parser rejecting duplicates/cycles/NULs) and verifies byte-for-byte equality against raw `<in.core>` on disk (**`rc=15`** on any 1-byte mismatch).
   - `om_seal verify-elf`: independently parses `Cert.elfBytes` and verifies byte-for-byte equality against raw `<staging.elf>` on disk (**`rc=16`** on any 1-byte mismatch).
   - `evidentia_store author`: encodes `cert.evp` extending `11_kernel_metatheory.omev2` (`goals=0`, **`rc=17`** on author failure).
   - `om_seal check-goals`: independently pins all **7** canonical `goal <name> <64-hex-type-digest>` entries (**`rc=18`** on any forged or weakened theorem type):
     - `Cert.certify_src_to_elf`: `d4fe024a7dc6bd214c9f064c8ee001731a50af4c54a04af9e43732787f2ae0ac`
     - `Cert.src_parse_exact`: `c513ac51fdf4d88848f640152ccdcf7b20cfc0c9c9bced7b5b7ac7b17cd7edac`
     - `Cert.wf`: `7aae8a77a80dfa604b86b9ee891dbe9d7df67a5919432c9e11700aeecc9ef002`
     - `Cert.words_exact`: `5aa53d811bda0e893ce5bbfe3923c7d3f081637c498b0b7bb87fbff87dd06e0a`
     - `Cert.elf_exact`: `4f850070e77f68b5692269ab9f236b81fe12d3ba91eabb2d05bf3bc586d64971`
     - `Cert.is_wx`: `3d90db8715b564fb3b21476687cdce42ee8347a6d8727c28affa4638d5a5ccab`
     - `Cert.soundness`: `a9eb85a54f59c961dd9a4325f5abb7dc9267896b92b39c33e68dff4d3742d8d9`
   - **`evidentia_kernel_v2_dual --verify-v2 cert.omev2 --no-axioms`**: dual-ISA zero-axiom CIC check (`axiom_mask=0 declared_axioms=NONE`, **`rc=76`** on proof rejection).
   - **ONLY** on PASS of all checks does `seal_v0.sh` `chmod 0500` and atomically `mv` staging -> `<out.elf>`. On ANY of the **9** tested attacks (1B flip in `Cert.elfBytes` `rc=76`, 1W flip in `Cert.words` `rc=76`, bad `Cert.prog` `rc=76`, staging-only ELF flip `rc=16`, forged trivial theorem types `rc=18`, spoofed base slab `rc=20`, `<in.core>` vs `Cert.srcBytes` flip `rc=15`, simultaneous `<in.core>` + `Cert.srcBytes` flip `rc=76`, or `axiom` injection `rc=73`), staging is removed and `<out.elf>` is never created.

### 5.5 Dual-ISA Prover Lockstep & TCB Reduction (`seed/verified/PROVER.md`)

On x86-64 hosts, running only unmodified `a64linux` `evidentia_kernel_v2` under `qemu-aarch64-static` leaves QEMU as a single point of failure; running only a patched `x86linux` binary would leave the x86 backend and patch as a single point of failure. `evidentia_kernel_v2_dual` runs **both** oracles in parallel and fails closed (`rc=90..94`) on any exit-code, stderr, `/proc/self/exe` `kernel_sha256`, or normalized-stdout divergence:
- **Oracle A (`a64/evidentia_kernel_v2`, `b3f97317...`):** 100% unmodified upstream `omega-evidentia@69181258` compiled to `a64linux`.
- **Oracle B (`bin/evidentia_kernel_v2_x86`, `c084dad8...`):** Native zero-QEMU `x86linux` binary built via the strictly minimal, ablation-verified 8-site ANF/guard split `minimal_x86_split.patch` (`55c253ec...`, zero logic/control-flow changes).
- Both binaries (plus `evidentia_store`) are deterministically rebuilt 2x bit-exact from the cold-bootstrapped `omc_uni` via `sh build/verified/prover/rebuild_prover.sh "$OMC_BIN"`.

### 5.6 Repository-Wide Zero-Axiom Evidentia Proof Audit (`seed/verified/audit_repo_proofs.sh`, `seed/verified/REPO-PROOFS-AUDIT.md`)

Beyond the 18-module compiler proof chain, `seed/verified/audit_repo_proofs.sh` (`sha256=6b448b288ca96cd064328b55a6bfb687d91554bc46989f350679b71fb74f872f`) audits **every** tracked `.evp` proof file across the entire `omega-mv` repository outside `evidence/` and `seed/verified/` (`54/54` files, fail-closed against `git ls-files` drift) in dual-ISA lockstep:
- **35 / 35 positive repo `.evp` proofs `PASS`** (`18` standalone incl. `aienux/aienos/proofs/admission.evp`, `4` chained `proofs/flow/`, `1` chained `aienux/aienos/proofs/voice.evp`, `12` extending pinned `omega-evidentia@69181258` `specs/native/{induction,arithmetic}.evp`, both bases verified `axiom_mask=0` first): every one returns `OMEV02_KERNEL_V2_PASS`, `axiom_mask=0`, `declared_axioms=NONE` (`580` own theorems / `863` cumulative slab goals).
- **19 / 19 negative control repo `.evp` files `PASS`** (`15` standalone + `4` chained `proofs/flow/*-broken.evp`): all encode `goals=0` and reject semantically with **`rc=76`**.
- **27 / 27 committed `.omev2` slabs `EXACT_BYTES`**, **6 / 6** non-committed documented pins exact (incl. `state.omev2.sha256`), **8 / 8** `proofs/flow/*.goals` + **7 / 7** `addresses.goals` `Q36.*` exact, and **1 / 1** 1-byte tamper rejected **`rc=74`**.
- **Repo-wide static scan:** `0` `axiom`/`sorry`/`admit`-tactic/`opaque`/`quot`/`native_decide` violations across all `90` `.evp` files (`54` repo + `36` `seed/verified/proofs/`, plus `2` pinned native bases) and all `49` tracked historical `.lean` files (`6/6` scanner negative self-tests caught; benign non-tactic identifiers and historical Lean 4 `NOT_RUN` replay boundary transparently disclosed in `seed/verified/REPO-PROOFS-AUDIT.md` §4).

---

## 6. Executable Prototype & Master Verification Gate (`seed/verified/`)

Implemented in **100% pure seeded OM-2** (zero C, zero Python, zero Rust, zero Lean) compiled via the freshly cold-bootstrapped `omc_uni` (`seed/out/omc-x86_64` on `x86_64`, `seed/out/omc` on `aarch64`):

1. **`seed/verified/om_seal.om`** (`1,822` lines):
   - Completely independent pure seeded OM-2 admission binary sharing **zero source code** with `omc_v0.om`: streaming FIPS 180-4 SHA-256 (`sha256`, `check-base` `rc=20`), define-before-use FNV-1a `.evp` byte-list parser rejecting duplicates/cycles/NULs (`verify-src` `rc=15`, `verify-elf` `rc=16`), zero-axiom policy guard (`check-policy` `rc=73`), canonical 7-goal digest verifier (`check-goals` `rc=18`), and built-in `19/19` `selftest`.
2. **`seed/verified/omc_v0.om`** (`4,582` lines):
   - Untrusted self-certifying compiler: `CoreOM-0` parser preserving exact unmodified raw `<in.core>` bytes, canonical pretty-printer (`print` / `v0_print_stmt` + structural `v0_stmt_eq` verifying `parse(print(ast)) == ast`), `eval_core`, `WfStmtFull`, `lower` + `eval_ir`, `codegen` (§4.3), bit-exact 32-bit `enc_rv64`/`dec_rv64`, 120-byte strict W^X ELF64 emitter, standalone zero-axiom Evidentia `.evp` certificate emitter (`cert <in.core> <out.elf> <out.evp>` emitting `Cert.srcBytes` + `Cert.src_parse_exact` + `Cert.certify_src_to_elf`-backed `Cert.soundness`), and `14/14` fail-closed `selftest`.
3. **`seed/verified/test_v0.om`** (`689` lines):
   - `36` edge cases + `1,200` deterministic pseudo-random `CoreOM-0` programs (`1,236/1,236` total) asserting 3-way exact agreement (`eval_core == eval_ir == exec_rv64`), `parse(print(ast)) == ast` structural equality on all `1,236/1,236` programs, `2,953` codec checks, `626,501/626,501` `dec(enc(w)) == w` round-trips, `36/36` edge raw-source + cert-byte checks, and `100` ELF64 binaries for `rv64_sim.om` cross-execution.
4. **`seed/verified/seal_v0.sh`** & **`seed/verified/run_v0.sh`**:
   - `run_v0.sh` honors `OMC`, `EVIDENTIA_STORE`, `EVIDENTIA_KERNEL`, and `CERT_BASE_SLAB`, verifies 2x bit-exact builds of independent `om_seal`, `omc_v0`, `test_v0`, and unmodified `seed/rv64/rv64_sim.om`, runs `om_seal selftest` (`19/19`), `omc_v0 selftest` (`14/14`), `test_v0` (`1,236/1,236`), `100/100` `rv64_sim` cross-execs + W^X `p_flags=7` refusal (`rc=91`), seals `5` real `.core` programs from raw source bytes (`gcd=21`, `arith_branch=42`, `wrap64=99`, `divz=102`, `loop_overrun=104`) via independent `om_seal` + `seal_v0.sh` + executes them on `rv64_sim`, and verifies **`9/9`** cert attack refusals (`8/8` mandatory + `axiom` injection: `rc=76`×4, `rc=15`, `rc=16`, `rc=18`, `rc=20`, `rc=73`; `0` binaries sealed).
5. **`seed/verified/audit_repo_proofs.sh`** & **`seed/verified/REPO-PROOFS-AUDIT.md`**:
   - Dual-ISA zero-axiom replay & static zero-axiom/zero-`sorry` gate across all `52/52` tracked repo `.evp` files (`33` positive + `19` negative), `27/27` committed `.omev2` slabs, `74` total `.evp` + `2` native bases + `49` historical `.lean` files (`AUDIT_REPO_PROOFS_PASS`).
6. **`seed/verified/verify_all.sh`** (`sha256=593e9bbba345d82b486ddc45bb32175fa0ac1d7889eefa100cace997eb3ef105`; One-Command Cold-Seeded Master Gate, pure POSIX `sh`, fail-closed `set -eu`):
   - **Stage 1 (Cold Seed Bootstrap):** Runs `seed/challenge/run.sh --tree "$PWD" --out build/verified/all/challenge` on `x86_64` (328 B `seed0_x86_64.hex` -> 5,535,533 B `omc_uni`, `cmp` byte-identical to `seed/out/omc-x86_64`), or `seed/omega-from-seed.sh --verify` on `aarch64` (408 B `seed0.hex` -> `uni_stage3` == `seed/out/omc`). Uses the freshly cold-bootstrapped `OMC_BIN` for every subsequent stage.
   - **Stage 2 (Dual-ISA Prover Rebuild & Selftest):** Runs `sh build/verified/prover/rebuild_prover.sh "$OMC_BIN"` (2x bit-exact builds of Oracle A `a64`, Oracle B `x86`, and `evidentia_store`, checks all pinned SHA-256s + `minimal_x86_split.patch` `29ec9419...`, runs `evidentia_store selftest` `11/11` + `evidentia_kernel_v2_dual --selftest` `36/36`).
   - **Stage 3 (18-Slab Zero-Axiom Evidentia Proof Suite `01..18`):** Pins `SLABS.tsv` SHA-256 (`2c905f5c...`), runs `verify_proofs.sh` (`a76d9b1c...`) in dual-ISA lockstep, asserts all 18 pinned `slab_merkle_root`s AND on-disk `.omev2` SHA-256s (`01..18`), `axiom_mask=0`, `227/227` required headline theorems (`1,213` total proved theorems), `18/18` `*-broken.evp` rejections (`rc=76`), and `1/1` 1-byte tamper on `18_v4_ddc_closure.omev2` (`rc=74`).
   - **Stage 4 (Cold-Bootstrapped Independent `om_seal` + `omc_v0..v4`):** Runs `OMC="$OMC_BIN"` across `run_v0.sh` (`om_seal` `19/19`, `omc_v0` `14/14`, `1,236/1,236`, `626,501/626,501`, `100/100` `rv64_sim`, `5/5` sealed + `9/9` cert refusals), `run_v1.sh`, `run_v2.sh`, `run_v3.sh`, and `run_v4.sh` (`eab57158...`, Stage D `18/18` + `pinned_root_18=3e63d3b3...`).
   - **Stage 5 (Repo-Wide 54-`.evp` Proof Audit & Policy Hygiene):** Runs `audit_repo_proofs.sh` (`6b448b28...`, `54/54` `AUDIT_REPO_PROOFS_PASS`), `tests/gates/run.sh zero-disk-secrets`, and `tests/gates/run.sh evidence-immutable`, asserts zero `.lean`/`.c`/`.h`/`.py`/`.rs`/`.omev2` files under `seed/verified/`, exact `36` `.evp` files (`18` pos + `18` broken), `omega-inspector` `11/11` (`decl_after_fn=0`, `unbounded_while=0`, `9/9` `CLEAN`), `om_seal.om` independence, and emits `VERIFY_ALL_PASS`.

---

## 7. Completed Multi-Phase Roadmap (`omc_v0 .. omc_v4`)

| Phase | Milestone | Language & IR Additions | Target & Proof Milestones (Pure Evidentia `OMEV02`) |
|---|---|---|---|
| **Phase 0 + 1 Seam + Phase 2** *(complete)* | `omc_v0` + Independent `om_seal` | Raw ASCII `.core` bytes -> `CoreOM-0` (`u64`, 16 vars, `if`, bounded `while` -> trap `4`, `div` -> trap `2`, `ret`, `trap 1..7`) -> `ΩIR-0` -> `RV64IM-0` -> `Word32` -> 120 B W^X `ELF64` | **Slabs `01..11`** (`2,182` decls / `923` thms / `11/11` `rc=76` / `1/1` `rc=74`), independent `om_seal.om` + `seal_v0.sh` (`5/5` sealed ELFs + `9/9` cert refusals), dual-ISA `evidentia_kernel_v2_dual`, `verify_all.sh` |
| **Phase 3a (Lang)** *(complete)* | `omc_v1` Full Scalar OM-1 + Calls | All 9 scalar types (`bool`, `u8..u64`, `i8..i64`, `void`), signed overflow (trap `1`), shift check (trap `7`), checked casts (trap `5`), multi-fn calls (`JAL`/`JALR`, stack limit trap `6`), cross-bound `verify-cert` (`rc=16`) | **Slabs `12..13`** (`2,555` decls / `+150` thms / `106/106` 3-way `OSC1IR v1` parity vs `rv64_lib.om` / `8/8` refusals `20..27` / `6/6` mutants) |
| **Phase 3b (Lang)** *(complete)* | `omc_v2` Memory Safety + SSA `ΩIR` | Local `new` arrays, `global`/`text`, `view`/`edit` non-aliasing (slots `0..5`), bounds checks (trap `3`), `layout` structs, SSA `ΩIR` with `tok` (`28`) & `origin=0/1` facts (`29`) | **Slabs `14..15`** (`2,696` decls / `+53` thms / `ngcheck_core.oir=03e622a7...` / `53/0` `test_v2` / `16/16` fresh-CLI regressions + `7/7` probes / `8/8` mutants) |
| **Phase 3c (Opt+Multi-ISA)** *(complete)* | `omc_v3` Verified Opts + Multi-ISA + Extractor | 5 `ΩIR` passes (const-fold, DCE, tok-epoch CSE, BCE `origin=1`, regalloc+spilling); `a64linux` (`NATIVE`), `x86linux` (`QEMU_USER_EMULATION`), `rv64` (`rv64_sim`), `a64macos` (Mach-O SHA-256 CD, exec=`NOT_RUN`) | **Slabs `16..17`** (`2,952` decls / `+67` thms / `28/28` 4-target matrix / `9/9` mutants / universal `Extract.translate_sound`, `parse_emit_roundtrip_fuel`, `H_src_correct_discharged`) |
| **Phase 3d (Self-Host)** *(complete)* | `omc_v4` Self-Hosting + 4-Strand Helix DDC | `omc_v4.om` (`3,962` lines, `317eccaa...`, `CLEAN`) compiles itself (`s1==s2`) and the real 12,475-line `evidentia_kernel_v2.om` (`ev_k2_by_v4` `--selftest` `12/6`, `10/10`, `36/36`), with cross-namespace disjointness, `w`-bit `rotr`, `const` immutability, strict W^X `mapnew` | **Slab `18`** (`3,008` decls / `227/227` headline / `1,213` total proved thms / `final_root=3e63d3b3...` / `18/18` `rc=76` / `1/1` `rc=74` / `81/81` probes / `10/10` mutants). Remaining honest gaps: `ng a64` opcode `110` for direct `ev_k2.om`, `omB2` on current `ng.src`, `evidentia_store.om` subset, macOS/RISC-V/GB10 physical silicon `NOT_RUN` |
