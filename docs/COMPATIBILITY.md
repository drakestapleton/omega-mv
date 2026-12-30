<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Compiler Compatibility and Support Matrix

This document states what `omc` supports, how programs enter execution, which mode and target combinations are tested, how binary sizes vary across builds and architectures, and what remains unsupported or untested.

**Plain-English summary:** Starting in **Omega 2.0.1**, `omc` is fail-closed across its external language front ends (`--mode c|python|rust|go|zig|js|cuda|lean` and `--lang-spec <spec.tsv>`). When a program uses a supported subset, `omc` preserves source types, widths, signedness, scoping, mutability, and arithmetic rules across native executables, WebAssembly (`--target wasm`), and semantic IDs (`--sem-id`). When a program uses an unsupported construct or an incompatible target, `omc` exits nonzero with a source-located diagnostic naming the construct and target, writes no artifact to stdout, and leaves any `--out` path untouched (pre-existing files keep their original bytes and permissions; fresh paths are not created).

---

## 1. Source Modes vs. Internal Modes (`--mode`)

`omc` accepts **22 built-in `--mode` names** plus `--mode custom` (which requires `--lang-spec <spec.tsv>`). Those modes fall into two distinct groups:

### 10 External Source Language Modes (`omc --print-langs`)

These 10 modes lower external source languages through the UNCOL front end (`seed/uncol/uncol_front.om`) into typed OM-2 and canonical `OSC1IR`:

| Mode | Block Style | Comments | Type model | Reference Oracle |
| --- | --- | --- | --- | --- |
| `c` | braces (`{}`) | `//`, `/* */` | Explicit fixed-width signed/unsigned integers (`unsigned char`, `signed char`, `int8_t`..`uint64_t`, `short`, `int`, `long`, `typedef` aliases); truncating `/` and `%` | GCC |
| `python` | indentation | `#` | Signed 64-bit integers with Python floor `//` and floor `%`, wide shifts (`<<`, `>>` including counts >= 64), chained comparisons, true `not` precedence | CPython |
| `rust` | braces (`{}`) | `//`, `/* */` | Explicit fixed-width integers (`i8`..`i64`, `u8`..`u64`, `bool`), immutable `let` vs `let mut`, legal `let` shadowing, lexical block scoping | `rustc` (for matching functions) |
| `go` | braces (`{}`) | `//`, `/* */` | Explicit Go integer types (`int`, `int32`, `uint64`, etc.), `var` and `:=`, `for` loops, lexical block scoping | `go` (for matching functions) |
| `zig` | braces (`{}`) | `//` | Explicit Zig integer types (`i32`, `u64`, etc.), `const`/`var`, `@intCast`, `and`/`or`, lexical block scoping | `zig` (for matching functions) |
| `js` | braces (`{}`) | `//`, `/* */` | IEEE-754 `binary64` (`f64`) `Number` arithmetic everywhere (including `2^53` rounding, fractional `/`, `Infinity`/`NaN`/`-0.0`), `ToInt32`/`ToUint32` + `count & 31` for bitwise/shifts, strict `===`/`!==` distinguishing `Boolean` vs `Number`, `const`/duplicate-`let` validation | Node.js |
| `cuda` | braces (`{}`) | `//`, `/* */` | `__device__` scalar integer functions + parsed-AST `__global__` elementwise vector kernels (`vecadd`, `vecadd_un`, `vecsub`, `vecmul`, `vecrev`, 5-param `axpy`) lowering to SM121 SASS / `--cubin` and SPIR-V | `nvcc` / CPU parity |
| `lean` | equational (`def`/`theorem`) | `--` | Bounded integer `def` functions and equational `theorem` declarations (`rfl`, `simp`, `omega`) lowered to zero-axiom Evidentia `OMEV02` `.evp` via `--emit-evp` | Evidentia `OMEV02` kernel |
| `csharp` | braces | `//` | Bounded C# subset | [C# and F# gate](../seed/uncol/test_uncol_fsharp_csharp.sh) |
| `fsharp` | indentation | `//` | Bounded F# subset | [C# and F# gate](../seed/uncol/test_uncol_fsharp_csharp.sh) |

Runtime-defined external modes can also be loaded via `--lang-spec <spec.tsv>` (22-column TSV, such as `examples/uncol/lua.lang.tsv` and `examples/uncol/swift.lang.tsv`).

