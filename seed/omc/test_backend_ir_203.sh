#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/omc/test_backend_ir_203.sh
# Focused regression suite for v2.0.3 backend, IR, RV64, and CLI fixes:
# ZDB-03, ZDB-04, ZDB-05 (audit), ZDB-06, ZDB-07, ZDB-10, ZDB-12.
# Usage: sh seed/omc/test_backend_ir_203.sh [path/to/omc]
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
OMC="${1:-$ROOT/seed/out/omc}"
case "$OMC" in
  /*) ;;
  *) OMC="$PWD/$OMC" ;;
esac
[ -x "$OMC" ] || { echo "FAIL missing executable omc: $OMC" >&2; exit 2; }

QEMU_X86=$(command -v qemu-x86_64 2>/dev/null || true)
QEMU_RV64=$(command -v qemu-riscv64 2>/dev/null || true)
NODE_BIN=$(command -v node 2>/dev/null || true)

TMP=$(mktemp -d "${TMPDIR:-/tmp}/backend-ir-203.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM

PASS=0
FAIL=0

pass_case() {
  echo "PASS $1"
  PASS=$((PASS + 1))
}

fail_case() {
  echo "FAIL $1" >&2
  FAIL=$((FAIL + 1))
}

run_bin() {
  tgt="$1"
  bin="$2"
  rc=0
  case "$tgt" in
    a64linux)
      chmod 755 "$bin"
      timeout 15 "$bin" >/dev/null 2>/dev/null || rc=$?
      ;;
    x86linux)
      [ -n "$QEMU_X86" ] || { echo "SKIP"; return 0; }
      timeout 15 "$QEMU_X86" "$bin" >/dev/null 2>/dev/null || rc=$?
      ;;
    rv64)
      [ -n "$QEMU_RV64" ] || { echo "SKIP"; return 0; }
      timeout 15 "$QEMU_RV64" "$bin" >/dev/null 2>/dev/null || rc=$?
      ;;
    wasm)
      [ -n "$NODE_BIN" ] || { echo "SKIP"; return 0; }
      timeout 15 "$NODE_BIN" -e '
const fs = require("fs");
const b = fs.readFileSync(process.argv[1]);
if (!WebAssembly.validate(b)) process.exit(97);
const inst = new WebAssembly.Instance(new WebAssembly.Module(b));
process.exit(Number(inst.exports.main()) & 255);
' "$bin" >/dev/null 2>/dev/null || rc=$?
      ;;
  esac
  echo "$rc"
}

check_run_eq() {
  name="$1"
  tgt="$2"
  src="$3"
  want="$4"
  out="$TMP/${name}_${tgt}.bin"
  err="$TMP/${name}_${tgt}.err"
  crc=0
  OMC_DIAGNOSTICS=1 timeout 20 "$OMC" --target "$tgt" --out "$out" < "$src" >/dev/null 2>"$err" || crc=$?
  if [ "$crc" -ne 0 ]; then
    fail_case "$name [$tgt] compile rc=$crc err=$(tr '\n' ' ' < "$err")"
    return 0
  fi
  got=$(run_bin "$tgt" "$out")
  if [ "$got" = "SKIP" ] || [ "$got" = "$want" ]; then
    pass_case "$name [$tgt] = $got"
  else
    fail_case "$name [$tgt] got=$got want=$want"
  fi
}

check_compile_rc() {
  name="$1"
  tgt="$2"
  src="$3"
  want_rc="$4"
  want_pat="${5:-}"
  out="$TMP/${name}_${tgt}.out"
  err="$TMP/${name}_${tgt}.err"
  crc=0
  OMC_DIAGNOSTICS=1 timeout 20 "$OMC" --target "$tgt" --out "$out" < "$src" >/dev/null 2>"$err" || crc=$?
  if [ "$crc" -ne "$want_rc" ]; then
    fail_case "$name [$tgt] rc=$crc want=$want_rc err=$(tr '\n' ' ' < "$err")"
    return 0
  fi
  if [ -e "$out" ] && [ "$want_rc" -ne 0 ]; then
    fail_case "$name [$tgt] wrote --out on error"
    return 0
  fi
  if [ -n "$want_pat" ] && ! grep -F -q "$want_pat" "$err"; then
    fail_case "$name [$tgt] stderr missing [$want_pat] got=$(tr '\n' ' ' < "$err")"
    return 0
  fi
  pass_case "$name [$tgt] rc=$crc"
}

# --- ZDB-03: raw binary OSC1IR recursion rejected on all 4 targets ---
printf '#include <stdint.h>\nuint64_t fib(uint64_t n){if(n<=1){return n;}return fib(n-1)+fib(n-2);}\nint main(void){return (int)(fib(10)&255);}\n' > "$TMP/z3_rec.c"
z3_ir="$TMP/z3_rec.ir"
if OMC_DIAGNOSTICS=1 timeout 20 "$OMC" --mode c --emit-ir --out "$z3_ir" < "$TMP/z3_rec.c" >/dev/null 2>"$TMP/z3.err" && [ -s "$z3_ir" ]; then
  check_compile_rc "zdb03_raw_rec" a64linux "$z3_ir" 11 "oir refused"
  check_compile_rc "zdb03_raw_rec" x86linux "$z3_ir" 11 "oir refused"
  check_compile_rc "zdb03_raw_rec" rv64 "$z3_ir" 26 "rv64: INVALID"
  check_compile_rc "zdb03_raw_rec" wasm "$z3_ir" 26 "irwasm: INVALID"
else
  fail_case "zdb03_emit_ir failed"
fi

# Raw binary OSC1IR forward call rejected on rv64
printf '#include <stdint.h>\nuint64_t g(uint64_t x);\nuint64_t f(uint64_t x){return g(x)+1;}\nuint64_t g(uint64_t x){return x+41;}\nint main(void){return (int)(f(0)&255);}\n' > "$TMP/z3_fwd.c"
z3_fir="$TMP/z3_fwd.ir"
if OMC_DIAGNOSTICS=1 timeout 20 "$OMC" --mode c --emit-ir --out "$z3_fir" < "$TMP/z3_fwd.c" >/dev/null 2>"$TMP/z3f.err" && [ -s "$z3_fir" ]; then
  check_compile_rc "zdb03_raw_fwd" rv64 "$z3_fir" 26 "rv64: INVALID"
else
  fail_case "zdb03_fwd_emit_ir failed"
fi

# Valid non-recursive backward OSC1IR call works on rv64
printf '#include <stdint.h>\nuint64_t add2(uint64_t a, uint64_t b){return a+b;}\nint main(void){return (int)(add2(20,22)&255);}\n' > "$TMP/z3_ok.c"
z3_oir="$TMP/z3_ok.ir"
if OMC_DIAGNOSTICS=1 timeout 20 "$OMC" --mode c --emit-ir --out "$z3_oir" < "$TMP/z3_ok.c" >/dev/null 2>"$TMP/z3o.err" && [ -s "$z3_oir" ]; then
  check_run_eq "zdb03_raw_ok_bwd" rv64 "$z3_oir" 42
else
  fail_case "zdb03_ok_emit_ir failed"
fi

# Source-mode recursive C still compiles and runs on rv64
crc=0
OMC_DIAGNOSTICS=1 timeout 20 "$OMC" --mode c --target rv64 --out "$TMP/z3_src_rv64" < "$TMP/z3_rec.c" >/dev/null 2>"$TMP/z3s.err" || crc=$?
if [ "$crc" -eq 0 ]; then
  got=$(run_bin rv64 "$TMP/z3_src_rv64")
  if [ "$got" = "SKIP" ] || [ "$got" = "55" ]; then
    pass_case "zdb03_src_rec [rv64] = $got"
  else
    fail_case "zdb03_src_rec [rv64] got=$got want=55"
  fi
else
  fail_case "zdb03_src_rec [rv64] compile rc=$crc"
fi

# --- ZDB-04: parenthesized expressions across all 4 targets ---
printf 'fn main to long\n  ret (11)\nend\n' > "$TMP/z4_p1.om"
printf 'fn main to long\n  ret (((11)))\nend\n' > "$TMP/z4_p3.om"
printf 'fn main to long\n  ret add (long 5) (long 6)\nend\n' > "$TMP/z4_bin.om"
printf 'fn main to long\n  ret (11\nend\n' > "$TMP/z4_unclosed.om"
printf 'fn main to long\n  ret 11)\nend\n' > "$TMP/z4_extra.om"
printf 'ir\nfn main to long\n  ret (11)\nend\n' > "$TMP/z4_classic_ir.om"
for t in a64linux x86linux rv64 wasm; do
  check_run_eq "zdb04_paren1" "$t" "$TMP/z4_p1.om" 11
  check_run_eq "zdb04_paren3" "$t" "$TMP/z4_p3.om" 11
  check_run_eq "zdb04_paren_bin" "$t" "$TMP/z4_bin.om" 11
  check_compile_rc "zdb04_unclosed" "$t" "$TMP/z4_unclosed.om" 16
  check_compile_rc "zdb04_extra" "$t" "$TMP/z4_extra.om" 5
done
check_compile_rc "zdb04_classic_ir_paren" a64linux "$TMP/z4_classic_ir.om" 3

# --- ZDB-05: OM-1 error 12 audit control + OM-2 parity ---
cat << 'OMEOF' > "$TMP/z5_args6.om"
fn f6 a long b long c long d long e long f long to long
  ret add add add mul a 2 mul b 3 mul c 5 add add mul d 7 mul e 11 mul f 13
end
fn main to long
  r = f6 1 2 3 4 5 6
  if eq r 184
    ret 11
  end
  ret r
end
OMEOF
check_compile_rc "zdb05_om1_args6" a64linux "$TMP/z5_args6.om" 12
{ printf 'om2\n'; cat "$TMP/z5_args6.om"; } > "$TMP/z5_args6_om2.om"
check_run_eq "zdb05_om2_args6" a64linux "$TMP/z5_args6_om2.om" 11
check_run_eq "zdb05_om2_args6" x86linux "$TMP/z5_args6_om2.om" 11

# --- ZDB-06: float intrinsics cross-backend diagnostics ---
printf 'fn main to u64\na = f64 2\nb = f64 3\nc = f64 1\nr = fma a b c\nif eq r f64 7\nret 11\nend\nret 22\nend\n' > "$TMP/z6_fma.om"
printf 'fn main to u64\nm = bitcast f64 u64 9223372036854775808\nr = fsqrt m\nb = bitcast u64 r\nif eq b u64 0\nret 11\nend\nret 22\nend\n' > "$TMP/z6_fsqrt.om"
printf 'fn main to u64\na = f64 1\nn = bitcast f64 u64 9221120237041090560\nr = fmin n a\nb = bitcast u64 r\nif eq b u64 4607182418800017408\nret 11\nend\nret 22\nend\n' > "$TMP/z6_fmin.om"
printf 'ir\nfn main to u64\na = f64 2\nb = f64 3\nc = f64 1\nr = fma a b c\nret 11\nend\n' > "$TMP/z6_classic_fma.om"

check_run_eq "zdb06_fma" a64linux "$TMP/z6_fma.om" 11
check_compile_rc "zdb06_fma" x86linux "$TMP/z6_fma.om" 9
check_compile_rc "zdb06_fma" rv64 "$TMP/z6_fma.om" 7 "floating-point intrinsic is unsupported for this IR target"
check_compile_rc "zdb06_fma" wasm "$TMP/z6_fma.om" 7 "floating-point intrinsic is unsupported for this IR target"
check_run_eq "zdb06_fsqrt" a64linux "$TMP/z6_fsqrt.om" 22
check_run_eq "zdb06_fsqrt" x86linux "$TMP/z6_fsqrt.om" 22
check_compile_rc "zdb06_fsqrt" rv64 "$TMP/z6_fsqrt.om" 7 "floating-point intrinsic is unsupported for this IR target"
check_compile_rc "zdb06_fsqrt" wasm "$TMP/z6_fsqrt.om" 7 "floating-point intrinsic is unsupported for this IR target"
check_run_eq "zdb06_fmin" a64linux "$TMP/z6_fmin.om" 11
check_run_eq "zdb06_fmin" x86linux "$TMP/z6_fmin.om" 11
check_compile_rc "zdb06_fmin" rv64 "$TMP/z6_fmin.om" 7 "floating-point intrinsic is unsupported for this IR target"
check_compile_rc "zdb06_fmin" wasm "$TMP/z6_fmin.om" 7 "floating-point intrinsic is unsupported for this IR target"
check_compile_rc "zdb06_classic_ir_fma" a64linux "$TMP/z6_classic_fma.om" 3

# --- ZDB-07: fparse exact 2^63 and 2^64-1 literals + overflow/syntax controls ---
printf 'fn main to int\nx = f64 9223372036854775808.0\nb = bitcast u64 x\nif eq b u64 4890909195324358656\nret 11\nend\nret 22\nend\n' > "$TMP/z7_2p63.om"
printf 'fn main to int\nx = f64 18446744073709551615.0\nb = bitcast u64 x\nif eq b u64 4895412794951729152\nret 11\nend\nret 22\nend\n' > "$TMP/z7_u64max.om"
printf 'fn main to int\nx = f64 18446744073709551616.0\nret 0\nend\n' > "$TMP/z7_ovf1.om"
printf 'fn main to int\nx = f64 9223372036854775808.5\nret 0\nend\n' > "$TMP/z7_ovf2.om"
printf 'fn main to int\nx = f64 1e309\nret 0\nend\n' > "$TMP/z7_ovf3.om"
printf 'fn main to int\nx = f64 1.\nret 0\nend\n' > "$TMP/z7_bad1.om"

for t in a64linux x86linux rv64 wasm; do
  check_run_eq "zdb07_2p63_bits" "$t" "$TMP/z7_2p63.om" 11
  check_run_eq "zdb07_u64max_bits" "$t" "$TMP/z7_u64max.om" 11
done
check_compile_rc "zdb07_ovf_2p64" a64linux "$TMP/z7_ovf1.om" 8
check_compile_rc "zdb07_ovf_2p63_5" a64linux "$TMP/z7_ovf2.om" 8
check_compile_rc "zdb07_ovf_1e309" a64linux "$TMP/z7_ovf3.om" 8
check_compile_rc "zdb07_bad_dot" a64linux "$TMP/z7_bad1.om" 6

# --- ZDB-10: error line parity across all 7 targets ---
printf 'fn main to long\n  ret bad_sym\nend\n' > "$TMP/z10_bare.om"
printf 'om2\nfn main to long\n  ret bad_sym\nend\n' > "$TMP/z10_om2.om"
printf 'target x86linux\nfn main to long\n  ret bad_sym\nend\n' > "$TMP/z10_hdr.om"

for t in a64linux x86linux a64macos a64efi x86efi rv64 wasm; do
  check_compile_rc "zdb10_bare" "$t" "$TMP/z10_bare.om" 3 "omc: line 2: error 3"
  check_compile_rc "zdb10_om2" "$t" "$TMP/z10_om2.om" 3 "omc: line 3: error 3"
done
crc=0
OMC_DIAGNOSTICS=1 timeout 20 "$OMC" --out "$TMP/z10_hdr.out" < "$TMP/z10_hdr.om" >/dev/null 2>"$TMP/z10_hdr.err" || crc=$?
if [ "$crc" -eq 3 ] && grep -F -q "omc: line 3: error 3" "$TMP/z10_hdr.err"; then
  pass_case "zdb10_explicit_target_hdr rc=3 line 3"
else
  fail_case "zdb10_explicit_target_hdr rc=$crc err=$(tr '\n' ' ' < "$TMP/z10_hdr.err")"
fi
check_compile_rc "zdb10_fsqrt_line3" rv64 "$TMP/z6_fsqrt.om" 7 "omc: line 3: error 7"
check_compile_rc "zdb10_fsqrt_line3" wasm "$TMP/z6_fsqrt.om" 7 "omc: line 3: error 7"

# --- ZDB-12: strict CLI --disasm sm121 ---
printf '\276\272\376\312\357\276\255\336\010\007\006\005\004\003\002\001' > "$TMP/z12_unk16.bin"
z12_rc=0
OMC_DIAGNOSTICS=1 timeout 20 "$OMC" --disasm sm121 < "$TMP/z12_unk16.bin" > "$TMP/z12_unk16.out" 2>"$TMP/z12_unk16.err" || z12_rc=$?
if [ "$z12_rc" -eq 1 ] && [ ! -s "$TMP/z12_unk16.out" ] && grep -F -q "?? 0x" "$TMP/z12_unk16.err"; then
  pass_case "zdb12_unk16_strict rc=1 out=0"
else
  fail_case "zdb12_unk16_strict rc=$z12_rc out=$(wc -c < "$TMP/z12_unk16.out") err=$(tr '\n' ' ' < "$TMP/z12_unk16.err")"
fi

z12_rc=0
OMC_DIAGNOSTICS=1 timeout 20 "$OMC" --disasm sm121 --out "$TMP/z12_unk_file.txt" < "$TMP/z12_unk16.bin" > "$TMP/z12_uo.out" 2>"$TMP/z12_uo.err" || z12_rc=$?
if [ "$z12_rc" -eq 1 ] && [ ! -e "$TMP/z12_unk_file.txt" ] && [ ! -s "$TMP/z12_uo.out" ] && grep -F -q "?? 0x" "$TMP/z12_uo.err"; then
  pass_case "zdb12_unk16_out_strict rc=1 no_file"
else
  fail_case "zdb12_unk16_out_strict rc=$z12_rc"
fi

# >64 KiB dynamic-buffer path (sdis_disasm_in): valid prefix + unknown word at 0x10000
OMC_DIAGNOSTICS=1 timeout 20 "$OMC" --target sm121 --op rope_f32 < /dev/null > "$TMP/z12_rope.sass" 2>"$TMP/z12_rope.err"
: > "$TMP/z12_big.bin"
i=0
while [ "$i" -lt 128 ]; do
  cat "$TMP/z12_rope.sass" >> "$TMP/z12_big.bin"
  i=$((i + 1))
done
dd if="$TMP/z12_big.bin" of="$TMP/z12_big_unk.bin" bs=16 count=4096 2>/dev/null
cat "$TMP/z12_unk16.bin" >> "$TMP/z12_big_unk.bin"
z12_rc=0
OMC_DIAGNOSTICS=1 timeout 20 "$OMC" --disasm sm121 < "$TMP/z12_big_unk.bin" > "$TMP/z12_big.out" 2>"$TMP/z12_big.err" || z12_rc=$?
if [ "$z12_rc" -eq 1 ] && [ ! -s "$TMP/z12_big.out" ] && grep -F -q "0x10000" "$TMP/z12_big.err"; then
  pass_case "zdb12_big_in_strict rc=1 out=0 off=0x10000"
else
  fail_case "zdb12_big_in_strict rc=$z12_rc out=$(wc -c < "$TMP/z12_big.out") err=$(tr '\n' ' ' < "$TMP/z12_big.err")"
fi

z12_rc=0
OMC_DIAGNOSTICS=1 timeout 20 "$OMC" --disasm sm121 < "$TMP/z12_rope.sass" > "$TMP/z12_ok.out" 2>"$TMP/z12_ok.err" || z12_rc=$?
if [ "$z12_rc" -eq 0 ] && [ ! -s "$TMP/z12_ok.err" ] && grep -F -q "/*0000*/" "$TMP/z12_ok.out"; then
  pass_case "zdb12_valid_rope rc=0"
