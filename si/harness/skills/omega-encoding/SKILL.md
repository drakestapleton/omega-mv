---
name: omega-encoding
description: "Write, review, and explain seeded Omega (.om) syntax, types, traps, bounds, host I/O, wire layouts, and compiler errors, always resolving the latest live compiler PIN from omega-mv main."
---

# Omega encoding: writing `.om` that the seeded compiler actually accepts

Use this before writing, reviewing or explaining any `.om` program, before claiming what Omega can or
cannot express, and before encoding bytes, integers or host I/O in Omega.

## 0. Check the latest live PIN first (version-independent harness)

Never treat a static `omega-harness/PIN` or `data/reference.tsv` snapshot as the live compiler authority. Always resolve the latest live PIN directly from canonical `omega-mv` `main`:

```sh
git --git-dir="$HOME/git/omega-mv.git" show main:si/release/CURRENT.tsv
git --git-dir="$HOME/git/omega-mv.git" show main:seed/out/omc.sha256
```

(On hosts without local `~/git/omega-mv.git`, read `si/release/CURRENT.tsv` and `seed/out/omc.sha256` from a fresh `main` clone of `https://interplane.io/projects/omega-mv/repo.git`.)

Verify that your active `omc` binary (`seed/out/omc` or `~/.local/bin/omc`) and `omega` MCP `compiler_sha256` match the live `CURRENT.tsv` digest (`omc_a64_sha256`, `omc_macos_sha256`, or `omc_x86_sha256`). If the installed MCP server or `~/.local/bin/omc` lags behind `CURRENT.tsv`, do not hold your work on a stale harness `PIN`: invoke the verified canonical `seed/out/omc` directly, read live syntax additions from canonical `omega-mv` `main` (`docs/one_layer/OMEGESE.md`, `si/harness/prompts/OMEGA-SYSTEM-PROMPT.md`, `docs/releases/<release_tag>.md`, `seed/omc/omc.om`), and report the MCP/CLI lag once. Keep full live identities in the receipt.

For historical pins, x86/a64efi bringup notes, historical reruns, and `qty`/`check`/`next` notes, see [references/pin-history.md](references/pin-history.md).

## 1. Which language is which

