<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Chapter 3: The Omega Language (Omegese, OM-1, OM-2, and OM-3)

**Normative references:** [`docs/one_layer/OMEGESE.md`](../one_layer/OMEGESE.md) (OM-1 & core language), [`spec/omegese-om2.md`](../../spec/omegese-om2.md) & [`spec/omegese-om2-errata.md`](../../spec/omegese-om2-errata.md) (frozen OM-2 profile), [`spec/omegese-om3.md`](../../spec/omegese-om3.md) (OM-3 draft & Strand 5 Aegis linear silicon profile).

---

## 3.1 Design Philosophy: Why `.om` Looks the Way It Does

Omega source files (`.om`, also called **Omegese**) look unfamiliar at first glance if you are used to C or Python: there are no semicolons, no commas, no curly braces, no operator-precedence tables, and no pointers. Every syntactic choice is deliberate:

1. **Prefix expressions (zero precedence ambiguity):** Every operator takes a fixed number of operands (`add a b`, `eq rem n 2 0`). Expressions nest naturally without parentheses: `add mul r r 4` always means `(r * r) + 4`. Optional grouping parentheses `( <value> )` are allowed for human readability, but they never change semantics.
2. **One statement per line, whitespace-delimited:** No indentation sensitivity, no semicolons, no commas. Every construct closes with `end`.
3. **Optimized for verified programs per unit of compute:** Originally designed so both humans and AI writers spend zero effort on punctuation, register numbering, or implicit coercion puzzles. Under typical subword tokenizers, keywords like `uint`, `add`, `ret`, `while`, and `end` are single tokens.
4. **Strict, bottom-up typing with zero implicit conversions:** Mixing `int` and `ulong` in an expression is a compile-time error (`error 7`). Every conversion is explicit (`ulong x`).
5. **No undefined behavior anywhere in the specification:** Signed arithmetic traps on overflow; unsigned arithmetic wraps modulo $2^w$; division by zero traps; out-of-bounds array access traps; loops carry explicit or default iteration bounds.

---

## 3.2 Lexical Rules & Program Structure

A `.om` unit is a sequence of top-level declarations, one per line:
- **Profile / target directives** (optional, at the top before code, after any blank lines or `note` comments):
  - `om2`, `om2 diag`, or `om2 fmt`: opts into the **OM-2** profile.
  - `om3`: opts into the **OM-3** Zero-Pointer Linear Silicon Capability profile (verified by Strand 5 Aegis).
  - `ir`: emits OSC binary IR v1 (scalar subset) instead of machine code.
  - `target <name>`: selects a non-default target (`a64macos`, `a64efi`, `x86linux`, `x86efi`).
- **Comments:** `note ...` comments out the rest of the line.
- **Constants, globals, texts, structs, layouts, abstracts, and functions:**
  - `const <name> <type> <value>`: compile-time constant.
  - `global <name> <type> <count>`: fixed-size zero-initialized global array.
  - `global <name> <type> *`: dynamically growable run-time pool (Chapter 5).
  - `text <name> "..."`: read-only length-delimited byte array.
  - `struct <name> ... end`: 8-byte-cell composite record.
  - `layout <name> <size> ... end` (OM-2): exact byte-offset and endianness wire/hardware layout.
  - `abstract <name> <rep>` + `holds <name> <rule>` (OM-2): sealed nominal type with constructor discipline.
  - `fn <name> (<param> <type>)* to <type> | void ... end`: function definition.
  - `export fn <name> ...` (OM-2): exported entry point for function-mode/bridge units.

### Program Mode vs. Function Mode

- **Program mode:** A unit containing `fn main to int` compiles to a standalone executable. `main`'s return value (mod 256) is the process exit status; a runtime trap exits with `100 + trap_code`.
- **Function mode:** A unit without `fn main` compiles to bare machine code (or an `OMOBJ001` object) intended to be called through `omega-bridge` or `bridge/shlib/`.

---

## 3.3 Type System