else
  fail_case "zdb12_valid_rope rc=$z12_rc"
fi


# ---------------------------------------------------------------------------
# 8. Cross-backend parenthesized literal cast parity (Wave 1 #98)
# ---------------------------------------------------------------------------
printf 'fn main to long\nret add long (5) (6)\nend\n' > "$TMP/pr_add.om"
printf 'fn main to long\nret add long ((5)) (6)\nend\n' > "$TMP/pr_nest.om"
printf 'fn main to long\nret add (5) long (6)\nend\n' > "$TMP/pr_rhs.om"
printf 'fn main to long\nx = long (11)\nret x\nend\n' > "$TMP/pr_asn.om"
printf 'om2\nfn main to long\nret add long (5) (6)\nend\n' > "$TMP/pr_om2.om"
printf 'fn main to byte\nret byte (127)\nend\n' > "$TMP/pr_b127.om"
printf 'fn main to long\nx = int 7\nret long (x)\nend\n' > "$TMP/pr_var.om"
printf 'fn main to ulong\nif eq ulong (9223372036854775808) ulong 9223372036854775808\nret 11\nend\nret 22\nend\n' > "$TMP/pr_u63.om"
printf 'fn main to byte\nret byte (128)\nend\n' > "$TMP/pr_b128.om"
printf 'fn main to bool\nret bool (2)\nend\n' > "$TMP/pr_bool2.om"
printf 'fn main to long\nret long (9223372036854775808)\nend\n' > "$TMP/pr_l63.om"
printf 'fn main to ulong\nret ulong (18446744073709551616)\nend\n' > "$TMP/pr_u64.om"
printf 'fn main to long\nret long (5\nend\n' > "$TMP/pr_uncl.om"
printf 'fn main to long\nret long (5))\nend\n' > "$TMP/pr_extra.om"
printf 'fn main to long\nret add (5) (6)\nend\n' > "$TMP/pr_bare.om"
printf 'fn main to long\nret long ()\nend\n' > "$TMP/pr_empty.om"
for t in a64linux x86linux rv64 wasm; do
  check_run_eq "paren_add_long" "$t" "$TMP/pr_add.om" 11
  check_run_eq "paren_add_nested" "$t" "$TMP/pr_nest.om" 11
  check_run_eq "paren_add_rhs" "$t" "$TMP/pr_rhs.om" 11
  check_run_eq "paren_assign_long" "$t" "$TMP/pr_asn.om" 11
  check_run_eq "paren_byte_max" "$t" "$TMP/pr_b127.om" 127
  check_run_eq "paren_cast_var" "$t" "$TMP/pr_var.om" 7
  check_run_eq "paren_ulong_2p63" "$t" "$TMP/pr_u63.om" 11
  check_compile_rc "paren_byte_ovf" "$t" "$TMP/pr_b128.om" 8
  check_compile_rc "paren_bool_ovf" "$t" "$TMP/pr_bool2.om" 8
  check_compile_rc "paren_long_2p63_ovf" "$t" "$TMP/pr_l63.om" 8
  check_compile_rc "paren_ulong_2p64_ovf" "$t" "$TMP/pr_u64.om" 8
  check_compile_rc "paren_unclosed" "$t" "$TMP/pr_uncl.om" 16
  check_compile_rc "paren_extra_close" "$t" "$TMP/pr_extra.om" 5
  check_compile_rc "paren_bare_add" "$t" "$TMP/pr_bare.om" 11
