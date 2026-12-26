#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Disjoint Wave 3 backend regression suite (POSIX sh).
# Covers RT-S1-09, RT-S2-11, RT-S2-06, RT-S2-12, and RT-S1-10.
# Does not touch seed/omc/test_backend_ir_203.sh.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
OMC=${OMC:-$ROOT/seed/out/omc}
TMP=$(mktemp -d "${TMPDIR:-/tmp}/backend_w3_203.XXXXXX")
trap 'rm -rf "$TMP"' EXIT

PASS=0
FAIL=0

ok() {
  PASS=$((PASS + 1))
  printf 'PASS %s\n' "$1"
}

bad() {
  FAIL=$((FAIL + 1))
  printf 'FAIL %s: %s\n' "$1" "$2" >&2
}

expect_rc() {
  _name=$1
  _want=$2
  shift 2
  set +e
  "$@" >"$TMP/out" 2>"$TMP/err"
  _got=$?
  set -e
  if [ "$_got" -eq "$_want" ]; then
    ok "$_name (rc=$_got)"
  else
    bad "$_name" "expected rc=$_want got rc=$_got err=$(head -n 1 "$TMP/err" | cut -c1-120)"
  fi
}

expect_compile_rc() {
  _name=$1
  _tgt=$2
  _src=$3
  _want=$4
  _out=$5
  _need_err=${6:-0}
  set +e
  OMC_DIAGNOSTICS=1 "$OMC" --target "$_tgt" --out "$_out" <"$_src" >"$TMP/cout" 2>"$TMP/cerr"
  _got=$?
  set -e
  if [ "$_got" -ne "$_want" ]; then
    bad "$_name" "target=$_tgt expected rc=$_want got rc=$_got err=$(head -n 1 "$TMP/cerr" | cut -c1-120)"
    return
  fi
  if [ "$_need_err" -eq 1 ] && [ ! -s "$TMP/cerr" ]; then
    bad "$_name" "target=$_tgt rc=$_got had empty stderr"
    return
  fi
  ok "$_name ($_tgt rc=$_got)"
}

echo '=== [1/5] RT-S1-09: rv64_sim stack size vs 32 KiB recursive local arena ==='
"$OMC" --target a64linux --out "$TMP/rv64_sim" <"$ROOT/seed/rv64/rv64_sim.om" 2>"$TMP/sim_build.err"
chmod 755 "$TMP/rv64_sim"