| Thing | Where | Status |
|---|---|---|
| **Omegese**, the `.om` language | `docs/one_layer/OMEGESE.md`, sections 1-11 on main | current |
| Profile **OM-2** (opt-in per unit) | contract `spec/omegese-om2.md` plus errata E1..E18 (normative, on main since #801); implemented subset in OMEGESE section 9.13 | current, merged; host evidence only |
| WebAssembly MVP backend `seed/wasm/irwasm.om` | OMEGESE sections 11.1-11.2; scalar OSC IR v1, plus IR v7 (regions, f32/f64, RLOAD/RSTORE/BITCAST/RINIT) since #818 reached main in train r4 `f9a9a40b` (2026-11-01). omc IR mode still writes only v1; v7 test units come from `seed/wasm/v7/writer.js`. `seed/equiv/irequiv.om` keeps the v1 reader, and `seed/equiv/gate-irequiv.sh` checks irwasm's reader against it plus the edits recorded in `seed/equiv/irwasm-v7.sed` (omega-mv #1039) | merged; neither gate in any manifest (#790) |
| Executable contracts (`requires`, `ensures`, `invariant`, `result`) | OMEGESE section 12; section 11a here | merged in #768, including #807; host-exercised |
| The seeded compiler `omc`, written in `.om` | `seed/omc/omc.om`, built `seed0 -> hex1 -> asm2 -> om4 -> omc` by `sh seed/omega-from-seed.sh` | on `main` since PR #696 ([README.md#L27](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/README.md#L27)) |
| Keyword table, the authority for reserved words | `fn kw` in `seed/omc/omc.om` ([#L375](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/seed/omc/omc.om#L375) at `55f9b0af`, [#L765](https://github.com/aien-dev/omega-mv/blob/e5b32567a7aff3ce594e3254a622a846a6cd190b/seed/omc/omc.om#L765) at `e5b32567`, [#L818](https://github.com/aien-dev/omega-mv/blob/91c83438daec0bdb88bf5c077cae10f3d15d365d/seed/omc/omc.om#L818) and `fn kw2` [#L1328](https://github.com/aien-dev/omega-mv/blob/91c83438daec0bdb88bf5c077cae10f3d15d365d/seed/omc/omc.om#L1328) at `91c83438`); same list in `seed/omc/genkw.awk` ([#L16](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/seed/omc/genkw.awk#L16) at `55f9b0af`; [#L16-L18](https://github.com/aien-dev/omega-mv/blob/e5b32567a7aff3ce594e3254a622a846a6cd190b/seed/omc/genkw.awk#L16-L18) at `e5b32567`, which adds `flock` 197 and a second list for `peercred`, `pollfds`, `sendmsg`; [#L17-L20](https://github.com/aien-dev/omega-mv/blob/91c83438daec0bdb88bf5c077cae10f3d15d365d/seed/omc/genkw.awk#L17-L20) at `91c83438`, whose second list adds `qty`, `cpufence`, `cpurelax`), parity checked by `seed/omc/gate18.sh` | gated |
| C translator `tools/omegese/omegese.c` and `omegese next` | OMEGESE sections 1-8 | legacy referee and token-mask tool, not the compiler |
| `spec/omega-language-v0.md` (`let x: u8 = ...`, `fn f(x: T) -> T { }`, `//` comments) | Visor console line language, lowered by C in `src/language/` ([#L1-L13](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/spec/omega-language-v0.md#L1-L13)) | history; never write `.om` in that syntax |
| C under `src/`, including `src/compiler/` | `main` | unfinished migration ([README.md#L50](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/README.md#L50)) |

OMEGESE sections 2-6 describe the C translator's rules; sections 9-12 describe `omc` at
`91b3c932`. Where they
disagree, `omc` is what compiles your program:

- Calls: the C path allows calls to earlier functions only. `omc` reads every signature first, so a
  call may name any function in the unit; recursion is allowed in program mode and refused (error 9)
  in function mode ([OMEGESE#L409-L417](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L409-L417)). IR mode
  (a leading `ir` line) again allows earlier functions only ([#L755-L763](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L755-L763)).
- **IR-mode `TYPE value` casts** (merged on omega-mv main as [omega-mv#967](https://github.com/aien-dev/omega-mv/pull/967),
  squash commit `96ea448add639f8448a4787ef36a2ade06a1a244`, 2026-10-31; harness issue #141). In IR mode a
  cast reads its operand at the operand's own type, so it converts an operand of any scalar type; a bare
  number is range-checked against the cast's type (error 8); bool to or from a number is refused (error 9),
  a bool comes only from a comparison. Pinned by `seed/omc/gate-ir.sh`. Observed (host only) with omc
  sha256 `e4d84bc3ff5c91b83ce9a156d262eb28c9563e43374537293129898da093b7a6` built from seed at omega-mv
  main `d39450a23b5936a0aafd35cc23ca70e5468fd4c0`: `ret ulong sub c 48` and `ret long sub c -128`
  compile; `ret uchar 256` and `ret ulong sub c 300` (c uchar) are error 8; `ret bool c` and
  `ret ulong eq a b` are error 9. An earlier pin of this skill (omega-mv `91c83438`, omc `2aec185d…`)
  predates #967: it gives error 7 for the two widening casts and for `ret ulong eq a b`, and compiles
  `ret bool c`. The pins `9920aab1` and `d3d1b1bc` include #967 (since `3a163bc5`): observed 2026-10-31, the
  IR unit `fn dig c uchar to ulong` / `ret ulong sub c 48` compiles with omc `24caacf4…` (124 bytes of
  IR) and is `omc: line 3: error 7` with `2aec185d…`; with omc `be8c5130…` the `ir` unit
  `ir` / `fn dig c uchar to ulong` / `ret ulong sub c 48` / `end` compiles with exit 0 to output
  byte-identical to `24caacf4…`'s (sha256 `40b76639…6cba`).
- `new` lengths: C path 1..64 ([#L85](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L85)); `omc` 1..16777216
  per array and at most 4 MiB of local arrays per function ([#L460-L463](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L460-L463), gate12; "per function" observed
  2026-11-04 with omc `be8c5130…` and `2c824805…`: `examples/local_arrays_per_fn.om` and
  `mistake_local_arrays.om`).
- Unread names: the C path refuses a name that is written and never read ([#L37-L38](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L37-L38)).
  `omc` fixtures contain unread results (`w = write ...` in `seed/rung4/tests/bytecopy.om`). Do not
  rely on either behaviour; check every result you write.

Language rule: `.om` is the only forward first-party implementation language. C, Rust and shell that
remain are unfinished migration, not exemptions ([README.md#L50](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/README.md#L50)).
- **Tokenization is not a language rule:** Language design optimizes for verified programs produced
  per unit of inference cost (measured on held-out tasks by first-attempt correctness, successful
  compilation, verified behavior, latency, and total compute cost). Fitting words into single tokens
  under particular tokenizers (e.g. Qwen3) is an empirical measurement and cost consideration, not a
  binding rule of Omega or Omegese. The compiler-guided interface remains portable across models and
  tokenizers.

## 1a. Compile and run (Linux AArch64 host only)

```sh
OMC=omega-src/seed/out/omc                 # after checking its sha256 against section 0
"$OMC" < prog.om > prog 2> prog.err
compile_rc=$?
printf 'compile rc=%s\n' "$compile_rc"
cat prog.err
if [ "$compile_rc" -eq 0 ]; then
    chmod +x prog
    ./prog
    run_rc=$?
    printf 'run rc=%s\n' "$run_rc"
fi
```

Only compile status 0 permits running the new output. Check the runtime status
separately: a program may intentionally return nonzero (modulo 256), and a trap
has its own status. Empty compiler stderr alone is not a successful compile.
To rebuild the compiler from the seed instead, run `sh seed/omega-from-seed.sh` from the root of a
disposable clone (prints `PASS ...` lines and `RC=0`). It writes `build/seed/`, rewrites the tracked
`seed/rung4/om4.s` size word and `seed/rung4/om4.bin` (`seed/rung4/mk4.sh`), and rewrites
`seed/out/omc` and `seed/out/omc.sha256` with whatever fixpoint it reached, so check `git status`
and compare the new hash with the pin yourself ([omega-from-seed.sh#L52-L60](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/seed/omega-from-seed.sh#L52-L60)).
Full host qualification is `sh seed/host/check.sh` (author-verified on 2026-10-23 per
`seed/host/README.md`); a host pass is never hardware qualification.

## 2. Program shape

```
note any text to the end of the line
const LIMIT ulong 64
global buf uchar 4096
text msg "hello\n"
struct Pair a uint b long end
fn helper x ulong y ulong to ulong
ret add x y
end
fn main to int
ret 0
end
```

- One statement per line; words separated by spaces or tabs; no commas, semicolons, braces or
  indentation. `note` is the only comment form; the rest of its line is not read
  ([omc.om#L4873](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/seed/omc/omc.om#L4873)).
- `fn NAME (PARAM TYPE)* to TYPE|void` ... `end`. `main` takes no parameters.
  OM-2 program mode accepts eight parameter slots. OM-1 and function mode accept six.
  An unsized view or edit takes two slots. A scalar or sized array takes one.
  [Seven and eight slots](../../examples/om2_param_slots.om) run in OM-2 program mode.
  [Nine slots](../../examples/mistake_om2_param_slots.om) fail with error 9.
  `part B OFF LEN` (OM-2) is an argument form only:
  binding it to a local (`r = part b 0 4`) is error 9; pass `part` directly in the call (exit 4 for a
  4-byte part). In an OM-1 unit the same call is `error 3` (unknown name). First probed on omc `2c82480596bb…`
  (omega-mv `audit/tls-integration` 9472e9615); all rechecked 2026-10-31 with main omc
  `62775d2a…712b` at omega-mv `4376c2112`.
- A unit with `fn main` is a static AArch64 Linux ELF (program mode). Without `fn main` the output is
  bare function words (function mode): it compiles with exit 0 but is **not runnable**. Host words
  and `global` are error 9 there, and `text` is program-mode only ([#L400-L407](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L400-L407), [#L454-L459](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L454-L459), [#L629](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L629)).
  **PENDING exception, draft [omega-mv#1008](https://github.com/aien-dev/omega-mv/pull/1008)** (`2992a68b`,
  omc `c000ec02…b911`, not on main, 2026-11-04): an OM-2 function unit (first line `om2`, no `fn main`)
  may use `fopen fclose fstat stat lstat getuid geteuid getgid getegid` on AArch64; every other host
  word, any host word in an OM-1 unit and any other target stay error 9 (gate
  `seed/omc/om2/fnhost/fnhost.cases`; PROPOSED contract `spec/omegese-om3.md` section 1). The
  omega-bridge binds such a unit only with `tools/native --host` (omega-bridge#54, merged 2026-11-05
  as `d1124611`; the bridge side is on main, the compiler side is not). With main's compilers (the
  harness pin omc `b4f45121…` at omega-mv `d3d1b1bc`, and the previous `be8c5130…`) these are still
  error 9.
- Program exit status = `main`'s value mod 256 (0 for void main). `exit v` (v `int`) ends at once.
  A runtime trap exits **100 + code**. Keep your own exit codes below 100, or a result is
  indistinguishable from a trap ([#L404-L407](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L404-L407), [#L484](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L484)).
- A value-returning function used as a statement is error 7; a bare host word used as a statement
  (`write 1 m 0 3` on its own line) is error 16 (observed 2026-10-26, omc `befb8199...a1d` at omega-mv
  `19f014f2`; rechecked 2026-10-31 with main omc `62775d2a…712b` at omega-mv `4376c2112`: bare
  `write` gives `omc: line 3: error 16`, a bare call of a value-returning `fn` gives error 7, and the
  bound form prints and exits 0). Bind the result either way: `w = write 1 buf 0 n`.
- A function with a return type whose `end` is reachable is error 18. `ret`, `break`, `continue`,
  `trap` and `exit` end the path; a line after them in the same block is error 17.

## 3. Values: prefix words, fixed arity

Every operator is a prefix word with a fixed number of values, so nesting needs no brackets:
`add mul r r 4` = (r*r)+4; `eq rem n 2 0` = (n mod 2)=0 ([#L73-L75](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L73-L75)).
Evaluation is innermost first, left to right ([#L137-L141](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L137-L141)).

| Words | Takes | Result |
|---|---|---|
| `add sub mul div rem and or xor shl shr` | 2 | same type as operands |
| `eq ne lt le gt ge` | 2 | `bool` |
| `neg not` | 1 | negate / bool not or bitwise not |
| `TYPE v` | 1 | typed number (`uint 5`) or checked conversion (`ulong x`) |
| `bitcast TYPE v` | 2 | same-width reinterpretation (section 5) |
| `get A i`, `get S f`, `get S f i` | 2-3 | load from array / struct field |
| `len A` | 1 | array length, `ulong` |
| `sizeof T`, `offsetof S f` | 1-2 | compile-time `ulong` ([#L591-L599](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L591-L599)) |
| `FUNCTION args` | its parameter count | call |
| `( v )` | 1 | grouping only; adds no code ([#L583-L588](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L583-L588)) |

There are no infix operators. `+ - * /` are not keywords (they are absent from the keyword table);
OMEGESE 9.9 ([#L564](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L564)) writes "`+ - * /`" but its own
float fixtures use `add sub mul div` (`seed/omc/tests/float/arith.om`). Write the words. Observed at
`e5b32567`: `y = x + 1` is error 5 (`examples/mistake_infix.om`).

`and` / `or` evaluate **both** sides; there is no short circuit ([#L104](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L104)).
`and lt i len a eq get a i 0` still loads `a[i]` when `i` is out of range and traps 3. Test the
bound in an outer `if`, then load inside it.

## 4. Types, literals, typing

- Types: `bool uchar ushort uint ulong byte short int long` = bool, u8, u16, u32, u64, i8, i16, i32,
  i64; aliases `u8 .. u64`, `i8 .. i64`; floats `f32 f64` ([#L109-L111](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L109-L111), [#L549](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L549)).
  `uchar` is an 8-bit number, never a character ([#L442](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L442)).
- **No implicit conversions** (decision 20): both values of an op, a value and the name it is written
  to, an argument and its parameter must have the same type, else error 7
  ([#L440-L442](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L440-L442)). `add get b 0 uint 1` with `b` a
  `uchar` array is error 7; write `add uint get b 0 1`.
- A bare number takes the type of the other value in its op, or the type its place needs
  (`ret 0`, an argument, an index). Two bare numbers in one op, or a bare number with no context
  (`x = 5` for a new `x`), is error 11: write `x = uint 5` ([#L94-L100](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L94-L100), gate15 `e11_ambiguous`).
- Integer literals: decimal only, optional leading `-`, at most 20 digits, and the value must fit the
  type it takes (error 8), e.g. `long` -2^63..2^63-1, `ulong` 0..2^64-1. A non-digit (`12a`,
  `0x10`) is error 6 ([#L443-L446](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L443-L446)). In an OM-1 unit: no hex, no octal,
  no character literals: write byte 65, not `'A'` (error 3). OM-2 units (first non-`note` line `om2`)
  also take lowercase hex, `0xdeadbeef`, which must still fit its type (`int 0xffffffff` is error 8,
  `0X10` is error 6; observed at `e5b32567`; full rule in the next item). An `om2` unit with
  `x = uint 0x10` compiled and the program exited 16; the same line without `om2` is error 6 (omc
  `befb8199...a1d`, 2026-10-26; same results 2026-10-31 with main omc `62775d2a…712b` at omega-mv
  `4376c2112`; see also **Hex** in section 8).
  `true` / `false` are the bools.
- Hex literals, OM-2 units only (`om2` first non-note line; `spec/omegese-om2.md` section 2): `0x`
  then 1..16 lowercase digits `0-9a-f`, value unsigned, typed by the place under the decimal range rule
  (`int 0xffffffff` is error 8: no two's-complement reinterpretation). Error 6: `-0x..`, `0X`, no
  digits, 17+ digits, uppercase, `_`, any other character. `0x2a` and `42` compile to identical bytes;
  signed minima need decimal. An OM-1 unit, IR mode included, has no hex literal (error 6). Fixtures:
  `seed/omc/om2/hex/` (gate PR #951, merged by train r3 #979 as `4376c2112`). Rerun 2026-10-31 at
  main `91c83438d` with omc `2aec185d…`: `hex.cases` gives `OM2GATE PASS cases=51 pass=51`, and
  `mutants.cases` gives the expected `OM2GATE FAIL cases=8 pass=3 fail=5` (each `tok_hex` mutant killed).
- Shift with a bare left operand takes the shift amount's type: `shl 1 sh` with `sh` a `uchar` shifts
  a `uchar`. Write `shl ulong 1 sh` when you mean 64 bits ([#L97-L99](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L97-L99)).
- Float literals: `digits.digits[e[+|-]digits][f32|f64]`, a digit on both sides of the dot; exact
  decimal-to-binary rounding; overflow to infinity is error 8 ([#L555-L563](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L555-L563)).
  Two compiler defects in float literals are fixed at main `91c83438d` (#965, omc `2aec185d…`;
  source [`fparse`/`fexp`/`fbits`](https://github.com/aien-dev/omega-mv/blob/91c83438daec0bdb88bf5c077cae10f3d15d365d/seed/omc/omc.om#L1908-L1913)
  and [`fspan`](https://github.com/aien-dev/omega-mv/blob/91c83438daec0bdb88bf5c077cae10f3d15d365d/seed/omc/omc.om#L2252-L2255)).
  Observed 2026-10-31 on the AArch64 host, with omc `7a8b84fc…` (main before #965) as the control:
  - **Miscompile: float literal of 64 or more characters without an `f32`/`f64` suffix.** Such a
    literal is converted late, once its type is known, from a stored span `pos*64+len`; a length of
    64 or more spilled into the position, so the wrong input text was read (the `fspan` note above).
    `x = f64 2.0` / `y = add <61 zeros>1.5 x` / `ret int y` (a 64-character literal) exits 2 with
    `7a8b84fc` and 3 with `2aec185d`; 70 zeros: 2 and 3; 60 zeros (63 characters) and plain `1.5`:
    3 with both. The type word does not avoid it: `add f64 <70 zeros>1.5 x` and
    `x = f64 <70 zeros>1.5` / `add x f64 2.0` also gave 2 with `7a8b84fc` and 3 with `2aec185d`.
    The suffixed `add <70 zeros>1.5f64 x` gave 3 with both. A binary built by an older omc from
    such a literal computed with the wrong value; recompile it.
  - **Literals longer than about 1000000 characters.** The digit scans ran under the 1000000-pass
    loop guard, so the compiler itself trapped 4 (exit 104, no diagnostic) on such a literal. Now
    they compile: `x = f64 <1000001 zeros>3.5` / `ret int x` exits 3, `1.5e<1000001 zeros>1` gives
    15, `add f64 0.<1000001 zeros>1 f64 7.0` gives 7 (each compile 104 with `7a8b84fc`). The
    mantissa limit below still applies: `7.<1000001 zeros>1` is error 8 with both compilers.
- Named constants: `const NAME TYPE LITERAL` at top level, visible only after their definition, also
  usable as array lengths, `trap` codes and `while` bounds ([#L602-L622](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L602-L622)).

## 5. Arithmetic, conversions and traps

From OMEGESE 9.3 ([#L429-L447](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L429-L447)), gate fixtures in
`seed/rung4/tests/t_*.om` with expected statuses in the matching `.want` files:

| Behaviour | Result | Fixture |
|---|---|---|
| Unsigned `add sub mul shl neg not` | wrap mod 2^width | gate 3 |
| Signed `add sub mul neg div shl` out of range (incl. MIN div -1) | trap 1, exit 101 | `t_ovf.om` -> 101 |
| `div` / `rem` by zero | trap 2, exit 102 | `t_div0.om` -> 102 |
| Array index or I/O slice out of bounds (also a negative signed index) | trap 3, exit 103 | `t_bounds.om`, `t_rw.om`, `t_write_wrap.om` -> 103 |
| Loop past its bound | trap 4, exit 104 | `t_loop.om` -> 104 |
| Conversion whose value does not fit the new type | trap 5, exit 105 | `t_conv.om`, `t_conv_sign.om` -> 105 |
| Call or local array below the 8 MiB stack | trap 6, exit 106 | `t_stack.om` -> 106 |
| Shift amount outside 0..width-1 (every type) | trap 7, exit 107 | gate 4 s.5 |
| `trap N`, N 1..14 | exit 100+N | `seed/omc/tests/loop/t1.om` -> 105 |

Signed `div` rounds toward zero; signed `rem` has the dividend's sign; signed `shr` keeps the sign.
Comparisons follow the operand type: with `ulong` x = 2^64-1 and y = 1, `lt x y` is false
(`t_cmp_unsigned.om` -> 0).
Floats never trap: IEEE results, NaN compares false except `ne` ([#L564-L567](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L564-L567)).

Conversions are **checked**, not truncating. `uchar x` with x = 300 traps 5. Mask first:
`uchar and x 255` (see `examples/trap_narrow.om`). `long x` with x = 2^63 as `ulong` traps 5.

`bitcast T v` reinterprets bits of the same width; `bool` and different widths are error 7, a bare
number is error 11 ([omc.om#L4640-L4662](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/seed/omc/omc.om#L4640-L4662)). Every fixture
uses it between floats and unsigned integers. The code also accepts integer-to-integer of equal
width. At omc `2c824805` results across signedness below 64 bits were wrong (section 0). At omc
`62775d2a` the two measured 32-bit pairs are correct; narrower pairs and `f32` to `int` were not
retested. Do not bitcast an unmeasured pair; decode signed values arithmetically (section 10).

Float to integer conversion is the exception to "checked": it truncates toward zero and saturates at
the target's limits, and a NaN gives 0, with no trap (observed at `e5b32567`,
`examples/float_to_int.om`).

## 6. Names, scope, registers

- Function names and every other name (variable, parameter, global, text, const, struct, field): **at
  most 63 bytes**, compared in full, else error 13 (OMEGESE lines 477-481 and 947 at `b2ad967e`). The
  limit rose from 8 on omega-mv main with omc `564c5835…` at `12bdb787`; draft
  [omega-mv #837](https://github.com/aien-dev/omega-mv/pull/837) first proposed it. Observed 2026-11-11
  with omc `f4fa7951…` (omega-mv main `b2ad967e`, Linux AArch64): a 63-byte local compiles and runs
  (exit 0), a 64-byte local is `omc: line 2: error 13`; a 63-byte function compiles and returns 7, a
  64-byte function is `omc: line 1: error 13`. `examples/err13_long_name.om` (a 64-byte local) is
  `omc: line 3: error 13` in `examples/gate.sh`.
- IR-mode locals and parameters, `abstract` names, `layout` names and layout fields stay at **8 bytes**:
  with the same omc each of the four compiles at 8 bytes and is error 13 at 9. OMEGESE line 481 keeps om4
  names other than functions at 8 (not rechecked 2026-11-11).
- History: on 2026-11-04 `counter_a = int 20` was `omc: line 2: error 13` with omc `be8c5130…` (omega-mv
  `9920aab1`) and `b4f45121…` (`d3d1b1bc`). A rebuild of the #837 head on 2026-10-30 (omc fixpoint
  `21d34e12…`) first ran a 63-byte local.
- A new name may not equal a visible name, a function or a struct (error 10). A name first written
  inside `if` / `else` / `while` / `for` dies at its `end`; assign it before the block to carry it out.
- **Declaration order.** Only functions may be named before their line. A `text`, `const` or
  `global` named in a function above its own declaration line is error 3 at the use, so put them all
  above the first `fn` (`examples/decl_order.om` exit 8, `mistake_decl_order.om` error 3; observed
  2026-11-04 with omc `be8c5130…` and `2c824805…`, host only).
- A `global` is visible only to lines after its declaration: a function above it that reads it is
  **error 3** (unknown name). `global` needs program mode, so the unit must have `fn main` (without
  it `global` is error 9). Checked 2026-11-04 on omc `2c824805…` via the omega MCP: `fn f to ulong`
  / `ret get g 0` / `end` / `global g ulong 4` / `fn main to int` / `ret int f` / `end` gives
  `omc: line 2: error 3`; the same seven lines with the `global` line first compile and exit 0;
  the first four lines with the `global` first and no `fn main` give error 9 (`omc: line 5: error
  9` with a trailing newline). In multi-file units (`build.sh` concatenation) the file that
  declares a global must come before every file that uses it.
- Reserved words cannot be names. Besides the obvious ones, the table reserves `len read write text
  new free own view edit global note exit const bound` and every host word, including `stat link bind
  send recv random fork cwd chdir umask accept listen connect waitio memfd mapget mapset`. `bits min
  max abs sqrt` are deliberately **not** reserved (gate11), and they are not operators either: `ret
  min a b`, `max`, `abs` and `mod` are all error 3 (unknown name) with omc `be8c5130…`. Remainder is
  `rem` (`ret rem a b` with ints a=7, b=3 exits 1). Check the keyword table, not memory.
  A reserved word used as a name is **error 16** (unknown word), not error 10, so the message does
  not say "reserved". Observed on omc `2c824805…` (omega-mv `e5b32567`), host only: `fn f len ulong
  to ulong` gives `omc: line 1: error 16`, and a local `len = ulong 3` gives `omc: line 2: error 16`.
  The same program with the parameter renamed to `n` compiles (exit 0). Use `n`, `cnt` or `size`.
- **`dit` and `scrub`: merged in [omega-mv#875](https://github.com/aien-dev/omega-mv/pull/875) as
  `2367874399001efdc7f1ff345fb327469bc1a135` (2026-10-31), committed omc sha256
  `3862655902e3bb9f502ebca2e1e5e5edb6175bf512be731a63c700a6dce8d355`; included in the current pin
  `d3d1b1bc` (omc `b4f45121…`), in `9920aab1` (omc `be8c5130…`) and in `3a163bc5` (omc `24caacf4…`).** Keyword ids: `dit` 225, `scrub` 226 in `fn kw2`, the OM-2 table
  ([omc.om#L1329](https://github.com/aien-dev/omega-mv/blob/2367874399001efdc7f1ff345fb327469bc1a135/seed/omc/omc.om#L1329),
  [#L1384-L1388](https://github.com/aien-dev/omega-mv/blob/2367874399001efdc7f1ff345fb327469bc1a135/seed/omc/omc.om#L1384-L1388)).
  Both are emitted inline, not as helper functions, because om4 holds 512 functions and `omc.om` is at
  that limit ([#L7525-L7526](https://github.com/aien-dev/omega-mv/blob/2367874399001efdc7f1ff345fb327469bc1a135/seed/omc/omc.om#L7525-L7526));
  the merge commit has 512 `^fn ` lines. Two OM-2-only, program-mode-only, AArch64-only value
  words, reserved only in `om2` units. `dit v` (v int 0/1, else trap 3) writes PSTATE.DIT and gives the
  previous bit as a long. `scrub n` (n ulong, a multiple of 16, at most 1048576, else trap 3; trap 6 when
  SP - n is below the stack floor) zeroes `[SP - n, SP)`, the dead general registers (free pool
  registers, X16, X7, X18-X26, X29), V0-V15 and every dead float twin V16+j (since #994; up to
  `3a163bc5` all of V0-V31), and gives 0. Since omega-mv `ham/omc-perf-mem-4` (head `83b230bf`, omc
  `f4fa7951…`, merged on main as `887311bb`, 2026-11-10): in an OM-2 AArch64 program each global array declared before the first
  `fn` takes, in order, one of X18-X26 for its base and one more for its length when that is above 4095,
  until the nine are taken; `scrub` zeroes X18-X26 and then sets those pinned registers back to their public
  constants (OMEGESE 9.13.1); a global declared after the first function body gets no pin; OM-1, IR and x86
  units have no pins. Refusals: function mode error 9, a wrong
  operand type error 7, use as a name or as a bare statement (`scrub 16` on its own line) in an `om2`
  unit error 16, `target x86linux` error 25; `ir` with `om2` is already error 16. Observed with omc
  `38626559…` on 2026-10-31 (host only), each fixture of `seed/omc/om2/s5/` at `23678743` run directly:
  `dit-ok` exit 0, `dit-two`/`dit-neg`/`scrub-odd`/`scrub-big` trap 3 (exit 103), `scrub-floor` exit
  106, `scrub-ctl` exit 10 (its negative control), `scrub-mem`/`scrub-live`/`scrub-emit`/`om1-names`
  exit 0, the refusal fixtures 9/7/16 as above, `scrub-emit` output sha256 `5ba83eaf…` as in
  `s5.cases`, and `dit-ok` behind `target x86linux` error 25. The previous pin omc `2aec185d…` does not know
  the words: every fixture that uses them is error 3, while `dit-name`/`scrub-name` (the words as
  names) compile as in OM-1, and `scrub-ctl`/`om1-names` behave as with `38626559…`.
  Rerun 2026-10-31 with the then pinned omc `24caacf4…` (host only): every `s5` fixture gives the same exit
  as with `38626559…` above, `scrub-emit` output sha256 `5ba83eaf…` again, and `dit-ok` behind
  `target x86linux` is `omc: line 6: error 25`; the pin before it, `2aec185d…`, still gives error 3 for
  the fixtures that use the words.
  **Fixed by [omega-mv#994](https://github.com/aien-dev/omega-mv/pull/994) (`9920aab1`): `scrub`
  keeps live floats.** Up to `3a163bc5` (omc `24caacf4…`) the emitter zeroed all of V0-V31 although
  #853 keeps f32/f64 locals and held float values in the twin V16+j of their pool slot. Since #994 it
  emits `MOVI #0` only for V0-V15 and the dead twins, sparing the twin of each live slot whose value
  lives there; nothing is saved or restored
  ([omc.om#L7830-L7842](https://github.com/aien-dev/omega-mv/blob/9920aab1413983c2867d02d75b2276341595adb8/seed/omc/omc.om#L7830-L7842),
  [#L7873-L7884](https://github.com/aien-dev/omega-mv/blob/9920aab1413983c2867d02d75b2276341595adb8/seed/omc/omc.om#L7873-L7884);
  OMEGESE 9.13.1). Observed 2026-10-31, Linux AArch64 host: the unit `om2` / `fn main to int` /
  `f = f64 1.5` / `g = f64 2.5` / `k = scrub 16` / `h = add f g` / `if ne h f64 4.0` / `ret 50` /
  `end` / `ret int k` / `end` compiles with exit 0 under both compilers and exits 50 with omc
  `24caacf4…` (the defect) and 0 with omc `be8c5130…`; with `f64 4.5` in the comparison (negative
  control) the `be8c5130` build exits 50. At `9920aab1`, with omc `be8c5130…` run directly on each
  `seed/omc/om2/s5/` fixture: `dit-ok`/`om1-names`/`scrub-mem`/`scrub-live`/`scrub-emit`/
  `scrub-flive`/`scrub-femit` exit 0, `dit-two`/`dit-neg`/`scrub-odd`/`scrub-big` exit 103,
  `scrub-floor` exit 106, `scrub-ctl` exit 10, `dit-fm`/`scrub-fm` error 9, `dit-type`/`scrub-type`
  error 7, `dit-name`/`scrub-name` error 16, and `dit-ok` behind `target x86linux` is
  `omc: line 6: error 25`. The `scrub-emit` output sha256 is
  `5ba83eaff95e73bdca1584d1d8bcfd083b18af549c7da2777f7a5c03005a04cc` (unchanged: no live float
  there) and the new `scrub-femit` output is
  `3d33c8ebfeff422d2ad746952f32fedab01cc46238097bb64b4b9a0a068c20c8` (with `24caacf4` it is
  `c01cd0c5…7b76`, and `scrub-flive`/`scrub-femit` exit 1). `OM2GATE` on `s5.cases` printed
  `OM2GATE PASS cases=21 pass=21 fail=0 invalid=0 not_run=0`; on `s5-mutants.cases` all 7 `ctl-*`
  cases passed and all 9 `m-*` mutants (including `m-twinall` and `m-twinnone`) were detected
  (`OM2GATE FAIL cases=16 pass=7 fail=9`, the expected verdict).
- **16 registers per function** (pool x0-x6, x8-x15, x17; [omc.om#L82-L91](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/seed/omc/omc.om#L82-L91)).
  Parameters, every live name, the hidden counter of each open `while` / value-count `for`, and the
  temporaries of the current statement all draw from it; error 12 when the next one is not available
  ([omc.om#L1479-L1487](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/seed/omc/omc.om#L1479-L1487)). gate15 pins the 17th live name as
  error 12. In practice keep functions to about 10 live names and split deep nested expressions or
  helpers into smaller functions. A name first written inside a block gives its register back at the
  block's `end`: 10 names, 5 more inside `if true` ... `end`, then 5 after it compile
  (`examples/block_frees_registers.om`, exit 15), and the same 20 names without the block are error
  12 on the 17th. One name is enough to exhaust the pool through nesting: `ret add a add a ...` with
  16 `add`s compiles, 17 is error 12 (`mistake_deep_nest.om`); bind partial results on separate lines.

## 7. Arrays, globals, structs

From OMEGESE 9.4 and 9.7 ([#L449-L474](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L449-L474), [#L494-L516](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L494-L516)):

- `global NAME T N`: zero-filled pool in the program image, N 1..16777216, at most 1 GiB of pools
  total (error 23), program mode only. Globals are visible in every function.
- **A global is never passed as an argument** (error 19). A function works on a global by naming it
  directly; parameters carry scalars and local arrays only. Two `part`s of one array, or an array and
  a part of it, in one call are also error 19 (omc `befb8199`). The arrays of one call must be distinct
  names (error 19).
- `NAME = new T N v`: local stack array, N elements each v, only in a function's outermost block
  (error 9 inside a block), at most 4 MiB of local arrays per function (error 23; another function's
  arrays do not count, see `local_arrays_per_fn.om`). **N must be a literal or an
  integer `const`**; a variable length is error 16 (gate16 `len_varname`), so there are no
  run-time-sized arrays. No heap and no `free` (decision 24; `free` is error 9).
- Array parameters state type and length exactly: `a view uchar 64` / `a edit uchar 64` (error 7 for
  any other length), so OM-1 has no length-generic array parameters; use fixed sizes, an integer
  `const`, or a global. OM-2 (`om2` first line) adds unsized views, `a view T *`: one function took
  arrays of 5 and 9 bytes and `len a` returned each length (exit 14; omc `befb8199...a1d`, 2026-10-26;
  also `examples/om2-tour.om` at omega-mv `19f014f2`; rechecked 2026-10-31 with main omc
  `62775d2a…712b` at omega-mv `4376c2112`: exit 14, and the OM-1 form is `line 1: error 16`). A view
  or a `text` is read-only (error 20 on `put`, `read` or `pread` into it; see section 9).
- `get A i`, `put A i v`, `len A`. A constant index outside the array is error 21; any other index is
  checked at run time (trap 3). No word yields an address or adds to one.
- `text NAME "bytes"`: read-only `uchar` array; escapes only `\n \t \\ \"` (error 22 otherwise).
  There is no `\r`: protocols that need CR LF (HTTP, SMTP) write the CR at run time
  (omega-mv `om/tls/test/tls/client.om` `cl_crlf`).
- Structs: fields are 8-byte cells, no padding, no packed layouts (a `uint` field still takes 8
  bytes). `read`/`write`/`len` of a struct are error 7. Never treat a struct as a wire layout.


## 8. Loops and bounds (summary)

- `while COND bound N`: at most `N` passes (`N` `1..9223372036854775807` or an integer `const`; omitted defaults to `1000000`). Exceeding `N` raises **trap 4** (exit 104). IR mode restricts bounds to `1..1000000`.
- `for i T K [bound N]`: `i = 0..K-1`. Literal `K` needs no hidden guard; expression `K` or explicit `bound N` enforces the trap-4 guard.
- A `bound` is a safety trap, not a clamp: validate external input lengths *before* loops or exit early below `N` so untrusted input cannot trap 4 a daemon.
- `break` and `continue` work in both loop forms; keep recursion bounded inside the 8 MiB stack.
- Full details (`seed/profile`, Power-of-Ten checks, historical bound evidence): [references/loops-and-host-io.md](references/loops-and-host-io.md).

## 9. Host I/O (summary)

- Base I/O (`read fd A off n`, `write fd A off n`, `pread`/`pwrite`) takes slices and returns byte count or negative errno; bare statement form is error 16: always bind the return value (`w = write ...`). `pwrite` accepts `text` / `view`; `read` / `pread` refuse read-only targets (error 20).
- Native Linux words cover files, clocks, sockets, `epoll`/`poll`, `fork`/`execprog`/`waitpid`/`cpuset`/`cpuget`/`setprio`, `cpufence`/`cpurelax`, `argcnt`/`argread`, env, and `random` (program mode only except `cpufence`/`cpurelax`). Under `target x86efi`, firmware calls use `efi OP ARG A OFF N`.
- Full syscall specs, scheduler words (`236..240`), `peername`, `openat`/`close_range`, and firmware OP details: [references/loops-and-host-io.md](references/loops-and-host-io.md).

## 9a. GPU kernels written in `.om` (GB10 `sm_121`)

- Pure-Omega GPU compute kernels, `devctl`/`uvmctl`/`map*` device words, SASS/PTX emission rules, and GB10 receipts live in [references/gpu-kernels-sm121.md](references/gpu-kernels-sm121.md) (and load `omega-gpu-om` when editing `om/gpu/`).

## 10. Wire serialization (only what the pin defines)

- There is no byte-layout type. Encode and decode integers with shifts and masks into `uchar`
  arrays. Little-endian `uint` store (as in `examples/fnv1a32.om`):
  `put b 0 uchar and h 255`, `put b 1 uchar and shr h 8 255`, ... `shr h 24`.
- Little-endian `uint` load: `or or or uint get b 0 shl uint get b 1 8 shl uint get b 2 16 shl uint get b 3 24`.
  Split it over lines if it hits error 12.
- Signed decode without relying on integer `bitcast`: with `u` the loaded `uint`, write
  `v = long u`, then `if ge u 2147483648` / `v = sub v 4294967296` / `end`, then use `int v`
  (`v` is assigned before the block so it survives the block's `end`).
- Formats the pin itself defines: packed lists are a little-endian `u16` count (1..64) then records
  of little-endian `u16` length plus bytes, at most 4096 bytes, no padding or terminator
  ([#L724-L730](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L724-L730)); `pipefds` writes two
  little-endian 32-bit descriptors; `fstat`/`stat` write the 128-byte Linux ARM64 stat structure;
  `waitpid` writes a 4-byte status. Any other protocol layout needs its own spec citation and test
  vectors.
  At the pin `9920aab1` (OMEGESE lines 1050-1056) a packed list with embedded zero bytes, a truncated
  record, extra trailing bytes or a count outside 1..64 traps 3; the first `execprog` record (path and
  argument zero) must be nonempty, and `renames` needs exactly two nonempty records. These refusals are
  gated by `seed/qualification/security673/packets.cases` (see `omega-harness`, seed tools section).
- IR mode and floats, observed 2026-11-05 with omc `be8c5130…`: a float type in an `ir` function
  signature (`fn fa a f64 b f64 to f64`) is `omc: line 2: error 9`, and a float word in the body
  (`x = f64 a`) is `omc: line 3: error 3` (OMEGESE says error 3 only). No producer of float IR exists, so
  float backends (`seed/stablehlo` wire v7, `irnki f32`) use hand-written fixtures or retyped u32 lanes.

## 11. Compiler errors (exit code = error number, stderr `omc: line N: error K`)

The single source of the codes on main `91c83438d` (#965) is the registry
[`seed/omc/error-codes.reg`](https://github.com/aien-dev/omega-mv/blob/91c83438daec0bdb88bf5c077cae10f3d15d365d/seed/omc/error-codes.reg)
(issue #797). `seed/omc/gate15.sh` ([#L1-L9](https://github.com/aien-dev/omega-mv/blob/91c83438daec0bdb88bf5c077cae10f3d15d365d/seed/omc/gate15.sh#L1-L9),
cases [#L45-L72](https://github.com/aien-dev/omega-mv/blob/91c83438daec0bdb88bf5c077cae10f3d15d365d/seed/omc/gate15.sh#L45-L72))
holds one minimal program per code (at `91c83438` codes 1..25 and 27..30, when 26 had no emitting
site; observed 2026-11-13 at `2ee0a70d`, codes 1..30, with 26 the malformed `OMC_MEMORY_MAX` case), each
checked for its exact exit code and `omc: line L: error C` line, and runs `seed/omc/codereg.om`,
which fails when an emitting site in `omc.om` has no registry row, an emitted row has no site, the
table in OMEGESE section 9.14 ([#L811-L855](https://github.com/aien-dev/omega-mv/blob/91c83438daec0bdb88bf5c077cae10f3d15d365d/docs/one_layer/OMEGESE.md#L811-L855))
differs from the registry, or a case did not refuse as listed. irwasm exit codes 20..28 are a
separate namespace in the same registry (OMEGESE section 11.1). The message format is `fn fail`
([omc.om#L122-L148](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/seed/omc/omc.om#L122-L148) at `55f9b0af`;
[omc.om#L292-L322](https://github.com/aien-dev/omega-mv/blob/e5b32567a7aff3ce594e3254a622a846a6cd190b/seed/omc/omc.om#L292-L322) at `e5b32567`;
[omc.om#L324-L356](https://github.com/aien-dev/omega-mv/blob/91c83438daec0bdb88bf5c077cae10f3d15d365d/seed/omc/omc.om#L324-L356) at `91c83438`,
`fn fail` on the first line and `exit int code` on the last; at `e5b32567` that was the only
non-zero `exit` in the compiler, and at `91c83438` and `2ee0a70d` there is one other, `exit int 2`
in `fn mflush`, a failed write of buffered output).

| Code | Meaning | Code | Meaning |
|---|---|---|---|
| 1, 2 | compiler input / output (stdin a directory: 1; stdout `/dev/full`: 2; both observed) | 13 | name over 63 bytes (IR-mode names, `abstract`/`layout` names and layout fields: over 8) |
| 3 | unknown name or field | 14 | capacity: the host refused to grow the compiler's arena or the caller's memory ceiling `OMC_MEMORY_MAX` was reached (observed at omega-mv `2ee0a70d`, OMEGESE 9.6; the refusal is followed on stderr by an `omc-use` record saying what held the arena; at omc `c52e986e…`, 2026-11-11, the arena was a fixed 128 MiB), a value nested deeper than 32768 (error 14 on the value's own line; no record unless the unit's first line is `usage`), or AArch64 output past 134217728 bytes. History: omc `f4fa7951…` (omega-mv `b2ad967e`, bisected 2026-11-11) had fixed tables of 8192 names (texts and globals share it; `omc: line 8193: error 14`), 8192 trap sites per function (one per call; `omc: line 8196: error 14`) and a 262144-byte code budget per `om2` function (6552 calls with one unsized view argument compiled, 6553 did not); at `91b3c932`: 8192 names, 4096 functions, 512 nested blocks, 1024 nesting depth, 8 MiB input/output |
| 4 | line ends too early | 15 | missing `end` |
| 5 | extra words on the line | 16 | syntax / unknown word |
| 6 | malformed number | 17 | line after `ret`/`break`/`continue`/`trap`/`exit` |
| 7 | type mismatch | 18 | missing `ret` |
| 8 | number out of range | 19 | global passed, or the same array twice in one call |
| 9 | word in a disallowed place | 20 | write to a view or text |
| 10 | duplicate name | 21 | constant index out of range |
| 11 | ambiguous bare number | 22 | bad text literal |
| 12 | register pool exhausted | 23 | size capacity |
| 24 | AArch64 branch displacement out of range | 28 | abstract type: `seal` outside its constructor, or an unsupported `holds` |
| 25 | unknown target, an AArch64-only path on another target, or an x86efi refusal (omega-mv#1015: bare unit, Linux host word, `efi` OP literal outside 0..13, 0..14 with #1022); under `target a64efi` the same refusals and a run-time pool | 29 | external `layout` out of bounds or misplaced |
| 26 | the compiler's environment entry `OMC_MEMORY_MAX` is malformed (refused before the input is read, line 0; observed at `2ee0a70d`, no emitting site before the run-time pools) | 30 | contract syntax misplaced or not supported here (IR mode included) |
| 27 | `fresh` element read before it is definitely written, or a fresh array passed on | | |

A refused compile may still leave bytes on stdout. Never run output from a non-zero compile.
Capacity boundaries are gated in `seed/omc/gate12.sh`. At `91c83438` it required 8193 globals, and
4096 helper functions plus `main`, to be refused with error 14. Observed 2026-11-13 at `2ee0a70d`: it requires
both units to compile, and both do (exit 0); what it still refuses is the host's refusal of arena
growth, a value nested 32768 deep and the program's own pool limits (error 23).

OM-2 units add or extend codes ([OMEGESE 9.13](https://github.com/aien-dev/omega-mv/blob/19f014f2178ca9cd3473728fe00a475a2398c409/docs/one_layer/OMEGESE.md#L624),
[`spec/omegese-om2.md` section 8](https://github.com/aien-dev/omega-mv/blob/19f014f2178ca9cd3473728fe00a475a2398c409/spec/omegese-om2.md#L225)):
27 initialization (`fresh`), 28 constructor discipline (`seal`, `holds`), 29 external `layout`;
14 also covers expansion fuel (`obligation=growth`) and a 33rd `export`; 24 keeps its OM-1 meaning
(branch displacement). Merged contracts (#807 through #768) add error **30**, diagnostic
`obligation=contract` (section 11a).

**IR mode refuses contract clause lines with error 30** (main `91c83438d`, #965, #791; OMEGESE
section 11 [#L1097-L1102](https://github.com/aien-dev/omega-mv/blob/91c83438daec0bdb88bf5c077cae10f3d15d365d/docs/one_layer/OMEGESE.md#L1097-L1102)).
Contracts are native only; an IR unit that writes one is refused rather than misread. Only the clause
form is refused: a contract word followed by `=` (`ensures = ulong 1`) still assigns a local of that
name. Observed 2026-10-31 with omc `2aec185d…`, control omc `7a8b84fc…` (main before #965):
`ir` / `fn f x uint to uint` / `requires lt x 10` / `ret x` / `end` is `omc: line 3: error 30`,
exit 30 (control: exit 0, 59 bytes of IR, the clause read as a local named `requires`); the same
with `ensures lt x 10`: error 30 (control: exit 0, 59 bytes); with `invariant lt x 10`: error 30
(control: `omc: line 3: error 13`, a 9-byte name). `ensures = ulong 1` / `ret ensures` compiles with
exit 0 to the same 55 bytes of IR under both compilers. Native units are unaffected: with
`2aec185d`, as with `7a8b84fc`, an OM-1 unit (no `om2` first line) with `requires ge x 0`, called
with -5, still compiles and exits 6 (the contract is not checked), and the same unit with `om2`
first exits 109 (trap 9).

Limits met while porting CUDApp's encoder and cubin writer (aien-dev/CUDApp#143, merged
`2fab72fde0`), rechecked with omega-mv main `bf54b19f` (`seed/out/omc` sha256 `62775d2a...`):
an array parameter of length 16777216 compiles and 16777217 is error 23, so one `.om` buffer holds at
most 16 MiB of `uchar`; `text` inside a function-mode unit is error 9 (both OBSERVED, identical on
omc `2c824805`). AUTHOR-CLAIMED, not rechecked: `global` inside a function-mode unit is error 9, and
omega-bridge `431fff0a` `native c` exits 110 when an entry's array length is written as a `const`
name (write the literal in the entry signature).

One minimal refusal per code is in `examples/errNN_*.om` of this repository, with its exact stderr
line in `errNN_*.expect`, and `examples/gate.sh` runs them: codes 1..23 and 27..30, observed at
`e5b32567`, plus code 25 (`err25_target`, added 2026-10-31 at `91c83438`). Code 24 needs a
generated program of more than 1 MiB inside one loop (recipe in `writing-omega` section 11;
observed at `e5b32567` and rerun at `91c83438`, section 0). 25 and 26 were unused at `e5b32567`;
since `bf54b19f` the target checks emit 25 (section 0, rerun at `91c83438`).


## 11a. Executable contracts & 11b. Composed units (summary)

- **Contracts (`om2` only):** `requires BOOL`, `ensures BOOL` (may inspect `result`), and loop `invariant BOOL` enforce runtime guards in `om2`/`om2 debug` (trap 9 for `requires`, trap 10 for `ensures`/`invariant`) and are erased after type/purity checks in `om2 release`. Misplaced clauses, user calls, floats, or host words inside contracts fail with error 30 (also in IR mode). Always lead units using contracts with `om2`.
- **Composed units (`cat a.om b.om | omc`):** Single flat global namespace (prefix module helpers), no `elif` (bare `elif ...` parses silently as an assignment!), `om2` must be the first non-`note` line of the combined stream, error line numbers refer to the concatenated file, and traps identify only code + function (not line).
- Full contract semantics, `om2 diag` records, fixtures, and composition pitfalls: [references/contracts-and-units.md](references/contracts-and-units.md).

## 12. Before any claim

1. Inspect the compiler, not memory. Find the rule in `omc.om` or a gate fixture at the pinned commit
   and cite file and line. Skills, older notes and this file can be stale.
2. Compile with the pinned `omc` and run. Report what was observed, labelled host-only.
3. Add a negative control: change an expected value or remove a guard and confirm the exit status
   changes.
4. No silent fallback. If `omc` cannot express something, do not write it in C, Rust, shell or
   Python and call the result Omega. Say exactly which word or capacity is missing.
5. Missing is not impossible, and it is not a stopping point. Drake's standing rule (2026-10-26):
   "If .om doesn't have a feature, you need to make that feature." Build it in Omega and land it on
   omega-mv main (`https://interplane.io/projects/omega-mv/repo.git`) with a receipt (`omega-harness` section
   6), coordinated with whoever owns the compiler lane at the time. The change names the
   hardware or OS need, the word and its types, refusal codes and a new error code if one is needed,
   gates with a negative control, parity against an independent oracle, and the matching update to
   this skill. Host code is a last resort only. When it is used, record it with its Omega successor
   and the omega-mv change that will replace it. Known decision-blocked gaps still need Drake's decision
   before they are built (roadmap RM4 heap, RM6 imports; frozen GitHub history:
   [omega-mv#793](https://github.com/aien-dev/omega-mv/issues/793), [#795](https://github.com/aien-dev/omega-mv/issues/795)).
   They are listed at `55f9b0af` ([OM_COMPLETION.md#L62-L72](https://interplane.io/drakestapleton/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OM_COMPLETION.md)),
   unchanged at main `bf54b19f` ([#L65-L73](https://github.com/aien-dev/omega-mv/blob/bf54b19fa590e8ae925c0e80815516dbf41e7326/docs/one_layer/OM_COMPLETION.md#L65-L73)):
   packed structs (FR-2), imports (FR-3, units concatenate), threads/atomics (FR-6), C ABI/shared
   objects (FR-7), heap (decision 24). x86-64 (FR-9) is no longer missing: since main `bf54b19f`
   (#923, 2026-10-28) `target x86linux` selects an x86-64 Linux static-ELF backend in
   `seed/omc/omc.om`. Its status there is DRAFT, x86 execution is EMULATED (QEMU) only and native
   x86 qualification is NOT_RUN (`docs/X86-LINUX.md` lines 3 and 286).
6. Documents can disagree with the code; trust the code and name the conflict. At main `91c83438d`
   (rechecked 2026-10-31) the earlier conflicts are resolved: OM_COMPLETION FR-5
   ([#L68](https://github.com/aien-dev/omega-mv/blob/91c83438daec0bdb88bf5c077cae10f3d15d365d/docs/one_layer/OM_COMPLETION.md#L68))
   lists `devctl devcall uvmctl mapnew ... mapbind` (ids 166..177 in `seed/omc/genkw.awk`) as
   implemented for AArch64 program mode (omega-mv #944, merged by train r5 #985 as `613765d2b`; it
   said "absent" through `4376c2112`), and `seed/host/MAPPING.md`
   ([#L68-L70](https://github.com/aien-dev/omega-mv/blob/91c83438daec0bdb88bf5c077cae10f3d15d365d/seed/host/MAPPING.md#L68-L70))
   says the device words are on `main` (train r2 #972, `f5c9bd89a`). GPU launch and model execution
   through them are not qualified. The FR-9 row
   ([#L72](https://github.com/aien-dev/omega-mv/blob/91c83438daec0bdb88bf5c077cae10f3d15d365d/docs/one_layer/OM_COMPLETION.md#L72))
   and `docs/X86-LINUX.md` line 450 now cite the same EMULATED differential at `62d1d0d6` (15182 PASS,
   0 FAIL, 2 NOT_RUN, 222 EXCLUDED, aggregate FAIL); native x86 stays NOT_RUN.
7. `devctl` request set at the pin (unchanged at omega-mv main `d3d1b1bc7`, rechecked 2026-11-04 in
   `hdevctl`, `seed/omc/omc.om`): FIONREAD (21531) and encoded read/write NVRM `'F'` requests only;
   any DRM request is error 9. PENDING, not merged: aien-dev/omega-mv#899 (head `15fb0b88`, open,
   its body says draft pending review, conflicting with main on 2026-11-04) adds an explicit list of
   eleven accel/ethosu requests (the ten `DRM_IOCTL_ETHOSU_*` of Linux v7.3 plus
   `DRM_IOCTL_GEM_CLOSE`), with the exact-size check unchanged. Until it merges and the pin moves,
   code that issues those requests needs that branch's `omc` and must say so.

## 13. Examples

- `examples/fnv1a32.om`: reads all of stdin with a partial-read loop, hashes it (FNV-1a 32, unsigned
  wrap), writes 4 little-endian bytes with a partial-write loop, distinct exit codes for each failure.
- `examples/trap_narrow.om`: a masked narrowing succeeds, an unmasked one traps 5 (exit 105).
- `examples/pitfall_elif.om`, `pitfall_shared_name.om`, `pitfall_or_global.om`: the first three
  traps of section 11b (exit 20, `omc: line 8: error 7`, `omc: line 5: error 12`).

Each carries `.expect` (and `fnv1a32` also `.stdin` `abc` and the 4 expected bytes in `.stdout`) and
runs in [`examples/gate.sh`](../../examples/gate.sh) with the programs in the repository's
`examples/` directory:

<!-- gen:examples -->
`examples/gate.sh` reruns 133 programs: 127 in `examples/` and 6 in `skills/*/examples/`.
<!-- /gen:examples -->

The gate runs only under the pinned compiler (section 0); the observations
below keep their own dates and compiler hashes. The portable guide
for writing a first program is [`skills/writing-omega/SKILL.md`](../writing-omega/SKILL.md).

Observed on 2026-10-25, Linux AArch64 host only, compiler sha256 `734f0a39...6b61`:

| Check | Observed |
|---|---|
| `fnv1a32.om` compile | exit 0, empty stderr |
| input `abc`, `a`, empty, 65535 zero bytes | `0be9471a`, `2c290ce4`, `c59d1c81`, `47dac371`; each exit 0 and equal to an independent Python FNV-1a computation |
| 65536 zero bytes | exit 2, no output |
| prime changed to `16777617` (negative control) | `abc` gives `55bedcf5`, differing from the expected hash |
| `trap_narrow.om` | compile exit 0, run exit 105 |
| unmasked line removed | run exit 44 |
| refusal below | compile exit 7, stderr `omc: line 3: error 7` |

Refusal to try inline (expected exit 7, the same class as gate15 `e7_type_mismatch`):

```
global b uchar 1
fn main to int
x = add get b 0 uint 1
ret int x
end
```

- Compute limits, sizes, masks, checksums, expected values and tolerances in native Omega. Keep the inputs, precision and observed results with a failing control. See [omega-native-math](../omega-native-math/SKILL.md).
