<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega 2.1.7 Compiler & Language Reference

This document summarizes the Omega 2.1.7 (`omc`) language, targets, and release
artifacts matching `si/release/CURRENT.tsv` (checked by `release-governance-gate`).
It provides factual reference information only; a tutorial on how to use Omega is
optional and depends on the human's preference.

## Self-Describing Compiler Queries (`omega.agent.v1`)

- Offline queries on the active compiler binary: `omc --agent`, `omc --agent skill`, `omc --agent lookup WORD`, `omc --agent explain CODE|101..114|trap:N|irwasm:CODE|D<site>`, `omc --agent errors`, `omc --agent topics`, `omc --agent topic ID`, `omc --agent examples`, `omc --agent example [FILE]`, and `omc --agent spec`.
- **Executable SHA-256 identity:** The SHA-256 of the executable (`sha256sum /path/to/omc` on Linux or `shasum -a 256 /path/to/omc` on macOS) identifies its `--agent` output. The `diagnostic_source_sha256` field identifies only the diagnostic core, not the whole executable.

## Compiler Identity (Omega 2.1.7, `v2.1.7`)

- Source of truth: `si/release/CURRENT.tsv` (release notes: `docs/releases/v2.1.7.md`, compatibility: `docs/COMPATIBILITY.md`, manifest: `si/release-2.1.7/SHA256SUMS.txt`).
- Shipped compiler artifacts and SHA-256 digests:
  - `seed/out/omc` (Linux ARM64, `12,622,436 B`): `e1918fa63d1e3792234085e1c8b4dde1a9782ea1f34a98e852ae06eb9f7dcec0`
  - `seed/out/omc-macos` (Apple Silicon macOS, `10,964,160 B`): `4595c828d4c7c8986aa25787a14901141e539efedc2af7e5843d6c7245b5751e`
  - `seed/out/omc-x86_64` (Linux x86-64 / WSL 2, `10,005,629 B`): `8860d1c5aa5207e01b91e56899be004b277a9cd46ff12d9103cca813a32b475b`
  - `seed/omc/omc.om` (Rung-5 compiler source, `1,178,559 B`): `88583c1a98225783da6b272135bd548f3c36560690f27d6db6156566a02ab844`
- Cold-seed roots: 6 full-ladder roots (`seed0` 408 B AArch64, `seed0_x86_64` 328 B x86-64, `seedE0` 608 B clean-room AArch64 + `OMEV02`, `seedB0` 396 B, `seedC0` 404 B, `seedD0` 404 B) + RV64 R0..R2 `PARTIAL_LADDER` (`seed0_rv64i` 372 B; `NO_OM4_RV64`, `NO_OMC_RV64_SELF_HOST`; `seed/challenge/expected-*-v2.0.0.txt`, `sh seed/challenge/test-seed-*.sh`).

## Omega 2.1 UNCOL & DGX Spark GB10 Capabilities

- **23 built-in front ends + runtime `--lang-spec <tsv>`:** `--mode <c|python|rust|go|zig|js|cuda|lean|fsharp|csharp|dew|om1|om2|omi|om-mod|oir|oxir|tile|om3|om4|lang-strand|mlir|auto>`, positional `<file.dew>`, `--print-langs`, `--emit-om2`, `--emit-ir`, `--emit-evp`, `--sem-id` (11-way identical `OSC1IR` and SHA-256 `SEMANTIC_ID`; parsed-AST CUDA `__global__` to SM121 SASS/cubin, WGSL, SPIR-V, and WASM; Lean 4 `theorem` to zero-axiom Evidentia `.evp`).
- **19 compiler targets + embedded `chips.tsv`:** `--target <a64linux|x86linux|a64macos|a64efi|x86efi|rv64|wasm|wgsl|spirv|stablehlo|nki|sm90|sm103|sm121|gfx942|gfx1201|intel-xe|tile-a64|cil>`, `--print-chips`, `--chips <tsv>`.
- **10 single-file drivers & built-in GPU/OS toolkit:** `driver spark[-nvrm|-blas|-dnn|-math|-all]`, `driver amd-kfd`, `driver intel-xe`, `driver memlend`, `driver hailo`, `kernel <name> target sm121 chip sm121 ... end`, `--disasm sm121 [--pairs]`, `--cubin [--fn NAME]`, `--inspect-cubin`, `--gpu-doctor`, 132 empty-directory `--build-app <name|list>` native apps (including Symphony `sym` / `omc sym`, Atlas, Core Aienux, and Core AienOS), and 4 `--build-os <spark-baremetal|spark-qemu|x86-efi|host|list> [--disk-img] --out <dir>` suite builders. See `docs/SPARK-GPU-DRIVER.md`.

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
- **Compact `short` blocks (`seed/ng/infix/infix_front.om`):** Opt-in `short { ... }` and dense `short s, t[257] { ... }` lower to bounds-checked standalone Pure Omega.
  - Word operators: `and`, `or`, `to`, `in`, `min`, `max`, `abs`, compound `min=` / `max=`.
  - Direct slice byte iteration: `for x in s`, `for i, x in s`, dense `#s` length.
  - Checked reductions: `sum`, `count`, `max`, `all`, `any`.
  - Zero-copy `argview(i)` builtin on `x86linux`, `a64linux`, and `a64macos`: returns a bounds-checked read-only view of `argv[i]` (max `1,048,575` non-NUL bytes; traps exit `103` when missing or `>= 1,048,576` B; refused on `edit` with error `20` and EFI with error `25`).
  - Dense `match` lowering: emits 2-byte offset jump tables on `x86linux`.

## Always-On Runtime Trap Codes

Runtime safety checks remain active in compiled binaries and exit `100 + N`:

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

- Native proofs are authored in `.evp` source and replayed as `.omev2` bytes with `evidentia_kernel_v2` (`axiom_mask=0`, paired with broken negative controls).
- Omega 1.6 range-bound interval proof: `seed/omc/proofs/rg_ubnd_sound.evp` / `seed/omc/proofs/rg_ubnd_sound.omev2` (`decls=20`, `axiom_mask=0`) with weakened-premise negative control `seed/omc/proofs/rg_ubnd_bad.evp` (`rc=76`). Scope: Peano interval lemmas; compiler-to-machine-code correspondence is not yet formalized.

## Release Verification Commands

```sh
sh si/release/test_release_gate.sh
sha256sum -c seed/out/omc.sha256 seed/out/omc-macos.sha256 seed/out/omc-x86_64.sha256 si/release-2.1.7/SHA256SUMS.txt
```

- `sh si/release/test_release_gate.sh --guide` builds `build/omega-guide.tar.gz` with `REVISION`, `GALLERY.md`, and `SHA256SUMS.txt`.
- `sh si/release/test_release_gate.sh --rust-scale` checks typed bindings, large function tables, source boundaries, and streaming scalar Rust mode (`seed/out/omc --mode rust --stream --out app < input.rs`).
- See `si/release/README.md` for native qualification and hardware verification commands.