for spec in '250:1:251' '260:1:5' '2047:0:73' '2048:0:103'; do
  depth=${spec%%:*}
  rest=${spec#*:}
  inc=${rest%%:*}
  want=${rest#*:}
  if [ "$inc" -eq 1 ]; then
    cat >"$TMP/rec_$depth.om" <<OM
om2
fn dive n ulong to ulong
  b = new ulong 1 0
  put b 0 n
  if ne n 0
    r = dive sub n 1
    if ne get b 0 n
      ret 99
    end
    ret add r 1
  end
  ret 1
end
fn main to int
  ret int and dive $depth 255
end
OM
  else
    cat >"$TMP/rec_$depth.om" <<OM
om2
fn dive n ulong to ulong
  b = new ulong 1 0
  put b 0 n
  if ne n 0
    r = dive sub n 1
    if ne get b 0 n
      ret 99
    end
    ret add r 0
  end
  ret 73
end
fn main to int
  ret int dive $depth
end
OM
  fi
  expect_compile_rc "rt_s1_09_compile_$depth" rv64 "$TMP/rec_$depth.om" 0 "$TMP/rec_$depth.elf"
  expect_rc "rt_s1_09_sim_$depth" "$want" "$TMP/rv64_sim" "$TMP/rec_$depth.elf"
  if command -v qemu-riscv64 >/dev/null 2>&1; then
    expect_rc "rt_s1_09_qemu_$depth" "$want" qemu-riscv64 "$TMP/rec_$depth.elf"
  fi
done

echo '=== [2/5] RT-S2-11: om2 hex literals in unified IR mode ==='
printf 'om2\nfn main to int\n  x = ulong 0x10\n  ret int x\nend\n' >"$TMP/hex10.om"
for tgt in a64linux x86linux rv64 wasm; do
  expect_compile_rc "rt_s2_11_hex10_$tgt" "$tgt" "$TMP/hex10.om" 0 "$TMP/hex10_$tgt"
done
chmod 755 "$TMP/hex10_a64linux"
expect_rc rt_s2_11_hex10_run_a64 16 "$TMP/hex10_a64linux"
expect_rc rt_s2_11_hex10_run_sim 16 "$TMP/rv64_sim" "$TMP/hex10_rv64"
if command -v qemu-x86_64 >/dev/null 2>&1; then
  expect_rc rt_s2_11_hex10_run_x86 16 qemu-x86_64 "$TMP/hex10_x86linux"
fi

printf 'om2\nfn main to int\n  x = ulong 0xffffffffffffffff\n  ret int and shr x 60 15\nend\n' >"$TMP/hexmax.om"
for tgt in a64linux x86linux rv64 wasm; do
  expect_compile_rc "rt_s2_11_hexmax_$tgt" "$tgt" "$TMP/hexmax.om" 0 "$TMP/hexmax_$tgt"
done
chmod 755 "$TMP/hexmax_a64linux"
expect_rc rt_s2_11_hexmax_run_a64 15 "$TMP/hexmax_a64linux"
expect_rc rt_s2_11_hexmax_run_sim 15 "$TMP/rv64_sim" "$TMP/hexmax_rv64"

for badhex in '0x' '0xG' '0xFF' '0X1a' '-0x10' '0x10000000000000000'; do
  tag=$(printf '%s' "$badhex" | tr -c 'A-Za-z0-9' '_')
  printf 'om2\nfn main to int\n  x = ulong %s\n  ret int x\nend\n' "$badhex" >"$TMP/badhex_$tag.om"
  for tgt in a64linux rv64 wasm; do
    expect_compile_rc "rt_s2_11_refuse_$tag" "$tgt" "$TMP/badhex_$tag.om" 6 "$TMP/badhex_$tag" 1
  done
done

printf 'om2\nfn main to int\n  x = uchar 0x100\n  ret int x\nend\n' >"$TMP/hex_oob.om"
expect_compile_rc rt_s2_11_oob_uchar rv64 "$TMP/hex_oob.om" 8 "$TMP/hex_oob" 1
expect_compile_rc rt_s2_11_oob_uchar wasm "$TMP/hex_oob.om" 8 "$TMP/hex_oob" 1

printf 'ir\nfn main to int\n  x = ulong 0x10\n  ret int x\nend\n' >"$TMP/ir_hex.om"
expect_compile_rc rt_s2_11_classic_ir_refuse rv64 "$TMP/ir_hex.om" 6 "$TMP/ir_hex" 1
expect_compile_rc rt_s2_11_classic_ir_refuse wasm "$TMP/ir_hex.om" 6 "$TMP/ir_hex" 1

echo '=== [3/5] RT-S2-06: om2 >= 1,000,000-byte function-body tokens ==='
{ printf 'om2\nfn main to int\n  x = f64 0.'; head -c 999997 /dev/zero | tr '\0' '0'; printf '\n  ret 0\nend\n'; } >"$TMP/tok_999k_f64.om"
{ printf 'om2\nfn main to int\n  x = f64 0.'; head -c 999998 /dev/zero | tr '\0' '0'; printf '\n  ret 0\nend\n'; } >"$TMP/tok_1m_f64.om"
{ printf 'om2\nfn main to void\n  '; head -c 1000005 /dev/zero | tr '\0' 'a'; printf ' = ulong 1\n  ret\nend\n'; } >"$TMP/tok_1m_id.om"
{ printf 'om2\nfn main to int\n  x = ulong '; head -c 1000005 /dev/zero | tr '\0' '1'; printf '\n  ret 0\nend\n'; } >"$TMP/tok_1m_int.om"
{ printf 'om2\nfn main to void\n  text t "'; head -c 1000005 /dev/zero | tr '\0' 'a'; printf '"\n  ret\nend\n'; } >"$TMP/tok_1m_txt.om"
{ printf 'om2\nnote '; head -c 1000005 /dev/zero | tr '\0' 'a'; printf '\nfn main to int\n  ret 0\nend\n'; } >"$TMP/tok_1m_note.om"

for tgt in a64linux x86linux rv64 wasm; do
  expect_compile_rc rt_s2_06_999k_f64 "$tgt" "$TMP/tok_999k_f64.om" 0 "$TMP/t999_$tgt"
  expect_compile_rc rt_s2_06_1m_f64 "$tgt" "$TMP/tok_1m_f64.om" 0 "$TMP/t1mf_$tgt"
  expect_compile_rc rt_s2_06_1m_note "$tgt" "$TMP/tok_1m_note.om" 0 "$TMP/t1mn_$tgt"
  expect_compile_rc rt_s2_06_1m_id "$tgt" "$TMP/tok_1m_id.om" 13 "$TMP/t1mi_$tgt" 1
  expect_compile_rc rt_s2_06_1m_int "$tgt" "$TMP/tok_1m_int.om" 6 "$TMP/t1md_$tgt" 1
  want_txt=9
  if [ "$tgt" = "rv64" ]; then
    want_txt=61
  fi
  expect_compile_rc rt_s2_06_1m_txt "$tgt" "$TMP/tok_1m_txt.om" "$want_txt" "$TMP/t1mt_$tgt" 1
done

echo '=== [4/5] RT-S2-12: sm121_disasm write loop bound 512 ==='
c=$(grep -c 'while lt pos n bound 512' "$ROOT/gpu/spark/sm121_disasm.om" || true)
if [ "$c" -eq 2 ]; then
  ok 'rt_s2_12_bound_512 (count=2)'
else
  bad rt_s2_12_bound_512 "expected 2 matches, got $c"
fi

printf '\377\377\377\377\377\377\377\377\377\377\377\377\377\377\377\377' >"$TMP/sdis_bad.bin"
set +e
"$OMC" --disasm sm121 <"$TMP/sdis_bad.bin" >"$TMP/sd_out" 2>"$TMP/sd_err"
sd_rc=$?
set -e
sd_len=$(wc -c <"$TMP/sd_err" | tr -d ' ')
if [ "$sd_rc" -eq 1 ] && [ ! -s "$TMP/sd_out" ] && [ "$sd_len" -gt 100 ]; then
  ok "rt_s2_12_full_diag (rc=1 stderr=${sd_len}B)"
else
  bad rt_s2_12_full_diag "rc=$sd_rc out_bytes=$(wc -c <"$TMP/sd_out") err_bytes=$sd_len"
fi

echo '=== [5/5] RT-S1-10: IR caps 480 vregs/consts, 512 blocks, 4096 ops ==='
{
  printf 'om2\nfn main to int\n  s = ulong 0\n'
  i=1
  while [ "$i" -le 90 ]; do
    printf '  s = add s ulong %d\n' "$i"
    i=$((i + 1))
  done
  j=1
  while [ "$j" -le 180 ]; do
    printf '  s = add s ulong 1\n'
    j=$((j + 1))
  done
  printf '  late = ulong 73\n'
  printf '  if ne s ulong 4275\n    ret 91\n  end\n  ret int late\nend\n'
} >"$TMP/ir_caps_ok.om"
for tgt in a64linux x86linux rv64 wasm; do
  expect_compile_rc rt_s1_10_over255vreg_90const "$tgt" "$TMP/ir_caps_ok.om" 0 "$TMP/ir_caps_ok_$tgt"
done
chmod 755 "$TMP/ir_caps_ok_a64linux"
expect_rc rt_s1_10_ok_run_a64 73 "$TMP/ir_caps_ok_a64linux"
expect_rc rt_s1_10_ok_run_sim 73 "$TMP/rv64_sim" "$TMP/ir_caps_ok_rv64"
if command -v qemu-x86_64 >/dev/null 2>&1; then
  expect_rc rt_s1_10_ok_run_x86 73 qemu-x86_64 "$TMP/ir_caps_ok_x86linux"
fi

{
  printf 'om2\nfn main to int\n  s = ulong 0\n'
  i=1
  while [ "$i" -le 482 ]; do
    printf '  s = add s ulong %d\n' "$i"
    i=$((i + 1))
  done
  printf '  ret int and s 255\nend\n'
} >"$TMP/ir_caps_over.om"
expect_compile_rc rt_s1_10_over480_refuse rv64 "$TMP/ir_caps_over.om" 14 "$TMP/ir_caps_over_rv64" 1
expect_compile_rc rt_s1_10_over480_refuse wasm "$TMP/ir_caps_over.om" 14 "$TMP/ir_caps_over_wasm" 1

{
  printf 'om2\nfn chk x f64 want int to ulong\n  if ne int x want\n    ret 1\n  end\n  ret 0\nend\n'
  printf 'fn main to int\n  bad = ulong 0\n'
  k=0
  while [ "$k" -lt 25 ]; do
    printf '  bad = add bad chk f64 %d.0 int %d\n' "$k" "$k"
    k=$((k + 1))
  done
  printf '  if ne bad 0\n    ret 9\n  end\n  ret 73\nend\n'
} >"$TMP/ir_25chk.om"
for tgt in a64linux x86linux rv64 wasm; do
  expect_compile_rc rt_s1_10_25chk "$tgt" "$TMP/ir_25chk.om" 0 "$TMP/ir_25chk_$tgt"
done
expect_rc rt_s1_10_25chk_sim 73 "$TMP/rv64_sim" "$TMP/ir_25chk_rv64"

printf 'SUMMARY pass=%d fail=%d\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
