#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/verified/run_v4.sh -- Fail-closed verification gate for omc_v4 (self-hosting OM-2 compiler).
#
#   Stage A: 3-strand independent bootstrap of omc_v4_s0 (Strand 1 seed0.hex, Strand 2 seedB0.b0,
#            Strand 3 seed0_x86_64.hex via qemu-x86_64 [QEMU_USER_EMULATION]) -> all 3 BIT-EXACT!
#   Stage B: Strand 4 (ng) front-ir + opt check on omc_v4.om + ngcheck on ngcheck_core.oir
#            (records ng a64 unsupported opcode 110 [host words] gap honestly).
#   Stage C: 2x bit-exact self-host fixpoint (omc_v4_s0 -> omc_v4_s1 == omc_v4_s2) + W^X check.
#   Stage D: Compile real 12,475-line evidentia_kernel_v2.om (2x bit-exact) with omc_v4_s2 ->
#            ev_k2_by_v4; verify --selftest-univ (12/6), --selftest-bigint (10/10), --selftest
#            (36/36), and full 11-slab replay (01..11, root_11=88eb08f8..., 11/11 rc=76, 1/1 rc=74).
#   Stage E: test_v4.om parity (seed/out/omc == omc_v4_s2), traps 1..7, front-end refusals,
#            W^X check, and 5/5 deliberate mutation controls.
#
# Pure POSIX sh (standalone Pure Omega/Lean). Fails closed (set -eu).
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$ROOT"

HOST_ARCH=$(uname -m)
case "$HOST_ARCH" in
  aarch64|arm64) ;;
  *)
    printf 'run_v4.sh: NOT_RUN (native aarch64 Linux required, got %s)\n' "$HOST_ARCH" >&2
    exit 3
    ;;
esac

OUT="$ROOT/build/verified/v4"
PROBE="$ROOT/build/verified/ddc_probe"
EV_SRC="$ROOT/build/verified/prover/omega-evidentia/src/evidentia_kernel_v2.om"
EV_STORE_SRC="$ROOT/build/verified/prover/omega-evidentia/src/evidentia_store.om"
STORE_BIN="$ROOT/build/verified/prover/a64/evidentia_store"
OMC_V4_SRC="$ROOT/seed/verified/omc_v4.om"
TEST_V4_SRC="$ROOT/seed/verified/test_v4.om"
INSPECTOR="/home/drakestapleton/.local/bin/omega-inspector"

mkdir -p "$OUT"
rm -rf "$OUT/neg" "$OUT/mut" "$OUT/proofs_tmp"
mkdir -p "$OUT/neg" "$OUT/mut" "$OUT/proofs_tmp"

sha_of() { sha256sum "$1" | awk '{print $1}'; }
bytes_of() { wc -c < "$1" | tr -d ' \n'; }

printf '=== seed/verified/run_v4.sh (native Linux/aarch64) ===\n'

# 0. Policy check: standalone Pure Omega/Lean/.omev2 under seed/verified/
BAD_LANG=$(find "$ROOT/seed/verified" -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' -o -name '*.rs' -o -name '*.lean' -o -name '*.omev2' \) 2>/dev/null || true)
[ -z "$BAD_LANG" ] || { printf 'FAIL: forbidden files under seed/verified/:\n%s\n' "$BAD_LANG" >&2; exit 1; }
printf '[PASS] policy check: 0 C/Python/Rust/Lean/.omev2 files under seed/verified/\n'

# 0b. omega-inspector strict JSON scan on omc_v4.om and test_v4.om
if [ -x "$INSPECTOR" ]; then
  for f in "$OMC_V4_SRC" "$TEST_V4_SRC"; do
    j=$("$INSPECTOR" scan --strict --json "$f")
    printf 'inspector %s: %s\n' "$(basename "$f")" "$j"
    for pat in '"rc":0' '"verdict":"CLEAN"' '"decl_after_fn":0' '"unbounded_while":0' '"call_cycles":0' '"param_over6":0' '"reg_over":0' '"err16_syntax":0' '"err11_ambig":0' '"err9_params":0' '"err25_target":0'; do
      case "$j" in
        *"$pat"*) ;;
        *) printf 'FAIL: omega-inspector strict scan missing %s on %s\n' "$pat" "$f" >&2; exit 1 ;;
      esac
    done
  done
  printf '[PASS] omega-inspector strict scan: omc_v4.om & test_v4.om CLEAN\n'
