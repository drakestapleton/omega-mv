<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Evidentia OMEV02 Prover Setup and Reference (`seed/verified`)

This document pins the Evidentia `OMEV02` native proof toolchain used to author and machine-check zero-axiom formal compiler proofs under `seed/verified/proofs/`.

## 1. Pinned Upstream Source & Digests

- **Canonical Repository:** `https://interplane.io/drakestapleton/omega-evidentia.git`
  (Note: the GitHub mirror `https://github.com/drakestapleton/omega-evidentia` is at `7a69d1e8a1a80deb6d86009e2df32048809ce78e`, prior to commit `61ed15d6327b2b7d549f6ea6c8b55175175ea467` which added native `.evp` authoring to `evidentia_store.om` and `--no-axioms`/`--require-root` policy flags to `evidentia_kernel_v2.om`. Cloning or fetching `interplane/main` brings in `61ed15d` plus Rumble M0..M8.)
- **Pinned Commit (`main`):** `69181258a07e7c653faab8c334f6f02946bd114d`
- **Local Scratch Checkout (gitignored):** `build/verified/prover/omega-evidentia`
- **Host Compiler (`omega-mv`):**
  - `seed/out/omc-x86_64` SHA-256: `bba1237726646b8fc24dc585f96c01578eec8f638a109077b0a3bcd197a481b7`
  - `seed/out/omc` (AArch64 reference) SHA-256: `7a1069718f5cefff5affae888a74d5b0514619864b59a9bec27673bedf931b19`

### Source & Built Binary SHA-256 Table

| Artifact | Path | Target / Mode | Bytes | SHA-256 |
|---|---|---|---:|---|
| Kernel v2 source (TCB, unmodified upstream) | `build/verified/prover/omega-evidentia/src/evidentia_kernel_v2.om` | OM-2 source (`SHA256SUMS.txt` match) | 329,589 | `1e4232ee095a7fab0950d6afe6a8e850954833bbfa0dfc7af5616b0ffde9fb1f` |
| Minimal x86-64 ANF/guard split patch | `build/verified/prover/x86_src/minimal_x86_split.patch` | Deterministic `diff -u` (8 strictly minimal sites) | 3,627 | `55c253ec2022235aa1b29cbef6a3842c8eb0f9362f28c234dedd847e25deb17f` |
| Kernel v2 source (x86-64 mechanical split) | `build/verified/prover/x86_src/evidentia_kernel_v2.om` | OM-2 source (`target x86linux` + 8 splits) | 330,005 | `62a8696c6939139106007d82e1102ba7f330cc1942ebb8268bd163237b2550ce` |
| Store/Author source (untrusted) | `build/verified/prover/omega-evidentia/src/evidentia_store.om` | OM-2 source (`SHA256SUMS.txt` match) | 105,621 | `2d71c338e7a01d9997db45cde7ae25fdda7a1f83624aa44e7639f607627a22ec` |
| Kernel v2 binary — **Oracle A** (TCB, unmodified) | `build/verified/prover/a64/evidentia_kernel_v2` | Static ELF64 `a64linux` | 347,456 | `b3f973177eef93f4ae1e42455ef27bdcaa5ad34ad3e2e3a8c943be172d2c8239` |
| Kernel v2 binary — **Oracle B** (native zero-QEMU) | `build/verified/prover/bin/evidentia_kernel_v2_x86` | Static ELF64 `x86linux` (native x86-64) | 677,047 | `c084dad813aeb2639e00baaa2b5175b0ab637561535303feef7bb7b26e6778b9` |
| Store binary (native x86-64, untrusted) | `build/verified/prover/bin/evidentia_store` | Static ELF64 `x86linux` | 215,093 | `4cfff47b7cfa2c6ce9cce083d7ef5309a0c5473e3ec429aca6732fb2af2a594f` |
| Store binary (AArch64, untrusted) | `build/verified/prover/a64/evidentia_store` | Static ELF64 `a64linux` | 108,912 | `8f158013b5ecf8b6a8b288d6e44afbccb864f0399a7956392af8e1609e2de4be` |
| Kernel v2 **Dual-ISA lockstep wrapper** | `build/verified/prover/bin/evidentia_kernel_v2_dual` | POSIX `sh` (runs Oracle A + Oracle B in lockstep) | 4,039 | `36f0aa8614fc2b28b1ea1b4566047ff54ecc16f58df5917f5e52cd9d11213764` |
| Kernel v2 Oracle A dispatcher wrapper | `build/verified/prover/bin/evidentia_kernel_v2` | POSIX `sh` (`a64` native or `qemu-aarch64-static`) | 524 | Wrapper around unmodified `a64/evidentia_kernel_v2` |
| Reproducible dual-ISA builder | `build/verified/prover/rebuild_prover.sh` | POSIX `sh` (`rebuild_prover.sh <OMC_BIN>`) | 7,606 | `46694ab71bba2c584b415443bab24be4621eaad344a32e2839fba8a6a7ef7641` |

