<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# The Omega Formal Handbook

**A complete, human-readable formal reference to how Omega is structured, how it works, and how every claim is verified.**

> **Snapshot:** Documented against Omega 2.0.3 (`v2.0.3`, 2026-12-26, `si/release/CURRENT.tsv`, **Omega 2.0: The Realized UNCOL**).
> **Pinned compiler:** `seed/out/omc` (`7,507,932` bytes, SHA-256 `43fde93ff059a5f2d8b1b66e090316f0a74f9e46ff8b123f5cf81ab1263c4cab`), `seed/out/omc-macos` (`7,711,264` bytes, `ad0395e1bcf013d7d11a4406a4526d55a73763fc4837c51388ca4fdfefb8dde7`), `seed/out/omc-x86_64` (`8,793,403` bytes, `cc47de7a34216324f027cf91e2a12b1f0cda1e9f598622cd82c685b08f7cf819`), built from Rung-5 `seed/omc/omc.om` (`897,502` bytes, SHA-256 `dfef97291317c373f1cf568e28378c782f37f6c39f7025e8552f062e5f3be9e5`) + Rung-6 `seed/omc/uni/` + `seed/uncol/`.
> **Normative precedence:** Where this handbook summarizes a normative specification (such as `docs/one_layer/OMEGESE.md`, `spec/omegese-om2.md`, `spec/omegese-om3.md`, `spec/omegese-om4.md`, or `seed/ng/IR.md`), the normative specification and executable gates are authoritative.

---

## Why This Handbook Exists

Omega (`omega-mv`) has grown into a full vertical computing stack: from a 408-byte hand-written machine-code seed, through the self-hosting Rung-5 and unified Rung-6 compiler (`seed/out/omc`, single-file mixed host+GPU compilation) and typed SSA intermediate representation, all the way to bare-metal UEFI images, native Blackwell GPU kernels, a 35B-parameter LLM inference server, pure-Omega training (`train/forge/`), and Evidentia `OMEV02` formal proofs.

Until now, that knowledge has been spread across dozens of normative specs, engineering notes, per-directory READMEs, and immutable evidence receipts. This handbook pulls the entire system into **one coherent, formal reference** so any human reader (newcomer, systems engineer, compiler researcher, or security auditor) can understand how every layer works and how the pieces fit together.

---

## What Omega Unlocks (In Plain English)

Imagine trying to audit a modern AI server from top to bottom. Normally you face millions of lines of Python, PyTorch, CUDA, C++, LLVM, glibc, and opaque binary drivers: a tower so tall that no single human can inspect the path from source code to silicon.

Omega replaces that tower with **one inspectable chain**:

1. **Born from 408 bytes:** Instead of trusting a pre-existing C compiler, Omega grows its own compiler (`seed/out/omc`) from a 408-byte hand-written AArch64 hex loader, rung by rung, until the compiler rebuilds itself to identical bytes. Four independent seeds (the 4-Strand BFT Braid) must converge bit-for-bit on the same compiler.
2. **Safe by construction, zero runtime bloat:** The Omega language (`.om`, also called Omegese) has **no raw pointers**, **no manual `free`**, **no aliasing**, and **no undefined behavior**. Programs compile directly into small, statically linked executables with no `libc`, no dynamic linker, and no garbage collector.
3. **Straight to the GPU without CUDA:** Omega emits GPU machine code directly (for example, NVIDIA Blackwell SM121 SASS, Hopper SM90, AMD gfx942 HSACO, Intel Xe, pure-Omega SPIR-V, and WGSL) and talks directly to kernel device interfaces, compiling a full 35B-parameter LLM server or mixed host+GPU program into a single statically linked native binary.
4. **Trust from checks, never from authority:** Every architectural claim is backed by an exact command, an immutable content-addressed receipt under `evidence/` or `docs/evidence/`, and (for critical safety invariants) independently replayed **Evidentia `OMEV02`** proofs (`.evp`/`.omev2`; historical Lean 4 modules are preserved for mandatory replay only) plus adversarial negative controls.

---

## Chapter Map

| Chapter | Title | What It Covers |
| --- | --- | --- |
| **Ch. 1** | [System Architecture & Repository Map](01-architecture-overview.md) | End-to-end layered architecture, how `omega-mv` integrates the Sovereign Intelligence (SI) stack, pure `.om` vs. legacy C retirement. |
| **Ch. 2** | [The Seed Chain & Diverse Double Compilation](02-bootstrap-and-seed-chain.md) | Rungs 0 through R5 (`seed0 → hex1 → asm2 → om3 → om4 → omc`), fixpoint self-rebuilding, the 4-Strand BFT Braid, and 7-way cross-OS/ISA DDC convergence. |
| **Ch. 3** | [The Omega Language (OM-1, OM-2, OM-3, OM-4)](03-language-specification.md) | Complete formal guide to `.om`: syntax, prefix expressions, type inference, control flow, bounded loops, structs, `layout`, `abstract`/`seal`, `fresh`, `unroll`/`inline`, `om3` linear silicon capabilities, and `OM-4` overview. |
| **Ch. 4** | [Compiler Internals (`omc`), Omega NG (`ng`), and IRs](04-compiler-and-ir.md) | How `omc.om` and Rung-6 unified `omc` (`seed/omc/uni/`, `seed/rv64/`, mixed host+GPU `kernel`) compile source directly to ELF/Mach-O/PE32+/GPU ISA, error/trap registries, Omega NG (`seed/ng/`), and `ΩIR` SSA. |
| **Ch. 5** | [Memory Model, Effects, Capabilities, and Runtime](05-memory-effects-and-safety.md) | No-pointer/no-`free` memory safety, bounds checks, run-time pools (`enlarge`), host syscall words, effect manifests, Strand 5 Aegis 4-step DMA fence, and `OMEGA-MEMO`. |
| **Ch. 6** | [Native GPU Architecture & LLM Inference](06-gpu-and-inference-stack.md) | Multi-vendor `gpu/` backends (NVIDIA SM121/SM90, `gpu/tile/`, AMD gfx942, Intel Xe, pure-Omega SPIR-V), direct device submission, `q36-35b` / `q36-serve` architecture, and Arboris prefetching. |
| **Ch. 7** | [The Proof-Carrying Helix, Hive Shield & Formal Verification](07-helix-and-formal-verification.md) | The 4 Organs, Four-Wall Loop-1 Helical RSI, EGP2 e-graph dual-checker, SM121 Evolutionary JIT, Strands 5-9 Hive Shield, Evidentia `OMEV02` proofs (`.evp`/`.omev2`), and historical Lean 4 replay modules. |
| **Ch. 8** | [The Sovereign Intelligence Stack](08-sovereign-intelligence-layers.md) | Pure-Omega layers beyond the compiler: `aienux/`, `core/`, `protocol/`, `train/` (`omega-llm` + `train/forge/`), `bridge/`, `apps/`, and `si/`. |
| **Ch. 9** | [Verification Gates, Receipts, and Operations](09-verification-gates-and-evidence.md) | Verdict vocabulary, immutable `evidence/` receipts, `tests/gates/run.sh`, `./uxl-run.sh`, C-to-OM retirement discipline, and how to build, test, and audit Omega. |

