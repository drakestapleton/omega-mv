<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Compiler Compatibility and Support Matrix

This document states what `omc` supports, how programs enter execution, which mode and target combinations are tested, how binary sizes vary across builds and architectures, and what remains unsupported or untested.

**Plain-English summary:** Starting in **Omega 2.0.1**, `omc` is fail-closed across its external language front ends (`--mode c|python|rust|go|zig|js|cuda|lean` and `--lang-spec <spec.tsv>`). When a program uses a supported subset, `omc` preserves source types, widths, signedness, scoping, mutability, and arithmetic rules across native executables, WebAssembly (`--target wasm`), and semantic IDs (`--sem-id`). When a program uses an unsupported construct or an incompatible target, `omc` exits nonzero with a source-located diagnostic naming the construct and target, writes no artifact to stdout, and leaves any `--out` path untouched (pre-existing files keep their original bytes and permissions; fresh paths are not created).

---

## 1. Source Modes vs. Internal Modes (`--mode`)

`omc` accepts **20 built-in `--mode` names** plus `--mode custom` (which requires `--lang-spec <spec.tsv>`). Those modes fall into two distinct groups:

### 8 External Source Language Modes (`omc --print-langs`)

These 8 modes lower external source languages through the UNCOL front end (`seed/uncol/uncol_front.om`) into typed OM-2 and canonical `OSC1IR`:

| Mode | Block Style | Comments | Type Model in `omc` 2.0.1 | Reference Oracle |
| --- | --- | --- | --- | --- |
| `c` | braces (`{}`) | `//`, `/* */` | Explicit fixed-width signed/unsigned integers (`unsigned char`, `signed char`, `int8_t`..`uint64_t`, `short`, `int`, `long`, `typedef` aliases); truncating `/` and `%` | GCC |
| `python` | indentation | `#` | Signed 64-bit integers with Python floor `//` and floor `%`, wide shifts (`<<`, `>>` including counts >= 64), chained comparisons, true `not` precedence | CPython |
| `rust` | braces (`{}`) | `//`, `/* */` | Explicit fixed-width integers (`i8`..`i64`, `u8`..`u64`, `bool`), immutable `let` vs `let mut`, legal `let` shadowing, lexical block scoping | `rustc` (for matching functions) |
| `go` | braces (`{}`) | `//`, `/* */` | Explicit Go integer types (`int`, `int32`, `uint64`, etc.), `var` and `:=`, `for` loops, lexical block scoping | `go` (for matching functions) |
| `zig` | braces (`{}`) | `//` | Explicit Zig integer types (`i32`, `u64`, etc.), `const`/`var`, `@intCast`, `and`/`or`, lexical block scoping | `zig` (for matching functions) |
| `js` | braces (`{}`) | `//`, `/* */` | IEEE-754 `binary64` (`f64`) `Number` arithmetic everywhere (including `2^53` rounding, fractional `/`, `Infinity`/`NaN`/`-0.0`), `ToInt32`/`ToUint32` + `count & 31` for bitwise/shifts, strict `===`/`!==` distinguishing `Boolean` vs `Number`, `const`/duplicate-`let` validation | Node.js |
| `cuda` | braces (`{}`) | `//`, `/* */` | `__device__` scalar integer functions + parsed-AST `__global__` elementwise vector kernels (`vecadd`, `vecadd_un`, `vecsub`, `vecmul`, `vecrev`, 5-param `axpy`) lowering to SM121 SASS / `--cubin` and SPIR-V | `nvcc` / CPU parity |
| `lean` | equational (`def`/`theorem`) | `--` | Bounded integer `def` functions and equational `theorem` declarations (`rfl`, `simp`, `omega`) lowered to zero-axiom Evidentia `OMEV02` `.evp` via `--emit-evp` | Evidentia `OMEV02` kernel |

Runtime-defined external modes can also be loaded via `--lang-spec <spec.tsv>` (22-column TSV, such as `examples/uncol/lua.lang.tsv` and `examples/uncol/swift.lang.tsv`).

### 12 Internal Omega, IR, and MLIR Modes

These 12 modes are native Omega compiler, IR, module, and dialect pipelines (not external programming language front ends):