### 12 Internal Omega, IR, and MLIR Modes

These 12 modes are native Omega compiler, IR, module, and dialect pipelines (not external programming language front ends):

`auto`, `om1`, `om2`, `omi`, `om-mod`, `oir`, `oxir`, `tile`, `om3`, `om4`, `lang-strand`, `mlir`.

### Unsupported Modes

Any unlisted mode name (for example `--mode c++` or `--mode cpp`) is rejected immediately at CLI parsing with exit status `2`, an explicit stderr diagnostic (`omc: unsupported --mode 'c++' ...`), zero bytes on stdout, and no file created or modified at `--out`.

---

## 2. Entry Points: Dialect Integer `main` vs. Standard Executables

UNCOL standalone executable builds use a uniform integer-returning `main` contract across the original 8 external modes. **This differs from standard Rust, Go, and Zig executable conventions:**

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
| `csharp` | braces | `//` | Bounded C# subset | [C# and F# gate](../seed/uncol/test_uncol_fsharp_csharp.sh) |
| `fsharp` | indentation | `//` | Bounded F# subset | [C# and F# gate](../seed/uncol/test_uncol_fsharp_csharp.sh) |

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

Short-circuit conditions skip checked arithmetic on an unused branch. For example, with a signed C `int` at its maximum, `x > 0 || x + 1 == 0` returns true without evaluating the addition. A required operand still follows its normal overflow rules. This applies to signed addition, subtraction, multiplication and negation, and to checked natural addition and multiplication in the Lean subset.

In the scalar C, Python, Rust, Go, Zig, JavaScript and Lean frontends, an identifier like `add` can name a function, parameter or local where the source language permits it. UNCOL gives it a distinct OM-2 name when necessary. A declared function takes precedence over a cast with the same spelling. Calling a scalar binding is rejected. Existing restrictions on unsafe operations still apply.

- **Original 8 external modes:** Scalar integer arithmetic (`+`, `-`, `*`, `/`, `%`, bitwise `&`, `|`, `^`, `~`, shifts), comparisons, boolean logic, `if`/`else` (and Python `elif`), `while` / `for` loops, nested lexical block scoping, local variable declarations, mutability checks, multi-function modules, direct recursion, forward calls (including C function prototypes), and mutual recursion.
- **C (`--mode c`):** Fixed-width integer types (`unsigned char`, `signed char`, `short`, `int`, `long`, `int8_t`..`uint64_t`), `typedef` integer aliases, explicit casts with modulo wraparound for unsigned narrow types (`unsigned char` modulo 256), C11 truncating signed `/` and `%`, `const` local immutability, function prototypes (`int g(int x);`).
  - Write octal integers with a leading zero (`077`). Hexadecimal (`0xff`) and the binary extension (`0b11`) are supported. C mode rejects underscores in numbers, `0o` prefixes and suffixes such as `u32`.
  - A `u` or `U` can precede or follow `l`, `L`, `ll` or `LL`. Both letters in `ll` or `LL` must have the same case. Decimal integers without `u` or `U` must fit the signed 64-bit range. Use `18446744073709551615ULL` or `0xffffffffffffffff` for the largest unsigned value.