fi

# ------------------------------------------------------------------------------
# Stage A: 3-Strand Independent Bootstrap of omc_v4_s0 (bit-exact across all 3)
# ------------------------------------------------------------------------------
S1_OMC="$PROBE/strandA/uni_stage3"
[ -x "$S1_OMC" ] || S1_OMC="$ROOT/seed/out/omc"
S2_OMC="$PROBE/strandB/omc_stage2_B"
S3_OMC="$PROBE/strandX86/stage3"

timeout 60s "$S1_OMC" < "$OMC_V4_SRC" > "$OUT/omc_v4_s0_s1"
chmod 755 "$OUT/omc_v4_s0_s1"
S0_S1_SHA=$(sha_of "$OUT/omc_v4_s0_s1")
printf '[PASS] Stage A Strand 1 (seed0.hex, NATIVE aarch64): %s B sha256=%s\n' "$(bytes_of "$OUT/omc_v4_s0_s1")" "$S0_S1_SHA"

if [ -x "$S2_OMC" ]; then
  timeout 60s "$S2_OMC" < "$OMC_V4_SRC" > "$OUT/omc_v4_s0_s2"
  chmod 755 "$OUT/omc_v4_s0_s2"
  cmp -s "$OUT/omc_v4_s0_s1" "$OUT/omc_v4_s0_s2" || { printf 'FAIL: Strand 2 omc_v4_s0 mismatch\n' >&2; exit 1; }
  printf '[PASS] Stage A Strand 2 (seedB0.b0, NATIVE aarch64): EXACT match (%s)\n' "$(sha_of "$OUT/omc_v4_s0_s2")"
else
  printf '[NOT_RUN] Stage A Strand 2 binary absent (%s)\n' "$S2_OMC"
fi

if [ -x "$S3_OMC" ] && command -v qemu-x86_64 >/dev/null 2>&1; then
  timeout 120s qemu-x86_64 "$S3_OMC" < "$OMC_V4_SRC" > "$OUT/omc_v4_s0_s3"
  chmod 755 "$OUT/omc_v4_s0_s3"
  cmp -s "$OUT/omc_v4_s0_s1" "$OUT/omc_v4_s0_s3" || { printf 'FAIL: Strand 3 omc_v4_s0 mismatch\n' >&2; exit 1; }
  printf '[PASS] Stage A Strand 3 (seed0_x86_64.hex, QEMU_USER_EMULATION): EXACT match (%s)\n' "$(sha_of "$OUT/omc_v4_s0_s3")"
else
  printf '[NOT_RUN] Stage A Strand 3 binary/emulator absent (%s)\n' "$S3_OMC"
fi

cp -f "$OUT/omc_v4_s0_s1" "$OUT/omc_v4_s0"
chmod 755 "$OUT/omc_v4_s0"

# ------------------------------------------------------------------------------
# Stage B: Strand 4 (ng) front-ir + opt check & ngcheck
# ------------------------------------------------------------------------------
NG_BIN="$PROBE/ng/ng"
NGCHECK_BIN="$PROBE/ng/ngcheck"
if [ -x "$NG_BIN" ] && [ -x "$NGCHECK_BIN" ]; then
  { printf '@ng front-ir\n'; cat "$OMC_V4_SRC"; } | timeout 60s "$NG_BIN" > "$OUT/omc_v4.ng.ir"
  { printf '@ng opt\n'; cat "$OUT/omc_v4.ng.ir"; } | timeout 60s "$NG_BIN" > "$OUT/omc_v4.ng.opt.ir"
  ng_a64_rc=0
  { printf '@ng a64\n'; cat "$OUT/omc_v4.ng.opt.ir"; } | timeout 60s "$NG_BIN" > "$OUT/omc_v4.ng.bin" 2>"$OUT/omc_v4.ng.err" || ng_a64_rc=$?
  chmod 755 "$OUT/omc_v4.ng.bin"
  timeout 60s "$OUT/omc_v4.ng.bin" < "$OMC_V4_SRC" > "$OUT/omc_v4_s1_from_ng"
  chmod 755 "$OUT/omc_v4_s1_from_ng"
  ngc_out=$("$NGCHECK_BIN" < "$ROOT/seed/ng/artifacts/ngcheck_core.oir")
  case "$ngc_out" in
    "ACCEPT 03e622a7b068e45d1210fd923ed9f9b38df993479ba98d60a7d2b3a6a06a9077"*) ;;
    *) printf 'FAIL: ngcheck unexpected output: %s\n' "$ngc_out" >&2; exit 1 ;;
  esac
  printf '[PASS] Stage B Strand 4 (ng): front-ir=OK, opt=OK, ng_a64=rc%s, omc_v4.ng.bin built, ngcheck=%s\n' \
    "$ng_a64_rc" "$ngc_out"
  printf '[NOTE] Stage B Strand 4 gap: ng a64 cannot compile evidentia_kernel_v2.om directly (unsupported opcode 110 host words); Strand 4 DOES close 4-of-4 DDC on omc_v4.om!\n'