`auto`, `om1`, `om2`, `omi`, `om-mod`, `oir`, `oxir`, `tile`, `om3`, `om4`, `lang-strand`, `mlir`.

### Unsupported Modes

Any unlisted mode name (for example `--mode c++` or `--mode cpp`) is rejected immediately at CLI parsing with exit status `2`, an explicit stderr diagnostic (`omc: unsupported --mode 'c++' ...`), zero bytes on stdout, and no file created or modified at `--out`.

---

## 2. Entry Points: Dialect Integer `main` vs. Standard Executables

UNCOL standalone executable builds use a uniform integer-returning `main` contract across all 8 external modes. **This differs from standard Rust, Go, and Zig executable conventions:**

| Mode | Required Standalone Executable Entry Point in `omc` | Standard Language Convention (NOT Accepted as Standalone Entry) |
| --- | --- | --- |
| `c` | `int main(void) { ... return <int>; }` | Matches standard C (`argc`/`argv` omitted in bounded UNCOL) |
| `python` | `def main() -> int:` returning an integer | Top-level executable script statements / `if __name__ == "__main__":` |
| `rust` | `fn main() -> i32 { ... return <i32>; }` | Standard unit `fn main()` returning `()`, implicit tail expressions, `std::process::exit` |
| `go` | `func main() int { ... return <int>; }` | Standard void `func main()` with `os.Exit` |
| `zig` | `pub fn main() i32 { ... return <i32>; }` | Standard `pub fn main() void` or `!void` |
| `js` | `function main() { ... return <number>; }` | Top-level script evaluation / `process.exit` |
| `cuda` | `__device__` helper + `int main(void)` (CPU/IR/WASM), or `__global__ void <name>(...)` (SM121/SPIR-V device kernel) | Full CUDA host launcher runtime calls (`cudaMalloc`, `<<<grid, block>>>`) |
| `lean` | `def main : Int := ...` (or `theorem ...` for `--emit-evp`) | Standard `def main : IO Unit` |

**Important notes on entry points and observable return values:**
- **Rust unit `fn main()` is rejected fail-closed**, rather than silently returning 0 or miscompiling.
- **POSIX exit status width:** Native OS binaries (`a64linux`, `x86linux`, `a64macos`) return `main()`'s value as the process exit code, which POSIX truncates to the low 8 bits (`value & 0xFF`).
- **Full-width observation via WebAssembly:** `--target wasm` exports `main` returning its full WebAssembly value (`i32`, `i64`, or `f64` for JS), allowing callers such as Node.js `WebAssembly.Instance` to inspect full-width results beyond 8-bit exit codes.
- **Non-executable inspection modes:** `--sem-id`, `--emit-om2`, `--emit-ir`, and `--emit-evp` accept modules without requiring a `main` function.
- **Semantic ID honesty:** Because JavaScript `Number` uses IEEE-754 `f64` + `ToInt32`/`ToUint32` bitwise coercion (differing from 64-bit integers at values such as `2^32` and `2^53 + 1`) and Python `int` uses signed floor `//`/`%` (differing from unsigned 64-bit modulo on negative inputs), JS and Python produce honest, distinct `SEMANTIC_ID`s where language semantics genuinely differ. Semantically equivalent programs across the 9 unsigned 64-bit integer modes (`c`, `rust`, `go`, `zig`, `cuda`, `lean`, `lua`, `swift`, `om`) converge to byte-identical `OSC1IR` and `SEMANTIC_ID`, and equivalent programs within JS or Python converge to identical `SEMANTIC_ID`s for their respective semantics.

---

## 3. Supported Syntax and Explicit Rejections Per Language Mode

UNCOL does **not** claim full compliance with ISO C, CPython, `rustc`, Go, Zig, ECMAScript, NVCC, or Lean 4. Constructs outside the supported subset are rejected fail-closed before lossy lowering.

### Supported Constructs (Core Subset)

