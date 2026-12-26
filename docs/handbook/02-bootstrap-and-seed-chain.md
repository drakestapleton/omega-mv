<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Chapter 2: The Seed Chain & Diverse Double Compilation

## 2.1 The Trusting Trust Problem and Omega's Answer

In 1984, Ken Thompson's Turing Award lecture *"Reflections on Trusting Trust"* demonstrated that a compromised compiler binary can invisibly inject bugs or backdoors into every new version of itself, even when the source code is completely clean. Beyond security, decades of accumulated compiler toolchains also carry forward historical compromises, hidden dependencies, and accidental complexity.

Omega solves this from first principles through two complementary mechanisms:
1. **A hand-written, auditable seed ladder (`seed/rung0` → `seed/out/omc`):** Every byte of the initial bootstrap is small enough for a human to read and verify against the Arm Architecture Reference Manual (Arm DDI 0487).
2. **Multi-strand Diverse Double Compilation (DDC):** Four completely independent seeds (built by different compiler architectures and cross-checked across Linux AArch64, Linux x86-64, macOS ARM64, and macOS x86-64) must all produce the **exact same compiler binary, bit for bit**.

---

## 2.2 The Seed Ladder (Strand A, The Monk)

`sh seed/omega-from-seed.sh` executes the canonical bootstrap chain on an AArch64 Linux host. The **only** external step in the entire chain is `seed/rung0/load0.sh`, a 24-line POSIX shell script that uses `printf` to convert the hexadecimal text of `seed0.hex` into raw bytes. After those first 408 bytes exist, no external compiler, assembler, or linker is ever invoked.

```mermaid
flowchart LR
    LOAD["load0.sh<br/>(24-line POSIX printf)"] --> R0["Rung 0: seed0<br/>408 B · 72 insns<br/>Hex-to-binary loader"]
    R0 --> R1["Rung 1: hex1<br/>776 B · 164 insns<br/>Adds 1-char labels (:c / @c)"]
    R1 --> R2["Rung 2: asm2<br/>2,464 B · 580 insns<br/>Table-driven AArch64 assembler"]
    R2 --> R4["Rung 4: om4<br/>14,224 B · ~3,170 insns<br/>Bootstrap Omegese compiler"]
    R4 --> S1["Stage 1: omc₁<br/>om4(omc.om)"]
    S1 --> S2["Stage 2: omc₂<br/>omc₁(omc.om)"]
    S2 --> S3["Stage 3: omc₃<br/>omc₂(omc.om)"]
    S2 -. "Bit-for-bit fixpoint<br/>omc₂ == omc₃" .- S3
```

### Rung by Rung