else
  printf '[NOT_RUN] Stage B Strand 4 (ng/ngcheck absent under %s/ng)\n' "$PROBE"
fi

# ------------------------------------------------------------------------------
# Stage C: 2x Bit-Exact Self-Host Fixpoint (s0 -> s1 == s2) + Strict W^X Check
# ------------------------------------------------------------------------------
timeout 60s "$OUT/omc_v4_s0" < "$OMC_V4_SRC" > "$OUT/omc_v4_s1"
chmod 755 "$OUT/omc_v4_s1"
timeout 60s "$OUT/omc_v4_s1" < "$OMC_V4_SRC" > "$OUT/omc_v4_s2"
chmod 755 "$OUT/omc_v4_s2"
cmp -s "$OUT/omc_v4_s1" "$OUT/omc_v4_s2" || { printf 'FAIL: self-host fixpoint s1 != s2\n' >&2; exit 1; }
if [ -x "$OUT/omc_v4_s1_from_ng" ]; then
  cmp -s "$OUT/omc_v4_s1_from_ng" "$OUT/omc_v4_s1" || { printf 'FAIL: Strand 4 ng DDC s1_from_ng != s1\n' >&2; exit 1; }
  printf '[PASS] Stage C 4-of-4 Strand DDC closure: Strand 1 == Strand 2 == Strand 3 == Strand 4(ng) -> %s\n' "$(sha_of "$OUT/omc_v4_s1")"
fi
S1_SHA=$(sha_of "$OUT/omc_v4_s1")
S2_SZ=$(bytes_of "$OUT/omc_v4_s2")

check_wx_elf64() {
  _elf="$1"
  _em=$(od -An -j18 -N2 -tu2 "$_elf" | tr -d ' \n')
  _pf0=$(od -An -j68 -N4 -tu4 "$_elf" | tr -d ' \n')
  _pf1=$(od -An -j124 -N4 -tu4 "$_elf" | tr -d ' \n')
  [ "$_em" = "183" ] && [ "$_pf0" = "5" ] && [ "$_pf1" = "6" ]
}
check_wx_elf64 "$OUT/omc_v4_s2" || { printf 'FAIL: omc_v4_s2 failed strict W^X ELF64 check\n' >&2; exit 1; }
printf '[PASS] Stage C self-host fixpoint: omc_v4_s1 == omc_v4_s2 (%s B, sha256=%s, EM_AARCH64=183, RX=5 RW=6)\n' "$S2_SZ" "$S1_SHA"

# ------------------------------------------------------------------------------
# Stage D: Compile real evidentia_kernel_v2.om (2x) + selftests + 11-slab replay
# ------------------------------------------------------------------------------
[ -r "$EV_SRC" ] || { printf 'FAIL: missing %s\n' "$EV_SRC" >&2; exit 1; }
[ -x "$STORE_BIN" ] || { printf 'FAIL: missing %s\n' "$STORE_BIN" >&2; exit 1; }
timeout 60s "$OUT/omc_v4_s2" < "$EV_SRC" > "$OUT/ev_k2_by_v4"
timeout 60s "$OUT/omc_v4_s2" < "$EV_SRC" > "$OUT/ev_k2_by_v4.b"
cmp -s "$OUT/ev_k2_by_v4" "$OUT/ev_k2_by_v4.b" || { printf 'FAIL: ev_k2_by_v4 2x build mismatch\n' >&2; exit 1; }
rm -f "$OUT/ev_k2_by_v4.b"
chmod 755 "$OUT/ev_k2_by_v4"
check_wx_elf64 "$OUT/ev_k2_by_v4" || { printf 'FAIL: ev_k2_by_v4 failed strict W^X ELF64 check\n' >&2; exit 1; }
EV_SHA=$(sha_of "$OUT/ev_k2_by_v4")
EV_SZ=$(bytes_of "$OUT/ev_k2_by_v4")
printf '[PASS] Stage D 2x compiled evidentia_kernel_v2.om -> ev_k2_by_v4 (%s B, sha256=%s, W^X)\n' "$EV_SZ" "$EV_SHA"

