<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# `seed/verified/`: Formally Verified Proof-Carrying Omega Compiler (`omc_v0` + Independent `om_seal`)

This directory contains the Phase 0 + Phase 1 seam-closed + Phase 2 premise-eliminated vertical slice of Omega's CompCert/CakeML-style formally verified, proof-carrying compiler (`Raw ASCII .core Bytes -> CoreOM-0 -> ΩIR-0 -> RV64IM-0 -> Word32 -> 120-Byte W^X ELF64`), implemented 100% in pure seeded OM-2 (zero C, zero Python, zero Rust) and formally verified in zero-axiom **Evidentia `OMEV02`** (zero axioms, zero `sorry`, zero `opaque`, zero new Lean kernels) across **dual-ISA lockstep** (`evidentia_kernel_v2_dual`: unmodified `a64linux` + native zero-QEMU `x86linux`).

Normative specification: [`docs/VERIFIED-COMPILER-SPEC.md`](../../docs/VERIFIED-COMPILER-SPEC.md).

---

## Layout

| Path | Role |
|---|---|
| [`verify_all.sh`](verify_all.sh) | **One-command cold-seeded master gate** (pure POSIX `sh`, fail-closed `set -eu`): 328 B `seed0_x86_64.hex` (or 408 B `seed0.hex` on `aarch64`) -> cold `omc_uni` -> dual-ISA prover rebuild & selftests -> **11-slab** zero-axiom `verify_proofs.sh` (`01..11`, pinned roots + `SLABS.tsv` SHA-256s) -> cold-built independent `om_seal` + `run_v0.sh` (`5` raw-`.core`-to-ELF sealed binaries + `9/9` cert attack refusals) -> `audit_repo_proofs.sh` (`52/52` repo `.evp`) + repo hygiene (`VERIFY_ALL_PASS`) |
| [`PROVER.md`](PROVER.md) | Pinned Evidentia `OMEV02` dual-ISA prover toolchain (`evidentia_store`, unmodified `a64linux` Oracle A `b3f97317...`, native zero-QEMU `x86linux` Oracle B `c084dad8...` via strictly minimal 8-site `minimal_x86_split.patch`, lockstep wrapper `evidentia_kernel_v2_dual`, `rebuild_prover.sh`), CLI, `.evp` grammar, TCB, and wall-time benchmarks |
| [`REPO-PROOFS-AUDIT.md`](REPO-PROOFS-AUDIT.md) | Complete fail-closed audit of all `52/52` tracked repo `.evp` proof files outside `evidence/` & `seed/verified/` (`33/33` positive `PASS` `axiom_mask=0` / `572` own theorems, `19/19` negative `rc=76`, `27/27` committed `.omev2` `EXACT_BYTES`, `6/6` documented non-committed pins exact, `1/1` tamper `rc=74`) plus repo-wide `0`-axiom/`0`-`sorry` static scan across all `74` `.evp` + `2` native bases + `49` historical `.lean` files |
| [`audit_repo_proofs.sh`](audit_repo_proofs.sh) | Reproducible pure POSIX `sh` dual-ISA verifier for `REPO-PROOFS-AUDIT.md` (`AUDIT_REPO_PROOFS_PASS`, `6/6` scanner self-tests, `git ls-files` drift protection) |
| [`HOST-GATES-REPORT.md`](HOST-GATES-REPORT.md) | Native x86-64 host verification report (cold 328-byte seed-chain bootstrap, UXL, compiler suites, starter lessons, honest verdicts) |
| `om_seal.om` | **Independent admission sealer (`1,822` lines, ZERO shared source code with `omc_v0.om`):** streaming FIPS 180-4 SHA-256 (`sha256`, `check-base` `rc=20`), define-before-use FNV-1a `.evp` byte-list parser (`verify-src` `rc=15`, `verify-elf` `rc=16`), zero-axiom policy guard (`check-policy` `rc=73`), canonical 7-goal digest checker (`check-goals` `rc=18`), and built-in `19/19` `selftest` |
| `omc_v0.om` | Untrusted pure seeded OM-2 self-certifying compiler (`4,582` lines): `CoreOM-0` parser preserving exact raw `<in.core>` bytes, canonical pretty-printer (`print` + `parse(print(ast))==ast`), `eval_core`, `WfStmtFull` (`<= 262,143` words), `lower` & `eval_ir`, `codegen`, bit-exact 32-bit `enc_rv64`/`dec_rv64`, 120-byte W^X ELF64 emitter, standalone zero-axiom `.evp` certificate emitter (`cert`, emitting `Cert.srcBytes` + `Cert.src_parse_exact` + `Cert.certify_src_to_elf`-backed `Cert.soundness`), and `14/14` `selftest` controls |
| `test_v0.om` | Pure seeded OM-2 differential & parser round-trip suite (`36` edge + `1,200` random = `1,236/1,236` 3-way `eval_core == eval_ir == exec_rv64` + `parse(print(ast))==ast`, `2,953` codec checks, `626,501/626,501` `dec(enc(w))==w`, `36/36` edge raw-source + cert-byte checks, `100` ELFs for `rv64_sim.om`) |
| `seal_v0.sh` | Fail-closed proof-carrying binary sealer (`seal_v0.sh <in.core> <out.elf> [work_dir]` & `--seal-staged <in.core> <in.elf> <in.evp> <out.elf> [work_dir]`): NEVER invokes `omc_v0` to verify its own outputs; uses independent `om_seal` for `check-base` (`11_kernel_metatheory.omev2` `2f94d1c0...`, `rc=20`), `check-policy` (`rc=73`), `verify-src` (`Cert.srcBytes == <in.core>`, `rc=15`), `verify-elf` (`Cert.elfBytes == <staging>`, `rc=16`), `check-goals` (all `7` canonical `Cert.*` type SHA-256s, `rc=18`), plus dual-ISA `evidentia_kernel_v2_dual --verify-v2 --no-axioms` (`axiom_mask=0`), and only then `chmod 0500` + atomic `mv` |
| `run_v0.sh` | Fail-closed POSIX runner (honors `OMC`, `EVIDENTIA_STORE`, `EVIDENTIA_KERNEL`, `CERT_BASE_SLAB`): 2x bit-exact builds (`om_seal`, `omc_v0`, `test_v0`, unmodified `rv64_sim`), `om_seal selftest` (`19/19`), `omc_v0 selftest` (`14/14`), `test_v0` (`1,236/1,236`), `100/100` `rv64_sim` cross-exec + W^X `p_flags=7` `rc=91`, `5/5` raw-`.core`-to-ELF sealed binaries (`gcd=21`, `arith_branch=42`, `wrap64=99`, `divz=102`, `loop_overrun=104`), and `9/9` cert attack refusals (`rc=76`×4, `rc=15`, `rc=16`, `rc=18`, `rc=20`, `rc=73`; `0` binaries sealed) |
| `proofs/SLABS.tsv` | Pure-text pin manifest (`sha256=454aa306...`) of all **11** generated `.omev2` binary slabs (`~118 MiB` total, exact `omev2_sha256` and `slab_merkle_root`; binary `.omev2` slabs are not committed to git and are generated deterministically into `build/verified/proofs/`) |
| `proofs/01_core_semantics.evp` (+ `-broken.evp`) | Concrete zero-axiom 64-bit `Word64` `WordOps.inhabited`, `CoreOM-0` AST & semantics, `Core.core_deterministic`, trap theorems (`decls=535`, root `97ee1a82...`) |
| `proofs/02_lower_sound.evp` (+ `-broken.evp`) | `ΩIR-0` stack IR & semantics, `Lower.lower_sound` by structural induction over all `CoreOM-0` ASTs (`decls=574`, root `17087f16...`) |
| `proofs/03_codegen_sound.evp` (+ `-broken.evp`) | `RV64IM-0` small-step machine & `Codegen.codegen_sound` over flat `List RvInsn` with relative `BNE`/`JAL`, stack/frame invariants, and `ECALL` halts (`decls=777`, root `d42545a8...`) |
| `proofs/04_enc_roundtrip.evp` (+ `-broken.evp`) | Exact 32-bit RV64IM-0 bit-level codec (`Word32`), `RvCodec.enc_dec_roundtrip` over all 16 instructions & bitfields (`decls=835`, root `236a1f4c...`) |
| `proofs/05_end_to_end_cakeml.evp` (+ `-broken.evp`) | Composed `Compiler.compile_end_to_end`, Wheeler/CakeML `CakeML.cakeml_ddc_closure`, and `CakeML.thompson_fixpoint_insufficient` (`decls=856`, root `9837e087...`) |
| `proofs/06_isa_bytes_elf.evp` (+ `-broken.evp`) | **Seam 1:** `RvInsn -> Word32` lowering (`Bytes.WfStmtFull`/`wfStmtFullB`), decoded-word execution via `RvCodec.decode`, byte-for-byte 120-byte strict W^X ELF64 (`p_flags=5`, RWX `p_flags=7` rejected), `Bytes.compile_words_end_to_end`, `Elf64.compile_elf_end_to_end`, `CakeML.cakeml_elf_ddc_closure` (`decls=1287`, root `fc98d189...`) |
| `proofs/07_parser_roundtrip.evp` (+ `-broken.evp`) | **Seam 2:** 18-ctor canonical `CoreTok`, `Front.{parseExpr_printExpr,parseStmt_printStmt,parseProg_printStmt,printStmt_injective}`, `Front.full_pipeline_end_to_end`, and per-binary `Cert.certify_elf*` (`decls=1368`, root `c201dc54...`) |
| `proofs/08_ascii_lexer_parser.evp` (+ `-broken.evp`) | **Premise A eliminated:** raw-ASCII `ByteFront.{lexBytes,parseSrcBytes,printSrcBytes,compileSrcBytes}` over `Core.List@1 Byte`, unconditional `ByteFront.parseSrc_printSrc_roundtrip`, `ByteFront.printSrc_injective`, `ByteFront.bytes_to_elf_end_to_end`, `Cert.certify_src_to_elf`, `5/5` live `rfl` real-`.core` witnesses, `7/7` malformed-ASCII refusals (`decls=1679`, root `d6bbeb33...`) |
| `proofs/09_word64_ring_euclid.evp` (+ `-broken.evp`) | **Premise B eliminated:** `+189` universal `Arith64.*` theorems over `01`'s exact `Word64` ops: complete commutative ring $\mathbb{Z}/2^{64}\mathbb{Z}$, strict total order (`cmp`/`ltu`), and exact 64-bit restoring Euclidean division (`Arith64.divu_euclid_rem_lt`, `Arith64.divu_euclid_eq`, `divu_euclid_unique_q/r`) (`decls=1895`, root `85c09e3b...`) |
| `proofs/10_cakeml_sealer_bft.evp` (+ `-broken.evp`) | **Premise C eliminated:** concrete zero-hypothesis `CakeML.concrete_unconditional_elf_soundness`, `N=4, f=1` BFT quorum `CakeML.bft4_quorum_elf_soundness`, dual-ISA BFT `Sealer.dual_isa_single_fault_eliminated`, `Sealer.admit_src_to_elf_sound`, universal attack refusals `Sealer.reject_*`, and necessity refutations (`decls=2059`, root `5cb3679f...`) |
| `proofs/11_kernel_metatheory.evp` (+ `-broken.evp`) | **Premise D internal meta-theory (honest Gödel boundary):** `KernelMeta.univ_irrefl`/`univ_trans`, `CoreTT` type safety + realizability soundness & empty-context consistency (`corett_weakening`, `corett_subst_pres`, `corett_subject_reduction`, `corett_progress`, `corett_soundness_model`, `corett_consistent`), `axiom_mask_zero_iff`, `unchecked_axiom_inconsistent`, and `merkle_binds_chain` (explicit `CollisionResistant h`) (`decls=2182`, `923` cumulative theorems, pinned root `88eb08f8...`) |
| `proofs/verify_proofs.sh` | Deterministically generates all **11** `.omev2` slabs into `build/verified/proofs/`, verifies exact `SLABS.tsv` SHA-256 (`454aa306...`) + pinned `--require-root` and `118/118` headline theorems (`923` total) in dual-ISA lockstep (`axiom_mask=0`), asserts all `11/11` `*-broken.evp` fail `rc=76`, and asserts 1-byte tamper on `11_kernel_metatheory.omev2` fails `rc=74` |