### Dual-ISA Prover Architecture: Unmodified `a64linux` (Oracle A) + Native `x86linux` (Oracle B)

When `target x86linux` is prepended directly to unmodified `src/evidentia_kernel_v2.om`, `seed/out/omc-x86_64` fails with `error 12` (`alloc` register pool exhaustion): in `seed/omc/omc.om`, `a64linux` (`xtarget == 0`) permits `16 + cs_n` active slots, whereas `x86linux` (`xtarget != 0`) enforces a strict 16-register pool (`cs_n = 0`) during evaluation of deeply nested expressions.

To close the x86-64 prover TCB seam **without** discarding upstream SHA-256 provenance, we run **two independent prover binaries in fail-closed lockstep**:

1. **Oracle A (`build/verified/prover/a64/evidentia_kernel_v2`, `b3f97317...`):** Compiled **100% unmodified** from upstream `omega-evidentia@69181258` `src/evidentia_kernel_v2.om` to AArch64 Linux ELF64 (`a64linux`). Bit-exact across `./seed/out/omc-x86_64` and `qemu-aarch64-static ./seed/out/omc`, and preserved intact (never overwritten). Runs natively on AArch64 hosts and via `/usr/bin/qemu-aarch64-static` on x86-64 hosts.
2. **Oracle B (`build/verified/prover/bin/evidentia_kernel_v2_x86`, `c084dad8...`):** Compiled natively for `target x86linux` from `build/verified/prover/x86_src/evidentia_kernel_v2.om`, which applies the strictly minimal, audited, semantics-preserving mechanical split patch `build/verified/prover/x86_src/minimal_x86_split.patch` to unmodified upstream `src/evidentia_kernel_v2.om`. Executes **natively on x86-64 Linux with zero QEMU**, verified 2x bit-exact under `omc-x86_64` AND bit-exact across `omc-x86_64` vs `qemu-aarch64-static ./seed/out/omc`.
3. **Dual-ISA Lockstep Wrapper (`build/verified/prover/bin/evidentia_kernel_v2_dual`):** Invokes **both** Oracle A and Oracle B in parallel, verifies identical exit codes, identical stderr, exact `/proc/self/exe` `kernel_sha256` self-reporting against each binary's actual on-disk SHA-256, and byte-for-byte identical normalized stdout (`profile`, `decls`, `slab_merkle_root`, `payload_sha256`, `io_mode`, `axiom_mask`, `declared_axioms`). Fails closed (`rc=90..94`) on any missing oracle or divergence.

#### Exact Audited Minimal Patch (`build/verified/prover/x86_src/minimal_x86_split.patch`)

Ablation-verified **strictly minimal** across all 12,476 lines of `src/evidentia_kernel_v2.om`: removing **any single one** of the 8 sites causes `omc-x86_64` to fail with `error 12` at that exact line. Total diff: `+1` `target x86linux` directive, `-8` original lines replaced by `+28` pure mechanical split lines (`x86_*` local names verified absent from upstream; zero logic, control-flow, or evaluation-order changes):

| # | Upstream Line | Function | Mechanical Refactor (100% Semantics-Preserving) |
|---:|---:|---|---|
| 1 | `5418` | `whnf_try_iota_reduce` | Split 6-way right-associative `and` guard into two 3-way nested `if` guards in exact left-to-right order |
| 2 | `5435` | `whnf_try_iota_reduce` | Split 6-way right-associative `and` guard into two 3-way nested `if` guards in exact left-to-right order |
| 3 | `5828` | `whnf_ex` | ANF-bind 4 pure `get` arguments (`x86_dv`, `x86_dlp`, `x86_eb`, `x86_ec`) before `expr_inst_levels` |
| 4 | `6421` | `expr_struct_eq` | ANF-bind 2 pure `get` arguments (`x86_la`, `x86_lb`) before `lvl_struct_eq` |
| 5 | `7301` | `dtt_step_infer_cont` | ANF-bind 4 pure `get` arguments (`x86_ct`, `x86_cl`, `x86_hb`, `x86_hc`) before `expr_inst_levels` |
| 6 | `8589` | `check_strict_pos_field` | ANF-bind 2 pure `get` arguments (`x86_la`, `x86_lb`) before `lvl_eq` |
| 7 | `9014` | `admit_ind_block_member` | ANF-bind 2 pure `get` arguments (`x86_na`, `x86_nb`) before `name_eq` |
| 8 | `9278` | `admit_ctor` | ANF-bind 2 pure `get` arguments (`x86_la`, `x86_lb`) before `lvl_eq` |