- **All 8 external modes:** Scalar integer arithmetic (`+`, `-`, `*`, `/`, `%`, bitwise `&`, `|`, `^`, `~`, shifts), comparisons, boolean logic, `if`/`else` (and Python `elif`), `while` / `for` loops, nested lexical block scoping, local variable declarations, mutability checks, multi-function modules, direct recursion, forward calls (including C function prototypes), and mutual recursion.
- **C (`--mode c`):** Fixed-width integer types (`unsigned char`, `signed char`, `short`, `int`, `long`, `int8_t`..`uint64_t`), `typedef` integer aliases, explicit casts with modulo wraparound for unsigned narrow types (`unsigned char` modulo 256), C11 truncating signed `/` and `%`, `const` local immutability, function prototypes (`int g(int x);`).
- **Python (`--mode python`):** Signed integer arithmetic with true Python floor division (`//`) and floor modulo (`%`) satisfying `a == (a // b) * b + a % b` for `b != 0`, wide shifts (`<<`, `>>` including shift counts >= 64 and 128), chained comparisons (`a < b < c` evaluating each middle operand once with short-circuiting), true `not` precedence (lower than comparisons, higher than `and`/`or`), `range(...)` loops.
- **JavaScript (`--mode js`):** IEEE-754 `f64` `Number` arithmetic (fractional division, `Infinity`, `NaN`, `-0.0`, `2^53` rounding), ECMAScript `ToInt32`/`ToUint32` + `count & 31` for `<<`, `>>`, `>>>`, `|`, `&`, `^`, `~`, strict `===`/`!==` distinguishing `Boolean` vs `Number`, loose `==`/`!=` numeric coercion, `let`/`const` block scoping with compile-time rejection of `const` reassignment and same-scope duplicate declarations.
- **Rust (`--mode rust`):** `fn`/`pub fn`, `let` (immutable) vs `let mut` (mutable), legal `let` shadowing, explicit integer types and `as` casts, explicit `return`.
- **CUDA (`--mode cuda`):** `__device__` scalar helpers plus parsed-AST `__global__` kernels (`vecadd`, `vecadd_un`, `vecsub`, `vecmul`, `vecrev`, 5-param `axpy`) with signed/unsigned index bounds and ordered integer casts.
- **Lean 4 (`--mode lean`):** Pure integer `def` functions and equational `theorem` declarations (`rfl`, `simp`, `omega`) lowered to Evidentia `OMEV02` `.evp`.
  - A direct comparison of an `Int` power to zero can use the sign of the base. This also applies to a previously defined two-argument `Int`, `Nat` function whose entire body raises the first parameter to the second. The compiler evaluates the base once and preserves the exponent, so an even power of a negative base is positive and `0 ^ 0` is one.
  - A returned or stored power, or a comparison that needs its magnitude, still requires a bounded integer. For example, a direct test of `power 2 64 > 0` succeeds, while binding `power 2 64` to an `Int` first traps on overflow. Compile-time rejection of out-of-range constant powers still applies.
  - The [native sign proof](../seed/uncol/proofs/int_power_sign.evp) covers the arithmetic identity over exact integers. The [language tests](../seed/uncol/test_lean_semantics.sh) check the compiler's handling of expressions, calls and scalar overflow.

### Explicitly Rejected / Unsupported Constructs (Fail-Closed)

| Language | Rejected Constructs (Nonzero Exit, Diagnostic, Untouched `--out`) |
| --- | --- |
| **C** | Array indexing (`a[i]`), pointer dereference (`*p`) outside CUDA `__global__`, `struct`/`union` fields, `double`/`float` host arithmetic, `printf`/libc I/O, preprocessor macros (`#define`, `#ifdef`), short-circuit side effects in unsupported expression positions, variadic functions, dynamic memory (`malloc`), arbitrary non-standard headers |
| **Python** | Negative shift counts, arbitrary-precision `int` outside supported bounds, `list`/`dict`/`str`/classes/objects, `import`, exceptions (`try`/`except`/`raise`), comprehensions, generators, lambdas, decorators, top-level scripts without `def main() -> int:` |
| **JavaScript** | `BigInt` (`10n`, `BigInt(...)`), `const` reassignment, duplicate same-scope `let`/`const`, strings, arrays, objects, closures, `var` hoisting, `undefined`/`null` coercion, classes, async/await, DOM/Node runtime APIs |
| **Rust** | Unit `fn main()` without integer return, implicit tail expressions without `return`, reassigning immutable `let`, macros (`println!`, `vec!`, `format!`), `std::process::exit`, references/borrowing (`&T`, `&mut T`), structs/enums/traits/pattern matching/generics |
| **Go / Zig** | Standard void `main()`, imports (`import` / `@import`), slices, maps, structs, pointers, goroutines/channels, `defer`, Zig `comptime`/error unions/optionals |
| **CUDA** | Inline PTX `asm`, unsupported `__global__` division or math intrinsics, 64-bit SM121 casts (`rc=61`), host runtime launch syntax (`<<<...>>>`) inside UNCOL `.cu` (use Pure Omega `driver spark` + `kernel ... target sm121` for full Blackwell SM121 kernels) |
| **Lean 4** | `sorry`, `axiom`, `native_decide` (all refused `rc=61`; `--emit-evp` enforces `sorry_count: 0`, `native_decide_count: 0`, `axioms: []`, with broken-model negative controls rejected), inductive/dependent types, Mathlib imports, general tactic blocks |

