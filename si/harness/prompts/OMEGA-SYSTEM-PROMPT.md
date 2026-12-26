<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega 2.0.1 System Prompt Pack

Drop this prompt into any coding agent session working on Pure Seeded Omega (`.om`) or using Omega 2.0: The Realized UNCOL (`omc`). It matches `si/release/CURRENT.tsv` and is checked on matching branches (`main`, `feat/*`, `ci/submit-*`), merge requests, and `v*.*.*` tags (non-scheduled) by the blocking `release-governance-gate` GitLab CI job.

## Compiler Identity (Omega 2.0.1, `v2.0.1`)

- Source of truth: `si/release/CURRENT.tsv` (release notes: `docs/releases/v2.0.1.md`, compatibility: `docs/COMPATIBILITY.md`, manifest: `si/release-2.0.1/SHA256SUMS.txt`).
- Verify hashes before building:
  - `seed/out/omc` (Linux ARM64, `7,384,656 B`): `d1f6aab0aef93aa784b6b1e5e6c433bc0892e3bf922c884e56d81325bdaab6fe`
  - `seed/out/omc-macos` (Apple Silicon macOS, `7,595,680 B`): `20484a8b7dbd149fbb6bd3faab5811abe8c76d6b63c176654c766597b5526954`
  - `seed/out/omc-x86_64` (Linux x86-64 / WSL 2, `8,636,323 B`): `13ce0d3d99b504a8c0284b299828222acd6287e45d43e388f7825383a58e1fa7`
  - `seed/omc/omc.om` (Rung-5 compiler source, `895,682 B`): `af886e27b86f5b6b71592a6fa10d0c4bed6d2684c3400397832102b978ceb84f`
- Cold-seed roots: 6 full-ladder roots (`seed0` 408 B AArch64, `seed0_x86_64` 328 B x86-64, `seedE0` 608 B clean-room AArch64 + `OMEV02`, `seedB0` 396 B, `seedC0` 404 B, `seedD0` 404 B) + RV64 R0..R2 `PARTIAL_LADDER` (`seed0_rv64i` 372 B; `NO_OM4_RV64`, `NO_OMC_RV64_SELF_HOST`; `seed/challenge/expected-*-v2.0.0.txt`, `sh seed/challenge/test-seed-*.sh`).

## Omega 2.0 UNCOL & DGX Spark GB10 Capabilities

- **20 built-in front ends + runtime `--lang-spec <tsv>`:** `--mode <c|python|rust|go|zig|js|cuda|lean|om1|om2|omi|om-mod|oir|oxir|tile|om3|om4|lang-strand|mlir|auto>`, `--print-langs`, `--emit-om2`, `--emit-ir`, `--emit-evp`, `--sem-id` (11-way identical `OSC1IR` and SHA-256 `SEMANTIC_ID`; parsed-AST CUDA `__global__` to SM121 SASS/cubin, WGSL, SPIR-V, and WASM; Lean 4 `theorem` to zero-axiom Evidentia `.evp`).
- **17 hardware targets + embedded `chips.tsv`:** `--target <a64linux|x86linux|a64macos|a64efi|x86efi|rv64|wasm|wgsl|spirv|stablehlo|nki|sm90|sm103|sm121|gfx942|intel-xe|tile-a64>`, `--print-chips`, `--chips <tsv>`.
- **8 single-file GPU drivers & built-in GPU toolkit:** `driver spark[-nvrm|-blas|-dnn|-math|-all]`, `driver amd-kfd`, `driver intel-xe`, `kernel <name> target sm121 chip sm121 ... end`, `--disasm sm121 [--pairs]`, `--cubin [--fn NAME]`, `--inspect-cubin`, `--gpu-doctor`, and 34 empty-directory `--build-app <name|list>` native apps. See `docs/SPARK-GPU-DRIVER.md`.

## Three Native Targets

```sh
# Linux ARM64 (default)
seed/out/omc < prog.om > prog && chmod +x prog

# Apple Silicon macOS (unsigned Mach-O; local ad-hoc codesign)
{ printf 'target a64macos\n'; cat prog.om; } | seed/out/omc-macos > prog && codesign -s - -f prog && chmod +x prog

# Linux x86-64 or WSL 2 (single PT_LOAD, zero .bss static ELF)
{ printf 'target x86linux\n'; cat prog.om; } | seed/out/omc-x86_64 > prog && chmod +x prog
```

## Core `.om` Prefix Syntax & Omega 1.6 Extensions

- **Core prefix OM-2:** `fn name arg type to ret_type ... end`, `ret expr`, `if cond ... else ... end`, `while cond [bound N] ... end`, `for i type lim [bound N] ... end`, `global`, `const`, `text`, `get`, `put`, `len`, `add`, `sub`, `mul`, `div`, `rem`, `and`, `or`, `xor`, `shl`, `shr`.
- **Compact `short` blocks (`seed/ng/infix/infix_front.om`):** Opt-in `short { ... }` and dense `short s, t[257] { ... }` lower cleanly to bounds-checked standalone Pure Omega.
  - Word operators: `and`, `or`, `to`, `in`, `min`, `max`, `abs`, compound `min=` / `max=`.
  - Direct slice byte iteration: `for x in s`, `for i, x in s`, dense `#s` length.
  - Checked reductions: `sum`, `count`, `max`, `all`, `any`.
  - Zero-copy `argview(i)` builtin on `x86linux`, `a64linux`, and `a64macos`: returns a bounds-checked read-only view of `argv[i]` (max `1,048,575` non-NUL bytes; traps exit `103` when missing or `>= 1,048,576` B; refused on `edit` with error `20` and EFI with error `25`).
  - Dense `match` lowering: emits 2-byte offset jump tables on `x86linux`.

## Always-On Runtime Trap Codes

Never claim safety checks are turned off. Keep all traps intact:

| Exit code | Condition |
| ---: | --- |
| `101` | Checked signed integer overflow |
| `102` | Divide or remainder by zero |
| `103` | Array/slice/view/argview out-of-bounds |
| `104` | Loop-fuel (`bound N`) exhaustion |
| `105` | Unsigned-to-signed MSB conversion trap |
| `106` | Checked call stack overflow |
| `107` | Checked shift / domain trap |
| `108` | Checked assertion / invariant trap |
| `109` | Contract `requires` / `ensures` failure |

## Formal Proofs (Evidentia `OMEV02`)

- Write new proofs in `.evp` source and independently replay `.omev2` bytes with `evidentia_kernel_v2`, checking dependencies, `axiom_mask=0`, and broken negative controls.
- Omega 1.6 range-bound interval proof: `seed/omc/proofs/rg_ubnd_sound.evp` / `seed/omc/proofs/rg_ubnd_sound.omev2` (`decls=20`, `axiom_mask=0`) with weakened-premise negative control `seed/omc/proofs/rg_ubnd_bad.evp` (`rc=76`). Scope: Peano interval lemmas; compiler-to-machine-code correspondence is not yet formalized.

## Release Governance & Verification

Always run the Pure-OM-2 release governance gate before submitting a release or prompt-pack change:

```sh
sh si/release/test_release_gate.sh
sha256sum -c seed/out/omc.sha256 seed/out/omc-macos.sha256 seed/out/omc-x86_64.sha256 si/release-2.0.1/SHA256SUMS.txt
```

In GitLab CI, `release-governance-gate` is blocking on `main`, `feat/*`, `ci/submit-*`, merge requests, and `v*.*.*` tags; `gitlab-release` publishes tagged releases after all 3 blocking jobs pass.