Sanity check: stripping line 1 (`target x86linux`) from `x86_src/evidentia_kernel_v2.om` also compiles cleanly to `a64linux` and passes `--selftest-univ`, `--selftest-bigint`, and `proofs/flow/conservation.omev2` with identical Merkle roots.

## 2. Exact Reproducible Build Commands

### One-Command Reproducible Rebuild (Used by Cold-Seeded Master Gate)

Given any verified `omc` binary `<OMC_BIN>` (e.g., cold-bootstrapped `omc_uni` from `seed/challenge/run.sh`, or `./seed/out/omc-x86_64`):

```sh
# Rebuilds all 4 binaries 2x each with <OMC_BIN>, checks pinned source/patch/binary SHA-256s
# and 2x bit-exact cmp, preserves existing Oracle A untouched, and runs store (11/11) +
# dual-ISA kernel --selftest (36/36):
sh build/verified/prover/rebuild_prover.sh ./seed/out/omc-x86_64

# Faster selftest mode (store 11/11 + dual univ/bigint + native x86 36/36):
sh build/verified/prover/rebuild_prover.sh ./seed/out/omc-x86_64 --fast-selftest

# Rebuild & verify 2x bit-exact pins only (skip selftests):
sh build/verified/prover/rebuild_prover.sh ./seed/out/omc-x86_64 --skip-selftest
```

### Initial Upstream Fetch & Full Bootstrap (From Scratch)

Run from the repository root `/home/antigravity/drakestapleton/omega-mv`:

```sh
set -euo pipefail
mkdir -p build/verified/prover/bin build/verified/prover/a64 build/verified/prover/x86_src

# 1. Fetch pinned canonical omega-evidentia commit (never inside tracked paths)
git clone https://interplane.io/drakestapleton/omega-evidentia.git \
  build/verified/prover/omega-evidentia
git -C build/verified/prover/omega-evidentia checkout 69181258a07e7c653faab8c334f6f02946bd114d

# Verify upstream source SHA-256 pins
(cd build/verified/prover/omega-evidentia && \
  grep -E 'src/evidentia_(kernel_v2|store)\.om$' SHA256SUMS.txt | sha256sum -c -)

# 2. Apply audited minimal_x86_split.patch and rebuild all dual-ISA artifacts 2x bit-exact
sh build/verified/prover/rebuild_prover.sh ./seed/out/omc-x86_64
```

## 3. CLI Usage & Exit Codes

### Step A: Untrusted `.evp` Encoding (`evidentia_store`)

`evidentia_store` parses `.evp` source and writes a binary `OMEV02` Merkle-DAG slab. Its output `OMEV02_ENCODED_UNCHECKED` establishes **nothing logically**; only `evidentia_kernel_v2` decides mathematical validity.

```sh
# Author a standalone .evp file into an OMEV02 slab (empty initial environment):
build/verified/prover/bin/evidentia_store author <source.evp> <out.omev2>

# Author a .evp file extending an existing base slab:
build/verified/prover/bin/evidentia_store author <source.evp> <out.omev2> <base.omev2>

# List theorem names and canonical type SHA-256 digests:
build/verified/prover/bin/evidentia_store goals <slab.omev2>

# Lossless text DAG round-trip & structural inspection:
build/verified/prover/bin/evidentia_store disassemble <slab.omev2> > slab.dag
build/verified/prover/bin/evidentia_store assemble slab.dag <out.omev2>
build/verified/prover/bin/evidentia_store inspect <slab.omev2> [--force-pread]
build/verified/prover/bin/evidentia_store selftest
```

### Step B: Trusted Verification (`evidentia_kernel_v2_dual`, `_x86`, Oracle A)