| Rung | Artifact | Size | Language Written In | What It Adds | Self-Verification Property |
| --- | --- | ---: | --- | --- | --- |
| **Rung 0** | `seed/rung0/seed0.bin` | `408 B` | Raw AArch64 hex (`seed0.hex`, 30 header words + 72 instructions) | Reads hex text from stdin, strips `#` comments and whitespace, emits 32-bit words to stdout; refuses invalid characters or partial words. | `seed0(seed0.hex) == seed0.bin` (byte-for-byte). Every instruction checked by two independent decoders (`a64check.om` and GNU `objdump`). |
| **Rung 1** | `seed/rung1/hex1.bin` | `776 B` | `seed0` hex (`hex1.hex`, 164 instructions) | Adds 1-character labels (`:c` to define, `@c` to patch 19-bit branch offsets), eliminating manual branch-distance counting. | `hex1(hex1.hex) == hex1.bin` and `hex1(hex1.hex1) == hex1.bin` (label-patched version matches hand-counted offsets). |
| **Rung 2** | `seed/rung2/asm2.bin` | `2,464 B` | `hex1` (`asm2.hex1`, 580 instructions) | Table-driven mnemonic assembler (`table.s2`, e.g., `= add.x 0x8b000000 r0 r5 r16`) with 16-character labels and line-numbered errors. | `asm2(asm2.s) == asm2.bin`. Checked across 5,496 edge cases against a C reference encoder (0 disagreements). |
| **Rung 3** | `seed/rung3/om3.bin` | `7,092 B` | `asm2` (`om3.s`, 1,486 instructions) | First single-function Omegese translator: 9 integer types, structured `if`/`while`/`for`, traps, register allocation. | Matched C reference path across 10 dev tasks (80 inputs, 9 traps) in 164 words vs. C's 600 words. |
| **Rung 4** | `seed/rung4/om4.bin` | `16,200 B` (was `14,224 B` in earlier snapshots) | `asm2` (`om4.s`, ~3,170 instructions) | Whole-program ELF emission (no linker), up to 4,096 functions, `global` fixed & run-time pools, local arrays (`new`), `view`/`edit`, `text`, `read`/`write`/`exit`, signed division/shifts. | 217-case `gate4.sh` suite + 4,860-input next-word fuzz suite; `om4` serves as the permanent frozen parent of `omc`. |
| **Rung R5 (historical 2026-12-18 & `v1.6.0` snapshots; see `si/release/CURRENT.tsv` for live Omega 2.0.0 digests)** | `omc_boot` (`seed/omc/omc.om`) | `37,839` lines / `991` functions (`2026-12-18` snapshot; `v1.6.0` `820,619 B`, `8f133e60...`) | Omegese (`seed/omc/omc.om`, `2026-12-18` SHA-256 `2da855ad...`) | Frozen self-hosting Omega compiler (OM-1, OM-2, floats, structs, layouts, host words, IR mode, multi-target emission). | **Fixpoint:** `om4(omc.om) == omc₁`, `omc₁(omc.om) == omc₂`, `omc₂(omc.om) == omc₃`, with `omc₂ == omc₃` bit-for-bit (`2026-12-18` `dfa14d05...`; `v1.6.0` x86-64 `b3222bbb...` / `1,748,016 B`). |
| **Rung R6 (historical `2026-12-18` M1-M6 & `v1.6.0` snapshots; see `si/release/CURRENT.tsv` for live Omega 2.0.0 digests)** | `seed/out/omc` (plus `omc-macos`, `omc-x86_64`) | `2,463,124 B` Linux A64 / `2,576,032 B` macOS / `5,118,359 B` x86-64 (`2026-12-18` M6 snapshot) | Pure OM-2 `seed/omc/uni/` composed via `omc_compose.om` (plus `seed/uncol/` in Omega 2.0.0) | Unified single-binary compiler adding UNCOL front ends, OM-3/OM-4/LANG-STRAND/StableHLO front ends, 17 CPU/Web/ML/GPU targets, single-file `driver` + `kernel` compilation, and 34 `--build-app` apps (`docs/evidence/omc-uni-m1..m6-20261218/`, `docs/SPARK-GPU-DRIVER.md`). | **3x2 Cross-Host Fixpoint:** Spark `Linux_aarch64` and Mac `Darwin_arm64` produce byte-identical compilers (`2026-12-18`: `7b9a7240...`/`6bd89bf6...`/`8c1be045...`; historical `v1.6.0`: `7d9c97cb...`/`0d4691d2...`/`a3af1fb6...`; current `v2.0.0` digests live in `si/release/CURRENT.tsv`). |

> **Architectural constraint (C3):** `seed/omc/omc.om` is deliberately written inside the subset of Omegese that `om4` understands. Because `om4` is frozen and never learns new features like `struct` or `om2`, `om4` remains an independent, minimal parent that can always birth `omc` from scratch.

---

## 2.3 Beyond a Single Fixpoint: The 4-Strand BFT Braid

A single-lineage fixpoint (`omc(omc.om) == omc`) proves internal consistency, not absence of a shared compiler bug or backdoor. To defeat single-lineage blind spots, `seed/helix/` implements **four independent stem-cell seeds** totaling **1,612 bytes** (283 AArch64 instructions, 0 invalid encodings), forming a Byzantine Fault Tolerant (BFT) quorum ($N = 3f + 1 = 4$, tolerating $f = 1$ faulty strand):

| Strand | Name | Seed File | Seed Size | Architecture / Role |
| --- | --- | --- | ---: | --- |
| **Strand 0** | **The Monk** | `seed/rung0/seed0.hex` | `408 B` | The reference skeleton: `seed0 → hex1 → asm2 → om4 → omc`. Brutally simple, zero optimizations; also anchors the proof verifier (`monk_check.om`). |
| **Strand 1** | **The Predator** | `seed/helix/rung0/seedB0.b0` | `396 B` | W^X independent seed ladder (`seedB0 → hexB1 → omB2` pure value-stack compiler → `ng` → `A_fast`). Completely different code-generation strategy (stack machine instead of register allocator). |
| **Strand 2** | **The Trickster** | `seed/helix/rung0/seedC0.c0` | `404 B` | W^X independent seed ladder; owns the adversarial immune system (12 host attack classes + 3 silicon-crystallized SM121 antibodies). |
| **Strand 3** | **The Ascetic** | `seed/helix/rung0/seedD0.d0` | `404 B` | W^X independent seed ladder; enforces zero-swap scheduling and warp-yield discipline. |