done
check_run_eq "paren_add_long_om2" a64linux "$TMP/pr_om2.om" 11
check_run_eq "paren_add_long_om2" x86linux "$TMP/pr_om2.om" 11
check_compile_rc "paren_empty" a64linux "$TMP/pr_empty.om" 16
check_compile_rc "paren_empty" x86linux "$TMP/pr_empty.om" 16
check_compile_rc "paren_empty" rv64 "$TMP/pr_empty.om" 3
check_compile_rc "paren_empty" wasm "$TMP/pr_empty.om" 3


# ---------------------------------------------------------------------------
# ---------------------------------------------------------------------------
# 9. Float literal mantissa requirement (RT-S1-FPARSE)
# ---------------------------------------------------------------------------
printf 'om2\nfn f to f64\nret -e1f64\nend\nfn main to int\nret 0\nend\n' > "$TMP/fp_neg1.om"
printf 'om2\nfn f to f64\nret -f64\nend\nfn main to int\nret 0\nend\n' > "$TMP/fp_neg2.om"
printf 'om2\nfn f to f64\nret -e1\nend\nfn main to int\nret 0\nend\n' > "$TMP/fp_neg3.om"
printf 'om2\nfn f to f64\nret -.f64\nend\nfn main to int\nret 0\nend\n' > "$TMP/fp_neg4.om"
printf 'om2\nfn f to f64\nret .e1\nend\nfn main to int\nret 0\nend\n' > "$TMP/fp_neg5.om"
printf 'om2\nfn f to f64\nret 0f64\nend\nfn g to f64\nret -0f64\nend\nfn h to f64\nret 0.0\nend\nfn k to f64\nret -.5\nend\nfn m to f64\nret 0e0\nend\nfn n to f64\nret -0.0\nend\nfn main to int\na = bitcast ulong g\nb = bitcast ulong k\nif and eq shr a 63 1 eq b 0xbfe0000000000000\nret 11\nend\nret 22\nend\n' > "$TMP/fp_pos1.om"
for t in a64linux x86linux; do
  check_compile_rc "fparse_neg_me1f64" "$t" "$TMP/fp_neg1.om" 6
  check_compile_rc "fparse_neg_mf64" "$t" "$TMP/fp_neg2.om" 6
  check_compile_rc "fparse_neg_me1" "$t" "$TMP/fp_neg3.om" 6
  check_compile_rc "fparse_neg_mdotf64" "$t" "$TMP/fp_neg4.om" 6
  check_compile_rc "fparse_neg_dote1" "$t" "$TMP/fp_neg5.om" 3
  check_run_eq "fparse_pos_valid" "$t" "$TMP/fp_pos1.om" 11