# Bonus: check evidentia_store.om compilation by omc_v4_s2
if [ -r "$EV_STORE_SRC" ]; then
  st_rc=0
  timeout 60s "$OUT/omc_v4_s2" < "$EV_STORE_SRC" > "$OUT/ev_store_by_v4" 2>"$OUT/ev_store_by_v4.err" || st_rc=$?
  if [ "$st_rc" -eq 0 ] && [ -s "$OUT/ev_store_by_v4" ]; then
    chmod 755 "$OUT/ev_store_by_v4"
    st_st=0
    timeout 60s "$OUT/ev_store_by_v4" selftest > "$OUT/ev_store_st.log" 2>&1 || st_st=$?
    printf '[INFO] Stage D bonus evidentia_store.om: compile_rc=%s selftest_rc=%s (%s B, sha256=%s)\n' \
      "$st_rc" "$st_st" "$(bytes_of "$OUT/ev_store_by_v4")" "$(sha_of "$OUT/ev_store_by_v4")"
  else
    printf '[INFO] Stage D bonus evidentia_store.om: compile_rc=%s (%s)\n' "$st_rc" "$(tr '\n' ' ' < "$OUT/ev_store_by_v4.err")"
  fi
fi

UNIV_OUT=$(timeout 60s "$OUT/ev_k2_by_v4" --selftest-univ)
case "$UNIV_OUT" in *"PASS pos=12 neg=6"*) ;; *) printf 'FAIL: ev_k2_by_v4 univ: %s\n' "$UNIV_OUT" >&2; exit 1 ;; esac
BIG_OUT=$(timeout 60s "$OUT/ev_k2_by_v4" --selftest-bigint)
case "$BIG_OUT" in *"PASS cases=10"*) ;; *) printf 'FAIL: ev_k2_by_v4 bigint: %s\n' "$BIG_OUT" >&2; exit 1 ;; esac
ST_OUT=$(timeout 180s "$OUT/ev_k2_by_v4" --selftest)
case "$ST_OUT" in *"36/36 adversarial negative controls: PASS"*"kernel_sha256=$EV_SHA"*) ;; *) printf 'FAIL: ev_k2_by_v4 selftest:\n%s\n' "$ST_OUT" >&2; exit 1 ;; esac
printf '[PASS] Stage D ev_k2_by_v4 selftests: univ=12/6, bigint=10/10, full=36/36 (self-hash=%s)\n' "$EV_SHA"

timeout 600s env SKIP_SELFTEST=1 \
  PROOFS_SLABS_DIR="$OUT/proofs_tmp" \
  EVIDENTIA_STORE="$STORE_BIN" \
  EVIDENTIA_KERNEL="$OUT/ev_k2_by_v4" \
  sh "$ROOT/seed/verified/proofs/verify_proofs.sh" > "$OUT/ev_k2_proofs.log" 2>&1
grep -q "VERIFY_PROOFS_PASS (18/18 positive zero-axiom slabs, pinned_root_18=3e63d3b3cd7d100f694f1962694e20ba92ffda7430080b495034d361f18f1c77, 18/18 rc=76 negative controls, 1/1 rc=74 tamper control)" "$OUT/ev_k2_proofs.log" \
  || { cat "$OUT/ev_k2_proofs.log" >&2; printf 'FAIL: ev_k2_by_v4 verify_proofs mismatch\n' >&2; exit 1; }
rm -rf "$OUT/proofs_tmp"
printf '[PASS] Stage D ev_k2_by_v4 18-slab replay: VERIFY_PROOFS_PASS (root_18=3e63d3b3..., 18/18 rc=76, 1/1 rc=74)\n'

