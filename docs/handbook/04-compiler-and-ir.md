<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Chapter 4: Compiler Internals (`omc`), Omega NG (`ng`), and Intermediate Representations

## 4.1 Two Compilers in One Ecosystem

Omega currently maintains **two pure-Omega compilers** with distinct roles:

1. **`seed/out/omc` (The Unified Rung-6 Compiler, built from frozen Rung-5 `seed/omc/omc.om`):** Rung-5 `seed/omc/omc.om` is `37,839` lines (`991` functions, SHA-256 `2da855ad...`) of `om4`-compatible Omegese. Rung-6 (`seed/omc/uni/` composed via `omc_compose.om`, milestones M1-M6) wraps it into one single compiler binary per host (`seed/out/omc`, `seed/out/omc-macos`, `seed/out/omc-x86_64`) supporting OM-1/OM-2/OM-3/OM-4/LANG-STRAND/StableHLO frontends, native CPU/WASM/RV64/NKI/GPU backends (`sm121`, `sm90`, `intel-xe`, `spirv`, `wgsl`, `tile-a64`, `gfx942`, `OMGS01`), and single-file mixed host+GPU compilation (`kernel <name> target <gpu> ... end`, `docs/evidence/omc-uni-m1..m6-20261218/`).
2. **`seed/ng/` (Omega NG, The Next-Generation SSA Compiler):** Built from modular pure-Omega units (`ir.om`, `front.om`, `opt.om`, `a64.om`, `main.om`), compiled by `seed/out/omc`. Omega NG introduces **`ΩIR`**, a canonical, typed, SSA-with-block-parameters intermediate representation that enables optimizing passes (e.g., 128-bit AArch64 NEON vectorization, e-graph rewrites, and `A_fast` optimization) while preserving exact trap ordering via explicit ordering tokens.

```mermaid
flowchart LR
    SRC[".om Source"] --> OMC["seed/out/omc<br/>(Direct Compiler)"]
    SRC --> NGF["ng front-ir<br/>(seed/ng/src/front.om)"]

    OMC -->|"Default"| ELF["AArch64 Linux ELF64<br/>"]
    OMC -->|"target a64macos"| MACHO["macOS ARM64 Mach-O"]
    OMC -->|"target a64efi / x86efi"| EFI["UEFI PE32+ (.EFI)"]
    OMC -->|"target x86linux"| X86["x86-64 Linux ELF64"]
    OMC -->|"target x86win"| WINX["x86-64 Windows .exe (PE32+)"]
    OMC -->|"ir"| OSCIR["OSC IR v1 (scalar)"]
    OSCIR --> WASM["irwasm.om -> WASM MVP"]
    OSCIR --> SPIRV["irspirv.om -> SPIR-V"]
    OSCIR --> SHLO["irstablehlo.om -> StableHLO"]
    OSCIR --> NKI["NKI / Tensix RV32IM"]

    NGF --> OIR["ΩIR (wire v9)<br/>omega.ng.ir.v1 / v2"]
    OIR --> NGCHK["ngcheck (Validator)<br/>ngrun (Interpreter)"]
    OIR --> NGOPT["ng opt (SSA Passes +<br/>Vectorization + E-Graph)"]
    NGOPT --> NGA64["ng a64 -> AArch64 + NEON"]
    OMC -->|"kernel ... target ..."| GPU["Mixed Host+GPU Binary<br/>sm121 / sm90 / xe / spirv / wgsl / gfx942"]
```

---

## 4.2 Inside `seed/omc/omc.om`

### Compilation Pipeline

When you run `seed/out/omc < prog.om > prog`, `omc` executes entirely in memory using one dynamically growing run-time pool (`a_ar`, bounded optionally by `OMC_MEMORY_MAX`):