Scratch/build artifacts live exclusively under gitignored `build/verified/` (`build/verified/all/`, `build/verified/proofs/`, `build/verified/prover/`, `build/verified/v0/`, `build/verified/repo_audit/`, `build/verified/gates/`).

---

## Quick Start (Linux x86-64 or AArch64)

### One-Command Cold-Seeded Master Gate (Recommended)

Assuming the pinned Evidentia prover checkout is present under `build/verified/prover/` (see [`PROVER.md`](PROVER.md) §2 for the initial clone from `omega-evidentia@69181258`):

```sh
# Runs ALL 5 stages cold from the 328-byte hand-written seed0_x86_64.hex (or 408-byte seed0.hex):
#   Stage 1: Cold seed bootstrap -> omc_uni (cmp == seed/out/omc*)
#   Stage 2: Dual-ISA prover 2x rebuild (using cold omc_uni) + store (11/11) & kernel (36/36) selftests
#   Stage 3: 11-slab zero-axiom Evidentia proof suite (01..11, 118/118 headline / 923 total) + 11 rc=76 + rc=74
#   Stage 4: Cold-built independent om_seal (19/19) + omc_v0 (14/14), 1,236 3-way, 100 rv64_sim, 5 raw-.core-to-ELF sealed + 9/9 cert controls
#   Stage 5: Repo-wide 52-.evp proof audit (audit_repo_proofs.sh) + zero-disk-secrets + evidence-immutable + hygiene -> VERIFY_ALL_PASS
sh seed/verified/verify_all.sh
```