---

## 4. Runtime and Compiler Limits

- **UNCOL loop bounds:** In Omega 2.0.1, UNCOL emits `bound 9223372036854775807` (`INT64_MAX`) on finite `while` and `for` loops across native targets, `--target wasm`, and `--sem-id`, removing the v2.0.0 `1,000,000`-iteration implicit trap (`exit 104` / WASM `unreachable`). Classic explicit `ir\n` mode (`seed/omc/gate-ir.sh`) retains its strict `1,000,000` bound contract.
- **Native OM-2 runtime safety traps (always enabled, cannot be disabled):**
  - `101`: integer divide or remainder by zero
  - `102`: array or `view` out-of-bounds access
  - `103`: `argview(i)` missing argument or length `>= 1,048,576` bytes
  - `104`: explicit `bound` counter exhaustion
  - `107`: invalid shift width (count `>=` bitwidth or negative)
  - `109`: failed `requires` or `ensures` contract
- **Register pool limits:** OM-1 permits up to 16 live locals (`error 12` when exceeded). OM-2 spills cleanly beyond 16 locals, and Omega 2.0.1 fixes frameless leaf x86-64 `div`/`rem` and float-immediate paths so valid small functions no longer trigger `error 12`.
- **Bounded RV64 IR target (`--target rv64`):** `32 KiB` emitted code window; the RV64 seed ladder (`seed0_rv64i`) is explicitly `PARTIAL_LADDER` (`R0..R2` only; `NO_OM4_RV64`, `NO_OMC_RV64_SELF_HOST`).
- **Compiler binary budget:** Each standalone host compiler binary must remain `< 16 MiB` (`16,777,216` bytes).

---

## 5. 17 Target Names vs. Actually Tested Combinations

`omc --target` accepts **17 canonical target names** (plus aliases `xe`, `spv`, `amd-gfx942`). **Not every mode x target pair is valid or tested.** Targets that cannot preserve a construct fail closed with a source-located construct+target diagnostic.

