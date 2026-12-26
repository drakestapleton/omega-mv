#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/uncol/test_rv64_go_gaps.sh -- Focused gate for RV64 recursion (#7) and Go := lexical scoping (#9).
# Usage: sh seed/uncol/test_rv64_go_gaps.sh [path/to/omc]
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
OMC="${1:-$ROOT/seed/out/omc}"
case "$OMC" in
  /*) ;;
  *) OMC="$PWD/$OMC" ;;
esac
[ -x "$OMC" ] || { echo "FAIL missing executable omc: $OMC" >&2; exit 2; }

GO_BIN="${GO_BIN:-$HOME/.local/bin/go}"
RUSTC_BIN="${RUSTC_BIN:-$HOME/.cargo/bin/rustc}"

TMP=$(mktemp -d "${TMPDIR:-/tmp}/rv64-go-gaps.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM

PASS=0
FAIL=0

fail_case() {
  echo "FAIL $*" >&2
  FAIL=$((FAIL + 1))
}

pass_case() {
  echo "PASS $*"
  PASS=$((PASS + 1))
}

run_bin() {
  tgt="$1"
  bin="$2"
  case "$tgt" in
    a64linux) timeout 30 "$bin" ;;
    x86linux) timeout 30 qemu-x86_64 "$bin" ;;
    rv64)     timeout 30 qemu-riscv64 "$bin" ;;
  esac
}

check_prog() {
  name="$1"
  mode="$2"
  src="$3"
  want="$4"
  printf '%b' "$src" > "$TMP/$name.src"
  for tgt in a64linux x86linux rv64; do
    rm -f "$TMP/$name.$tgt"
    set +e
    if [ -n "$mode" ]; then
      timeout 60 "$OMC" --mode "$mode" --target "$tgt" --out "$TMP/$name.$tgt" < "$TMP/$name.src" > "$TMP/$name.$tgt.out" 2> "$TMP/$name.$tgt.err"
    else
      timeout 60 "$OMC" --target "$tgt" --out "$TMP/$name.$tgt" < "$TMP/$name.src" > "$TMP/$name.$tgt.out" 2> "$TMP/$name.$tgt.err"
    fi
    crc=$?
    set -e
    if [ "$crc" -ne 0 ]; then
      fail_case "$name [$tgt] compile rc=$crc err=$(cat "$TMP/$name.$tgt.err")"
      continue
    fi
    chmod 755 "$TMP/$name.$tgt"
    set +e
    run_bin "$tgt" "$TMP/$name.$tgt"
    got=$?
    set -e
    if [ "$got" = "$want" ]; then
      pass_case "$name [$tgt] = $got"
    else
      fail_case "$name [$tgt] got=$got want=$want"
    fi
  done
}

check_go() {
  name="$1"
  body="$2"
  want="$3"
  if [ -x "$GO_BIN" ]; then
    printf 'package main\nimport "os"\n%s\nfunc main() { os.Exit(run()) }\n' "$(printf '%b' "$body" | sed 's/func main()/func run()/')" > "$TMP/go_${name}_ref.go"
    timeout 30 "$GO_BIN" build -o "$TMP/go_${name}_ref" "$TMP/go_${name}_ref.go"
    set +e
    "$TMP/go_${name}_ref"
    ref_rc=$?
    set -e
    if [ "$ref_rc" != "$want" ]; then
      fail_case "go_${name} reference go mismatch: ref=$ref_rc want=$want"
    fi
  fi
  check_prog "go_$name" go "${body}\n" "$want"
}

check_refuse_rc() {
  name="$1"
  want_rc="$2"
  want_pat="$3"
  src="$4"
  shift 4
  printf '%b' "$src" > "$TMP/$name.src"
  set +e
  timeout 30 "$OMC" "$@" < "$TMP/$name.src" > "$TMP/$name.out" 2> "$TMP/$name.err"
  got_rc=$?
  set -e
  out_sz=$(wc -c < "$TMP/$name.out" | tr -d ' ')
  if [ "$got_rc" != "$want_rc" ] || [ "$out_sz" != "0" ]; then
    fail_case "$name got_rc=$got_rc want_rc=$want_rc out_sz=$out_sz err=$(cat "$TMP/$name.err")"
    return
  fi
  if [ -n "$want_pat" ] && ! grep -q "$want_pat" "$TMP/$name.err"; then
    fail_case "$name missing diagnostic /$want_pat/ in: $(cat "$TMP/$name.err")"
    return
  fi
  pass_case "$name refused rc=$got_rc err=$(cat "$TMP/$name.err")"
}

# Rust nests block comments. C stops at the first closing delimiter.
check_prog rs_nested_comment rust 'fn main() -> u64 { /* outer /* inner */ return 91; // */\nreturn 7; }\n' 7
check_prog c_flat_comment c 'int main(void) { /* outer /* inner */ return 91; // */\nreturn 7; }\n' 91
check_refuse_rc rs_open_outer 61 'error 3: unclosed' 'fn main() -> u64 { /* outer /* inner */ return 91; }\n' --mode rust --target a64linux
check_refuse_rc rs_overlap 61 'error 3: unclosed' 'fn main() -> u64 { /*/*/ return 91; }\n' --mode rust --target a64linux

