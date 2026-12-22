<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# `seed/verified/`: Formally Verified Proof-Carrying Omega Compiler (`omc_v0`)

This directory contains the Phase 0 + Phase 1 seam-closed vertical slice of Omega's CompCert/CakeML-style formally verified, proof-carrying compiler (`CoreTok -> CoreOM-0 -> ΩIR-0 -> RV64IM-0 -> Word32 -> 120-Byte W^X ELF64`), implemented 100% in pure seeded OM-2 (zero C, zero Python, zero Rust) and formally verified in zero-axiom **Evidentia `OMEV02`** (zero axioms, zero `sorry`, zero `opaque`, zero new Lean kernels) across **dual-ISA lockstep** (`evidentia_kernel_v2_dual`: unmodified `a64linux` + native zero-QEMU `x86linux`).

Normative specification: [`docs/VERIFIED-COMPILER-SPEC.md`](../../docs/VERIFIED-COMPILER-SPEC.md).

---

## Layout

| Path | Role |
|---|---|
| [`verify_all.sh`](verify_all.sh) | **One-command cold-seeded master gate** (pure POSIX `sh`, fail-closed `set -eu`): 328 B `seed0_x86_64.hex` (or 408 B `seed0.hex` on `aarch64`) -> cold `omc_uni` -> dual-ISA prover rebuild & selftests -> 7-slab zero-axiom `verify_proofs.sh` -> cold-built `run_v0.sh` + 5 sealed ELFs + `6/6` cert negative controls -> repo hygiene (`VERIFY_ALL_PASS`) |
| [`PROVER.md`](PROVER.md) | Pinned Evidentia `OMEV02` dual-ISA prover toolchain (`evidentia_store`, unmodified `a64linux` Oracle A `b3f97317...`, native zero-QEMU `x86linux` Oracle B `c084dad8...` via strictly minimal 8-site `minimal_x86_split.patch`, lockstep wrapper `evidentia_kernel_v2_dual`, `rebuild_prover.sh`), CLI, `.evp` grammar, TCB, and wall-time benchmarks |
| [`HOST-GATES-REPORT.md`](HOST-GATES-REPORT.md) | Native x86-64 host verification report (cold 328-byte seed-chain bootstrap, UXL, compiler suites, starter lessons, honest verdicts) |
| `omc_v0.om` | Pure seeded OM-2 self-certifying compiler: `CoreOM-0` parser, canonical pretty-printer (`print` + structural `parse(print(ast))==ast`), `eval_core`, `WfStmtFull` (`<= 262,143` words), `lower` & `eval_ir`, `codegen`, bit-exact 32-bit `enc_rv64`/`dec_rv64`, 120-byte W^X ELF64 emitter, standalone zero-axiom Evidentia `.evp` certificate emitter (`cert`), pure-OM `verify-elf-bytes`, and `14/14` `selftest` controls |
| `test_v0.om` | Pure seeded OM-2 differential & parser round-trip suite (`36` edge + `1,200` random = `1,236/1,236` 3-way `eval_core == eval_ir == exec_rv64` + `parse(print(ast))==ast`, `2,953` codec checks, `626,501/626,501` `dec(enc(w))==w`, `36/36` edge cert-bytes, `100` ELFs for `rv64_sim.om`) |
| `seal_v0.sh` | Fail-closed proof-carrying binary sealer (`seal_v0.sh <in.core> <out.elf> [work_dir]` & `--seal-staged`): pins `build/verified/proofs/07_parser_roundtrip.omev2` SHA-256 (`rc=20`), stages `0600` ELF + `cert.evp`, runs `verify-elf-bytes` (`rc=16`), encodes `cert.omev2`, pins all 6 canonical `Cert.*` goal type SHA-256s (`rc=18`), requires dual-ISA `evidentia_kernel_v2_dual --verify-v2 --no-axioms` (`axiom_mask=0`), and only then `chmod 0500` + atomic `mv` |
| `run_v0.sh` | Fail-closed POSIX runner (honors `OMC`, `EVIDENTIA_STORE`, `EVIDENTIA_KERNEL`): 2x bit-exact builds (`omc_v0`, `test_v0`, unmodified `rv64_sim`), `test_v0`, `100/100` `rv64_sim` cross-exec + W^X `p_flags=7` `rc=91`, `5/5` proof-carrying sealed ELFs (`gcd=21`, `arith_branch=42`, `wrap64=99`, `divz=102`, `loop_overrun=104`), and `6/6` tampered/forged-cert rejections (`rc=76`×3, `rc=16`, `rc=18`, `rc=20`; `0` binaries sealed) |
| `proofs/SLABS.tsv` | Pure-text pin manifest of all 7 generated `.omev2` binary slabs (exact `omev2_sha256` and `slab_merkle_root`; binary `.omev2` slabs are not committed to git and are generated deterministically into `build/verified/proofs/`) |
| `proofs/01_core_semantics.evp` (+ `-broken.evp`) | Concrete zero-axiom 64-bit `Word64` `WordOps.inhabited`, `CoreOM-0` AST & semantics, `Core.core_deterministic`, trap theorems (`decls=535`, root `97ee1a82...`) |
| `proofs/02_lower_sound.evp` (+ `-broken.evp`) | `ΩIR-0` stack IR & semantics, `Lower.lower_sound` by structural induction over all `CoreOM-0` ASTs (`decls=574`, root `17087f16...`) |
| `proofs/03_codegen_sound.evp` (+ `-broken.evp`) | `RV64IM-0` small-step machine & `Codegen.codegen_sound` over flat `List RvInsn` with relative `BNE`/`JAL`, stack/frame invariants, and `ECALL` halts (`decls=777`, root `d42545a8...`) |
| `proofs/04_enc_roundtrip.evp` (+ `-broken.evp`) | Exact 32-bit RV64IM-0 bit-level codec (`Word32`), `RvCodec.enc_dec_roundtrip` over all 16 instructions & bitfields (`decls=835`, root `236a1f4c...`) |
| `proofs/05_end_to_end_cakeml.evp` (+ `-broken.evp`) | Composed `Compiler.compile_end_to_end`, Wheeler/CakeML `CakeML.cakeml_ddc_closure`, and `CakeML.thompson_fixpoint_insufficient` (`decls=856`, root `9837e087...`) |
| `proofs/06_isa_bytes_elf.evp` (+ `-broken.evp`) | **Seam 1:** `RvInsn -> Word32` lowering (`Bytes.WfStmtFull`/`wfStmtFullB`), decoded-word execution via `RvCodec.decode` (general `shamt6` `SLLI`, exact `a0=100+code` `ECALL`), byte-for-byte 120-byte strict W^X ELF64 (`p_flags=5`, RWX `p_flags=7` rejected), `Bytes.compile_words_end_to_end`, `Elf64.compile_elf_end_to_end`, `CakeML.cakeml_elf_ddc_closure` (`decls=1287`, root `fc98d189...`) |
| `proofs/07_parser_roundtrip.evp` (+ `-broken.evp`) | **Seam 2:** 18-ctor canonical `CoreTok`, `Front.{parseExpr_printExpr,parseStmt_printStmt,parseProg_printStmt,printStmt_injective}`, `Front.full_pipeline_end_to_end`, and per-binary `Cert.certify_elf*` helpers (`decls=1368`, `515` theorems, pinned root `c201dc54...`) |
| `proofs/verify_proofs.sh` | Deterministically generates all 7 `.omev2` slabs into `build/verified/proofs/`, verifies exact `SLABS.tsv` SHA-256 + pinned `--require-root` and `42/42` headline theorems in dual-ISA lockstep (`axiom_mask=0`), asserts all 7 `*-broken.evp` fail `rc=76`, and asserts 1-byte tamper fails `rc=74` |