done

# ---------------------------------------------------------------------------
# 10. Multi-header error line numbers (RT-S1-LSUB)
# ---------------------------------------------------------------------------
check_line_eq() {
  cl_name="$1"
  cl_src="$2"
  cl_want_rc="$3"
  cl_want_ln="$4"
  cl_cli="${5:-}"
  cl_err="$TMP/${cl_name}.err"
  cl_rc=0
  if [ -n "$cl_cli" ]; then
    OMC_DIAGNOSTICS=1 timeout 15 "$OMC" --target "$cl_cli" < "$cl_src" >/dev/null 2>"$cl_err" || cl_rc=$?
  else
    OMC_DIAGNOSTICS=1 timeout 15 "$OMC" < "$cl_src" >/dev/null 2>"$cl_err" || cl_rc=$?
  fi
  if [ "$cl_rc" -eq "$cl_want_rc" ] && grep -F -q "line ${cl_want_ln}:" "$cl_err"; then
    pass_case "$cl_name rc=$cl_rc line=$cl_want_ln"
  else
    fail_case "$cl_name rc=$cl_rc want=$cl_want_rc want_ln=$cl_want_ln err=$(tr '\n' ' ' < "$cl_err")"
  fi
}
printf 'fn main to int\nret badvar\nend\n' > "$TMP/ls_bare.om"
printf 'om2\nfn main to int\nret badvar\nend\n' > "$TMP/ls_om2.om"
printf 'ir\nfn main to int\nret badvar\nend\n' > "$TMP/ls_ir.om"
printf 'target a64linux\nfn main to int\nret badvar\nend\n' > "$TMP/ls_a64.om"
printf 'target a64linux\nom2\nfn main to int\nret badvar\nend\n' > "$TMP/ls_a64_om2.om"
printf 'target x86linux\nom2\nfn main to int\nret badvar\nend\n' > "$TMP/ls_x86_om2.om"
printf 'target rv64\nfn main to int\nret badvar\nend\n' > "$TMP/ls_rv64.om"
printf 'target rv64\nom2\nfn main to int\nret badvar\nend\n' > "$TMP/ls_rv64_om2.om"
printf 'target rv64\nir\nfn main to int\nret badvar\nend\n' > "$TMP/ls_rv64_ir.om"
printf 'target wasm\nfn main to int\nret badvar\nend\n' > "$TMP/ls_wasm.om"
printf 'target wasm\nom2\nfn main to int\nret badvar\nend\n' > "$TMP/ls_wasm_om2.om"
printf 'target wasm\nir\nfn main to int\nret badvar\nend\n' > "$TMP/ls_wasm_ir.om"
printf 'target rv64\n\nom2\nfn main to int\nret badvar\nend\n' > "$TMP/ls_rv64_bl.om"
printf 'target wasm\n\nom2\nfn main to int\nret badvar\nend\n' > "$TMP/ls_wasm_bl.om"
check_line_eq "lsub_bare" "$TMP/ls_bare.om" 3 2
check_line_eq "lsub_om2" "$TMP/ls_om2.om" 3 3
check_line_eq "lsub_ir" "$TMP/ls_ir.om" 3 3
check_line_eq "lsub_tgt_a64" "$TMP/ls_a64.om" 3 3
check_line_eq "lsub_tgt_a64_om2" "$TMP/ls_a64_om2.om" 3 4
check_line_eq "lsub_tgt_x86_om2" "$TMP/ls_x86_om2.om" 3 4
check_line_eq "lsub_tgt_rv64" "$TMP/ls_rv64.om" 3 3
check_line_eq "lsub_tgt_rv64_om2" "$TMP/ls_rv64_om2.om" 3 4
check_line_eq "lsub_tgt_rv64_ir" "$TMP/ls_rv64_ir.om" 3 4
check_line_eq "lsub_tgt_wasm" "$TMP/ls_wasm.om" 3 3
check_line_eq "lsub_tgt_wasm_om2" "$TMP/ls_wasm_om2.om" 3 4
check_line_eq "lsub_tgt_wasm_ir" "$TMP/ls_wasm_ir.om" 3 4
check_line_eq "lsub_tgt_rv64_blank_om2" "$TMP/ls_rv64_bl.om" 3 5
check_line_eq "lsub_tgt_wasm_blank_om2" "$TMP/ls_wasm_bl.om" 3 5
check_line_eq "lsub_cli_a64_om2" "$TMP/ls_om2.om" 3 3 a64linux
check_line_eq "lsub_cli_rv64_om2" "$TMP/ls_om2.om" 3 3 rv64
check_line_eq "lsub_cli_wasm_om2" "$TMP/ls_om2.om" 3 3 wasm