### Individual Stage Commands

```sh
# Rebuild dual-ISA prover 2x bit-exact with any verified omc binary:
sh build/verified/prover/rebuild_prover.sh ./seed/out/omc-x86_64

# Machine-check all 11 zero-axiom OMEV02 slabs (01..11) + 11 broken controls + 1-byte tamper in dual-ISA lockstep:
sh seed/verified/proofs/verify_proofs.sh

# Build independent om_seal + omc_v0/test_v0/rv64_sim, run 1,236 differential checks, seal 5 raw-.core-to-ELF binaries & test 9/9 cert attacks:
sh seed/verified/run_v0.sh

# Audit all 52/52 repo .evp files (33 pos + 19 neg) + 27 committed .omev2 + repo-wide 0-axiom/0-sorry scan:
sh seed/verified/audit_repo_proofs.sh

# Proof-carrying compile & seal a single CoreOM-0 program from raw .core bytes (chmod 0500 only after om_seal + dual-ISA kernel PASS):
sh seed/verified/seal_v0.sh program.core build/verified/v0/program.sealed.elf
```

---

## Honest Verification Boundary & Irreducible Minimal TCB

- **Mechanically proved (`OMEV02`, `axiom_mask=0`, `923` theorems / `2,182` decls across 11 chained slabs, verified in dual-ISA lockstep):**
  1. `01`–`05`: Concrete 64-bit `WordOps.inhabited`, `Core.core_deterministic`, `Lower.lower_sound`, `Codegen.codegen_sound`, `RvCodec.enc_dec_roundtrip` (all 16 RV64IM-0 instructions), `Compiler.compile_end_to_end`, `CakeML.cakeml_ddc_closure`, and `CakeML.thompson_fixpoint_insufficient`.
  2. `06`–`07`: Raw `Word32` decoded execution (`Bytes.compile_words_end_to_end`), byte-for-byte 120-byte strict W^X ELF64 (`Elf64.compile_elf_end_to_end`, `Elf64.rwx_rejected`, `CakeML.cakeml_elf_ddc_closure`), and canonical token pipeline (`Front.full_pipeline_end_to_end`, `Front.printStmt_injective`).
  3. `08` (**Premise A eliminated**): Raw-ASCII `ByteFront.parseSrcBytes` over `Core.List@1 Byte`, unconditional `ByteFront.parseSrc_printSrc_roundtrip`, `ByteFront.printSrc_injective`, `ByteFront.bytes_to_elf_end_to_end`, `Cert.certify_src_to_elf`, `5/5` live `rfl` real-`.core` witnesses, and `7/7` malformed-ASCII refusals.
  4. `09` (**Premise B eliminated**): `+189` universal `Arith64.*` theorems proving $\mathbb{Z}/2^{64}\mathbb{Z}$ ring laws, strict total order (`cmp`/`ltu`), and exact restoring Euclidean division (`Arith64.divu_euclid_rem_lt`, `Arith64.divu_euclid_eq`, `divu_euclid_unique_q/r`) over `01`'s exact `Word64` ops.
  5. `10` (**Premise C eliminated**): Zero-hypothesis `CakeML.concrete_unconditional_elf_soundness`, `N=4, f=1` BFT quorum `CakeML.bft4_quorum_elf_soundness`, `Sealer.dual_isa_single_fault_eliminated`, `Sealer.admit_src_to_elf_sound`, all universal attack-refusal theorems `Sealer.reject_*`, and necessity refutations (`no_goal_pin_insufficient`, `single_oracle_insufficient`).
  6. `11` (**Premise D internal meta-theory**): `KernelMeta.univ_irrefl`/`univ_trans`, `CoreTT` type safety (`corett_weakening`, `corett_subst_pres`, `corett_subject_reduction`, `corett_progress`), realizability soundness & empty-context consistency (`corett_soundness_model`, `corett_consistent`), `axiom_mask_zero_iff`, `unchecked_axiom_inconsistent`, and `merkle_binds_chain` (with explicit `CollisionResistant h`).