# Gap 1: RV64 self-recursion, forward calls, mutual recursion, and multi-language fib
check_prog c_fib10 c 'uint64_t fib(uint64_t n) { if (n <= 1) { return n; } return fib(n - 1) + fib(n - 2); }\nint main(void) { return (int)(fib(10) & 255); }\n' 55
check_prog c_fib11 c 'uint64_t fib(uint64_t n) { if (n <= 1) { return n; } return fib(n - 1) + fib(n - 2); }\nint main(void) { return (int)(fib(11) & 255); }\n' 89
check_prog c_fwd c 'int main(void) { return (int)helper(21); }\nuint64_t helper(uint64_t x) { return x * 2; }\n' 42
check_prog c_mut c 'uint64_t is_odd(uint64_t n) { if (n == 0) { return 0; } return is_even(n - 1); }\nuint64_t is_even(uint64_t n) { if (n == 0) { return 1; } return is_odd(n - 1); }\nint main(void) { return (int)(is_even(10) * 10 + is_odd(9) * 3); }\n' 13
check_prog om_fib10 '' 'om2\nfn fib n ulong to ulong\nif le n 1\nret n\nend\nret add fib sub n 1 fib sub n 2\nend\nfn main to int\nret int and fib 10 255\nend\n' 55
check_prog om_fwd '' 'om2\nfn main to int\nret int helper 21\nend\nfn helper x ulong to ulong\nret mul x 2\nend\n' 42
check_prog om_mut '' 'om2\nfn is_odd n ulong to ulong\nif eq n 0\nret 0\nend\nret is_even sub n 1\nend\nfn is_even n ulong to ulong\nif eq n 0\nret 1\nend\nret is_odd sub n 1\nend\nfn main to int\nret int add mul is_even 10 10 mul is_odd 9 3\nend\n' 13
check_prog om_sum200 '' 'om2\nfn sum n ulong acc ulong to ulong\nif eq n 0\nret acc\nend\nret sum sub n 1 add acc n\nend\nfn main to int\nif eq sum 200 0 20100\nret 1\nend\nret 0\nend\n' 1
check_prog om_rec6 '' 'om2\nfn acc a ulong b ulong c ulong d ulong e ulong f ulong to ulong\nif eq a 0\nret add add add add b c d e f\nend\nret acc sub a 1 add b 1 add c 2 add d 3 add e 4 add f 5\nend\nfn main to int\nif eq acc 5 0 0 0 0 0 75\nret 1\nend\nret 0\nend\n' 1
check_prog go_fib10 go 'func fib(n int) int { if n <= 1 { return n }; return fib(n - 1) + fib(n - 2) }\nfunc main() int { return fib(10) }\n' 55
check_prog py_fib10 python 'def fib(n):\n    if n <= 1:\n        return n\n    return fib(n - 1) + fib(n - 2)\ndef main():\n    return fib(10)\n' 55
check_prog rs_fib10 rust 'fn fib(n: u64) -> u64 { if n <= 1 { return n; } return fib(n - 1) + fib(n - 2); }\nfn main() -> u64 { return fib(10); }\n' 55
check_prog js_fib10 js 'function fib(n) { if (n <= 1) { return n; } return fib(n - 1) + fib(n - 2); }\nfunction main() { return fib(10); }\n' 55
check_prog zig_fib10 zig 'fn fib(n: u64) u64 { if (n <= 1) { return n; } return fib(n - 1) + fib(n - 2); }\npub fn main() u64 { return fib(10); }\n' 55
check_prog lean_fib10 lean 'def fib (n : UInt64) : UInt64 :=\n  if n <= 1 then n else fib (n - 1) + fib (n - 2)\ndef main : Int := (fib 10 &&& 255)\n' 55