1. **Input & Profile Detection:** Reads stdin into the arena. Skips leading blank lines and `note` lines; inspects the first directive (`om2`, `om2 diag`, `om2 fmt`, `ir`, or `target ...`).
2. **Names Pass:** Scans all top-level declarations (`const`, `global`, `text`, `struct`, `layout`, `abstract`, `fn`, `export fn`) so functions may call later functions or recurse mutually.
3. **Single-Pass Typechecking & Direct Code Emission:** Parses each function body statement by statement, infers types bottom-up, enforces definite assignment, bounds checks, aliasing rules, and OM-2 `fresh`/`seal`/`layout` obligations, and emits machine instructions directly into the code buffer.
   - **Register model:** Scalar variables and expression temporaries are allocated to up to **16 registers per function** (no hidden spilling; exceeding 16 registers refuses cleanly with `error 12`).
   - **Forward jumps & loop latches:** `if`/`else`/`while`/`for`/`break`/`continue` record branch patch sites (up to 1,024 sites per function) and patch exact displacements when blocks close. Out-of-range AArch64 branch displacements are refused (`error 24`) rather than silently truncated.
4. **Executable Image Framing:** If `fn main` is present, `omc` prepends the exact binary header (ELF64 program headers, Mach-O load commands, or PE32+ COFF/Optional headers), patches entry-point and segment sizes, and writes the complete executable to stdout.

### Runtime Trap Codes (`1..14`)

In program mode, any runtime trap aborts immediately with exit status `100 + trap_code` (in function mode, it returns the trap status through `OscRt.trap`):

| Trap Code | Exit Status (Program Mode) | Cause |
| ---: | ---: | --- |
| `1` | `101` | Division or remainder by zero. |
| `2` | `102` | Signed integer arithmetic overflow (e.g., `INT_MIN / -1`, signed add/sub/mul overflow). |
| `3` | `103` | Array, slice, `part`, `envread`, `argread`, or host-buffer index out of bounds. |
| `4` | `104` | Loop iteration bound exceeded (`while ... bound N` or `for`). |
| `5` | `105` | Out-of-range integer type conversion (e.g., `uchar int 300`). |
| `6` | `106` | Shift amount $\ge$ operand bit width. |
| `7`-`14` | `107`-`114` | Explicit `trap N`, contract/invariant violations, or stack exhaustion. |

### Compiler Error-Code Registry (`seed/omc/error-codes.reg`)

Every compiler refusal prints `omc: line N: error K` to stderr and exits with code `K`. All 30 codes are pinned in [`seed/omc/error-codes.reg`](../../seed/omc/error-codes.reg) and mechanically verified by `gate15` (`codereg.om`) against minimal refusing fixtures:

| Code | Meaning | Code | Meaning |
| ---: | --- | ---: | --- |
| `1` | Compiler stdin unreadable (I/O) | `16` | Syntax: unknown or misplaced word |
| `2` | Compiler stdout unwritable (I/O) | `17` | Unreachable line after `ret`/`break`/`continue`/`trap`/`exit` |
| `3` | Unknown name/field, or unsupported word in mode | `18` | Non-`void` function can reach its end without `ret` |
| `4` | Line ends where a word or value is needed | `19` | `global` passed as argument, or same array passed twice |
| `5` | Extra words after a complete statement | `20` | Write to a read-only `view` or `text` |
| `6` | Malformed number or token | `21` | Constant index outside fixed array bounds |
| `7` | Type mismatch | `22` | Malformed `text` literal |
| `8` | Number out of range for its type or place | `23` | Array or total global size capacity exceeded |
| `9` | Word or declaration in a disallowed place | `24` | AArch64 branch displacement out of range |
| `10` | Duplicate name | `25` | Unknown target or target-unsupported construct |
| `11` | Ambiguous bare number (no contextual type) | `26` | Invalid `OMC_MEMORY_MAX` environment value (I/O) |
| `12` | Register pool exhausted (>16 live registers) | `27` | `fresh` element read before definite write (OM-2) |
| `13` | Name too long (>63 B; >8 B for layout/abstract/IR) | `28` | `seal` outside constructor or unsupported `holds` (OM-2) |
| `14` | Capacity exceeded (arena, `OMC_MEMORY_MAX`, nesting, expansion) | `29` | `layout` field out of bounds or overlapping (OM-2) |
| `15` | Missing `end` | `30` | Contract syntax misplaced or unsupported |

---

## 4.3 Omega NG (`seed/ng/`) and `ΩIR`