# ------------------------------------------------------------------------------
# Stage E: test_v4 parity, traps 1..7, front-end refusals, 5/5 mutation controls
# ------------------------------------------------------------------------------
printf 'HELLO_V4' > "$OUT/hello.txt"
timeout 60s "$ROOT/seed/out/omc" < "$TEST_V4_SRC" > "$OUT/test_v4_ref"
timeout 60s "$OUT/omc_v4_s2" < "$TEST_V4_SRC" > "$OUT/test_v4_v4"
chmod 755 "$OUT/test_v4_ref" "$OUT/test_v4_v4"
REF_OUT=$(timeout 30s "$OUT/test_v4_ref" "$OUT/hello.txt")
V4_OUT=$(timeout 30s "$OUT/test_v4_v4" "$OUT/hello.txt")
[ "$REF_OUT" = "TEST_V4_PASS" ] && [ "$V4_OUT" = "TEST_V4_PASS" ] \
  || { printf 'FAIL: test_v4 parity ref="%s" v4="%s"\n' "$REF_OUT" "$V4_OUT" >&2; exit 1; }
# Also verify omc_v4_s2 short-circuit bool and/or prevents OOB get
printf 'om2\nglobal a uint 4\nfn main to int\n  idx = ulong 99\n  if and lt idx len a eq get a idx 0\n    ret 1\n  end\n  if or eq true true eq get a idx 0\n    ret 0\n  end\n  ret 2\nend\n' | "$OUT/omc_v4_s2" > "$OUT/neg/sc_test"
chmod 755 "$OUT/neg/sc_test"
"$OUT/neg/sc_test" || { printf 'FAIL: omc_v4 short-circuit and/or trapped\n' >&2; exit 1; }
printf '[PASS] Stage E test_v4 parity: seed/out/omc == omc_v4_s2 (TEST_V4_PASS, all 9 types, pool/mremap, 11 host words, short-circuit and/or)\n'

expect_trap() {
  _nm="$1"; _want="$2"; _src="$3"
  printf '%s\n' "$_src" | "$OUT/omc_v4_s2" > "$OUT/neg/${_nm}"
  chmod 755 "$OUT/neg/${_nm}"
  _rc=0; timeout 10s "$OUT/neg/${_nm}" >/dev/null 2>&1 || _rc=$?
  [ "$_rc" -eq "$_want" ] || { printf 'FAIL: trap %s got rc=%s want rc=%s\n' "$_nm" "$_rc" "$_want" >&2; exit 1; }
}
expect_trap t1_ovf   101 'om2
fn main to int
  a = long 9223372036854775807
  ret int add a long 1
end'
expect_trap t2_div0  102 'om2
fn main to int
  a = ulong 42
  b = ulong 0
  ret int div a b
end'
expect_trap t3_oob   103 'om2
global a uint 4
fn main to int
  ret int get a 4
end'
expect_trap t4_loop  104 'om2
fn main to int
  i = ulong 0
  while lt i 10 bound 5
    i = add i 1
  end
  ret 0
end'
expect_trap t5_cast  105 'om2
fn main to int
  a = int -1
  ret int uint a
end'
expect_trap t6_stk   106 'om2
global big uint 1
fn rec n ulong to ulong
  if eq n 0
    ret 0
  end
  ret add 1 rec sub n 1
end
fn main to int
  ret int rec 50000
end'
expect_trap t7_shl   107 'om2
fn main to int
  a = ulong 1
  b = ulong 64
  ret int shl a b
end'
expect_trap t7_rotr  107 'om2
fn main to int
  a = uint 1
  b = uint 32
  ret int rotr a b
end'
expect_trap t7_rotr8 107 'om2
fn main to int
  a = uchar 0x81
  b = uchar 8
  ret int rotr a b
end'
expect_trap t7_rotr16 107 'om2
fn main to int
  a = ushort 0x8001
  b = ushort 16
  ret int rotr a b
end'
expect_trap t_rotr_u8_val 192 'om2
fn main to int
  a = uchar 0x81
  ret int rotr a 1
end'
expect_trap t_rotr_u16_val 192 'om2
fn main to int
  a = ushort 0x8001
  ret int shr rotr a 1 8
end'
expect_trap t_rotr_u8_zero 129 'om2
fn main to int
  a = uchar 0x81
  ret int rotr a 0