- **Mechanically proved per sealed binary (`omc_v0 cert` -> independent `om_seal.om` + `seal_v0.sh`, Premise E eliminated):**
  - `omc_v0.om` is strictly an untrusted producer; **none** of `omc_v0.om` (lexer, parser, lowering, codegen, encoder, ELF framing, or cert generator) is in the TCB of any sealed binary. Independent `om_seal.om` (ZERO shared source code with `omc_v0.om`) enforces `check-base` (`11_kernel_metatheory.omev2`, `rc=20`), `check-policy` (`rc=73`), exact raw-source byte equality `Cert.srcBytes == <in.core>` (`rc=15`), exact ELF byte equality `Cert.elfBytes == <staging>` (`rc=16`), and all `7` canonical goal type SHA-256s (`rc=18`), followed by dual-ISA `evidentia_kernel_v2_dual --no-axioms` (`axiom_mask=0`) before `chmod 0500` sealing.
- **Repository-wide audit (`audit_repo_proofs.sh` / `REPO-PROOFS-AUDIT.md`):**
  - `52/52` tracked repo `.evp` files outside `evidence/` and `seed/verified/` verified live in dual-ISA lockstep (`33/33` positive `axiom_mask=0`, `19/19` negative `rc=76`, `27/27` committed `.omev2` `EXACT_BYTES`), plus `0` `axiom`/`sorry`/`admit`-tactic/`opaque`/`quot` across all `74` `.evp` + `2` native bases + `49` historical `.lean` files (Lean 4 compiler replay is **`NOT_RUN`** on this host).