| Binary / Wrapper | Path | When to Use |
|---|---|---|
| **Dual-ISA Lockstep (Recommended for gates/final certs)** | `build/verified/prover/bin/evidentia_kernel_v2_dual` | Runs **both** native `x86linux` (Oracle B) and unmodified `a64linux` (Oracle A) in parallel; fails closed on any divergence (`rc=90..94`). |
| **Native x86-64 (Zero QEMU, ~2.5x faster)** | `build/verified/prover/bin/evidentia_kernel_v2_x86` | Fast native iteration on x86-64 hosts with zero QEMU; always re-check final slabs with `evidentia_kernel_v2_dual`. |
| **Oracle A (Unmodified AArch64)** | `build/verified/prover/bin/evidentia_kernel_v2` | Unmodified upstream `a64linux` binary (`a64/evidentia_kernel_v2`, native on AArch64 or `qemu-aarch64-static` on x86-64). |

```sh
# Dual-ISA zero-axiom verification of an OMEV02 slab (recommended for final verification):
build/verified/prover/bin/evidentia_kernel_v2_dual --verify-v2 <slab.omev2> --no-axioms

# Dual-ISA verification pinned to an exact 64-hex-char slab_merkle_root:
build/verified/prover/bin/evidentia_kernel_v2_dual --verify-v2 <slab.omev2> --no-axioms \
  --require-root <64-hex-sha256>

# Fast native zero-QEMU x86-64 verification (interactive iteration):
build/verified/prover/bin/evidentia_kernel_v2_x86 --verify-v2 <slab.omev2> --no-axioms

# Built-in kernel self-tests (universe solver, multi-limb bigint, DTT + 36 adversarial controls):
build/verified/prover/bin/evidentia_kernel_v2_dual --selftest-univ
build/verified/prover/bin/evidentia_kernel_v2_dual --selftest-bigint
build/verified/prover/bin/evidentia_kernel_v2_dual --selftest
```

### Kernel v2 Verdict & Exit Codes

- **Success (`rc=0`):** Prints one line:
  `OMEV02_KERNEL_V2_PASS profile=1 decls=<N> slab_merkle_root=<HEX> payload_sha256=<HEX> kernel_sha256=<HEX> io_mode=<mapnew|pread> axiom_mask=0 declared_axioms=NONE`
- **Rejection (`rc!=0`):** Prints `OMEV02_KERNEL_V2_REJECT rc=<N>`:
  - `71` (`K_ERR_SORRY`): `sorryAx` detected
  - `72` (`K_ERR_NATDEC`): `Lean.ofReduceBool` / `native_decide` detected
  - `73` (`K_ERR_UNDECL_AX`): undeclared / disallowed axiom (or nonzero `axiom_mask` under `--no-axioms`)
  - `74` (`K_ERR_CORRUPT`): corrupt header, SHA-256/Merkle mismatch, or `--require-root` mismatch
  - `75` (`K_ERR_TYPE`): ill-typed declaration, undeclared/duplicate/circular reference, counterfeit primitive closure, bad constructor/projection
  - `76` (`K_ERR_DEFEQ`): proof term type does not match theorem statement (definitional equality failure; expected code for broken-theorem negative controls)
  - `77` (`K_ERR_TRUST_COMP`): `Lean.trustCompiler` detected
  - `78` (`K_ERR_STRICT_POS`): strict positivity violation in inductive declaration
  - `79` (`K_ERR_LARGE_ELIM`): forbidden large elimination from `Prop` into `Type`
  - `80` (`K_ERR_CAPACITY`): resource/step budget exceeded
  - `85` (`K_ERR_UNSUPPORTED`): unsupported profile/feature/imports/unsafe decl
  - `86` (`K_ERR_INTERNAL`): I/O or internal argument error
- **Dual-ISA Wrapper Fail-Closed Codes (`evidentia_kernel_v2_dual`):**
  - `90`: missing Oracle A/B binary or required emulator
  - `91`: exit-code divergence between Oracle A (`a64`) and Oracle B (`x86`)
  - `92`: stderr divergence between Oracle A and Oracle B
  - `93`: normalized stdout divergence (verdict, `decls`, `slab_merkle_root`, `payload_sha256`, `axiom_mask`, etc.)
  - `94`: `/proc/self/exe` `kernel_sha256` self-hash mismatch against on-disk binary SHA-256

## 4. Supported `.evp` Language, Grammar & Tactics