| # | Target Name (Aliases) | Output Artifact | Tested Input Modes | Verification Level (Generation vs. Execution) |
| --- | --- | --- | --- | --- |
| 1 | `a64linux` | Linux AArch64 static ELF64 | OM-1/OM-2/OMi, all 8 UNCOL modes, `--lang-spec`, 34 `--build-app` apps | **Native execution verified** on Linux AArch64 (DGX Spark & GitLab ARM64 CI) |
| 2 | `x86linux` | Linux x86-64 / WSL 2 static ELF64 | OM-1/OM-2/OMi, all 8 UNCOL modes, `--lang-spec`, 34 `--build-app` apps | **Native execution verified** on Linux x86-64 GitLab CI + **emulated** via `qemu-x86_64` on Spark |
| 3 | `a64macos` | Apple Silicon arm64 Mach-O (`LC_CODE_SIGNATURE`) | OM-1/OM-2/OMi, portable UNCOL & portable `--build-app` tools (Linux-syscall apps refused `rc=25`) | **Native Apple Silicon verified** on `Darwin 25.6.0 ARM64_T8112` (`codesign --verify OK`, `gate-macos-lib.sh` verified, exact self-host fixpoint `ad0395e1...`, `S1 == S2 == seed/out/omc-macos`, `GATE-MACOS-LIB PASS` 18/18) + Mach-O structure verified on Linux |
| 4 | `a64efi` | AArch64 PE32+ UEFI Application | OM-2 EFI programs (`aienux/` UEFI probes) | **Generation + PE32+ header audit** (`HOST_VERIFIED`) + optional QEMU (`EMULATOR_VERIFIED`); **physical silicon UEFI boot `NOT_RUN`** |
| 5 | `x86efi` | x86-64 PE32+ UEFI Application | OM-2 EFI programs (`m2_efi_seed_check.om`) | **Generation + PE32+ header audit** (`HOST_VERIFIED`) + optional OVMF (`EMULATOR_VERIFIED`); **physical x86 UEFI boot `NOT_RUN`** |
| 6 | `wasm` | WebAssembly binary (`.wasm`) | OM-2/IR + all 8 UNCOL modes (including recursion, wide loops, and JS `f64` via OSC IR v7) | **Generation + `WebAssembly.validate` + execution verified** via Node.js on Linux |
| 7 | `stablehlo` | StableHLO / MLIR text | Acyclic OM-2/OIR/UNCOL integer & v7 float modules (recursion refused fail-closed) | **Generation + syntax/round-trip audit** (`HOST_VERIFIED`); external XLA hardware execution `NOT_RUN` |
| 8 | `nki` | AWS Neuron Kernel Interface IR | Acyclic v1 integer OM-2/OIR modules (recursion and v7 float refused fail-closed) | **Generation audit only** (`HOST_VERIFIED`); Trainium/Inferentia silicon execution `NOT_RUN` |
| 9 | `rv64` | RISC-V 64-bit ELF64 (32 KiB bounded) | Acyclic v1 integer OM-2/OIR modules (recursion and v7 float refused fail-closed) | **Generation + `rv64-sim` / `qemu-riscv64` execution** (`EMULATOR_VERIFIED`, `SIMULATOR_VERIFIED`); physical RV64 silicon `NOT_RUN` |
| 10 | `sm121` | NVIDIA Blackwell GB10 128-bit SASS / `--cubin` | Tile kernels, `--op`, CUDA `__global__` (`.cu`) | **Generation + `--disasm sm121` + `--inspect-cubin`** (`HOST_VERIFIED`); **live GB10 execution** ONLY when `--gb10` hardware gate is explicitly run |
| 11 | `sm103` | NVIDIA Blackwell Ultra B300 SASS | Tile / `--op` kernels | **Generation audit only** (`HOST_VERIFIED`); physical B300 silicon `NOT_RUN` (`BLOCKED_HARDWARE`) |
| 12 | `sm90` | NVIDIA Hopper SASS | Tile kernels | **Generation audit only** in 2.0.3 (`HOST_VERIFIED`); live H100/H200 rerun `NOT_RUN` in 2.0.3 |
| 13 | `intel-xe` (`xe`) | Intel Xe2/Xe3 GPU binary | Tile / Intel Xe kernels | **Generation audit only** (`HOST_VERIFIED`); physical Intel Xe silicon `NOT_RUN` (`BLOCKED_HARDWARE`) |
| 14 | `spirv` (`spv`) | Khronos SPIR-V binary | Acyclic v1 integer modules, CUDA `__global__`, Tile kernels (recursion and v7 float refused fail-closed) | **Generation + `spirv-val` structural validation** (`HOST_VERIFIED`); physical Vulkan/OpenCL GPU execution `NOT_RUN` |
| 15 | `wgsl` | WebGPU Shading Language text | Tile / portable compute kernels | **Generation audit only** (`HOST_VERIFIED`); browser/GPU WebGPU execution `NOT_RUN` |
| 16 | `gfx942` (`amd-gfx942`) | AMD CDNA3 ISA | Tile / AMD KFD kernels | **Generation audit only** in 2.0.3 (`HOST_VERIFIED`); physical MI300X/MI325X silicon `NOT_RUN` (`BLOCKED_HARDWARE`) |
| 17 | `tile-a64` | AArch64 CPU Tile lowering | Tile kernels | **Generation + host audit** (`HOST_VERIFIED`) |

### Built-In Applications (`omc --build-app`)