- **What honestly remains in the irreducible TCB:**
  1. **Gödel's Second Incompleteness Theorem (Irreducible Mathematical Boundary):** No sufficiently expressive consistent formal system (including CIC / Evidentia `OMEV02`) can prove its own consistency from within itself. Module `11` proves internal meta-theory for `CoreTT` and `OMEV02` rules inside `OMEV02` (as in MetaCoq/Candle); it does **not** claim to defeat Gödel, nor does it verify the OM-2 source code of `evidentia_kernel_v2.om` itself. Likewise, `KernelMeta.merkle_binds_chain` explicitly exposes `CollisionResistant h` (SHA-256 collision resistance is an unproved cryptographic assumption).
  2. **Minimal redundant software TCB:** `evidentia_kernel_v2_dual` (unmodified `a64linux` Oracle A + native zero-QEMU `x86linux` Oracle B in lockstep), independent `om_seal.om` (`1,822` lines), and cold-bootstrapped `omc_uni` grown from `328 B` `seed0_x86_64.hex` (or `408 B` `seed0.hex`). Whole-compiler extraction discharging `H_src_correct` once-and-for-all on real OM-2 compiler source without per-binary proof checking remains Phase 3 (`omc_v3`).
  3. **Irreducible physical silicon, host OS, simulator, & spec faithfulness boundary:** Mathematical proofs bind raw `.core` bytes to `Elf64.execElf` and `Core.evalProg`, not physical RISC-V / x86-64 / AArch64 / GB10 silicon, host Linux kernel, or `seed/rv64/rv64_sim.om`. All runs on this Linux x86-64 host are reported strictly as **host/emulated `PASS`**, never physical AArch64, RISC-V, or GB10 silicon qualification.
