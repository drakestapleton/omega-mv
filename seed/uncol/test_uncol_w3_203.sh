#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/uncol/test_uncol_w3_203.sh -- Regression gate for omega-203 Wave 3 UNCOL fixes:
#   RT-S0-01: JS % exact IEEE-754 fmod reduction (a64linux, x86linux, wasm)
#   RT-S0-02: Lean Nat ascription and unary negation rejections
#   RT-S0-03: Rust untyped integer range loop var defaults to i32
#   RT-S1-04..06: Go narrow/signed shifts and int32 wrapping multiply
#   RT-S1-07: Lean Bool ascription unwrap
#   RT-S1-08: Python wide literal multiply constant folding and bigint bindings
#   RT-S2-07: Nat recursion
# Pure POSIX /bin/sh.

set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
OMC="${1:-$ROOT/seed/out/omc}"
case "$OMC" in
  /*) ;;
  *) OMC="$PWD/$OMC" ;;
esac

[ -x "$OMC" ] || { echo "UNCOL_W3_203 FAIL missing executable compiler: $OMC" >&2; exit 2; }
command -v qemu-x86_64 >/dev/null 2>&1 || { echo "UNCOL_W3_203 FAIL missing qemu-x86_64" >&2; exit 2; }
command -v qemu-riscv64 >/dev/null 2>&1 || { echo "UNCOL_W3_203 FAIL missing qemu-riscv64" >&2; exit 2; }
command -v node >/dev/null 2>&1 || { echo "UNCOL_W3_203 FAIL missing node" >&2; exit 2; }

TMP=$(mktemp -d "${TMPDIR:-/tmp}/uncol-w3-203.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM

PASS=0
fail() {
  printf 'UNCOL_W3_203 FAIL %s\n' "$*" >&2
  exit 1
}
pass() {
  PASS=$((PASS + 1))
  printf 'PASS [uncol-w3-203] %s\n' "$*"
}

run_wasm() {
  node -e '
const fs = require("fs");
const b = fs.readFileSync(process.argv[1]);
if (!WebAssembly.validate(b)) process.exit(91);
console.log(new WebAssembly.Instance(new WebAssembly.Module(b)).exports.main());
' "$1"
}

check_targets() {
  nm="$1"
  md="$2"
  src="$3"
  exp="$4"
  tgts="$5"
  printf '%s\n' "$src" > "$TMP/$nm.$md"
  for tgt in $tgts; do
    out="$TMP/${nm}_${tgt}"
    rm -f "$out"
    timeout 30 "$OMC" --mode "$md" --target "$tgt" --out "$out" < "$TMP/$nm.$md" >"$TMP/so" 2>"$TMP/se" \
      || fail "$nm ($tgt): compile failed: $(cat "$TMP/se")"
    [ ! -s "$TMP/so" ] || fail "$nm ($tgt): unexpected stdout"
    if [ "$tgt" = "wasm" ]; then
      w=$(run_wasm "$out" 2>"$TMP/we") || fail "$nm (wasm): runtime failed: $(cat "$TMP/we")"
      [ "$w" = "$exp" ] || fail "$nm (wasm): got=$w expected=$exp"
    else
      chmod +x "$out"
      rc=0
      case "$tgt" in
        a64linux) timeout 15 "$out" >/dev/null 2>"$TMP/re" || rc=$? ;;
        x86linux) timeout 15 qemu-x86_64 "$out" >/dev/null 2>"$TMP/re" || rc=$? ;;
        rv64) timeout 15 qemu-riscv64 "$out" >/dev/null 2>"$TMP/re" || rc=$? ;;
      esac
      [ "$rc" -eq "$exp" ] || fail "$nm ($tgt): rc=$rc expected=$exp"
    fi
  done
  pass "$nm ($exp across $tgts)"
}

check_reject() {
  nm="$1"
  md="$2"
  src="$3"
  printf '%s\n' "$src" > "$TMP/$nm.$md"
  rc=0
  timeout 15 "$OMC" --mode "$md" --emit-om2 < "$TMP/$nm.$md" >"$TMP/so" 2>"$TMP/se" || rc=$?
  [ "$rc" -eq 61 ] || fail "$nm: expected rc=61, got rc=$rc stdout=$(cat "$TMP/so") stderr=$(cat "$TMP/se")"
  [ ! -s "$TMP/so" ] || fail "$nm: expected empty stdout on rejection"
  grep -q 'line ' "$TMP/se" || fail "$nm: expected line-located diagnostic, got: $(cat "$TMP/se")"
  pass "$nm (rejected rc=$rc)"
}

check_reject_target() {
  nm="$1"
  md="$2"
  tgt="$3"
  src="$4"
  printf '%s\n' "$src" > "$TMP/$nm.$md"
  rc=0
  timeout 15 "$OMC" --mode "$md" --target "$tgt" --out "$TMP/${nm}_${tgt}" < "$TMP/$nm.$md" >"$TMP/so" 2>"$TMP/se" || rc=$?
  [ "$rc" -ne 0 ] || fail "$nm ($tgt): expected rejection, got rc=0"
  pass "$nm ($tgt rejected rc=$rc)"
}

check_elf_trap() {
  nm="$1"
  md="$2"
  src="$3"
  exp="$4"
  tgts="$5"
  printf '%s\n' "$src" > "$TMP/$nm.$md"
  for tgt in $tgts; do
    out="$TMP/${nm}_${tgt}"
    rm -f "$out"
    timeout 30 "$OMC" --mode "$md" --target "$tgt" --out "$out" < "$TMP/$nm.$md" >"$TMP/so" 2>"$TMP/se" \
      || fail "$nm ($tgt): compile failed: $(cat "$TMP/se")"
    chmod +x "$out"
    rc=0
    case "$tgt" in
      a64linux) timeout 15 "$out" >/dev/null 2>"$TMP/re" || rc=$? ;;
      x86linux) timeout 15 qemu-x86_64 "$out" >/dev/null 2>"$TMP/re" || rc=$? ;;
      rv64) timeout 15 qemu-riscv64 "$out" >/dev/null 2>"$TMP/re" || rc=$? ;;
    esac
    [ "$rc" -eq "$exp" ] || fail "$nm ($tgt): trap rc=$rc expected=$exp"
  done
  pass "$nm (trap rc=$exp across $tgts)"
}

FOUR="a64linux x86linux rv64 wasm"
ELF3="a64linux x86linux rv64"
JS_TGTS="a64linux x86linux rv64 wasm"

# 1. RT-S0-01: JS % exact IEEE-754 fmod reduction
check_targets rts001_js_1e20 js 'function main() { if (1e20 % 3 === 1) { return 11; } return 22; }' 11 "$JS_TGTS"
check_targets rts001_js_n1e20 js 'function main() { if (-1e20 % 3 === -1) { return 11; } return 22; }' 11 "$JS_TGTS"
check_targets rts001_js_1e16_3 js 'function main() { if (1e16 % 3 === 1) { return 11; } return 22; }' 11 "$JS_TGTS"
check_targets rts001_js_1e16_01 js 'function main() { if (1e16 % 0.1 === 0.04488848768742176) { return 11; } return 22; }' 11 "$JS_TGTS"
check_targets rts001_js_1e10_01 js 'function main() { if (1e10 % 0.1 === 0.09999944488848769) { return 11; } return 22; }' 11 "$JS_TGTS"
check_targets rts001_js_100_03 js 'function main() { if (100 % 0.3 === 0.1000000000000037) { return 11; } return 22; }' 11 "$JS_TGTS"
check_targets rts001_js_neg js 'function main() { if (-7 % 3 === -1 && 7 % -3 === 1 && -5.5 % 2 === -1.5) { return 11; } return 22; }' 11 "$JS_TGTS"
check_targets rts001_js_nzero js 'function main() { let r = -4 % 2; if (r === 0 && 1 / r === -Infinity) { return 11; } return 22; }' 11 "$JS_TGTS"
check_targets rts001_js_pzero js 'function main() { let r = 4 % 2; if (r === 0 && 1 / r === Infinity) { return 11; } return 22; }' 11 "$JS_TGTS"
check_targets rts001_js_azero js 'function main() { let r = (-0) % 3; if (r === 0 && 1 / r === -Infinity) { return 11; } return 22; }' 11 "$JS_TGTS"
check_targets rts001_js_special js 'function main() { let a = 5 % 0; let b = Infinity % 2; let c = Infinity % Infinity; if (a !== a && b !== b && c !== c && (5 % Infinity) === 5) { return 11; } return 22; }' 11 "$JS_TGTS"
check_targets rts001_js_subnorm js 'function main() { let r1 = 1.5e-323 % 1e-323; let r2 = -1.5e-323 % 1e-323; if (r1 === 5e-324 && r2 === -5e-324 && (1 % 5e-324) === 0) { return 11; } return 22; }' 11 "$JS_TGTS"
check_targets rts001_js_huge js 'function main() { if (1e308 % 1e-308 === 3.498445546245627e-309) { return 11; } return 22; }' 11 "$JS_TGTS"

# 2. RT-S0-02 & RT-S1-07: Lean Nat ascription/negation and Bool ascription
check_reject rts002_ln_neg1 lean 'def main : Nat := (-1 : Nat)'
check_reject rts002_ln_int_var lean 'def f (x : Int) : Nat := (x : Nat)'
check_reject rts002_ln_int_sub lean 'def main : Nat := ((3 : Int) - 5 : Nat)'
check_reject rts002_ln_int_cast lean 'def main : Nat := ((-1 : Int) : Nat)'
check_reject rts002_ln_uneg1 lean 'def main : Nat := -(1 : Nat)'
check_reject rts002_ln_uneg3 lean 'def main : Int := (-(3 : Nat)) - 5'
check_reject rts002_ln_bool_nat lean 'def main : Nat := (true : Nat)'
check_reject rts002_ln_int_bool lean 'def main : Bool := (1 : Bool)'
check_targets rts002_ln_ok3 lean 'def main : Nat := (3 : Nat)' 3 "$FOUR"
check_targets rts002_ln_ok0 lean 'def main : Nat := (0 : Nat)' 0 "$FOUR"
check_targets rts002_ln_sat lean 'def main : Nat := (3 : Nat) - 5' 0 "$FOUR"
check_targets rts002_ln_nat_nat lean 'def main : Nat := ((3 : Nat) : Nat)' 3 "$FOUR"
check_targets rts002_ln_nat_int lean 'def main : Int := if (((3 : Nat) : Int) - 5) == -2 then 11 else 22' 11 "$FOUR"
check_targets rts002_ln_neg_as_int lean 'def main : Int := -((3 : Nat) : Int) + 10' 7 "$FOUR"

check_targets rts107_ln_if_bool lean 'def main : Int := if (1 == 2 : Bool) then 2 else 1' 1 "$FOUR"
check_targets rts107_ln_if_bool_t lean 'def main : Int := if (2 == 2 : Bool) then 7 else 1' 7 "$FOUR"
check_targets rts107_ln_def_bool lean 'def f : Bool := (1 == 2 : Bool)
def main : Int := if f then 2 else 11' 11 "$FOUR"

# 3. RT-S0-03: Rust untyped integer range loop var defaults to i32
check_targets rts003_not_zero_rs rust 'fn main() -> i32 { for i in 0..=0 { if !i < 0 { return 11; } } return 22; }' 11 "$FOUR"
check_targets rts003_rs_sum10 rust 'fn main() -> i32 { let mut s: i32 = 0; for i in 0..10 { s += i; } return s; }' 45 "$FOUR"
check_targets rts003_rs_neg rust 'fn main() -> i32 { let mut s: i32 = 0; for i in -3..=2 { s += i; } return s + 10; }' 7 "$FOUR"
check_targets rts003_rs_u64 rust 'fn main() -> i32 { let s: u64 = 0; let mut n: i32 = 0; for i in s..=2 { n += 1; } return n; }' 3 "$FOUR"
check_targets rts003_rs_usize rust 'fn main() -> i32 { let s: usize = 0; let mut n: i32 = 0; for i in s..5 { n += 1; } return n; }' 5 "$FOUR"
check_targets rts003_rs_u8_max rust 'fn main() -> i32 { let s: u8 = 254; let e: u8 = 255; let mut n: i32 = 0; for i in s..=e { n += 1; } return n; }' 2 "$FOUR"
check_targets rts003_rs_i64 rust 'fn main() -> i32 { let s: i64 = 0; let mut n: i32 = 0; for i in s..5 { n += 1; } return n; }' 5 "$FOUR"
check_targets rts003_rs_u64_max rust 'fn main() -> i32 { let s: u64 = 18446744073709551614; let e: u64 = 18446744073709551615; let mut n: i32 = 0; for i in s..=e { n += 1; } return n; }' 2 "$FOUR"
check_targets rts003_rs_wide_lit rust 'fn main() -> i32 { let mut n: i32 = 0; for i in 2147483647..=2147483648 { n += 1; } return n; }' 2 "$FOUR"

# 4. RT-S1-04..06: Go narrow/signed shifts and int32 wrapping multiply
check_targets rts104_go_byte_shl go 'package main
func main() int { var b byte = 1; var s uint = 8; return int(b << s) }' 0 "$FOUR"
check_targets rts104_go_byte_shl64 go 'package main
func main() int { var b byte = 1; var s uint = 64; return int(b << s) }' 0 "$FOUR"
check_targets rts104_go_byte_shr go 'package main
func main() int { var b byte = 255; var s uint = 8; return int(b >> s) }' 0 "$FOUR"
check_targets rts104_go_u16_shl go 'package main
func main() int { var w uint16 = 1; var s uint = 16; return int(w << s) }' 0 "$FOUR"
check_targets rts104_go_u16_shr go 'package main
func main() int { var w uint16 = 65535; var s uint = 16; return int(w >> s) }' 0 "$FOUR"
check_targets rts104_go_i8_shl7 go 'package main
func main() int { var x int8 = 1; var s uint = 7; if (x << s) == -128 { return 11 }; return 22 }' 11 "$FOUR"
check_targets rts104_go_i8_shr_neg go 'package main
func main() int { var x int8 = -5; var s uint = 8; if (x >> s) == -1 { return 11 }; return 22 }' 11 "$FOUR"
check_targets rts104_go_i8_shr_pos go 'package main
func main() int { var x int8 = 5; var s uint = 8; if (x >> s) == 0 { return 11 }; return 22 }' 11 "$FOUR"
check_targets rts104_go_i16_shl15 go 'package main
func main() int { var x int16 = 1; var s uint = 15; if (x << s) == -32768 { return 11 }; return 22 }' 11 "$FOUR"
check_targets rts104_go_i16_shr_neg go 'package main
func main() int { var x int16 = -5; var s uint = 16; if (x >> s) == -1 { return 11 }; return 22 }' 11 "$FOUR"
check_targets rts104_go_i32_shl32 go 'package main
func main() int { var x int32 = 1; var s uint = 32; return int(x << s) }' 0 "$FOUR"
check_targets rts104_go_i32_shl32c go 'package main
func main() int { var x int32 = 1; return int(x << 32) }' 0 "$FOUR"
check_targets rts104_go_i32_shl31 go 'package main
func main() int { var x int32 = 1; var s uint = 31; if (x << s) == -2147483648 { return 11 }; return 22 }' 11 "$FOUR"
check_targets rts104_go_i32_shl31c go 'package main
func main() int { var x int32 = 1; if (x << 31) == -2147483648 { return 11 }; return 22 }' 11 "$FOUR"
check_targets rts104_go_i32_shr_neg go 'package main
func main() int { var x int32 = -5; var s uint = 32; if (x >> s) == -1 { return 11 }; return 22 }' 11 "$FOUR"
check_targets rts104_go_i32_shr_pos go 'package main
func main() int { var x int32 = 5; var s uint = 32; if (x >> s) == 0 { return 11 }; return 22 }' 11 "$FOUR"
check_targets rts104_go_rune_shr go 'package main
func main() int { var r rune = -1; var s uint = 32; if (r >> s) == -1 { return 11 }; return 22 }' 11 "$FOUR"
check_targets rts105_go_i64_shl64 go 'package main
func main() int { var x int64 = 1; var s uint = 64; return int(x << s) }' 0 "$FOUR"
check_targets rts105_go_i64_shl63 go 'package main
func main() int { var x int64 = 1; var s uint = 63; if (x << s) < 0 { return 11 }; return 22 }' 11 "$FOUR"
check_targets rts105_go_i64_shl63c go 'package main
func main() int { var x int64 = 1; if (x << 63) < 0 { return 11 }; return 22 }' 11 "$FOUR"
check_targets rts105_go_i64_shr_neg go 'package main
func main() int { var x int64 = -5; var s uint = 64; if (x >> s) == -1 { return 11 }; return 22 }' 11 "$FOUR"
check_targets rts106_go_i32_mul_wrap go 'package main
func f(x int32) int32 { return x * 2 }
func main() int { if f(1073741824) == -2147483648 { return 11 }; return 22 }' 11 "$FOUR"
check_reject rts104_go_neg_shift_lit go 'package main
func main() int { var x int32 = 1; return int(x << -1) }'
check_elf_trap rts104_go_neg_shift_dyn go 'package main
func sh(n int32) int32 { var x int32 = 1; return x << n }
func main() int { return int(sh(-1)) }' 105 "$ELF3"

# 5. RT-S1-08: Python wide literal multiply constant folding and bigint bindings
check_targets rts108_py_mul_gt python 'def main() -> int:
    x = 3037000500 * 3037000500
    if x > 9000000000000000000:
        return 11
    return 22' 11 "$FOUR"
check_targets rts108_py_mul_eq python 'def main() -> int:
    x = 3037000500 * 3037000500
    if x == 9223372037000250000:
        return 11
    return 22' 11 "$FOUR"
check_targets rts108_py_mul_neg python 'def main() -> int:
    x = -3037000500 * 3037000500
    if x < -9000000000000000000:
        return 11
    return 22' 11 "$FOUR"
check_targets rts108_py_mul_cancel python 'def main() -> int:
    x = 3037000500 * 3037000500
    x = x - 3037000500 * 3037000500
    return x + 7' 7 "$FOUR"
check_targets rts108_py_mul_direct python 'def main() -> int:
    return (3037000500 * 3037000500) == 9223372037000250000' 1 "$FOUR"
check_targets rts108_py_mul_aug python 'def main() -> int:
    x = 3037000500 * 3037000500
    x += 1
    if x == 9223372037000250001:
        return 11
    return 22' 11 "$FOUR"
check_reject rts108_py_rej_ret_var python 'def main() -> int:
    x = 3037000500 * 3037000500
    return x'
check_reject rts108_py_rej_ret_expr python 'def main() -> int:
    return 3037000500 * 3037000500'
check_reject rts108_py_rej_cond_assign python 'def f(a: int) -> int:
    x = 3037000500 * 3037000500
    if a > 0:
        x = 5
    return x'

# 6. RT-S2-07: Nat recursion
check_targets rts207_ln_hfn lean 'def hfn (x y : Nat) : Nat := if x > 0 then hfn (x - 1) (y + 2) else y
def main : Int := (hfn 4 13) % 50' 21 "$FOUR"
check_targets rts207_ln_base lean 'def hfn (x y : Nat) : Nat := if x > 0 then hfn (x - 1) (y + 2) else y
def main : Int := (hfn 0 13) % 50' 13 "$FOUR"
# A malformed clause between declarations must not disappear during parsing.
check_reject rts207_ln_empty_term lean 'def identity (x : Nat) : Nat := x
termination_by
def main : Nat := identity 3'
check_reject rts207_ln_malformed_decreasing lean 'def identity (x : Nat) : Nat := x
decreasing_by )
def main : Nat := identity 3'

# 7. RT3-S0-01: Python for-range reusing wide bigint slot fails closed
check_reject rt3s001_py_range_bi python 'def main() -> int:
    x = 100000000000000000000
    for x in range(3):
        if x == 0:
            return 11
    return 22'
check_reject rt3s001_py_range0_bi python 'def main() -> int:
    x = 100000000000000000000
    for x in range(0):
        return 11
    if x == 100000000000000000000:
        return 11
    return 22'

# 8. RT3-S0-02 & RT3-S1-04: Lean saturating Nat sub ascription & invalid ascriptions
check_targets rt3s002_ln_nat_sub lean 'def main : Int :=
  if (1 - 3 : Nat) == 0 then 11 else 22' 11 "$FOUR"
check_targets rt3s002_ln_nat_sub_pos lean 'def main : Int :=
  if (5 - 2 : Nat) == 3 then 11 else 22' 11 "$FOUR"
check_targets rt3s002_ln_nat_sub_nest lean 'def main : Int :=
  if (((1 - 3) + 5) : Nat) == 5 then 11 else 22' 11 "$FOUR"
check_reject rt3s104_ln_bool_to_int lean 'def main : Int := (true : Int)'
check_reject rt3s104_ln_u32_to_nat lean 'def main : Nat := ((2 : UInt32) : Nat)'

# 9. RT3-S1-03 & RT3-S1-05: Go untyped-LHS shift & signed wrap
check_targets rt3s103_go_untyped_shl go 'package main
func main() int {
    var s uint = 32
    var x int32 = 1 << s
    return int(x)
}' 0 "$FOUR"
check_targets rt3s105_go_i32_div_neg go 'package main
func main() int {
    var a int32 = -2147483648
    var b int32 = -1
    if a/b == -2147483648 && -a == -2147483648 && a%b == 0 {
        return 11
    }
    return 22
}' 11 "$FOUR"
check_targets rt3s105_go_narrow_i64_wrap go 'package main
func main() int {
    var c int8 = 16
    var d int8 = 127
    var e int8 = -128
    var f int16 = 256
    var g int64 = 9223372036854775807
    var h int64 = -9223372036854775808
    var k int64 = -1
    var m int8 = -1
    var n int16 = -32768
    var p int16 = -1
    if c*c == 0 && d+1 == -128 && e-1 == 127 && e/m == -128 && e%m == 0 && f*f == 0 && n/p == -32768 && g+1 == -9223372036854775808 && h/k == -9223372036854775808 && h%k == 0 {
        return 11
    }
    return 22
}' 11 "$FOUR"
# Negative control: Go divide by zero must still trap (never silently return 0)
check_elf_trap rt3s105_go_i32_div0 go 'package main
func main() int {
    var a int32 = 10
    var b int32 = 0
    return int(a / b)
}' 102 "a64linux x86linux rv64"
check_elf_trap rt3s105_go_i64_div0 go 'package main
func main() int {
    var a int64 = 10
    var b int64 = 0
    return int(a / b)
}' 102 "a64linux x86linux rv64"
check_elf_trap rt3s105_go_i8_div0 go 'package main
func main() int {
    var a int8 = 10
    var b int8 = 0
    return int(a / b)
}' 102 "a64linux x86linux rv64"

# 10. RT3-S1-01/02/06/07: self-contained OSC1IR v9 binary probes
oir_check_23() {
  _name="$1"
  _file="$2"
  _modes="$3"
  for _m in $_modes; do
    case "$_m" in
      a64) _arg="--target a64linux" ;;
      x86) _arg="--target x86linux" ;;
      *) _arg="$_m" ;;
    esac
    set +e
    timeout 30 "$OMC" $_arg < "$_file" > "$TMP/oir.out" 2> "$TMP/oir.err"
    _rc=$?
    set -e
    if [ "$_rc" -ne 23 ]; then
      fail "$_name [$_arg] rc=$_rc want=23 err=$(cat "$TMP/oir.err")"
    fi
    if ! grep -q "class 23" "$TMP/oir.err"; then
      fail "$_name [$_arg] missing class 23 diagnostic: $(cat "$TMP/oir.err")"
    fi
  done
  pass "$_name (class 23 across $_modes)"
}

base64 -d <<'B64_M1' > "$TMP/tsize_wrap_minus1.bin"
T1NDMUlSAAlvbWVnYS5uZy5pci52MQAAAwAAAAICAAAAgT1mAAIgAAAAgQIAAAIhAAAA////
/wEAAAAiAAAAAQIAAAAAAAMAAAAIAAAACAAAAAgAAAAIAAAAAQAAAAAAAAAFAAAADAgAAAAB
AAAAAgAAAAoIAAAABAAAAAMAAAABCAAAAAgAAAAAAAAADAgAAAAFAAAABgAAAD8AAAAAAAAA
AAcAAAACAAAAAAAIAAAAAQAAAAAAAAAFAAAAAQgAAAADAAAAAAAAAAEIAAAABAAAAAAAAAAB
CAAAAAUAAAAAAAAAQAgAAAADAAAAAAAAAAAAAAABAAAAAgAAAAMAAAA/AAAAAAQAAAAFAAAA
B64_M1
base64 -d <<'B64_Z0' > "$TMP/tsize_wrap_zero.bin"
T1NDMUlSAAlvbWVnYS5uZy5pci52MQAAAgAAAAIFAAAAAAAAgAIgAAAAAAAAQAEAAAAhAAAA
AQIAAAAAAAMAAAAIAAAACAAAAAgAAAAIAAAAAQAAAAAAAAAFAAAADAgAAAABAAAAAgAAAAoI
AAAABAAAAAMAAAABCAAAAAgAAAAAAAAADAgAAAAFAAAABgAAAD8AAAAAAAAAAAcAAAACAAAA
AAAIAAAAAQAAAAAAAAAFAAAAAQgAAAADAAAAAAAAAAEIAAAABAAAAAAAAAABCAAAAAUAAAAA
AAAAQAgAAAADAAAAAAAAAAAAAAABAAAAAgAAAAMAAAA/AAAAAAQAAAAFAAAA
B64_Z0
base64 -d <<'B64_D16A' > "$TMP/d16_a.bin"
T1NDMUlSAAlvbWVnYS5uZy5pci52MQAAEQAAAAICAAAAAQAAAAIgAAAAAQAAAAIhAAAAAQAA
AAIiAAAAAQAAAAIjAAAAAQAAAAIkAAAAAQAAAAIlAAAAAQAAAAImAAAAAQAAAAInAAAAAQAA
AAIoAAAAAQAAAAIpAAAAAQAAAAIqAAAAAQAAAAIrAAAAAQAAAAIsAAAAAQAAAAItAAAAAQAA
AAIuAAAAAQAAAAIvAAAAAQAAAAAAAAABAAAAAAABAAAAMAAAAAgAAAABAAAAAAAAAAIAAAAB
CAAAACoAAAAAAAAAPwAAAAAAAAAAAgAAAA==
B64_D16A
base64 -d <<'B64_D16B' > "$TMP/d16_b.bin"
T1NDMUlSAAlvbWVnYS5uZy5pci52MQAAEQAAAAICAAAAAgAAAAIgAAAAAQAAAAIhAAAAAQAA
AAIiAAAAAQAAAAIjAAAAAQAAAAIkAAAAAQAAAAIlAAAAAQAAAAImAAAAAQAAAAInAAAAAQAA
AAIoAAAAAQAAAAIpAAAAAQAAAAIqAAAAAQAAAAIrAAAAAQAAAAIsAAAAAQAAAAItAAAAAQAA
AAIuAAAAAQAAAAIvAAAAAQAAAAAAAAABAAAAAAABAAAAMAAAAAgAAAABAAAAAAAAAAIAAAAB
CAAAACoAAAAAAAAAPwAAAAAAAAAAAgAAAA==
B64_D16B
base64 -d <<'B64_DAG12' > "$TMP/dag12.bin"
T1NDMUlSAAlvbWVnYS5uZy5pci52MQAADAAAAAMBAAAAAQAAAAIAAAAAAAAAAAMEAAAABAAA
ACAAAAAAAAAAACAAAAAAAAAAACAAAAAAAAAAACAAAAAAAAAAAAMEAAAABAAAACEAAAAAAAAA
ACEAAAAAAAAAACEAAAAAAAAAACEAAAAAAAAAAAMEAAAABAAAACIAAAAAAAAAACIAAAAAAAAA
ACIAAAAAAAAAACIAAAAAAAAAAAMEAAAABAAAACMAAAAAAAAAACMAAAAAAAAAACMAAAAAAAAA
ACMAAAAAAAAAAAMEAAAABAAAACQAAAAAAAAAACQAAAAAAAAAACQAAAAAAAAAACQAAAAAAAAA
AAMEAAAABAAAACUAAAAAAAAAACUAAAAAAAAAACUAAAAAAAAAACUAAAAAAAAAAAMEAAAABAAA
ACYAAAAAAAAAACYAAAAAAAAAACYAAAAAAAAAACYAAAAAAAAAAAMEAAAABAAAACcAAAAAAAAA
ACcAAAAAAAAAACcAAAAAAAAAACcAAAAAAAAAAAMEAAAABAAAACgAAAAAAAAAACgAAAAAAAAA
ACgAAAAAAAAAACgAAAAAAAAAAAMEAAAABAAAACkAAAAAAAAAACkAAAAAAAAAACkAAAAAAAAA
ACkAAAAAAAAAAAMEAAAABAAAACoAAAAAAAAAACoAAAAAAAAAACoAAAAAAAAAACoAAAAAAAAA
AAAAAAABAAAAAAABAAAAKwAAAAgAAAABAAAAAAAAAAIAAAABCAAAACoAAAAAAAAAPwAAAAAA
AAAAAgAAAA==
B64_DAG12

oir_check_23 rt3s101_oir_tsize_m1 "$TMP/tsize_wrap_minus1.bin" "--sem-id --opt --egraph a64 x86"
oir_check_23 rt3s102_oir_tsize_z0 "$TMP/tsize_wrap_zero.bin" "--sem-id --opt --egraph a64 x86"
oir_check_23 rt3s106_oir_d16_a "$TMP/d16_a.bin" "--sem-id"
oir_check_23 rt3s106_oir_d16_b "$TMP/d16_b.bin" "--sem-id"
oir_check_23 rt3s107_oir_dag12 "$TMP/dag12.bin" "--sem-id"

printf 'UNCOL_W3_203 PASS cases=%d\n' "$PASS"