Derived directly from `src/evidentia_store.om` (`p_author`, `p_family`, `p_parse`, `p_proof`) and `src/evidentia_kernel_v2.om`:

### 4.1 Lexical Rules

- Comments begin with `;` and run to end of line.
- Identifiers are dot-separated segments (e.g., `Core.eval`, `Nat.succ`, `Eq.refl`).
- Explicit universe parameters/arguments follow `@`, comma-separated (e.g., `Eq@u_1`, `Eq@1`, `Eq.rec@0,1`, `List.rec@u,u_1`). There is **no implicit argument inference** and **no universe inference**.
- Integer literals `0`, `1`, `2`, ... parse as `EX2_NAT_LIT` (up to `u64` in `.evp` authoring; kernel supports multi-limb `> 2^128`) and require canonical `Nat` in scope.

### 4.2 Top-Level Declarations

| Form | Syntax | Notes |
|---|---|---|
| Definition | `def Name[@u,...] Type Term` | Unfolds under delta reduction |
| Opaque def | `opaque Name[@u,...] Type Term` | Type-checked; never unfolds under delta reduction |
| Theorem | `theorem Name[@u,...] Type (Term \| by ...)` | Proof term or tactic script; must inhabit `Prop` (`Sort 0`) |
| Non-recursive inductive | `inductive Name[@u,...] nParams nIndices nCtors Type` | Followed immediately by `nCtors` `ctor` lines in tag order and `rec`/`recK` |
| Recursive inductive | `recursive Name[@u,...] nParams nIndices nCtors Type` | Sets `IND_FLAG_IS_REC`; kernel checks strict positivity and derives recursor type |
| Constructor | `ctor Name.c[@u,...] nFields Type` | Parent prefix MUST match current family `Name` |
| Recursor | `rec Name.rec[@u,...] Type` | Must match kernel-derived recursor type (with universe param `u` for motive) |
| K-like Recursor | `recK Name.rec@u,... Type` | For `Prop` singleton inductives like `Eq` (sets K-reduction flag `2`) |
| Goal pin | `goal Name <64-hex-type-digest>` | Pins theorem type hash from `BASE` slab (inspect via `evidentia_store goals`) |
| Reprove | `reprove Name (Term \| by ...)` | Replaces proof of pinned theorem from `BASE` while retaining its exact type |

**Structurally forbidden in `.evp` authoring:** `axiom` and `quot` are rejected with `ST_ERR_UNSUPPORTED` (`rc=85`), enforcing zero axioms by construction.

### 4.3 Term Grammar

- `Prop` (`Sort 0`), `Type` (`Sort 1`), `Sort@0`..`Sort@32`, `Sort@u`
- Bound variables (lexically scoped, max depth 1024)
- Constants `Name` or `Name@l1,l2,...` (universe count must match declaration arity)
- Non-negative decimal literals `0`, `1`, ...
- Lambda: `(fun x T body)` (single binder per `fun`)
- Dependent product / arrow: `(forall x T body)` (single binder per `forall`; write non-dependent `A -> B` as `(forall _ A B)`)
- Application: `(f a b c)` (left-associative multi-argument application)
- **Not present in `.evp` surface syntax:** no `let`, no `proj`, no `match`, no implicit arguments, no infix operators, no mutual inductive blocks (declare one `inductive` or `recursive` family at a time; stratify mutually related types such as `Expr` then `Stmt`).

### 4.4 Proof Tactics (`by ...`)

A theorem body starting with `by` accepts zero or more `intro <name>` steps (each consuming one outer `forall` binder) followed by exactly one closing command:

1. `exact <Term>` -- supplies an explicit CIC proof term (most general; used with `Nat.rec@0`, `<AST>.rec@0`, `Eq.rec@0,1`).
2. `rfl` -- emits `(Eq.refl@u A lhs)` for target `(Eq@u A lhs rhs)`; kernel verifies `lhs == rhs` definitionally (beta/delta/iota/K/Nat-literal reduction).
3. `split_rfl` -- closes right-nested `And` conjunctions of equalities via `And.intro` + `Eq.refl` (requires `And` and `And.intro` in scope).
4. `cases` -- generates an exhaustive dependent recursor tree over outer `forall` binders whose domains are finite nullary `inductive` types (0 params, 0 indices, 1..32 ctors, up to 8 binders, max 256 total combinations), closing every leaf with `rfl` or `split_rfl`.
5. `poly` -- proof-producing polynomial normalizer over `Count.plus` and `Count.times` (distributes, associates, commutes, sorts). Requires `Count.{plus,times,same,trans,sym,liftLeft,liftRight,comm,timesComm,assoc,timesAssoc,swap,timesSwap,addTimes,timesAdd}` from `specs/native/induction.evp` + `specs/native/arithmetic.evp` in scope. Emits explicit library proof terms; adds zero kernel rules.