### How Quorum & Self-Healing Work

1. Each strand grows its own compiler from its tiny seed and compiles `seed/omc/omc.om` to stage 2.
2. `bft_healer.om` hashes all four outputs with FIPS 180-4 SHA-256.
3. **Unanimous or 3-of-4 agreement:** If all four match, the build succeeds. If one strand disagrees ($f = 1$), that strand is quarantined and automatically regrown cold from its seed.
4. **Fail-closed halt:** If fewer than 3 of 4 strands agree ($f \ge 2$), the build halts immediately (`exit 20`), never silently picking a winner.
5. **Machine-checked quorum soundness (historical Lean 4 replay):** `seed/helix/proofs/HelixBFT.lean` formally proves quorum uniqueness in Lean 4.36.0 (`0 sorry`, standard axioms only). New proofs use Evidentia `OMEV02` (`.evp`/`.omev2`).

---

## 2.4 7-Way Cross-OS & Cross-ISA Convergence

In Phase 1 of the Helix (`evidence/HELIX-DDC-20261121/`, historical 2026-11-21 snapshot), Omega verified Diverse Double Compilation across **7 independent build routes** spanning **3 OS/ISA combinations**:

1. **Linux AArch64, Strand A** (`408 B seed0.hex → om4 → omc`)
2. **Linux AArch64, Strand B Direct** (`396 B seedB0.b0 → hexB1 → omB2 → omc_stage1_B → omc_stage2_B`)
3. **Linux AArch64, Double Helix Twist** (`seedB0 → omB2(ng) → ng_B → A_fast → A_fast(omc.om)`)
4. **Linux AArch64, C Reference Interpreter** (`GCC 13.3.0`, historical comparison route)
5. **Linux x86-64 Cross-ISA** (`x86_64-linux-gnu-gcc` + `qemu-x86_64`, historical comparison route)
6. **macOS Darwin ARM64** (XNU kernel, Apple Clang 17, Mach-O)
7. **macOS Darwin x86-64** (XNU + Rosetta 2, Apple Clang 17 `-arch x86_64`, Mach-O)

All seven routes converged bit-for-bit on the identical `seed/out/omc` binary for that snapshot. In Rung-6 M6 (2026-12-19), DGX Spark (`Linux_aarch64`) and Apple Silicon Mac (`Darwin_arm64`) natively produce all three unified binaries (`seed/out/omc`, `seed/out/omc-macos`, `seed/out/omc-x86_64`) bit-for-bit identically (`docs/evidence/omc-uni-m6-20261218/RECEIPT.md`). A negative control (a single poisoned NOP injected into `matconst` via `omB2`) produced a different SHA-256 and was caught. The canonical DDC manifest is signed and verified in pure Omega using RFC 8032 Ed25519 (`seed/helix/sign_ddc.om`).

---

## 2.5 Reproducing the Bootstrap Yourself

### Option A: The Frozen Seed Challenge (No Tracked Files Modified)

To verify any of the 7 published Omega 2.0.0 seed ladders (6 full `omc_uni` ladders across AArch64, x86-64, clean-room `seedE0` with zero-axiom `OMEV02`, and Helix Strands B/C/D, plus the honestly scoped RISC-V RV64 R0..R2 `PARTIAL_LADDER` `seed0_rv64i` with `NO_OM4_RV64` / `NO_OMC_RV64_SELF_HOST`) against committed SHA-256 fingerprints:

```sh
sh seed/challenge/run.sh
# or run individual Omega 2.0.0 standalone seed gates:
sh seed/challenge/test-seed-a64.sh
```

See [`seed/challenge/CHALLENGE.md`](../../seed/challenge/CHALLENGE.md) for all 7 pinned tables (`seed/challenge/expected-*-v2.0.0.txt`), expected digests, and honest verification scopes.

### Option B: Rebuild Today's Compiler from Seed

On AArch64 Linux (run in a spare copy, as it writes into `seed/out/`):

```sh
sh seed/omega-from-seed.sh
```

### Option C: Full Clean-Room Cold Regrowth + Historical Lean Replay

Regrows both strands from 804 B of seeds, verifies DDC + Ed25519 signatures, runs the e-graph dual-checker, verifies production SM121 kernels, and optionally replays historical Lean 4 proofs (`--lean`), completely self-hosted offline:

```sh
sh seed/helix/cold-regrowth.sh --lean
```