# Gap 1 negative controls: undefined identifiers + strict explicit ir mode
check_refuse_rc om_undef_rv64 3 'line 3: error 3' 'om2\nfn main to int\nret int bogus 1\nend\n' --target rv64 --out "$TMP/u1.rv64"
check_refuse_rc ir_self_strict 3 'line 3: error 3' 'ir\nfn f n ulong to ulong\nret f n\nend\n'
check_refuse_rc ir_fwd_strict 3 'line 3: error 3' 'ir\nfn f to ulong\nret g\nend\nfn g to ulong\nret 1\nend\n'
check_refuse_rc ir_rv64_self_strict 3 'line 3: error 3' 'ir\nfn f n ulong to ulong\nret f n\nend\n' --target rv64 --out "$TMP/u2.rv64"

# Go predeclared aliases retain width and signedness, including function calls.
check_go alias_byte 'func main() int { var a byte = 255; a = a + 8; return int(a) }' 7
check_go alias_rune 'func main() int { var n int64 = 4294967295; var r rune = rune(n); if r == -1 { return 7 }; return 1 }' 7
check_go alias_uptr 'func main() int { var p uintptr = 4294967303; if p > 4294967295 { return int(p & 255) }; return 1 }' 7
check_go alias_call 'func f(x rune) byte { return byte(x) }\nfunc main() int { var r rune = -249; return int(f(r)) }' 7
check_go alias_shadow 'func byte(x int) int { return x + 3 }\nfunc main() int { return byte(4) }' 7
check_refuse_rc rs_no_rune 61 'syntax' 'fn main() -> i32 { let a: rune = 7; return a; }' --mode rust --target a64linux
check_go alias_byte_fn 'func u_gof0(x int) int { return x + 1 }\nfunc main() int { return byte(u_gof0(3)) }\nfunc byte(x int) int { return x + 3 }' 7
check_go alias_bool_fn 'func bool(x int) int { return x + 2 }\nfunc byte(x int) int { return x + 3 }\nfunc main() int { return bool(byte(2)) }' 7
check_go alias_byte_arg 'func f(byte int) int { return byte + 3 }\nfunc main() int { return f(4) }' 7
check_go alias_byte_local 'func main() int { u_v0 := 3; byte := 4; return u_v0 + byte }' 7
check_go alias_rune_scope 'func main() int { if true { rune := 3; if rune != 3 { return 1 } }; return int(rune(7)) }' 7
check_go alias_rune_arg 'func narrow(rune int) rune { return 7 }\nfunc main() int { return int(narrow(4)) }' 7
check_refuse_rc go_local_not_cast 61 'unsupported' 'func main() int { rune := 2; return rune(7) }' --mode go --target a64linux --emit-om2
check_refuse_rc go_local_not_type 61 'syntax' 'func main() int { rune := 2; var a rune = 7; return a }' --mode go --target a64linux --emit-om2
check_refuse_rc go_fn_not_type 61 'syntax' 'func rune(x int) int { return x }\nfunc main() int { var x rune = 7; return x }' --mode go --target a64linux --emit-om2
check_refuse_rc go_missing_type_init 61 'syntax' 'func main() int { var a; return 7 }' --mode go --target a64linux --emit-om2
for go_tgt in a64linux x86linux rv64; do
  check_refuse_rc "go_param_not_cast_$go_tgt" 61 'unsupported' 'func f(rune int) int { return rune(3) }\nfunc main() int { return f(7) }' --mode go --target "$go_tgt"
  check_refuse_rc "go_param_not_type_$go_tgt" 61 'tok=byte' 'func f(byte int) int { var b byte = 7; return b }\nfunc main() int { return f(7) }' --mode go --target "$go_tgt"
done
check_go alias_inferred 'func main() int { var a = 7; return a }' 7