### 4.5 Reserved Primitive Closure Guard (Important Gotcha)

`evidentia_kernel_v2` validates pinned canonical closure SHA-256 hashes (`foundation_id`) for the following reserved names:

- Root types: `Nat`, `Bool`, `String`, `Eq`, `Iff`, `Nonempty`
- `Nat` operations: `Nat.add`, `Nat.sub`, `Nat.mul`, `Nat.pow`, `Nat.div`, `Nat.mod`, `Nat.beq`, `Nat.ble`, `Nat.gcd`

**Rule for `.evp` authors:**
- Declare `Nat`, `Bool`, and `Eq` using their standard canonical declarations (matching `specs/native/induction.evp` and `proofs/word_replay/m3_word_replay.evp`), or extend `specs/native/induction.evp` + `specs/native/arithmetic.evp` via the `BASE` argument.
- **Never** define custom helpers under `Nat.add`, `Nat.sub`, `Nat.mul`, `Nat.div`, `Nat.mod`, `Nat.beq`, `Nat.ble`, `Nat.gcd`, or `Nat.pow` -- `evidentia_kernel_v2` will reject non-canonical closures with `OMEV02_PRIMITIVE ... rc=75`. Define custom arithmetic/comparison helpers in your own namespace (e.g., `Count.plus`, `Core.add`, `Core.sub`, `Core.mul`, `Core.div`, `Core.lt`, `Core.eq`).

## 5. Trusted Computing Base (TCB) & Dual-ISA Seam Reduction

| Component | In TCB? | Role & Dual-ISA Redundancy |
|---|---|---|
| `src/evidentia_kernel_v2.om` (CIC/DTT kernel logic) | **YES (Core TCB)** | Standalone iterative CIC/DTT type checker, strict positivity + large-elim guards, derived recursors, canonical Merkle-DAG + SHA-256 verification, zero-axiom enforcement, `/proc/self/exe` self-hashing. Zero external prover/solver/dataset/network I/O. |
| Oracle A (`a64/evidentia_kernel_v2`) + Oracle B (`bin/evidentia_kernel_v2_x86`) via `evidentia_kernel_v2_dual` | **YES (Redundant Dual-ISA Pair)** | Every proof checked by `evidentia_kernel_v2_dual` MUST be accepted byte-for-byte identically by **both** unmodified AArch64 Oracle A and native zero-QEMU x86-64 Oracle B (with verified on-disk `/proc/self/exe` self-hashes). |
| `/usr/bin/qemu-aarch64-static` (on x86-64 hosts) | **NO LONGER SINGLE POINT OF FAILURE** | Used ONLY by Oracle A on x86-64 hosts; **completely absent** from Oracle B (`evidentia_kernel_v2_x86`), which executes natively on the x86-64 CPU. A silent QEMU user-mode emulation bug cannot falsely accept an invalid proof because native Oracle B rejects it independently and `evidentia_kernel_v2_dual` fails closed (`rc=91..93`). |
| `omc` `x86linux` backend + 8-site `minimal_x86_split.patch` | **NO LONGER SINGLE POINT OF FAILURE** | Used ONLY by Oracle B; **completely absent** from Oracle A, which compiles 100% unmodified upstream `src/evidentia_kernel_v2.om` through `omc`'s `a64linux` backend. A silent x86-64 backend or split-patch bug cannot falsely accept an invalid proof because unmodified Oracle A rejects it independently and `evidentia_kernel_v2_dual` fails closed (`rc=91..93`). |
| `seed/out/omc-x86_64` / `omc_uni` (cold-bootstrapped from 328 B seed) | **YES (Mitigated by Dual Backends + Cold Seed)** | Pure seeded OM-2 compiler compiling both kernels (bit-exact parity verified across `omc-x86_64`, `omc`, and cold-bootstrapped `omc_uni`). |
| Host Linux kernel + x86-64 / AArch64 silicon | **YES (Physical TCB)** | Host OS/CPU execution. Note per `AGENTS.md`: host emulation of Oracle A on x86-64 is never reported as AArch64 hardware qualification; native AArch64 execution occurs on AArch64 Linux silicon (e.g., DGX Spark). |
| `src/evidentia_store.om` -> `build/verified/prover/bin/evidentia_store` | **NO (Untrusted)** | Parses `.evp` syntax, runs tactics (`rfl`/`split_rfl`/`cases`/`poly`), and serializes `OMEV02` slabs. Any bug in `evidentia_store` is caught by both `evidentia_kernel_v2` oracles. |