- **Python (`--mode python`):** Signed integer arithmetic with true Python floor division (`//`) and floor modulo (`%`) satisfying `a == (a // b) * b + a % b` for `b != 0`, wide shifts (`<<`, `>>` including shift counts >= 64 and 128), chained comparisons (`a < b < c` evaluating each middle operand once with short-circuiting), true `not` precedence (lower than comparisons, higher than `and`/`or`), `range(...)` loops.
- **JavaScript (`--mode js`):** IEEE-754 `f64` `Number` arithmetic (fractional division, `Infinity`, `NaN`, `-0.0`, `2^53` rounding), ECMAScript `ToInt32`/`ToUint32` + `count & 31` for `<<`, `>>`, `>>>`, `|`, `&`, `^`, `~`, strict `===`/`!==` distinguishing `Boolean` vs `Number`, loose `==`/`!=` numeric coercion, `let`/`const` block scoping with compile-time rejection of `const` reassignment and same-scope duplicate declarations.
- **Rust (`--mode rust`):** `fn`/`pub fn`, `let` (immutable) vs `let mut` (mutable), legal `let` shadowing, explicit integer types and `as` casts, explicit `return`.
- **CUDA (`--mode cuda`):** `__device__` scalar helpers plus parsed-AST `__global__` kernels (`vecadd`, `vecadd_un`, `vecsub`, `vecmul`, `vecrev`, 5-param `axpy`) with signed/unsigned index bounds and ordered integer casts.
- **Lean 4 (`--mode lean`):** Pure integer `def` functions and equational `theorem` declarations (`rfl`, `simp`, `omega`) lowered to Evidentia `OMEV02` `.evp`.
  - A direct comparison of an `Int` or `Nat` power with literal zero can use the sign of the base. Zero can be on either side, with an explicit type or an integer minus sign. This also works through a previously defined function whose entire body raises its first parameter (`Int` or `Nat`) to its second (`Nat`) and returns the base type.
  - The compiler evaluates the base once and preserves the exponent. A negative base raised to an even power is positive, `0 ^ 0` is one, and natural subtraction in the exponent stops at zero. Thus `2 ^ 64 > 0` is true for natural numbers. An explicit `UInt64` power still wraps, so `(2 ^ 64 : UInt64) == 0` is also true.
  - `Int` literals must fit the signed 64-bit range, including `-9223372036854775808`. The frontend reports an out-of-range literal at its source line. `Nat` and `UInt64` can use the full unsigned 64-bit range.
  - `UInt32` and `UInt64` apply their width to bare integer operands before arithmetic. For example, `(-1 / 2 : UInt32)` gives `2147483647`. A shift uses the width of its left operand. Explicitly typed unsigned operands must have the same width.
  - In `x % n` with an unsigned machine integer `x` and a `Nat` divisor `n`, the result has the type of `x`. The divisor retains its full range. For example, `(5 : UInt32) % (4294967297 : Nat)` gives `5`. A zero divisor also returns the dividend. This rule applies only to remainder.
  - When a program needs the value of a `Nat` sum, product or power, the runtime traps if the value exceeds `18446744073709551615`. The same operations on `UInt64` wrap at 64 bits. A conversion from `Nat` to `Int` must fit before the host narrows the return value of `main` to an exit status.
  - Subtraction in a `Nat` binding, function argument or return value stops at zero. A function's declared return type applies to the returned expression. Its conditions and local bindings keep their own types.
  - With `n : Nat` and an `Int` result, `n - 3` can be negative. Writing `(n - 3 : Nat)` keeps the natural subtraction. A `Nat` stored or passed as an `Int` must fit in a signed 64-bit value. The compiler checks explicit literals and the runtime traps on an out-of-range conversion.
  - The subset accepts `-n` in a signed expression. To negate an explicitly annotated natural number, convert it first with `-((3 : Nat) : Int)`. Direct negation of `(3 : Nat)` and signed values assigned to a `Nat` are rejected.
  - A comparison of a `Nat` with an `Int` preserves both ranges. For example, every natural number exceeds `(-1 : Int)`, including `18446744073709551615`. Both operands are evaluated once. Division and remainder still reject a mix of typed `Int` and `Nat` operands.
  - `Int32` and `Int64` interpret a literal at the declared width before arithmetic. For example, `(2147483648 / 2 : Int32)` is negative and `(18446744073709551615 : Int64)` is `-1`. The parser accepts magnitudes through `18446744073709551615`. Bare integer expressions can take their signed width from an annotation, binding, parameter, return type or the other operand of a comparison.
  - Each multiplication in a fixed-width power wraps at the base width. For example, `(2 : Int32) ^ 31 < 0` and `(2 : Int64) ^ 64 == 0` both hold. A `Nat` exponent leaves the width unchanged. The existing `UInt64` base and `UInt64` exponent combination remains an extension of this frontend.
  - The base and exponent still need to fit their scalar types. Returning or storing a power, comparing its magnitude, or comparing it with a computed zero such as `1 - 1` uses bounded arithmetic. Binding `power 2 64` to an `Int` first traps on overflow. Compile-time rejection of out-of-range signed constant powers still applies.
  - Native proofs cover the power identities for [integers](../seed/uncol/proofs/int_power_sign.evp) and [natural numbers](../seed/uncol/proofs/nat_power_sign.evp), plus [mixed comparisons in both operand orders](../seed/uncol/proofs/nat_int_compare.evp). The [language tests](../seed/uncol/test_lean_semantics.sh) check the generated code, including evaluation order, type conversions and scalar overflow.