**Normative specification:** [`seed/ng/IR.md`](../../seed/ng/IR.md) (wire version 9, domain tag `omega.ng.ir.v1` / `v2`).

While `omc` is intentionally simple and direct, **Omega NG** separates front-end checking, target-neutral optimization, and target code generation using **`ΩIR`**, a canonical binary SSA intermediate representation.

### Seven Architectural Principles of `ΩIR`

1. **Canonical binary identity:** Fixed-width little-endian fields, zero padding, closed enumerations. **Module identity = SHA-256 of the entire byte string.** Names are stripped from identity. Two type table entries with identical bytes are refused (`NONCANONICAL`).
2. **Total arithmetic:** Arithmetic and conversion ops never have undefined behavior and never trap. Traps come **only** from explicit `chk.*` ops, `trap`, and stack overflow.
3. **Ordering tokens (`tok`, type id `20`):** Every trap check (`chk.*`), side effect (store, atomic, host word, call, kernel launch, barrier), and block terminator threads a linear `tok` value. Trap order relative to observable effects is therefore a **dataflow edge**, so an optimizer can never illegally hoist a trap past an effect or reorder two traps.
4. **Covered memory accesses:** Every load/store must be dominated by either a runtime bounds check (`chk.*`) or a verified bounds **fact** on the same SSA values, at or after its token. An optimizer may only delete a runtime check by replacing it with a proved fact.
5. **No unchecked facts:** Front-end facts must sit under the runtime check that established them; pass-generated facts name the pass whose proof produced them.
6. **Target-neutral kernel IR:** One kernel representation lowers to CPU (loops + 128-bit AArch64 NEON SIMD in `seed/ng/src/a64.om`) and, via the Tile compiler (`gpu/tile/`), to multi-vendor GPU targets (SM121/SM90 SASS, Intel Xe, SPIR-V, WGSL, and `tile-a64`). The IR states what a kernel *requires* (`tx, ty, tz`, `subgroup` width, `FRAG` MMA tiles); the backend checks that against the target descriptor.
7. **Independent validation & execution:** `ngcheck.om` validates every structural, typing, dominance, token, and bounds-coverage invariant; `ngrun.om` is a reference interpreter; `ngas.om`/`ngdis.om` convert between text and binary `ΩIR`.

### `ΩIR` Type & Memory Spaces

- **Built-in scalars (ids 0..20):** `void`, `bool`, `u8..u64`, `i8..i64`, `f32`, `f64`, `f16`, `bf16`, `fp8 e4m3`, `fp8 e5m2`, and `tok`.
- **Constructed types (ids 32+):** `VEC` (2..64 lanes, up to 64 B), `ARRAY`, `STRUCT` (explicit offsets & endianness), `REF`, `SLICE`, and `FRAG` (tensor-core MMA operand tiles `A`, `B`, `C/D`).
- **Address spaces:** `0 HOST`, `1 GLOBAL` (GPU device), `2 SHARED` (block-shared SMEM), `3 CONSTANT` (read-only device), `4 PRIVATE` (per-thread).

---

## 4.4 Compilation Targets & Status

Omega separates **implemented** targets from **hardware-qualified** targets:

| Target | Invocation / Path | Output Format | Honest Status |
| --- | --- | --- | --- |
| **AArch64 Linux** | Default (`seed/out/omc`) & `ng a64` | Static ELF64 | **Production / Qualified** on DGX Spark, Raspberry Pi 5 & ARM64 Linux. |
| **AArch64 macOS** | `target a64macos` (`seed/out/omc-macos`) | Native Apple Silicon Mach-O (embedded ad-hoc signature) | **Production / Qualified** on Apple Silicon macOS (3-stage bit-exact fixpoint + `./uxl-run.sh` PASS + Spark parity, [`multiplatform-native-qual-20261217`](../evidence/multiplatform-native-qual-20261217/RECEIPT.md)). |
| **AArch64 UEFI** | `target a64efi` | Bare-metal PE32+ (`SPARK.EFI`) | **Implemented & Exercised** on physical DGX Spark and QEMU/EDK2 ([`docs/A64-EFI.md`](../A64-EFI.md)). |
| **x86-64 Linux** | `target x86linux` (`seed/out/omc-x86_64`) | Static ELF64 | **Production / Qualified** on native x86-64 Linux hardware (H100/H200/MI325X droplets [`do-m12-final-qualification`](../evidence/do-m12-final-qualification/SUMMARY.md), bare-metal Intel iMac `omega-imac-qual@cbaf9de`). |
| **x86-64 Windows** | `omc --target x86win` | Native PE32+ `.exe` | **Emulated**: programs and `omc.exe` itself pass under Wine; `NOT_RUN` on Windows itself ([`docs/X86-WIN.md`](../X86-WIN.md)). |
| **x86-64 UEFI** | `target x86efi` | Bare-metal PE32+ | **Exercised** on physical Intel x86-64 iMac ([`docs/X86-EFI.md`](../X86-EFI.md)). |
| **WebAssembly MVP** | `ir` → `seed/wasm/irwasm.om` (or unified `omc --target wasm`) | `.wasm` binary module | **Implemented & Host-Verified** against Node.js differential oracle (`seed/wasm/gate-irwasm.sh`, `gate-uni-m4.sh`). |
| **RISC-V RV64IM** | `seed/rv64/rv64_lib.om` (unified `omc --target rv64`) | Static ELF64 | **Implemented & Emulated** (`qemu-riscv64` in `gate-uni-m4.sh`, `docs/evidence/omc-uni-m4-20261218/`). |
| **SPIR-V (OpenCL & Vulkan)** | `ir` → `seed/spirv/irspirv.om`, `gpu/spirv/`, unified `omc --target spirv` | SPIR-V binary | **Implemented & Pure-Omega Host-Executed** (`emit.om`, `val.om`, `run.om`, `conform.om`); GPU device execution `NOT_RUN`. |
| **NVIDIA Blackwell SM121** | `gpu/nvidia/`, `gpu/tile/`, `om/gpu/q36/`, unified `omc --target sm121` | Native SM121 SASS / QMD / `HXP1` | **Silicon-Verified** on DGX Spark GB10 (incl. single-file mixed host+GPU M6 receipt `omc-uni-m6-20261218`). |
| **NVIDIA Hopper SM90 / AMD gfx942 / Intel Xe / WGSL / StableHLO / NKI / Tensix** | `gpu/tile/`, `gpu/amd/`, `gpu/intel/`, `seed/{stablehlo,nki,tensix}/`, unified `omc` | SASS / HSACO / Xe batch / WGSL / MLIR / NKI / RV32IM | **Implemented & Host/Simulator-Verified** (Hopper SM90 live-verified on H200 SXM; AMD MI300X launcher exercised; Intel Xe & others host-verified, physical GPU `NOT_RUN` unless receipted). |

---

## Omega 1.6 x86-64 Codegen & Range Proof (`rg_ubnd_sound.omev2`)

- **Single-`PT_LOAD`, zero-`.bss` static ELF (`x86linux`):** Static executables pack hot code from Page 0 into one `R E` segment with zero `.bss`/`.data`. Note: `a64linux` emits 2 `PT_LOAD` segments (`R E` + demand-paged `RW` `.bss`).
- **Compact lowering:** Dense `match` compiles to 2-byte offset jump tables, sibling 2-arg `(scalar, view)` tail calls (`x_tco_sv`) apply strict literal-range guards (`pt == 9 && tbig == 0 && a0v < 2^63`), `r15` holds the stack limit on `x86linux`, `xbackcc` emits `rel8` backward branches, and `xlpslot` keeps loop fuel in `[rbp - (c+1)*8]` even when `bound N > 2147483647`.
- **Compiler size:** Unified `seed/out/omc-x86_64` shrank from `6,185,006 B` (`v1.5.0`) to `4,583,078 B` (`-25.9%`).
- **Formal interval proof:** `seed/omc/proofs/rg_ubnd_sound.omev2` replays zero-axiom (`decls=20`, `axiom_mask=0`), with weakened negative control `seed/omc/proofs/rg_ubnd_bad.evp` rejected (`rc=76`). Scope: Peano interval lemmas; compiler-to-ASM lowering correspondence is not yet formalized.