Scratch/build artifacts live exclusively under gitignored `build/verified/` (`build/verified/all/`, `build/verified/proofs/`, `build/verified/prover/`, `build/verified/v0/`, `build/verified/gates/`).

---

## Quick Start (Linux x86-64 or AArch64)

### One-Command Cold-Seeded Master Gate (Recommended)

Assuming the pinned Evidentia prover checkout is present under `build/verified/prover/` (see [`PROVER.md`](PROVER.md) §2 for the initial clone from `omega-evidentia@69181258`):

```sh
# Runs ALL 5 stages cold from the 328-byte hand-written seed0_x86_64.hex (or 408-byte seed0.hex):
#   Stage 1: Cold seed bootstrap -> omc_uni (cmp == seed/out/omc*)
#   Stage 2: Dual-ISA prover 2x rebuild (using cold omc_uni) + store (11/11) & kernel (36/36) selftests
#   Stage 3: 7-slab zero-axiom Evidentia proof suite + 7 broken controls + tamper (dual-ISA lockstep)
#   Stage 4: Cold-built omc_v0, 1,236 3-way + parse(print(ast))==ast, 100 rv64_sim, 5 sealed ELFs + 6/6 cert neg controls
#   Stage 5: zero-disk-secrets + evidence-immutable + pure-.om hygiene -> VERIFY_ALL_PASS
sh seed/verified/verify_all.sh
```

