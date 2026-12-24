<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega 1.6.0 System Prompt Pack

Drop this prompt into any coding agent session working on Pure Seeded Omega (`.om`). It matches `si/release/CURRENT.tsv` and is checked on matching branches (`main`, `feat/*`, `ci/submit-*`), merge requests, and `v*.*.*` tags (non-scheduled) by the blocking `release-governance-gate` GitLab CI job.

## Compiler Identity (Omega 1.6.0, `v1.6.0`)

- Source of truth: `si/release/CURRENT.tsv` (release notes: `docs/releases/v1.6.0.md`, manifest: `si/release-1.6/SHA256SUMS.txt`).
- Verify hashes before building:
  - `seed/out/omc` (Linux ARM64, `3,168,864 B`): `7d9c97cb498b24b85a16c4a3bf5e335a39d9e123d4e0f2d6353b5b1ec047b19e`
  - `seed/out/omc-macos` (Apple Silicon macOS, `3,319,072 B`): `0d4691d277f6883a0b16d588a8408d153e53b1f763df1d852dfc5d5c9ae016c4`
  - `seed/out/omc-x86_64` (Linux x86-64 / WSL 2, `4,583,078 B`): `a3af1fb6656b6653a81adce457d509b43318770600c21bb42accc6d5e12e67a4`
  - `seed/omc/omc.om` (Rung-5 compiler source, `820,619 B`): `8f133e605328d4dd72bf4768cd07c338f2d96b21251874c151b29f46085dd9f5`
- Cold-seed roots: 408-byte AArch64 (`sh seed/omega-from-seed.sh --verify`) and 328-byte x86-64 (`seed/substrate/m2_multi_isa/seed0_x86_64.hex`). Zero C, zero LLVM, zero Rust, zero Python scaffolding.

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
- **Compact `short` blocks (`seed/ng/infix/infix_front.om`):** Opt-in `short { ... }` and dense `short s, t[257] { ... }` lower cleanly to checked Pure Omega with zero unsafe escapes, zero FFI, and zero libc.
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
sha256sum -c seed/out/omc.sha256 si/release-1.6/SHA256SUMS.txt && (cd seed/out && sha256sum -c omc-macos.sha256 omc-x86_64.sha256)
```

In GitLab CI, `release-governance-gate` is blocking on `main`, `feat/*`, `ci/submit-*`, merge requests, and `v*.*.*` tags; `gitlab-release` publishes tagged releases after all 3 blocking jobs pass.