## Division by a Constant: Proof and Compile-Time Check (`divconst.evp`)

- **What is proved:** for an unsigned 64-bit dividend and a constant divisor that is not a power of two, omc multiplies by a constant and shifts instead of dividing. `seed/omc/proofs/divconst.evp` proves with zero axioms that these steps give the true quotient and remainder for every dividend, if the constant meets one condition.
- **How omc uses it:** `xmagok` in `seed/omc/omc.om` tests that condition for each constant while compiling, on x86-64 and on 64-bit Arm. If it ever failed, omc would emit a divide instruction. The emitted bytes are the same as before.
- **Gate:** `sh seed/omc/proofs/divconst-gate.sh OMC` checks the proof and two broken copies of it, the compiler's constants for 4.2 million divisors, the order of the emitted instructions, 3,000 divisors in whole programs, and a compiler with wrong constants, whose programs stay right.
- **Not proved:** signed and narrow division, the step from the equations to the instruction bytes (tested, not proved), and the rest of omc's lowering. `seed/verified/` holds a separate, small compiler ladder that is proved from source to bytes.

## Omega 1.7 x86-64 Codegen & Loop-Clamp Proof (`for_clamp_sound.omev2`)

- **Zero-RMW `xforval` loop-bound clamping:** Runtime-bounded `for` loops with unmodified `i` and `k` clamp `lim = min(k, N)` once (`cmova`/`cmovg`), rotate the exit branch to the latch (`jb`/`jl rel8`), and enforce trap `104` via a post-loop `cmp i, k` check bypassed by `break` and inner traps.
- **Zero-frame leaves, exact frames, and self-TCO:** Pure leaves (`<= 7` physical slots `0..6`) emit zero prologue/epilogue (`x_nofrm`, fail-closed `fail 12`); `xpro` patches `sub rsp, align16(x_maxrbp)` at `xfinish`; `save`/`xrestore` emit exact 16-byte-aligned frames with `imm8` adjusts; `s_tco` handles 1..6-arg scalar self-tail calls on `x86linux`; backward trap jumps use 2-byte `rel8`; read-only `text` literals stay in single-`PT_LOAD` (`e_phnum=1`).
- **Compiler size:** Unified `seed/out/omc-x86_64` shrank from `4,583,078 B` (`v1.6.0`) to `4,367,149 B` (`-4.71%`).
- **Formal loop-clamp proof:** `seed/omc/proofs/for_clamp_sound.omev2` replays zero-axiom (`decls=31`, `axiom_mask=0`), with negative control `seed/omc/proofs/for_clamp_bad.evp` rejected (`rc=76`). Scope: constructive Peano arithmetic implications; compiler-to-ASM lowering correspondence is not yet formalized.

## Omega 2.0 Unified Compiler (`omc`, Rung-6 M8): The Realized UNCOL

- **Symmetric UNCOL in one standalone binary (`seed/omc/uni/` M1..M8 + `seed/uncol/`):** Keeping frozen Rung-5 `seed/omc/omc.om` byte-identical (`09f174791013...`), Omega 2.0 embeds `seed/uncol/uncol_front.om`, embedded `chips.tsv` (`--print-chips`), 17 CPU/Web/ML/GPU targets, 8 single-file GPU drivers, SM121/SM103 SASS emission (`--target sm121`/`--target sm103`), a 392-form SM121 disassembler (`--disasm sm121 [--pairs]`), ELF64 cubin packer/inspector (`--cubin`, `--inspect-cubin`), multi-vendor `--gpu-doctor`, and 34 empty-directory `--build-app` native applications into `seed/out/omc` (`7,285,292` B / `6.95 MiB`), `seed/out/omc-macos` (`7,480,096` B / `7.13 MiB`), and `seed/out/omc-x86_64` (`8,507,035` B / `8.11 MiB`), cold-bootstrapped from 408 bytes in `2,800 ms` (`2.80 s`) while maintaining AIEN Crucible 64 MiB baseline parity (`min 139.51 ms` vs `139.29 ms` baseline, `+0.16%`). See [`docs/SPARK-GPU-DRIVER.md`](../SPARK-GPU-DRIVER.md).