# Gap 2: Go := lexical block scoping (matched against real go 1.27.4 when present)
check_go if_shadow 'func main() int { x := 1; if true { x := 5; x += 1; if x != 6 { return 99 } }; return x }' 1
check_go else_shadow 'func main() int { x := 1; if false { x := 2; if x != 2 { return 98 } } else { x := 5; x += 1; if x != 6 { return 99 } }; return x }' 1
check_go if_reassign 'func main() int { x := 1; if true { x = 5; x += 1 }; return x }' 6
check_go rhs_outer 'func main() int { x := 1; if true { x := x + 10; if x != 11 { return 99 } }; return x }' 1
check_go for_body_shadow 'func main() int { x := 1; s := 0; for i := 0; i < 3; i++ { x := 10; x += i; s += x }; return x * 100 + s }' 133
check_go for_ivar_shadow 'func main() int { i := 9; s := 0; for i := 0; i < 3; i++ { s += i }; return i * 10 + s }' 93
check_go nested_blocks 'func main() int { x := 1; if true { x := 2; if true { x := 3; x += 1; if x != 4 { return 98 } }; if x != 2 { return 99 } }; return x }' 1
check_go param_shadow 'func f(x int) int { if true { x := 7; x += 1; if x != 8 { return 99 } }; return x }\nfunc main() int { return f(4) }' 4
check_go sibling_types 'func main() int { if true { x := 5; if x != 5 { return 98 } }; if true { x := true; if !x { return 99 } }; return 7 }' 7
check_go var_shadow 'func main() int { x := 1; if true { var x int = 5; x += 1; if x != 6 { return 99 } }; return x }' 1
check_go for_step_inner 'func main() int { i := 8; s := 0; for i := 0; i < 4; i += 2 { if true { i := 50; s += i }; s += i }; return i * 100 + s }' 134
check_go guard_ret_shadow 'func main() int { x := 1; if false { x := 5; return x }; return x }' 1
check_refuse_rc go_inner_out_of_scope 3 'error 3' 'func main() int { if true { y := 5 }; return y }\n' --mode go --target a64linux --out "$TMP/go_oos.a64"

# Go fixed-width arithmetic. Compare with the host Go toolchain when installed.
check_go wrap_add 'func main() int { var a int32 = 2147483647; a = a + 1; if a == -2147483648 { return 11 }; return 22 }' 11
check_go wrap_sub 'func main() int { var a int32 = -2147483648; a -= 1; if a == 2147483647 { return 11 }; return 22 }' 11
check_go wrap_lhs 'func main() int { var a int32 = 2147483647; if 1 + a == -2147483648 { return 11 }; return 22 }' 11
check_go wrap_inc 'func main() int { var a int32 = 2147483647; a++; if a == -2147483648 { return 11 }; return 22 }' 11
check_go wrap_negative 'func main() int { var a int32 = -2147483648; if a + -1 == 2147483647 { return 11 }; return 22 }' 11
check_go shift_width 'func main() int { var x uint64 = 1; var y uint64 = x << 64; return int(y & 255) }' 0
check_go shift_var 'func sh(n uint32) uint32 { var x uint32 = 1; return x << n }\nfunc main() int { return int(sh(32) & 255) }' 0
check_go shift_wide_count 'func sh(n uint64) uint32 { var x uint32 = 15; return x >> n }\nfunc main() int { return int(sh(4294967296)) }' 0
check_go shift_below_width 'func main() int { var x uint32 = 1; var n uint32 = 31; if x << n == 2147483648 { return 11 }; return 22 }' 11
check_go shift_wide_right 'func main() int { var x uint64 = 127; var n int32 = 65; return int(x >> n) }' 0
check_refuse_rc go_neg_shift 61 '' 'func main() int { var x uint32 = 1; return int(x << -1) }' --mode go --target rv64
check_prog go_negative_count_trap go 'func sh(n int32) uint32 { var x uint32 = 1; return x << n }\nfunc main() int { return int(sh(-1)) }' 105

# Rust shadowing and typed negation across the same three native targets.
if [ -x "$RUSTC_BIN" ]; then
  printf 'fn main() { let x: i64 = 1; if true { let x: i64 = 5; let y = x + 1; if y != 6 { std::process::exit(99); } } std::process::exit(x as i32); }\n' > "$TMP/rs_if_ref.rs"
  timeout 30 "$RUSTC_BIN" -o "$TMP/rs_if_ref" "$TMP/rs_if_ref.rs"
  set +e
  "$TMP/rs_if_ref"
  rs_want=$?
  set -e
  printf 'fn main() -> i64 { let x: i64 = 1; if true { let x: i64 = 5; let y = x + 1; if y != 6 { return 99; } } return x; }\n' > "$TMP/rs_if.rs"
  timeout 30 "$OMC" --mode rust --target a64linux --out "$TMP/rs_if.a64" < "$TMP/rs_if.rs"
  chmod 755 "$TMP/rs_if.a64"
  set +e
  "$TMP/rs_if.a64"
  rs_got=$?
  set -e
  if [ "$rs_got" = "$rs_want" ]; then
    pass_case "rust_if_shadow [a64linux] rustc=$rs_want"
  else
    fail_case "rust_if_shadow [a64linux] got=$rs_got rustc=$rs_want"
  fi
