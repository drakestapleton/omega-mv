# Writing Omega: Common Mistakes, Compiler Defects & Example Index (2026-10-26 to 2026-11-11)

## 12. Common mistakes

Each row is a program in `examples/` with its observed refusal.

| Mistake | Write instead | Refusal | Example |
|---|---|---|---|
| `y = x + 1` | `y = add x 1` | error 5 | `mistake_infix.om` |
| `f(1, 2)` | `f 1 2` | error 6 | `mistake_c_call.om` |
| `if x > 0` | `if gt x 0` | error 7 | `mistake_compare_operator.om` |
| `'A'` | `uchar 65` | error 3 | `mistake_char_literal.om` |
| `// comment` | `note comment` | error 16 | `mistake_slash_comment.om` |
| `x = 1;` | `x = uint 1` | error 6 | `mistake_semicolon.om` |
| `return x` | `ret x` | error 18 (silent assignment) | `mistake_return.om` |
| `else if c` | `else`, then a nested `if c` | error 5 | `mistake_else_if.om` |
| `fn main argc int to int` | `argcnt`, `argread` | error 9 | `mistake_main_args.om` |
| `while c bound 9223372036854775808` (or `bound 0`; at `e5b32567` also `bound 1000000`) | a bound 1..9223372036854775807 (1..999999 at `e5b32567`) | error 8 | `mistake_bound_range.om` |
| `ir` unit with `while c bound 1000001` | an IR bound 1..1000000 | error 8 | `mistake_ir_bound.om` |
| a scan `while lt q e bound 70` where `e` comes from outside input (111 letters) | a length check before the loop, or an early exit below the bound (`if gt q 64` / `ret 0`) | trap 4, exit 104 (a run, not a compile refusal) | `mistake_bound_input.om`, `bound_input_guard.om` |
| `a = new uchar n 0` | a literal or `const` length | error 16 | `mistake_new_var_len.om` |
| `free a` | nothing: no heap | error 9 | `mistake_free.om` |
| `len = ...` | another name | error 16 | `mistake_reserved_name.om` |
| `neg = ...` or `text neg "a"` | another name: `neg` is the negation word | error 16 | `mistake_neg_name.om` |
| `fresh = ...` in an `om2` unit (also `out`, `seal`, `open`) | another name; these four are reserved only in OM-2 mode, so a small test without `om2` compiles and hides it. `view` and `edit` are error 16 in both modes. `layout` is not error 16 at all: plain mode compiles it, and in OM-2 mode a line that starts with `layout` is read as a layout declaration, which inside a function sits after the first `fn` and so is error 29 | error 16 | `mistake_om2_word_name.om`, `mistake_om2_word_out.om`, `mistake_om2_word_seal.om`, `mistake_om2_word_open.om`, `mistake_word_view.om`, `mistake_word_edit.om`, `mistake_om2_word_layout.om`, `om2_word_plain.om`, `layout_word_plain.om` |
| `layout NAME SIZE` block written below `main` or another `fn` | move the block above the first `fn` (a `struct` there is error 9 instead) | error 29 on the `layout` line | `mistake_om2_layout_late.om` |
| `field tag uchar 0 at 0 little` (COUNT 0) | leave COUNT out for one element, or give 1..4096 | error 29 on the `field` line | `mistake_om2_layout_zero_count.om` |
| a bare call `f 1` with a result | `v = f 1` | error 7 | `mistake_value_stmt.om` |
| a 7th parameter | a struct or an array | error 9 | `mistake_seven_params.om` |
| 2 `view T *` plus 5 scalars (9 slots in OM-2) | a sized view, a struct, or fewer scalars (limit 8 in OM-2 program mode, 6 in OM-1 / function mode) | error 9 | `mistake_om2_param_slots.om` |
| `emit buf` with `buf` a global | name the global inside the function | error 19 | `err19_global_arg.om` |
| `a view uchar 8` given a 16-element array | the exact length, or OM-2 `view uchar *` | error 7 | `mistake_param_length.om` |
| `trap 15` | `trap 1` .. `trap 14` | error 8 | `mistake_trap_range.om` |
| `struct` after a `fn` | every `struct` before the first `fn` | error 9 | `mistake_struct_after_fn.om` |
| `rotr` or hex without `om2` | an `om2` first line | error 3 | `mistake_om1_rotr.om` |
| `0X10` or `0xFF` | `0x10`, `0xff` | error 6 | `mistake_om2_upper_hex.om` |
| `int 0xffffffff` | `int -1` | error 8 | `mistake_om2_int_hex.om` |
| `part` of a global passed to `edit` | `part` of a local (read-only `view` of a fixed global is allowed in OM-2) | error 19 | `mistake_om2_part_global.om` |
| `part` to a sized parameter | an unsized `view T *` parameter | error 7 | `mistake_om2_part_sized.om` |
| `s = part a 0 2` | `part` only as an argument | error 9 | `mistake_om2_part_statement.om` |
| `if and lt i n eq get a i 0` (C short circuit) | an outer `if lt i n` | trap 3, exit 103 | `mistake_short_circuit.om` |