### Go integers and loop bindings

Go mode uses 64-bit `int` and `uint` for values and helper signatures. An untyped integer in a short declaration, an inferred variable or a loop initializer defaults to signed `int`. Explicit widths and unsigned operands keep their types. The compiler checks that constants fit when assigning variables, passing arguments and returning values. Use an explicit conversion between integer widths or signs. The standalone `func main() int` entry point still returns an `i32` status on WebAssembly.

A three-clause loop has a separate body scope. In `for i := 0; i < 3; i++ { i := i + 1 }` the initializer inside the braces reads the header variable. The post statement increments that header variable. Neither binding escapes the loop.

The left operand and its context determine the width of a runtime shift, including inside a larger expression. The count has its own type. With `n := 64`, `x := 1 << n` yields zero. The compiler rejects `x := 1 << 64` because the constant overflows the inferred `int`. Named constants and converted constant counts retain their compile-time values. Constant folding uses bounded integer storage. Division and remainder of constants require magnitudes that fit in 64 bits.

The [Go reference tests](../seed/uncol/test_rv64_go_gaps.sh) compare supported programs against Go when it is installed. The [compiler checks](../seed/uncol/test_omega_201.sh) use fixed expected results and verify that rejected input leaves existing output files untouched.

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

- **Scalar IR capacity.** The RV64 and WebAssembly backends accept up to 480 virtual registers, 512 blocks and 4096 instructions per function. The unified compiler can reuse a temporary for repeated integer addition, subtraction, multiplication and bitwise operations within one expression. It keeps operand order and stops the search at calls, assignments and block boundaries. A program that still needs too many registers fails with error 14.
- **UNCOL loop bounds:** In Omega 2.0.1, UNCOL emits `bound 9223372036854775807` (`INT64_MAX`) on finite `while` and `for` loops across native targets, `--target wasm`, and `--sem-id`, removing the v2.0.0 `1,000,000`-iteration implicit trap (`exit 104` / WASM `unreachable`). Classic explicit `ir\n` mode (`seed/omc/gate-ir.sh`) retains its strict `1,000,000` bound contract.
- **Native OM-2 runtime safety traps (always enabled, cannot be disabled):**
  - `101`: integer divide or remainder by zero
  - `102`: array or `view` out-of-bounds access
  - `103`: `argview(i)` missing argument or length `>= 1,048,576` bytes
  - `104`: explicit `bound` counter exhaustion
  - `107`: invalid shift width (count `>=` bitwidth or negative)
  - `109`: failed `requires` or `ensures` contract