fi
check_prog rs_bang_i32 rust 'fn f(x: i32) -> i32 { return (!x) + 10; } fn main() -> i32 { return f(5); }' 4
check_prog rs_bang_u32 rust 'fn f(x: u32) -> u32 { return !x; } fn main() -> i32 { if f(5) == 4294967290 { return 11; } return 22; }' 11
check_prog rs_bang_u64 rust 'fn f(x: u64) -> u64 { return !x; } fn main() -> i32 { if f(0) > 4294967295 { return 11; } return 22; }' 11
check_prog rs_bang_bool rust 'fn f(x: bool) -> bool { return !x; } fn main() -> i32 { if f(false) && !f(true) { return 11; } return 22; }' 11
check_prog rs_range_outer rust 'fn main() -> i32 { let i: u64 = 9; for i in 0..3 { let _y: u64 = i; } return i as i32; }' 9
check_prog rs_range_bounds rust 'fn main() -> i32 { let i: u64 = 3; let mut s: u64 = 0; for i in 0..i { s += i; } return (s + i) as i32; }' 6
check_prog rs_nested_range rust 'fn main() -> i32 { let mut s: u64 = 0; for i in 0..3 { for i in 0..2 { s += i; } s += i; } return s as i32; }' 6
check_prog rs_body_shadow rust 'fn main() -> i32 { let mut s: u64 = 0; for i in 0..3 { let i: u64 = i + 10; s += i; } return s as i32; }' 33
check_prog rs_signed_range rust 'fn main() -> i32 { let mut s: i32 = 0; for i in -2..2 { s += i; } return s + 10; }' 8
check_prog rs_range_max rust 'fn main() -> i32 { let endval: u64 = 18446744073709551615; let mut n: i32 = 0; for i in endval..=endval { n += 1; if n > 1 { return 99; } } return n; }' 1
check_prog rs_range_control rust 'fn main() -> i32 { let i: u64 = 9; let mut s: u64 = 0; for i in 0..=5 { if i == 1 { continue; } if i == 4 { break; } s += i; } return (s + i) as i32; }' 14
check_prog rs_bang_wide rust 'fn flip() -> u64 { return !4294967296; } fn main() -> i32 { if flip() == 18446744069414584319 { return 11; } return 22; }' 11
check_prog rs_range_signed_max rust 'fn main() -> i32 { let m: i64 = 9223372036854775807; let mut n: i32 = 0; for i in m..=m { n += 1; if n > 1 { return 99; } } return n; }' 1
check_prog rs_range_empty rust 'fn main() -> i32 { let mut n: i32 = 0; for i in 3..=1 { n += 1; } return n; }' 0
check_prog rs_bang_narrow rust 'fn main() -> i32 { let x: u8 = !0; return x as i32; }' 255
check_refuse_rc rs_mixed_bounds 61 'unsupported' 'fn main() -> i32 { let x: u64 = 18446744073709551615; let y: i64 = 1; for i in x..y { return 11; } return 22; }' --mode rust --target a64linux
check_refuse_rc rs_range_leak 61 'undeclared' 'fn main() -> i32 { for i in 0..3 {} return i as i32; }' --mode rust --target rv64
check_refuse_rc rs_range_mut 61 'immutable' 'fn main() -> i32 { for i in 0..3 { i = 7; } return 0; }' --mode rust --target rv64
check_refuse_rc rs_bang_float 61 '' 'fn main() -> i32 { let f: f64 = 1.0; if !f { return 2; } return 1; }' --mode rust --target a64linux
check_prog rs_same_blk_shadow rust 'fn main() -> i64 { let x: i64 = 1; let x: i64 = x + 5; return x; }\n' 6
check_prog rs_if_reassign rust 'fn main() -> i64 { let mut x: i64 = 1; if true { x = 5; x += 1; } return x; }\n' 6

echo "RV64_GO_GAPS pass=$PASS fail=$FAIL omc=$OMC"
[ "$FAIL" -eq 0 ]