---

## Recommended Reading Paths

- **New to Omega (30-minute overview):** Read [Chapter 1](01-architecture-overview.md) → [Chapter 2](02-bootstrap-and-seed-chain.md) → [Chapter 3](03-language-specification.md) (Sections 1-4).
- **Systems & Language Engineers:** Read [Chapter 3](03-language-specification.md) → [Chapter 4](04-compiler-and-ir.md) → [Chapter 5](05-memory-effects-and-safety.md).
- **GPU & AI Inference Engineers:** Read [Chapter 1](01-architecture-overview.md) → [Chapter 6](06-gpu-and-inference-stack.md) → [Chapter 7](07-helix-and-formal-verification.md).
- **Security & Formal-Methods Auditors:** Read [Chapter 2](02-bootstrap-and-seed-chain.md) → [Chapter 5](05-memory-effects-and-safety.md) → [Chapter 7](07-helix-and-formal-verification.md) → [Chapter 9](09-verification-gates-and-evidence.md).

---

## Core Design Laws

Every subsystem in Omega obeys six standing engineering laws:

| Law | Principle | How It Is Enforced |
| --- | --- | --- |
| **1. One inspectable chain** | No black-box compiler or binary dependency on the forward path. | `seed/omega-from-seed.sh` grows `omc` from 408 B; 4 independent seeds converge bit-for-bit. |
| **2. Pure `.om` forward** | Omega (`.om`) is the sole forward first-party implementation language. | Legacy C under `src/` is tracked in `docs/migration/C-TO-OM-INVENTORY.md` and retired via `PARITY.tsv`. |
| **3. No undefined behavior** | Every error condition is either a compile-time refusal or a deterministic trap. | Checked indices, signed overflow traps, bounded loops, no raw pointers, no implicit casts. |
| **4. Trust is earned by checks** | *"Smart is not trusted, and intelligence is not authority."* | Gate manifests (`tests/gates/`), mutant kill-tests, negative controls, Evidentia `OMEV02` proofs (new), and historical Lean 4 replay. |
| **5. Immutable evidence** | Receipts are content-addressed, commit-pinned, and never edited in place. | `evidence/` is additions-only; failed experiments remain on record. |
| **6. Honest scope labels** | Host or emulator passes are never reported as hardware qualification. | Strict verdict words (`PASS`, `FAIL`, `NOT_RUN`, `BLOCKED_HARDWARE`, `BLOCKED_OPERATOR`, `MISSING_IMPLEMENTATION`). |

---

## Historical Repository Snapshot (Commit `97891cb36`, Pre-Omega 2.0 Baseline)

> Historical Rung-6 M6 metrics recorded at commit `97891cb36`. Live Omega 2.0.3 compiler sizes and SHA-256 digests are pinned in `si/release/CURRENT.tsv` and the Snapshot header at the top of this page.

| Metric | Value | Source |
| --- | ---: | --- |
| Tracked `.om` source files | `7,328` | `git ls-files '*.om'` |
| Tracked `.c` / `.h` files (FFI shims, competitors, oracles, immutable evidence) | `237` `.c` + `37` `.h` (`274` total; `src/`: `3` `.c`, `4` `.h`, `309` `.om`) | `git ls-files '*.c' '*.h'` |
| Pure-Omega gated SI units across 8 layers | `1,575` | `*/units.tsv` + `gpu/extra-units.tsv` |
| Evidentia `OMEV02` proof sources / artifacts | `50` `.evp` / `25` `.omev2` | `git ls-files '*.evp' '*.omev2'` |
| Historical Lean 4 proof modules (mandatory replay only) | `49` | `git ls-files '*.lean'` |
| Gate manifests | `95` | `tests/gates/*.gate` |
| `seed/omc/omc.om` source size (frozen Rung-5) | `37,839` lines / `991` functions | `seed/omc/omc.om` |
| `seed/out/omc` static AArch64 ELF size (Rung-6 M6) | `2,463,124` bytes | `seed/out/omc` |
| `seed/out/omc-macos` arm64 Mach-O size (Rung-6 M6) | `2,576,032` bytes | `seed/out/omc-macos` |
| `seed/out/omc-x86_64` static x86-64 ELF size (Rung-6 M6) | `5,118,359` bytes | `seed/out/omc-x86_64` |