# ---------------------------------------------------------------------------
# 11. OSC1IR v9 OOB type ID validation (RT-S1-SEMID-OOB)
# ---------------------------------------------------------------------------
printf '\117\123\103\061\111\122\000\011\157\155\145\147\141\056\156\147\056\151\162\056\166\061\000\000\000\000\000\000\000\000\000\000\002\000\000\000\000\000\003\000\000\000\010\000\000\000\010\000\000\000\010\000\000\000\010\000\000\000\001\000\000\000\000\000\000\000\005\000\000\000\014\010\000\000\000\001\000\000\000\002\000\000\000\012\010\000\000\000\004\000\000\000\003\000\000\000\001\010\000\000\000\010\000\000\000\000\000\000\000\014\010\000\000\000\005\000\000\000\006\000\000\000\077\000\000\000\000\000\000\000\000\007\000\000\000\002\000\000\000\000\000\010\000\000\000\001\000\000\000\000\000\000\000\005\000\000\000\001\010\000\000\000\003\000\000\000\000\000\000\000\001\010\000\000\000\004\000\000\000\000\000\000\000\001\010\000\000\000\005\000\000\000\000\000\000\000\100\010\000\000\000\003\000\000\000\000\000\000\000\000\000\000\000\001\000\000\000\002\000\000\000\003\000\000\000\077\000\000\000\000\004\000\000\000\005\000\000\000' > "$TMP/v9_valid.bin"
cp "$TMP/v9_valid.bin" "$TMP/v9_bad_pos44.bin"
printf '\002' | dd of="$TMP/v9_bad_pos44.bin" bs=1 seek=44 count=1 conv=notrunc 2>/dev/null
cp "$TMP/v9_valid.bin" "$TMP/v9_bad_pos228.bin"
printf '\377' | dd of="$TMP/v9_bad_pos228.bin" bs=1 seek=228 count=1 conv=notrunc 2>/dev/null
cp "$TMP/v9_valid.bin" "$TMP/v9_bad_ret.bin"
printf '\100' | dd of="$TMP/v9_bad_ret.bin" bs=1 seek=51 count=1 conv=notrunc 2>/dev/null