### Built-in Scalar Types

| Omega Name | IR Alias | Width | Semantics |
| --- | --- | ---: | --- |
| `bool` | `bool` | 1 B | `true` / `false`; never implicitly converts to or from integers (use comparisons). |
| `uchar` | `u8` | 1 B | Unsigned 8-bit integer; wraps modulo $2^8$. |
| `ushort` | `u16` | 2 B | Unsigned 16-bit integer; wraps modulo $2^{16}$. |
| `uint` | `u32` | 4 B | Unsigned 32-bit integer; wraps modulo $2^{32}$. |
| `ulong` | `u64` | 8 B | Unsigned 64-bit integer; wraps modulo $2^{64}$. |
| `byte` | `i8` | 1 B | Signed 8-bit integer; traps (`trap 2`) on overflow. |
| `short` | `i16` | 2 B | Signed 16-bit integer; traps (`trap 2`) on overflow. |
| `int` | `i32` | 4 B | Signed 32-bit integer; traps (`trap 2`) on overflow. |
| `long` | `i64` | 8 B | Signed 64-bit integer; traps (`trap 2`) on overflow. |
| `f32` | `f32` | 4 B | IEEE-754 binary32 (exact decimal literal conversion via multi-limb rational rounding). |
| `f64` | `f64` | 8 B | IEEE-754 binary64 (exact decimal literal conversion; no FMA surprises). |
| `void` | `void` | - | Return type only (function returns no value). |

### Composite & Array Types

- **Local arrays:** `arr = new <type> <len> <init>` allocates a stack-bound array of `len` elements initialized to `init`. Every array knows its length (`len arr`).
- **Array parameters:** Passed with explicit access mode:
  - `view <type> <len>` (or `view <type> *` in OM-2): read-only borrow; writes are refused at compile time (`error 20`).
  - `edit <type> <len>` (or `edit <type> *` in OM-2): exclusive mutable borrow.
  - `edit <type> <len> fresh` (OM-2): caller-owned uninitialized scratch buffer; reading any element before definite assignment is a compile-time error (`error 27`).
  - `out <type> <len>` (OM-2): output buffer for bridge/export ABI.
- **Structs:** `struct <name>` defines fields stored in 8-byte cells (`sizeof`, `offsetof` are compile-time `ulong` constants). Structs live on the stack and are reclaimed automatically on return.

### Type Inference Rules

1. Variables do not require type annotations: `x = add a 1` infers `x`'s type from `add a 1`.
2. A bare integer literal (`1`, `0x10`) takes the type of its sibling operand or target context (`ret 0`, `x = 5` for an existing `x`).
3. Two bare numbers in one operation (`add 1 2`) or a bare number with no contextual type (`x = 5` for a new `x`) are refused as **ambiguous** (`error 11`). Write `uint 5` to fix the type.
4. Once bound, a variable's type cannot change; reassigning a different type is `error 7`.

---

## 3.4 Statements, Expressions, and Control Flow

### Statements

| Statement | Meaning |
| --- | --- |
| `<name> = <expr>` (or `<name> <expr>`) | Bind a new variable or update an existing variable of the same type. |
| `if <bool-expr> ... [else ...] end` | Structured conditional. Names first written inside a branch die at `end` (definite assignment by construction). |
| `while <bool-expr> [bound N] ... end` | Bounded loop. Default bound is `1,000,000` iterations; exceeding `N` traps (`trap 4`). |
| `for <var> <type> <count> [bound N] ... end` | Counted loop (`0 .. count-1`). Constant counts need no guard; dynamic counts default to bound `1,000,000`. |
| `break` / `continue` | Exit or jump to the latch of the innermost loop. Outside a loop: `error 9`. Code after `break`/`continue`/`ret`/`trap`/`exit` in the same block: `error 17`. |
| `put <arr> <idx> <val>` / `put <s> <field> <val>` | Bounds-checked array store or struct/layout field write. |
| `ret [<expr>]` | Return from function. Falling off the end of a non-`void` function is `error 18`. |
| `trap <1..14>` | Deterministic runtime abort with trap code `1..14` (exits `100 + code` in program mode). |
| `<fn-name> <args...>` | Call a `void` function. |