`omc --build-app list` exposes **34** embedded applications. Always pass `--target <host_arch>` (`a64linux`, `x86linux`, or `a64macos`) to match the executing host and record the actual target architecture in receipts:
- **Linux `a64linux` and `x86linux`:** All 34 embedded apps compile cleanly. Host selftests (`--selftest`, `--audit`, `--host-only`) verify offline behavior without opening GPU devices.
- **macOS `a64macos`:** Portable host tools (`ommp-morph`, `oxir-check`, `rv64-sim`, `bridge-shlib`, `bridge-native`, `bridge-toc`, `gpu-prof`, `gpu-omtrace`, `gpu-tilelab`, `gpu-dagsim`) compile to arm64 Mach-O; Linux-specific kernel/ioctl GPU launchers fail closed with `error 25`.

---

## 6. Measured Binary Sizes Per Build and Architecture

**The ARM64 reference binary size is not universal.** Exact sizes depend on both target architecture (`a64linux` ELF64 vs `a64macos` Mach-O vs `x86linux` ELF64) and distribution packaging (`omega-mv` SRCL-1.3 monorepo vs SPDX-normalized standalone MIT `drakestapleton/omega-compiler`):

| Release & Distribution | `a64linux` (`omc`) | `a64macos` (`omc-macos`) | `x86linux` (`omc-x86_64`) |
| --- | ---: | ---: | ---: |
| `omega-mv` v2.0.0 (`0ed6a73bcb7e`, SRCL-1.3) | `7,285,292` B (`6.95 MiB`) | `7,480,096` B (`7.13 MiB`) | `8,507,035` B (`8.11 MiB`) |
| `omega-compiler` v2.0.0 (standalone MIT, GitHub Release) | Per-release `SHA256SUMS.txt` | Per-release `SHA256SUMS.txt` | `8,505,195` B (`8.11 MiB`, SHA-256 `6ed2a2d2fc1ee9aa...`) |
| `omega-mv` v2.0.2 (`cd4e8a353478`, SRCL-1.3) | `7,426,724` B (`7.08 MiB`) | `7,628,704` B (`7.28 MiB`) | `8,694,339` B (`8.29 MiB`) |
| `omega-mv` v2.0.3 (`si/release/CURRENT.tsv`, SRCL-1.3) | `7,507,932` B (`7.16 MiB`) | `7,711,264` B (`7.35 MiB`) | `8,793,403` B (`8.39 MiB`) |
| `omega-compiler` v2.0.3 (standalone MIT, GitHub Release) | Published in v2.0.3 `SHA256SUMS.txt` | Published in v2.0.3 `SHA256SUMS.txt` | Published in v2.0.3 `SHA256SUMS.txt` |

Always verify the exact SHA-256 sidecar or release `SHA256SUMS.txt` shipped with the specific distribution you downloaded.

---

## 7. Remaining Limitations and Untested Hardware Scope

To keep release claims strictly honest:
1. **Bounded external language subsets:** UNCOL is not a drop-in replacement for GCC, CPython, `rustc`, Go, Zig, Node.js, NVCC, or Lean 4 on arbitrary codebases. Unsupported constructs fail closed instead of silently producing wrong output.
2. **Memory safety scope:** Native OM-2 and lowered UNCOL programs enforce runtime bounds, divide-by-zero, shift, loop-bound, and contract traps (`101..109`). Universal memory safety is **not** claimed for arbitrary external C/CUDA code or unchecked FFI boundaries.
3. **Hardware skips (`NOT_RUN` / `BLOCKED_HARDWARE`):**
   - Physical **Raspberry Pi 5** silicon boot and Hailo/Dory execution (`PI5_SILICON=NOT_RUN`).
   - Physical USB **`SPARK.EFI`** console boot (`NOT_RUN`).
   - Non-attached GPU silicon (**NVIDIA B300 `sm103`**, **AMD `gfx942`**, **Intel `Xe2`/`Xe3`**, **H100/H200 `sm90`** reruns) (`BLOCKED_HARDWARE` / `NOT_RUN`).
   - Native **Windows `.exe`** host compiler (`NOT_RUN`; Windows runs `omc-x86_64` under WSL 2).
   - Unrun live GPU or LLM performance benchmarks are never inferred from host-only or emulator passes; any GPU claim requires a commit-pinned receipt from an explicit hardware run.