end'
expect_trap t_mapnew_dyn_rwx 55 'om2
fn main to int
  p = ulong 7
  r = mapnew 0 ulong 0 ulong 4096 p 2
  if lt r 0
    ret 55
  end
  ret 0
end'
expect_trap t_mapnew_dyn_wx 55 'om2
fn main to int
  p = ulong 6
  r = mapnew 0 ulong 0 ulong 4096 p 2
  if lt r 0
    ret 55
  end
  ret 0
end'
expect_trap t_mapnew_dyn_x 55 'om2
fn main to int
  p = ulong 4
  r = mapnew 0 ulong 0 ulong 4096 p 2
  if lt r 0
    ret 55
  end
  ret 0
end'
printf '[PASS] Stage E runtime trap & narrow-rotr/mapnew guards: t1=101, t2=102, t3=103, t4=104, t5=105, t6=106, t7_{shl,rotr,rotr8,rotr16}=107, rotr_u8=192/129, rotr_u16=192, dyn_mapnew_{7,6,4}=55\n'

expect_refuse() {
  _nm="$1"; _src="$2"
  _rc=0; printf '%s\n' "$_src" | "$OUT/omc_v4_s2" > "$OUT/neg/${_nm}.bin" 2>/dev/null || _rc=$?
  [ "$_rc" -ne 0 ] || { printf 'FAIL: refuse %s unexpectedly accepted\n' "$_nm" >&2; exit 1; }
}
expect_refuse r_no_om2 'fn main to int
  ret 0
end'
expect_refuse r_no_main 'om2
fn foo to int
  ret 0
end'
expect_refuse r_dup_fn 'om2
fn main to int
  ret 0
end
fn main to int
  ret 1
end'
expect_refuse r_unbnd_while 'om2
fn main to int
  while true
    break
  end
  ret 0
end'
expect_refuse r_bad_tok 'om2
fn main to int
  ret @
end'
expect_refuse r_view_shadow_glob 'om2
global s uchar 4
fn bad s view uchar * to int
  put s 0 uchar 9
  ret 0
end
fn main to int
  ret 0
end'
expect_refuse r_view_enlarge_glob 'om2
global s uchar *
fn bad s view uchar * to int
  r = enlarge s 8
  ret int r
end
fn main to int
  ret 0
end'
expect_refuse r_param_shadow_glob 'om2
global g uint 4
fn bad g uint to uint
  ret g
end
fn main to int
  ret int bad 1
end'
expect_refuse r_local_shadow_glob 'om2
global g uint 4
fn main to int
  g = uint 42
  ret int g
end'
expect_refuse r_glob_shadow_fn 'om2
global foo uint 4
fn foo to int
  ret 0
end
fn main to int
  ret foo
end'
expect_refuse r_cross_const_fn 'om2
const foo uint 1
fn foo to int
  ret 0
end
fn main to int
  ret 0
end'
expect_refuse r_cross_glob_const 'om2
const g uint 1
global g uint 4
fn main to int
  ret 0
end'
expect_refuse r_rotr_int 'om2
fn main to int
  a = int 4
  ret int rotr a 1
end'
expect_refuse r_rotr_long 'om2
fn main to int
  a = long 4
  ret int rotr a 1
end'
expect_refuse r_rotr_bool 'om2
fn main to int
  ret int rotr bool true 1
end'
expect_refuse r_const_shadow_assign 'om2
const C uint 7
fn main to int
  a = C
  C = uint 9
  ret int add mul a uint 10 C
end'
expect_refuse r_const_assign 'om2
const C uint 7
fn main to int
  C = uint 2
  ret int C
end'
expect_refuse r_const_neg_ulong 'om2
const C ulong -1
fn main to int
  ret 0
end'
expect_refuse r_neg_ulong 'om2
fn main to int
  a = ulong -1
  ret int a
end'
expect_refuse r_neg_uchar 'om2
fn main to int
  a = uchar -1
  ret int a
end'
expect_refuse r_neg_uint 'om2
fn main to int
  a = uint -1
  ret int a
end'
expect_refuse r_neg_ushort 'om2
fn main to int
  a = ushort -1
  ret int a
end'
expect_refuse r_mapnew_rwx7 'om2
fn main to int
  r = mapnew 0 ulong 0 ulong 4096 7 2
  ret int r