### Prefix Operators

| Category | Operators | Notes |
| --- | --- | --- |
| Arithmetic | `add`, `sub`, `mul`, `div`, `rem`, `neg` | Signed overflow traps (`trap 2`); div/rem by zero traps (`trap 1`). |
| Bitwise & shifts | `and`, `or`, `xor`, `not`, `shl`, `shr`, `rotr` (OM-2), `rotl` (OM-2) | Shift amount $\ge$ bit width traps (`trap 6`). `and`/`or` on `bool` evaluate both sides (no short-circuit). |
| Comparisons | `eq`, `ne`, `lt`, `le`, `gt`, `ge` | Return `bool`. IEEE-754 semantics for `f32`/`f64` (including `NaN`). |
| Floating-point | `fsqrt`, `fabs`, `fmin`, `fmax`, `bitcast` | `fmin`/`fmax` use IEEE `minNum`/`maxNum` with `-0.0` ordering. |
| Conversions | `<type> <expr>` | Explicit narrowing/widening; out-of-range integer cast traps (`trap 5`); float-to-int saturates. |
| Memory & layout | `get`, `len`, `new`, `part` (OM-2), `sizeof`, `offsetof` | `part A o k` slices without forming wrapping `o + k`. |

### Definite Assignment & Hygiene Rules

- Every variable written in a scope **must be read** before that scope ends (parameters and loop counters excepted). This catches typos like `rte a` (which would otherwise silently create a new variable `rte`).
- No variable may shadow an outer visible name.
- No aliasing: passing the same array twice to a single call, or passing a `global` array as an argument, is refused (`error 19`).

---

## 3.5 Worked Example (OM-1)

Here is Euclid's greatest common divisor (`gcd`) and a `main` entry point:

```text
note Greatest common divisor in OM-1
fn gcd a uint b uint to uint
while ne b 0 bound 100
t = rem a b
a = b
b = t
end
ret a
end

fn main to int
g = gcd uint 1071 uint 462
ret int g
end
```

Compile and run on AArch64 Linux:

```sh
seed/out/omc < gcd.om > gcd && chmod +x gcd && ./gcd; echo $?
# Prints: 21
```

---

## 3.6 The Four Language Profiles: OM-1 → OM-2 → OM-3 → OM-4

Omega evolves through **strictly additive, opt-in profiles**. Every valid OM-1 program retains its exact meaning and error codes forever.

| Profile | Opt-In Line | Status | What It Adds |
| --- | --- | --- | --- |
| **OM-1** | *(default)* | Frozen / Production | Core language, 9 integer types, `f32`/`f64`, fixed arrays, `struct`, `global` fixed & run-time pools, host words, OSC IR v1 scalar mode. |
| **OM-2** | `om2` (or `om2 diag`, `om2 fmt`) | Frozen / Production (`seed/out/omc`) | Unsized slices (`view T *`, `edit T *`), overflow-safe `part A o k`, `layout` (exact byte offsets & endianness), `abstract`/`holds`/`seal` (constructor discipline with provable check erasure), `fresh` definite-write tracking, `unroll` & `inline` (bounded expansion), `rotr`/`rotl`, `export fn`, structured `om2 diag` records. |
| **OM-3** | `om3` | Strand 5 Aegis (`seed/helix/strand5_aegis/om3_aegis.om`) & Rung-6 unified `omc` | **Zero-Pointer Linear Silicon Capabilities:** static compile-time enforcement of `NO_RAW_PTR` (27 banned words), `DISJOINT_DOMAINS` (physical + GPU VA disjointness), mandatory 4-step hardware DMA fence (`@unmap -> @tlbinval -> @fence_drain -> @vma_revoke -> @reclaim`), static bounds erasure (`@access`), and CFG linear-typestate soundness (historical Lean 4 replay `Om3MemorySafety.lean`; new proofs use Evidentia `OMEV02`) lowered with zero runtime overhead to `om2`. |
| **OM-4** | `om4` (`spec/omegese-om4.md`) | Rung-6 unified `omc` M3 (`docs/evidence/om4-m5..m9/`) | **Capability-Bound Artifacts & Evidence Records:** structured typed `Evidence` objects bound to 32-byte `proof_sha256` (`OMEV01`/`OMEV02`/historical Lean), `OM-4` frontend library (`seed/ng/om4_lib.om`), and verification receipts (`docs/evidence/omc-uni-m3-20261218/`). |

