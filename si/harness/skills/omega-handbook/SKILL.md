---
name: omega-handbook
description: "Complete formal human-readable Omega handbook covering architecture, 4-strand seed bootstrap, OM-1/OM-2/OM-3, omc/ng/ΩIR, memory/effects, Direct-hardware GPU, Helix/Hive Shield, SI stack, and gates."
---

# Omega Formal Handbook (Agent Reference)

Use this skill whenever you need a complete, human-readable mental model of **Omega: the language of intelligence** (`omega-mv`, one shared tongue across humans, agents, proofs, and silicon) and how the AienOS and Sovereign Intelligence (SI) stack is structured, how subsystems fit together, or how to explain Omega accurately to a human reader.

> **Normative precedence:** This handbook is an informative reference bundled from `omega-mv/docs/handbook/` (snapshot `7516fc55e`, 2026-11-28). For exact syntax, compiler limits, and pinned hashes at the current harness `PIN`, `skills/omega-encoding/SKILL.md`, `skills/writing-omega/SKILL.md`, `PIN`, and the normative specs inside `omega-mv` remain authoritative.

## Chapter Routing

Read only the chapter(s) relevant to the current task under `references/`:

| Chapter | File | Load When |
| --- | --- | --- |
| **Index** | [references/README.md](references/README.md) | Orienting a newcomer, summarizing Omega's core design laws, or picking a reading path. |
| **Ch. 1** | [references/01-architecture-overview.md](references/01-architecture-overview.md) | Mapping layers (`seed/`, `gpu/`, `aienux/`, `core/`, `protocol/`, `train/`, `bridge/`, `apps/`, `si/`), zero-linker emission, or C-to-OM migration status. |
| **Ch. 2** | [references/02-bootstrap-and-seed-chain.md](references/02-bootstrap-and-seed-chain.md) | Explaining or reproducing the 408 B `seed0 → hex1 → asm2 → om3 → om4 → omc` ladder, fixpoint self-rebuilding, 4-Strand BFT Braid, or 7-way DDC. |
| **Ch. 3** | [references/03-language-specification.md](references/03-language-specification.md) | Explaining `.om` (Omegese) syntax, prefix expressions, bottom-up type inference, bounded loops, and the OM-1 → OM-2 → OM-3 profile progression. |
| **Ch. 4** | [references/04-compiler-and-ir.md](references/04-compiler-and-ir.md) | Inspecting `seed/omc/omc.om`, error/trap registries, Omega NG (`seed/ng/`), `ΩIR` SSA with ordering tokens, or target backend status. |
| **Ch. 5** | [references/05-memory-effects-and-safety.md](references/05-memory-effects-and-safety.md) | Explaining pointer-free / no-`free` memory safety, run-time pools (`enlarge`), typed host syscall words, seccomp effect manifests, or `om3` Strand 5 Aegis 4-step DMA fences. |
| **Ch. 6** | [references/06-gpu-and-inference-stack.md](references/06-gpu-and-inference-stack.md) | Explaining Direct-hardware GPU codegen (SM121 SASS, AMD gfx942, Intel Xe, pure-Omega SPIR-V), the honest OS/firmware boundary, or `q36-35b` / `q36-serve` + Arboris. |
| **Ch. 7** | [references/07-helix-and-formal-verification.md](references/07-helix-and-formal-verification.md) | Explaining the 4 Organs, `EGP2` dual-checker, 15+ immune antibodies, Four-Wall Loop-1 RSI, Strands 5-9 Hive Shield, or the 28 Lean 4 proof modules. |
| **Ch. 8** | [references/08-sovereign-intelligence-layers.md](references/08-sovereign-intelligence-layers.md) | Navigating `aienux/`, `core/`, `protocol/`, `train/` (`omega-llm` & RLVR), `bridge/` (`shlib`), `apps/` (FHE/ZK/SAT/VSA/CA/MindMesh), and `si/`. |
| **Ch. 9** | [references/09-verification-gates-and-evidence.md](references/09-verification-gates-and-evidence.md) | Checking verdict words (`PASS`/`FAIL`/`NOT_RUN`/`BLOCKED_HARDWARE`/`BLOCKED_OPERATOR`/`MISSING_IMPLEMENTATION`), immutable `evidence/`, `tests/gates/run.sh`, `./uxl-run.sh`, or C retirement rules. |

## Usage Rules for Agents

1. **Never fabricate claims beyond the handbook or receipts:** Preserve the distinction between host-verified, emulated, and physical silicon-verified results.
2. **Keep `omega-mv/docs/handbook/` and `skills/omega-handbook/references/` in sync:** When updating the formal handbook in `omega-mv`, mirror the updated chapters here (keeping cross-repo paths as code spans rather than broken relative links).