for v9m in "--sem-id" "--opt" "--egraph" "--target a64linux" "--target x86linux"; do
  v9_rc=0
  timeout 15 "$OMC" $v9m < "$TMP/v9_valid.bin" >/dev/null 2>"$TMP/v9_ok.err" || v9_rc=$?
  if [ "$v9_rc" -eq 0 ]; then
    pass_case "v9_valid [$v9m] rc=0"
  else
    fail_case "v9_valid [$v9m] rc=$v9_rc err=$(tr '\n' ' ' < "$TMP/v9_ok.err")"
  fi
  for v9bad in v9_bad_pos44 v9_bad_pos228 v9_bad_ret; do
    v9_rc=0
    timeout 15 "$OMC" $v9m < "$TMP/${v9bad}.bin" >/dev/null 2>"$TMP/v9_bad.err" || v9_rc=$?
    if [ "$v9_rc" -eq 24 ] && grep -F -q "oir refused class 24" "$TMP/v9_bad.err"; then
      pass_case "${v9bad} [$v9m] rc=24"
    else
      fail_case "${v9bad} [$v9m] rc=$v9_rc err=$(tr '\n' ' ' < "$TMP/v9_bad.err")"
    fi
  done
done

echo "BACKEND_IR_203 pass=$PASS fail=$FAIL omc=$OMC"
[ "$FAIL" -eq 0 ]