### Worked Example (OM-2: `layout`, `abstract`/`seal`, `unroll`)

```text
om2
layout packet_hdr 8
field magic uint at 0 big
field flags uint at 4 little
end

abstract v32 ulong
holds v32 dup32
fn v32mk x uint to v32
ret seal v32 or shl ulong x 32 ulong x
end

fn checksum buf view uint * to uint
acc = uint 0
for i uint uint len buf
acc = xor acc rotr get buf i 7
end
ret acc
end
```

With `om2 diag`, `omc` emits machine-readable records showing every runtime trap site (`omc-site`) and every constructor invariant check that was proved erasable from the exact constructor body (`omc-check 1 erased line=... rule=dup32`).

---

## Omega 1.6 Extensions: `short` Blocks and `argview(i)`

- **Opt-in `short` blocks (`seed/ng/infix/infix_front.om`):** `short { ... }` and dense `short s, t[257] { ... }` lower to checked Pure Omega with zero unsafe escapes, zero FFI, and standalone Pure Omega. Supports word operators (`and`, `or`, `to`, `in`, `min`, `max`, `abs`), compound `min=`/`max=`, direct slice iteration (`for x in s`, `for i, x in s`), checked reductions (`sum`, `count`, `max`, `all`, `any`), and dense `#s` length.
- **Zero-copy `argview(i)` builtin:** Returns a bounds-checked read-only view of `argv[i]` on `x86linux`, `a64linux`, and `a64macos` without copying (max `1,048,575` non-NUL bytes; traps exit `103` when missing or `>= 1,048,576` B). Refused cleanly on `edit` (error `20`) and EFI targets (error `25`).

---

## Omega 2.0 Extensions: Symmetric UNCOL Front Ends & Single-File GPU `driver` Directives

- **20 built-in front ends + runtime `--lang-spec <spec.tsv>` (`seed/uncol/uncol_front.om`):** `omc --mode <c|python|rust|go|zig|js|cuda|lean|om1|om2|omi|om-mod|oir|oxir|tile|om3|om4|lang-strand|mlir|auto>` and `--lang-spec <tsv>` (`--print-langs`) lower external languages (including C, Python, Rust, Go, Zig, JavaScript, CUDA, Lean 4, Lua, and Swift) into byte-identical canonical `OSC1IR` and SHA-256 `SEMANTIC_ID`, lower parsed-AST CUDA `__global__` kernels with ordered integer-cast and C11 mixed-width guard fidelity into SM121 cubin/SASS, WGSL, SPIR-V, and trap-free modulo integer WASM, and emit zero-axiom Evidentia `.evp` proofs from Lean 4 `theorem` declarations (`sorry`/`axiom`/`native_decide` refused `rc=61`).
- **Single-file GPU `driver` directives:** Source files may declare `driver spark` (`spark-nvrm`, `spark-blas`, `spark-dnn`, `spark-math`, `spark-all`), `driver amd-kfd`, or `driver intel-xe` alongside `kernel <name> target <sm121|...> chip <id> ... end` to splice verified userspace GPU runtimes and statically hazard-checked machine code directly into one standalone native binary (see [`docs/SPARK-GPU-DRIVER.md`](../SPARK-GPU-DRIVER.md)).