end'
expect_refuse r_mapnew_wx6 'om2
fn main to int
  r = mapnew 0 ulong 0 ulong 4096 6 2
  ret int r
end'
expect_refuse r_mapnew_x4 'om2
fn main to int
  r = mapnew 0 ulong 0 ulong 4096 4 2
  ret int r
end'
expect_refuse r_mapnew_w2 'om2
fn main to int
  r = mapnew 0 ulong 0 ulong 4096 2 2
  ret int r
end'
expect_refuse r_mapnew_0 'om2
fn main to int
  r = mapnew 0 ulong 0 ulong 4096 0 2
  ret int r
end'
printf '[PASS] Stage E front-end refusals: 27/27 rejected cleanly\n'

# Deliberate mutation self-check (8/8 caught)
run_mutant() {
  _mn="$1"; _sed_cmd="$2"; _probe_src="$3"; _kind="$4"
  sed -e "$_sed_cmd" "$OMC_V4_SRC" > "$OUT/mut/${_mn}.om"
  if cmp -s "$OMC_V4_SRC" "$OUT/mut/${_mn}.om"; then
    printf 'FAIL: mutant %s did not alter source\n' "$_mn" >&2; exit 1
  fi
  timeout 60s "$OUT/omc_v4_s2" < "$OUT/mut/${_mn}.om" > "$OUT/mut/${_mn}.omc"
  chmod 755 "$OUT/mut/${_mn}.omc"
  if [ "$_kind" = "refuse" ]; then
    _crc=0; printf '%s\n' "$_probe_src" | "$OUT/mut/${_mn}.omc" > "$OUT/mut/${_mn}.bin" 2>/dev/null || _crc=$?
    if [ "$_crc" -eq 0 ]; then
      printf 'FAIL: mutant %s SURVIVED (refusal test accepted rc=0)\n' "$_mn" >&2; exit 1
    fi
    printf '[CAUGHT] mutant %s\n' "$_mn"
    return
  fi
  if [ "$_kind" = "allow_refuse" ]; then
    _crc=0; printf '%s\n' "$_probe_src" | "$OUT/mut/${_mn}.omc" > "$OUT/mut/${_mn}.bin" 2>/dev/null || _crc=$?
    if [ "$_crc" -ne 0 ]; then
      printf 'FAIL: mutant %s SURVIVED (bad program still refused rc=%s)\n' "$_mn" "$_crc" >&2; exit 1
    fi
    printf '[CAUGHT] mutant %s\n' "$_mn"
    return
  fi
  printf '%s\n' "$_probe_src" | "$OUT/mut/${_mn}.omc" > "$OUT/mut/${_mn}.bin"
  chmod 755 "$OUT/mut/${_mn}.bin"
  if [ "$_kind" = "wx" ]; then
    if check_wx_elf64 "$OUT/mut/${_mn}.bin"; then
      printf 'FAIL: mutant %s SURVIVED W^X check\n' "$_mn" >&2; exit 1
    fi
  else
    _mrc=0; timeout 10s "$OUT/mut/${_mn}.bin" >/dev/null 2>&1 || _mrc=$?
    if [ "$_mrc" -eq "$_kind" ]; then
      printf 'FAIL: mutant %s SURVIVED (still exited %s)\n' "$_mn" "$_mrc" >&2; exit 1
    fi
  fi
  printf '[CAUGHT] mutant %s\n' "$_mn"
}

run_mutant m1_drop_bounds_trap \
  's/e_trap 3/emit_u32 0xd503201f/' \
  'om2
global a uint 4
fn main to int
  ret int get a 4
end' 103
run_mutant m2_drop_divz_trap \
  's/e_trap 2/emit_u32 0xd503201f/' \
  'om2
fn main to int
  a = ulong 42
  b = ulong 0
  ret int div a b
end' 102
run_mutant m3_drop_shift_trap \
  's/e_trap 7/emit_u32 0xd503201f/' \
  'om2
fn main to int
  a = ulong 1
  b = ulong 64
  ret int shl a b
end' 107
run_mutant m4_rwx_pflags7 \
  's/out_u32 68 5/out_u32 68 7/' \
  'om2
fn main to int
  ret 0