- **Register pool limits:** OM-1 permits up to 16 live locals (`error 12` when exceeded). OM-2 spills cleanly beyond 16 locals, and Omega 2.0.1 fixes frameless leaf x86-64 `div`/`rem` and float-immediate paths so valid small functions no longer trigger `error 12`.
- **RV64 Linux limits**. The [source linker](../gpu/tile/OMGC.md#rv64-programs) uses a 32 KiB array arena. The [code emitter](../seed/rv64/rv64_lib.om) allows up to 262144 instruction words. Register, function, call and branch limits can stop a build earlier. The RV64 seed ladder remains `PARTIAL_LADDER` (R0 through R2, `NO_OM4_RV64`, `NO_OMC_RV64_SELF_HOST`).
- **Compiler binary budget:** Each standalone host compiler binary must remain `< 16 MiB` (`16,777,216` bytes).

---

## 5. Compiler targets and verification scope

Omega 2.1.0 recognizes 19 target names. Target selection is separate from execution on a physical device.

| # | Target Name (Aliases) | Output Artifact | Tested Input Modes | Verification Level (Generation vs. Execution) |
| --- | --- | --- | --- | --- |
| 1 | `a64linux` | Linux AArch64 static ELF64 | OM-1/OM-2/OMi, the original 8 UNCOL modes, `--lang-spec`, [built-in apps](#built-in-applications) | Native Linux AArch64 compiler and selected host selftests on DGX Spark. Device execution requires a separate check. |
| 2 | `x86linux` | Linux x86-64 / WSL 2 static ELF64 | OM-1/OM-2/OMi, the original 8 UNCOL modes, `--lang-spec`, [built-in apps](#built-in-applications) | Native x86-64 in historical GitLab CI. The source candidate uses `qemu-x86_64` on Spark. Native x86-64 **Unverified** for this candidate (`NOT_RUN`). |
| 3 | `a64macos` | Apple Silicon arm64 Mach-O (`LC_CODE_SIGNATURE`) | OM-1/OM-2/OMi, portable UNCOL and [built-in apps](#built-in-applications) | Native Apple Silicon qualification is pending. Check signatures with `codesign --verify --strict` and run the 18 checks in [gate-macos-lib.sh](../seed/omc/gate-macos-lib.sh). |
| 4 | `a64efi` | AArch64 PE32+ UEFI Application | OM-2 EFI programs (`aienux/` UEFI probes) | **Generation + PE32+ header audit** (`HOST_VERIFIED`) + optional QEMU (`EMULATOR_VERIFIED`); **physical silicon UEFI boot `NOT_RUN`** |
| 5 | `x86efi` | x86-64 PE32+ UEFI Application | OM-2 EFI programs (`m2_efi_seed_check.om`) | **Generation + PE32+ header audit** (`HOST_VERIFIED`) + optional OVMF (`EMULATOR_VERIFIED`); **physical x86 UEFI boot `NOT_RUN`** |
| 6 | `wasm` | WebAssembly binary (`.wasm`) | OM-2/IR + the original 8 UNCOL modes (including recursion, wide loops, and JS `f64` via OSC IR v7) | **Generation + `WebAssembly.validate` + execution verified** via Node.js on Linux |
| 7 | `stablehlo` | StableHLO / MLIR text | Acyclic OM-2/OIR/UNCOL integer & v7 float modules (recursion refused fail-closed) | **Generation + syntax/round-trip audit** (`HOST_VERIFIED`); external XLA hardware execution `NOT_RUN` |
| 8 | `nki` | AWS Neuron Kernel Interface IR | Acyclic v1 integer OM-2/OIR modules (recursion and v7 float refused fail-closed) | **Generation audit only** (`HOST_VERIFIED`); Trainium/Inferentia silicon execution `NOT_RUN` |
| 9 | `rv64` | RISC-V 64-bit Linux ELF | [Scalar source](../seed/rv64/README.md#compiling-rv64-linux-programs) with recursion and fixed arrays. Public OSC1IR accepts v1 integers and a scalar v7 floating-point subset. Floating operations require F/D. | `rv64-sim` and `qemu-riscv64` execution (`EMULATOR_VERIFIED`, `SIMULATOR_VERIFIED`). Physical RV64 silicon `NOT_RUN`. |
| 10 | `sm121` | NVIDIA Blackwell GB10 128-bit SASS / `--cubin` | Tile kernels, `--op`, CUDA `__global__` (`.cu`) | **Generation + `--disasm sm121` + `--inspect-cubin`** (`HOST_VERIFIED`); **live GB10 execution** ONLY when `--gb10` hardware gate is explicitly run |
| 11 | `sm103` | NVIDIA Blackwell Ultra B300 SASS | Tile / `--op` kernels | **Generation audit only** (`HOST_VERIFIED`); physical B300 silicon `NOT_RUN` (`BLOCKED_HARDWARE`) |
| 12 | `sm90` | NVIDIA Hopper SASS | Tile kernels | **Generation audit only** in 2.0.3 (`HOST_VERIFIED`); live H100/H200 rerun `NOT_RUN` in 2.0.3 |
| 13 | `intel-xe` (`xe`) | Intel Xe2/Xe3 GPU binary | Tile / Intel Xe kernels | **Generation audit only** (`HOST_VERIFIED`); physical Intel Xe silicon `NOT_RUN` (`BLOCKED_HARDWARE`) |
| 14 | `spirv` (`spv`) | Khronos SPIR-V binary | Acyclic v1 integer modules, CUDA `__global__`, Tile kernels (recursion and v7 float refused fail-closed) | **Generation + `spirv-val` structural validation** (`HOST_VERIFIED`); physical Vulkan/OpenCL GPU execution `NOT_RUN` |
| 15 | `wgsl` | WebGPU Shading Language text | Tile / portable compute kernels | **Generation audit only** (`HOST_VERIFIED`); browser/GPU WebGPU execution `NOT_RUN` |
| 16 | `gfx942` (`amd-gfx942`) | AMD CDNA3 ISA | Tile / AMD KFD kernels | **Generation audit only** in 2.0.3 (`HOST_VERIFIED`); physical MI300X/MI325X silicon `NOT_RUN` (`BLOCKED_HARDWARE`) |
| 17 | `tile-a64` | AArch64 CPU Tile lowering | Tile kernels | **Generation + host audit** (`HOST_VERIFIED`) |
| 18 | `gfx1201` (`amd-gfx1201`) | AMD RDNA 4 Wave32 HSACO v5 | ISA table, built-in `--op` or mixed kernel | Code generation only. Host code generation and replay. Physical R9700 **Unverified** (`NOT_RUN`) |
| 19 | `cil` | Common Intermediate Language | Supported UNCOL subsets | [CIL and CLR checks](../seed/uncol/test_uncol_fsharp_csharp.sh) |
| 20 | `x86win` (`windows`) | Windows x86-64 PE32+ console program (`.exe`) | OM-1/OM-2, `--mode` c, python and rust samples, the compiler itself | **Generation + image audit + execution under Wine** (`EMULATOR_VERIFIED`, `tests/x86win/run.sh`); **Windows itself `NOT_RUN`** |

For the Radeon AI PRO R9700, see the [native gfx1201 compiler and device checks](../gpu/amd/gfx1201/README.md) and the [GPU roadmap](GPU-ROADMAP.md). Physical R9700 execution is **NOT_RUN**. The Linux `amd-rdna selftest` checks host behavior only.

### Built-in applications

Run `omc --build-app list` to see the catalogue in your compiler. Pass `--target` explicitly, including on a Mac. For example, `omc --build-app gpu-prof --target a64macos --out gpu-prof` produces a Mach-O executable. An omitted target can produce a Linux ELF file on the same host.

Omega 2.1.0 embeds 95 applications. The [M8 application matrix](../seed/omc/gate-uni-m8.sh) lists the expected result for every app on each host. The gate checks both successful builds and explicit refusals from an empty directory.

The candidate's `gpu-dagsim eval FILE` runs the offline Omega scheduler. Use `--asof YYYY-MM-DD` to replay a calibration on a specific date. Otherwise the resolver uses the host clock. A refused schedule exits 1 and omits timing estimates. Invalid arguments or input files exit 2.

[The M8 gate](../seed/omc/gate-uni-m8.sh) checks the exact catalogue, executable formats and refusal diagnostics from an empty directory. It checks that a refused build preserves any existing output and leaves a missing output absent. Run it on Linux AArch64 and Apple Silicon to exercise each host's native tests.

---

## 6. Measured Binary Sizes Per Build and Architecture

Sizes depend on the target architecture and the exact build inputs. Both distributions now use MIT for their first-party code. The rows below retain each historical build’s original license. See the [current compiler measurements](../si/release/CURRENT.tsv) for this checkout.

| Release & Distribution | `a64linux` (`omc`) | `a64macos` (`omc-macos`) | `x86linux` (`omc-x86_64`) |
| --- | ---: | ---: | ---: |
| `omega-mv` v2.0.0 (`0ed6a73bcb7e`, SRCL-1.3) | `7,285,292` B (`6.95 MiB`) | `7,480,096` B (`7.13 MiB`) | `8,507,035` B (`8.11 MiB`) |
| `omega-compiler` v2.0.0 (standalone MIT, GitHub Release) | Per-release `SHA256SUMS.txt` | Per-release `SHA256SUMS.txt` | `8,505,195` B (`8.11 MiB`, SHA-256 `6ed2a2d2fc1ee9aa...`) |
| `omega-mv` v2.0.2 (`cd4e8a353478`, SRCL-1.3) | `7,426,724` B (`7.08 MiB`) | `7,628,704` B (`7.28 MiB`) | `8,694,339` B (`8.29 MiB`) |
| `omega-mv` v2.0.3 (`120c1ba22011`, SRCL-1.3) | `7,507,932` B (`7.16 MiB`) | `7,711,264` B (`7.35 MiB`) | `8,793,403` B (`8.39 MiB`) |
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
   - Native **Windows `.exe`** programs and `omc.exe` (`--target x86win`, [X86-WIN.md](X86-WIN.md)): `EMULATOR_VERIFIED` under Wine, `NOT_RUN` on Windows itself, which can also run `omc-x86_64` under WSL 2.
   - Unrun live GPU or LLM performance benchmarks are never inferred from host-only or emulator passes; any GPU claim requires a commit-pinned receipt from an explicit hardware run.