## 13. Known compiler defects at the pin

- **`bitcast` across signedness below 64 bits:** rechecked 2026-11-11 with omc `f4fa7951…` and again
  with omc `c52e986e…` (exit 7 both times, from one program testing all three): `uint 4294967295` to `int` compares
  equal to -1 and adding 2 returns 1, and `int -1` to `uint` compares equal to 4294967295. Those
  two cases were wrong at omc `2c824805` (not equal; adding 2 trapped 1). `ushort`/`short`,
  `uchar`/`byte` and `f32` to `int` were not retested on 2026-10-29. Do not assume they are fixed.
  Decode signed values arithmetically when you have not measured the pair
  ([`examples/wire_le.om`](../../examples/wire_le.om)).
- **Empty text through `view uchar *`** (omega-mv issue #775): reproduced on 2026-11-04 with omc
  `2c824805`: `om2`, `text e ""`, `fn n a view uchar * to ulong` / `ret len a`, `ret int n e` exits
  28 (60 with one more 32-byte text). Pass `part e 0 0`
  ([`examples/empty_text_part.om`](../../examples/empty_text_part.om)).
- **`and`/`or` are eager:** `if and gt n 0 eq get a sub n 1 13` traps 3 when `n` is 0. Guard an
  index with a nested `if`.
- **Function names:** a name of 9..63 bytes is not a keyword by its first 8 bytes. `continue_x`
  compiles and returns 7 ([`examples/defect_keyword_prefix.om`](../../examples/defect_keyword_prefix.om)).
  An exact keyword (`fn continue`) is still error 16. At omc `2c824805`, `continue_x` was error 16.
- OMEGESE 9.9 lists `+ - * /` for floats; the compiler refuses them. Write `add sub mul div`.

## 14. Example index

All in [`examples/`](../../examples/); each `NAME.om` has `NAME.expect` (compile status, exit status
or stderr line) and, when it prints, `NAME.stdout` with the exact bytes. Wolfram checks of the
arithmetic expectations are in [`examples/WOLFRAM.md`](../../examples/WOLFRAM.md).

- Start here: `hello`, `exit_status`, `print_decimal`, `functions`, `loops`, `arrays`, `text`.
- Arithmetic: `int_arith`, `int_bits_and`, `unsigned_wrap`, `checked_conv`, `float_arith`,
  `float_to_int`, `consts`.
- Data: `globals`, `structs`, `wire_le`.
- I/O: `stdin_count`, `echo_args`, `env_read`, `tmp_files`.
- Traps: `trap1_overflow` .. `trap7_shift`, `trap_code`.
- OM-2 and contracts: `om2_tour`, `om2_views`, `om2_hex_rotr`, `om2_part_trap`, `om2_param_slots`,
  `om2_word_plain`, `layout_word_plain`, `contracts_ok`, `contract_requires`, `contract_ensures`,
  `contract_invariant`, `contract_release`.
- Regression guards: `empty_text_part`, `defect_keyword_prefix`, `bound_input_guard`.
- Refusals: `err01_input` .. `err30_contract`, `mistake_*`.
