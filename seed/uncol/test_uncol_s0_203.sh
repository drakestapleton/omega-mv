#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/uncol/test_uncol_s0_203.sh -- Focused regression gate for omega-203 uncol-s0:
#   ZD-02: Go predeclared type aliases rune, byte, uintptr
#   ZDB-11: Preserve explicit integer return type on typed-language main
#   Lean parenthesized type ascription (expr : Type)
#   ZD-10: JS 0/0 and 5.5%2 parity confirmation (a64linux, x86linux, wasm)
# Pure POSIX /bin/sh.

set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
OMC="${1:-$ROOT/seed/out/omc}"
case "$OMC" in
  /*) ;;
  *) OMC="$PWD/$OMC" ;;
esac

[ -x "$OMC" ] || { echo "UNCOL_S0_203 FAIL missing executable compiler: $OMC" >&2; exit 2; }
command -v qemu-x86_64 >/dev/null 2>&1 || { echo "UNCOL_S0_203 FAIL missing qemu-x86_64" >&2; exit 2; }
command -v qemu-riscv64 >/dev/null 2>&1 || { echo "UNCOL_S0_203 FAIL missing qemu-riscv64" >&2; exit 2; }
command -v node >/dev/null 2>&1 || { echo "UNCOL_S0_203 FAIL missing node" >&2; exit 2; }

TMP=$(mktemp -d "${TMPDIR:-/tmp}/uncol-s0-203.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM

PASS=0
fail() {
  printf 'UNCOL_S0_203 FAIL %s\n' "$*" >&2
  exit 1
}
pass() {
  PASS=$((PASS + 1))
  printf 'PASS [uncol-s0-203] %s\n' "$*"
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
  [ "$rc" -ne 0 ] || fail "$nm: expected rejection, got rc=0 stdout=$(cat "$TMP/so")"
  [ ! -s "$TMP/so" ] || fail "$nm: expected empty stdout on rejection"
  grep -q 'line ' "$TMP/se" || fail "$nm: expected line-located diagnostic, got: $(cat "$TMP/se")"
  pass "$nm (rejected rc=$rc)"
}

FOUR="a64linux x86linux rv64 wasm"

# 1. ZD-02: Go predeclared type aliases rune, byte, uintptr
check_targets zd02_go_rune go 'func main() int { var a rune = 7; return int(a) }' 7 "$FOUR"
check_targets zd02_go_uptr go 'func main() int { var a uintptr = 7; return int(a) }' 7 "$FOUR"
check_targets zd02_go_byte go 'func main() int { var a byte = 7; return int(a) }' 7 "$FOUR"
check_targets zd02_go_byte_wrap go 'func main() int { var x byte = 255; x++; if x == 0 { return 7 }; return 3 }' 7 "$FOUR"
check_targets zd02_go_casts go 'func f(a rune, b byte, c uintptr) uintptr { return uintptr(a) + uintptr(b) + c }; func main() int { return int(f(rune(2), byte(3), uintptr(4))) }' 9 "$FOUR"

# Non-Go languages preserve rune, byte, and uintptr as ordinary identifiers
check_targets zd02_c_ids c 'int main(void) { int rune = 3; int uintptr = 4; return rune + uintptr; }' 7 a64linux
check_targets zd02_rs_ids rust 'fn main() -> i32 { let rune: i32 = 3; let uintptr: i32 = 4; return rune + uintptr; }' 7 a64linux
check_targets zd02_js_ids js 'function main() { let rune = 3; let uintptr = 4; return rune + uintptr; }' 7 a64linux
check_targets zd02_zig_ids zig 'pub fn main() i32 { var rune: i32 = 3; var uintptr: i32 = 4; return rune + uintptr; }' 7 a64linux
printf 'def main():\n    rune = 3\n    uintptr = 4\n    return rune + uintptr\n' > "$TMP/zd02_py_ids.py"
timeout 30 "$OMC" --mode python --target a64linux --out "$TMP/zd02_py_ids" < "$TMP/zd02_py_ids.py" >"$TMP/so" 2>"$TMP/se" \
  || fail "zd02_py_ids: compile failed: $(cat "$TMP/se")"
chmod +x "$TMP/zd02_py_ids"
rc=0; timeout 15 "$TMP/zd02_py_ids" >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 7 ] || fail "zd02_py_ids: rc=$rc expected=7"
pass "zd02_py_ids (7 on a64linux)"

for spec in \
  "c|int main(void) { int byte = 2; int rune = 3; return byte + rune; }" \
  "rust|fn main() -> i32 { let byte: i32 = 2; let rune: i32 = 3; return byte + rune; }" \
  "js|function main() { let byte = 2; let rune = 3; return byte + rune; }" \
  "zig|pub fn main() i32 { var byte: i32 = 2; var rune: i32 = 3; return byte + rune; }"; do
  md="${spec%%|*}"
  src="${spec#*|}"
  om=$(printf '%s\n' "$src" | timeout 15 "$OMC" --mode "$md" --emit-om2) || fail "zd02_byte_ident_$md: emit-om2 failed"
  printf '%s\n' "$om" | grep -q '^byte = ' || fail "zd02_byte_ident_$md: byte lost identifier form: $om"
  pass "zd02_byte_ident_$md"
done
printf 'def main():\n    byte = 2\n    rune = 3\n    return byte + rune\n' > "$TMP/zd02_byte_py.py"
om=$(timeout 15 "$OMC" --mode python --emit-om2 < "$TMP/zd02_byte_py.py") || fail "zd02_byte_ident_python: emit-om2 failed"
printf '%s\n' "$om" | grep -q '^byte = ' || fail "zd02_byte_ident_python: byte lost identifier form: $om"
pass "zd02_byte_ident_python"

# 2. ZDB-11: Preserve explicit integer return type on typed-language main
sid_u64_cast_a=$(printf 'uint64_t main(void){return (uint64_t)-1;}\n' | timeout 15 "$OMC" --mode c --sem-id)
sid_u64_cast_b=$(printf 'uint64_t main(void){return (uint64_t)-1;}\n' | timeout 15 "$OMC" --mode c --sem-id)
sid_u64_neg=$(printf 'uint64_t main(void){return -1;}\n' | timeout 15 "$OMC" --mode c --sem-id)
sid_int_neg=$(printf 'int main(void){return -1;}\n' | timeout 15 "$OMC" --mode c --sem-id)

[ -n "$sid_u64_cast_a" ] || fail "zdb11: empty sem-id for uint64_t cast"
[ "$sid_u64_cast_a" = "$sid_u64_cast_b" ] || fail "zdb11: sem-id nondeterministic"
[ "$sid_u64_cast_a" != "$sid_int_neg" ] || fail "zdb11: uint64_t main collided with int main"
[ "$sid_u64_neg" != "$sid_int_neg" ] || fail "zdb11: uint64_t main(-1) collided with int main(-1)"
[ "$sid_u64_cast_a" = "$sid_u64_neg" ] || fail "zdb11: uint64_t (uint64_t)-1 differed from implicit -1"
pass "zdb11_sem_id_distinct_deterministic"

om_u64=$(printf 'uint64_t main(void){return (uint64_t)-1;}\n' | timeout 15 "$OMC" --mode c --emit-om2)
printf '%s\n' "$om_u64" | grep -q '^fn main to ulong$' || fail "zdb11: expected fn main to ulong"
om_int=$(printf 'int main(void){return -1;}\n' | timeout 15 "$OMC" --mode c --emit-om2)
printf '%s\n' "$om_int" | grep -q '^fn main to int$' || fail "zdb11: expected fn main to int"
om_void=$(printf 'void main(void){ return 0; }\n' | timeout 15 "$OMC" --mode c --emit-om2)
printf '%s\n' "$om_void" | grep -q '^fn main to int$' || fail "zdb11: expected void main normalized to int"
om_rs_un=$(printf 'fn main() { return 0; }\n' | timeout 15 "$OMC" --mode rust --emit-om2)
printf '%s\n' "$om_rs_un" | grep -q '^fn main to int$' || fail "zdb11: expected unannotated rust main normalized to int"
om_go_un=$(printf 'func main() { return 0 }\n' | timeout 15 "$OMC" --mode go --emit-om2)
printf '%s\n' "$om_go_un" | grep -q '^fn main to int$' || fail "zdb11: expected unannotated go main normalized to int"
om_py=$(printf 'def main() -> int:\n    return 0\n' | timeout 15 "$OMC" --mode python --emit-om2)
printf '%s\n' "$om_py" | grep -q '^fn main to int$' || fail "zdb11: expected python main normalized to int"
om_js=$(printf 'function main() { return 0; }\n' | timeout 15 "$OMC" --mode js --emit-om2)
printf '%s\n' "$om_js" | grep -q '^fn main to int$' || fail "zdb11: expected js main normalized to int"
om_ln=$(printf 'def main : Nat := 0\n' | timeout 15 "$OMC" --mode lean --emit-om2)
printf '%s\n' "$om_ln" | grep -q '^fn main to int$' || fail "zdb11: expected lean main normalized to int"
om_rs=$(printf 'fn main() -> u64 { return 0; }\n' | timeout 15 "$OMC" --mode rust --emit-om2)
printf '%s\n' "$om_rs" | grep -q '^fn main to ulong$' || fail "zdb11: expected rust u64 main preserved"
om_go=$(printf 'func main() uint64 { return 0 }\n' | timeout 15 "$OMC" --mode go --emit-om2)
printf '%s\n' "$om_go" | grep -q '^fn main to ulong$' || fail "zdb11: expected go uint64 main preserved"
om_zig=$(printf 'pub fn main() u64 { return 0; }\n' | timeout 15 "$OMC" --mode zig --emit-om2)
printf '%s\n' "$om_zig" | grep -q '^fn main to ulong$' || fail "zdb11: expected zig u64 main preserved"
pass "zdb11_main_return_types"

# 3. Lean parenthesized type ascription (expr : Type)
check_targets ln_nat_sat1 lean 'def main : Nat := (3 : Nat) - 5' 0 "$FOUR"
check_targets ln_nat_sat2 lean 'def main : Nat := (10 : Nat) - 3' 7 "$FOUR"
check_targets ln_nat_nest lean 'def main : Nat := ((3 : Nat) + 1) - 5' 0 "$FOUR"
check_targets ln_i32_wrap lean 'def main : Int := if ((-2147483648 : Int32) - 1) == 2147483647 then 11 else 1' 11 "$FOUR"
check_targets ln_i64_wrap lean 'def main : Int := if ((9223372036854775807 : Int64) + 1) == -9223372036854775808 then 11 else 1' 11 "$FOUR"
check_targets ln_u64_shl lean 'def main : Int := if (1 : UInt64) <<< 64 == 1 then 11 else 1' 11 "$FOUR"
check_targets ln_int_div lean 'def main : Int := ((-7 : Int) / 2) + 10' 6 "$FOUR"
check_targets ln_int_mod lean 'def main : Int := ((-7 : Int) % 3) + 10' 12 "$FOUR"
check_targets ln_nat_div0 lean 'def main : Nat := (7 : Nat) / 0' 0 "$FOUR"
check_targets ln_nat_mod0 lean 'def main : Nat := (7 : Nat) % 0' 7 "$FOUR"
check_targets ln_reascribe lean 'def main : Int := if (((3 : Nat) : Int) - 5) == -2 then 11 else 1' 11 "$FOUR"

check_reject ln_rej_empty lean 'def main : Nat := (3 : )'
check_reject ln_rej_bogus lean 'def main : Nat := (3 : Bogus)'
check_reject ln_rej_unclosed lean 'def main : Nat := (3 : Nat'
check_reject ln_rej_mixed lean 'def main : Int := (3 : Int32) - (5 : Nat)'

# 4. ZD-10: JS 0/0 and 5.5%2 parity confirmation on a64linux/x86linux/wasm
JS_TGTS="a64linux x86linux wasm"
check_targets zd10_js_div0 js 'function main() { let x = 0 / 0; if (x !== x) { return 7; } return 3; }' 7 "$JS_TGTS"
check_targets zd10_js_remf js 'function main() { let x = 5.5 % 2; if (x === 1.5) { return 7; } return 3; }' 7 "$JS_TGTS"

printf 'UNCOL_S0_203 PASS cases=%d\n' "$PASS"