### Individual Stage Commands

```sh
# Rebuild dual-ISA prover 2x bit-exact with any verified omc binary:
sh build/verified/prover/rebuild_prover.sh ./seed/out/omc-x86_64

# Machine-check all 7 zero-axiom OMEV02 slabs + 7 broken controls + 1-byte tamper in dual-ISA lockstep:
sh seed/verified/proofs/verify_proofs.sh

# Build omc_v0/test_v0/rv64_sim, run 1,236 differential + parser checks, seal 5 ELFs & test 6/6 tampered/forged certs:
sh seed/verified/run_v0.sh

# Proof-carrying compile & seal a single CoreOM-0 program (chmod 0500 only after dual-ISA kernel PASS):
sh seed/verified/seal_v0.sh program.core build/verified/v0/program.sealed.elf
```

---

## Honest Verification Boundary & Minimal TCB

- **Mechanically proved (`OMEV02`, `axiom_mask=0`, `515` theorems across 7 chained slabs, verified in dual-ISA lockstep):**
  1. `WordOps.inhabited` (concrete wrapping 64-bit `Word64` model) & `Core.core_deterministic` (`01`)
  2. `Lower.lower_sound`: `forall p env, IR.evalProg (Lower.lowerStmt p) env = Core.evalProg p env` (`02`)
  3. `Codegen.codegen_sound`: `forall ir wf env, Rv.execProg (Codegen.codegenProg ir) env = IR.evalProg ir env` (`03`)
  4. `RvCodec.enc_dec_roundtrip`: `forall ins, RvCodec.decode (RvCodec.encode ins) = Some ins` over all 16 RV64IM-0 instructions (`04`)
  5. `Compiler.compile_end_to_end`, `CakeML.cakeml_ddc_closure`, and `CakeML.thompson_fixpoint_insufficient` (`05`)
  6. `Bytes.compile_words_end_to_end`, `Elf64.emit_is_wx`, `Elf64.rwx_rejected` (`p_flags=7`), **`Elf64.compile_elf_end_to_end`**, and **`CakeML.cakeml_elf_ddc_closure`** over raw decoded `Word32` instructions and exact 120-byte strict W^X ELF64 bytes (`06`)
  7. `Front.parseExpr_printExpr`, `Front.parseStmt_printStmt`, `Front.parseProg_printStmt`, `Front.printStmt_injective`, **`Front.full_pipeline_end_to_end`**, and per-binary `Cert.certify_elf*` (`07`)
- **Mechanically proved per sealed binary (`omc_v0 cert` + `seal_v0.sh`):**
  - Every binary sealed by `seal_v0.sh` carries an independent zero-axiom `OMEV02` proof (`Cert.{wf,words_exact,elf_exact,is_wx,soundness}`) binding the exact staged ELF64 bytes on disk (`verify-elf-bytes`) to `Elf64.compileToElf Cert.prog` and `Core.evalProg`, checked by `evidentia_kernel_v2_dual --no-axioms` before `chmod 0500` sealing. This removes `omc_v0`'s lowering, codegen, encoder, and ELF framing from the TCB of every sealed output.
- **What honestly remains in the TCB:**
  1. **Proof kernel & bootstrap compiler:** `evidentia_kernel_v2.om`'s CIC/DTT type-checking logic and the cold-bootstrapped `omc_uni` (mitigated by cold 328-byte seed bootstrap in `verify_all.sh` + dual-ISA lockstep execution of unmodified `a64linux` Oracle A and native zero-QEMU `x86linux` Oracle B, eliminating both silent QEMU bugs and silent `x86linux` backend/patch bugs as single points of failure).
  2. **Specification & text-to-AST review:** Faithfulness of `Core.evalProg` / `Elf64.execElf` to real RISC-V 64IM + Linux `SYS_exit`, and inspecting `Cert.prog` against the input `.core` text file (backed by `parse(print(ast))==ast` on `1,236/1,236` programs and `Front.*`). Full compiler-source extraction (`H_src_correct` once-and-for-all without per-binary proof checking) remains Phase 3 (`omc_v3`).
  3. **Host execution boundary:** Unmodified `seed/rv64/rv64_sim.om`, host Linux kernel, and host CPU (`x86_64` + `qemu-aarch64-static` for Oracle A on x86-64 hosts). Host/emulated runs are reported strictly as host/emulated `PASS`, never physical AArch64, RISC-V, or GB10 silicon qualification.