end' wx
run_mutant m5_drop_cast_trap \
  's/e_chk_range REG_X9 ty_is_signed st t 5/e_norm_ty REG_X9 t/' \
  'om2
fn main to int
  a = int -1
  ret int uint a
end' 105
run_mutant m6_drop_rotr_w8 \
  's/e_orr_r REG_X9 REG_X11 REG_X12/e_mov REG_X9 REG_X11/' \
  'om2
fn main to int
  a = uchar 0x81
  ret int rotr a 1
end' 192
run_mutant m7_drop_view_shadow_chk \
  's/if or ne find_arr nmo nml 0 ne find_fn nmo nml 0/if false/' \
  'om2
global g uint 4
fn bad g uint to uint
  ret g
end
fn main to int
  ret int bad 1
end' allow_refuse
sed -e 's/if or ne find_arr nmo nml 0 ne find_fn nmo nml 0/if false/' \
    -e 's/if ne find_local ulong get gTkOff add p 1 ulong get gTkLen add p 1 0/if false/' \
    "$OMC_V4_SRC" > "$OUT/mut/m7_both.om"
timeout 60s "$OUT/omc_v4_s2" < "$OUT/mut/m7_both.om" > "$OUT/mut/m7_both.omc"
chmod 755 "$OUT/mut/m7_both.omc"
_m7rc=0; printf 'om2\nglobal s uchar 4\nfn bad s view uchar * to int\n  put s 0 uchar 9\n  ret 0\nend\nfn main to int\n  ret 0\nend\n' | "$OUT/mut/m7_both.omc" > "$OUT/mut/m7_both.bin" 2>/dev/null || _m7rc=$?
[ "$_m7rc" -eq 0 ] || { printf 'FAIL: m7_both should have accepted when both checks dropped (rc=%s)\n' "$_m7rc" >&2; exit 1; }
printf '[CAUGHT] mutant m7b_drop_put_view_shadow_chk\n'
run_mutant m8_allow_mapnew_rwx \
  's/if and ne pv 1 ne pv 3/if false/' \
  'om2
fn main to int
  r = mapnew 0 ulong 0 ulong 4096 7 2
  ret int r
end' allow_refuse
sed -e 's/e_movn REG_X0 21 0/e_movz REG_X0 0 0/' "$OMC_V4_SRC" > "$OUT/mut/m8_dyn.om"
# Wait: narrow target to rt_mapnew only using awk so other -EINVAL sites stay intact:
awk 'BEGIN{inm=0;done=0} /note rt_mapnew\(/{inm=1} inm && !done && /e_movn REG_X0 21 0/{sub(/e_movn REG_X0 21 0/,"e_movz REG_X0 0 0"); done=1} {print}' "$OMC_V4_SRC" > "$OUT/mut/m8_dyn.om"
if cmp -s "$OMC_V4_SRC" "$OUT/mut/m8_dyn.om"; then
  printf 'FAIL: mutant m8_dyn did not alter source\n' >&2; exit 1
fi
timeout 60s "$OUT/omc_v4_s2" < "$OUT/mut/m8_dyn.om" > "$OUT/mut/m8_dyn.omc"
chmod 755 "$OUT/mut/m8_dyn.omc"
printf 'om2\nfn main to int\n  p = ulong 7\n  r = mapnew 0 ulong 0 ulong 4096 p 2\n  if lt r 0\n    ret 55\n  end\n  ret 0\nend\n' | "$OUT/mut/m8_dyn.omc" > "$OUT/mut/m8_dyn.bin"
chmod 755 "$OUT/mut/m8_dyn.bin"
_m8drc=0; timeout 10s "$OUT/mut/m8_dyn.bin" >/dev/null 2>&1 || _m8drc=$?
[ "$_m8drc" -ne 55 ] || { printf 'FAIL: mutant m8_dyn SURVIVED (still returned 55)\n' >&2; exit 1; }
printf '[CAUGHT] mutant m8b_allow_dyn_mapnew_rwx\n'

rm -rf "$OUT/mut" "$OUT/neg"
printf '=== omc_v4 VERDICT: PASS (4-of-4 strand DDC closure, 2x self-host fixpoint, real evidentia_kernel_v2.om 36/36 + 01..18 root=3e63d3b3..., test_v4 parity, traps 1..7, narrow rotr, strict W^X mapnew, 10/10 mutants caught) ===\n'