**Why Dual-ISA Lockstep Strictly Reduces the Prover TCB:**
- Running Oracle A alone on x86-64 trusted `qemu-aarch64-static` as a single point of failure.
- Running Oracle B alone would eliminate QEMU, but would trust the `x86linux` backend and the 8-site split patch as a single point of failure.
- Running **`evidentia_kernel_v2_dual`** requires simultaneous agreement between two independent ISAs, two independent `omc` backends, unmodified upstream source vs audited 8-site split source, and native x86-64 silicon (zero QEMU) vs QEMU AArch64 emulation — eliminating BOTH silent QEMU bugs AND silent `x86linux` backend/patch bugs simultaneously!

## 6. Verification, Dual-ISA Lockstep Parity & Wall-Time Benchmarks

All tests executed on `Linux devbox x86_64` comparing **Oracle A** (`build/verified/prover/a64/evidentia_kernel_v2`, `b3f97317...`, unmodified `a64linux` via `qemu-aarch64-static`) against **Oracle B** (`build/verified/prover/bin/evidentia_kernel_v2_x86`, `c084dad8...`, native `x86linux`, zero QEMU):

### 6.1 Determinism, Cross-Compiler Parity & Fail-Closed Wrapper Controls

1. **2x Determinism & Cross-Compiler Bit-Exact Parity (both ISAs):**
   - Oracle A (`a64linux` unmodified): `./seed/out/omc-x86_64` (2x) == `qemu-aarch64-static ./seed/out/omc` -> `PASS` (`IDENTICAL`, `b3f973177eef93f4ae1e42455ef27bdcaa5ad34ad3e2e3a8c943be172d2c8239`, `347,456 B`).
   - Oracle B (`x86linux` native): `./seed/out/omc-x86_64` (2x) == `qemu-aarch64-static ./seed/out/omc` -> `PASS` (`IDENTICAL`, `c084dad813aeb2639e00baaa2b5175b0ab637561535303feef7bb7b26e6778b9`, `677,047 B`).
   - Deterministic `patch` round-trip (`omega-evidentia/src/evidentia_kernel_v2.om` + `minimal_x86_split.patch` == `x86_src/evidentia_kernel_v2.om`) -> `PASS` (`BIT_EXACT`, `62a8696c...`).
   - `sh build/verified/prover/rebuild_prover.sh ./seed/out/omc-x86_64` -> `REBUILD_PROVER_PASS` (all 4 binaries 2x bit-exact + store `11/11` + dual-ISA kernel `36/36`).
2. **Store internal self-test (`x86linux` native):**
   - `evidentia_store selftest`: `PASS` (`4/4` fixtures round-trip, `100,000`-expr dynamic arena `2,400,304 B`, `200` sequential `mapnew` reads, `11/11` adversarial controls).
3. **Dual-ISA wrapper fail-closed negative controls (`evidentia_kernel_v2_dual`):**
   - Exit-code mismatch (`0` vs `76`) -> rejected `rc=91`; stderr mismatch -> rejected `rc=92`; stdout mismatch -> rejected `rc=93`; spoofed `kernel_sha256` -> rejected `rc=94` (`4/4 PASS`).

### 6.2 Dual-ISA Lockstep Matrix & Native x86-64 Wall-Time Speedup

Every row below verified **100% identical exit code, identical stderr, exact `/proc/self/exe` self-hashes (`b3f97317...` vs `c084dad8...`), identical `axiom_mask=0` / `declared_axioms=NONE`, and identical `slab_merkle_root` + `payload_sha256`**:

| Workload | Expected RC | Verdict / Merkle Root (prefix) | Native `x86` (Zero QEMU) | Unmodified `a64` (QEMU) | Speedup |
|---|---:|---|---:|---:|---:|
| `--selftest-univ` | `0` | `PASS pos=12 neg=6` | `30.5 ms` | `71.9 ms` | `2.35x` |
| `--selftest-bigint` | `0` | `PASS cases=10` | `28.4 ms` | `48.1 ms` | `1.69x` |
| `--selftest` (`36/36` controls) | `0` | `PASS` (Stage 3 + `36/36` Stage 4) | `39.78 s` | `77.41 s` | `1.95x` |
| `proofs/flow/conservation.omev2` | `0` | `decls=29`, `5d801260...`, `axiom_mask=0` | `74.6 ms` | `199.3 ms` | `2.67x` |
| `proofs/flow/conservation-broken` | `76` | `OMEV02_KERNEL_V2_REJECT rc=76` | `58.9 ms` | `136.4 ms` | `2.31x` |
| `proofs/flow/conservation` (1-B tamper) | `74` | `OMEV02_KERNEL_V2_REJECT rc=74` | `34.9 ms` | `71.6 ms` | `2.05x` |
| `seed/verified/proofs/01_core_semantics` | `0` | `decls=535`, `97ee1a82...`, `axiom_mask=0` | `905.0 ms` | `2066.2 ms` | `2.28x` |
| `01_core_semantics-broken` | `76` | `OMEV02_KERNEL_V2_REJECT rc=76` | `593.7 ms` | `1611.0 ms` | `2.71x` |
| `seed/verified/proofs/02_lower_sound` | `0` | `decls=574`, `17087f16...`, `axiom_mask=0` | `683.6 ms` | `1752.6 ms` | `2.56x` |
| `02_lower_sound-broken` | `76` | `OMEV02_KERNEL_V2_REJECT rc=76` | `705.7 ms` | `1836.0 ms` | `2.60x` |
| `seed/verified/proofs/03_codegen_sound` | `0` | `decls=777`, `d42545a8...`, `axiom_mask=0` | `2681.3 ms` | `6855.7 ms` | `2.56x` |
| `03_codegen_sound-broken` | `76` | `OMEV02_KERNEL_V2_REJECT rc=76` | `2681.9 ms` | `7746.3 ms` | `2.89x` |
| `seed/verified/proofs/04_enc_roundtrip` | `0` | `decls=835`, `236a1f4c...`, `axiom_mask=0` | `3587.6 ms` | `7084.8 ms` | `1.97x` |
| `04_enc_roundtrip-broken` | `76` | `OMEV02_KERNEL_V2_REJECT rc=76` | `2939.5 ms` | `7532.5 ms` | `2.56x` |
| `seed/verified/proofs/05_end_to_end_cakeml` | `0` | `decls=856`, `9837e087...`, `axiom_mask=0` | `3015.1 ms` | `7981.5 ms` | `2.65x` |
| `05_end_to_end_cakeml-broken` | `76` | `OMEV02_KERNEL_V2_REJECT rc=76` | `3295.3 ms` | `7802.9 ms` | `2.37x` |
| `05_end_to_end_cakeml` (1-B tamper) | `74` | `OMEV02_KERNEL_V2_REJECT rc=74` | `2019.6 ms` | `3613.6 ms` | `1.79x` |
| **Total `01..05` (5 pos + 5 broken)** | — | **10/10 exact dual-ISA lockstep match** | **`21.089 s`** | **`52.269 s`** | **`2.48x`** |

### 6.3 Additional Repository & Upstream Suite Checks

- **All 11/11 repository `.omev2` slabs under `evidentia_kernel_v2_dual --no-axioms`:** `proofs/flow/{authority,capacity,chamber,conservation,determinism,ownership,progress,replication}.omev2`, `proofs/word_replay/m3_word_replay.omev2`, `proofs/g9/residual.omev2`, and `proofs/l554/channel.omev2` -> **11/11 dual-ISA lockstep `PASS`** (`axiom_mask=0`, `declared_axioms=NONE`).
- **Upstream `omega-evidentia` native suite:** `core.evp` (`decls=5`), `induction.evp` + `arithmetic.evp` (`decls=38`, pinned root `f9ff1ecb...`), `disassemble`/`assemble` bit-exact round-trip, and negative controls (`wrong.evp` `rc=76`, `shadow.evp` `rc=75`, `circular.evp` `rc=75`) -> `PASS`.
- **Verified-compiler probe:** Universe-polymorphic `Option@u_1`, recursive `List@u_1` (`List.rec@0,u_1` proof of `append xs nil = xs`), and recursive `Expr` AST (`Expr.rec@1`) -> `PASS` (`decls=24`, `axiom_mask=0`).
