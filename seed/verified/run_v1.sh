#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/verified/run_v1.sh: Fail-closed pure-Omega build & verification runner for omc_v1.
# Compiles omc_v1 (2x bit-exact), test_v1 (2x bit-exact), unmodified seed/rv64/rv64_sim.om,
# and a build-local CLI wrapper around unmodified seed/rv64/rv64_lib.om.
# Runs omega-inspector strict scan, selftest (16/16), test_v1 (66 edge + 18 refusals +
# OSC1IR v1 refusals 20..27 + deep 18x480 stack guard + 200 random differential),
# 3-way OSC1IR v1 parity (omc_v1 eval == omc_v1 ELF/rv64_sim == unmodified rv64_lib/rv64_sim),
# CLI cert/verify-cert + SHA-256 check, and deliberate mutation negative controls.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
cd "$ROOT"

ARCH=$(uname -m)
case "$ARCH" in
  x86_64|amd64)
    OMC="${OMC:-$ROOT/seed/out/omc-x86_64}"
    TARGET_PREFIX="target x86linux"
    HOST_DESC="x86_64 (target x86linux)"
    ;;
  aarch64|arm64)
    OMC="${OMC:-$ROOT/seed/out/omc}"
    TARGET_PREFIX=""
    HOST_DESC="aarch64 (native a64linux)"
    ;;
  *)
    printf 'run_v1.sh: unsupported host architecture: %s\n' "$ARCH" >&2
    exit 3
    ;;
esac

if [ ! -x "$OMC" ]; then
  printf 'run_v1.sh: native seeded compiler not found: %s\n' "$OMC" >&2
  exit 3
fi

INSPECTOR="${OMEGA_INSPECTOR:-/home/drakestapleton/.local/bin/omega-inspector}"
OUT="$ROOT/build/verified/v1"
CASES="$OUT/cases"
CLI="$OUT/cli"
rm -rf "$CASES" "$CLI"
mkdir -p "$OUT" "$CASES" "$CLI"

sha_of() {
  sha256sum "$1" | awk '{print $1}'
}

compile_om() {
  src_file="$1"
  out_bin="$2"
  err_file="${out_bin}.err"
  if [ -n "$TARGET_PREFIX" ]; then
    { printf '%s\n' "$TARGET_PREFIX"; cat "$src_file"; } | timeout --kill-after=10s 120s "$OMC" > "$out_bin" 2> "$err_file"
  else
    timeout --kill-after=10s 120s "$OMC" < "$src_file" > "$out_bin" 2> "$err_file"
  fi
  chmod 755 "$out_bin"
  rm -f "$err_file"
}

compile_test_v1() {
  out_bin="$1"
  err_file="${out_bin}.err"
  if [ -n "$TARGET_PREFIX" ]; then
    {
      printf '%s\n' "$TARGET_PREFIX"
      sed '/^note === CLI_MAIN_BEGIN ===/,$d' "$ROOT/seed/verified/omc_v1.om"
      cat "$ROOT/seed/verified/test_v1.om"
    } | timeout --kill-after=10s 120s "$OMC" > "$out_bin" 2> "$err_file"
  else
    {
      sed '/^note === CLI_MAIN_BEGIN ===/,$d' "$ROOT/seed/verified/omc_v1.om"
      cat "$ROOT/seed/verified/test_v1.om"
    } | timeout --kill-after=10s 120s "$OMC" > "$out_bin" 2> "$err_file"
  fi
  chmod 755 "$out_bin"
  rm -f "$err_file"
}

build_rv64_cli() {
  out_src="$OUT/rv64_cli.om"
  out_bin="$OUT/rv64_cli"
  {
    printf 'om2\n'
    printf 'global rc_path uchar 4096\n'
    printf 'global rc_buf uchar 65536\n'
    cat "$ROOT/seed/rv64/rv64_lib.om"
    cat <<'OMEOF'
fn main to int
  if ne argcnt 3
    ret 90
  end
  u_pl = argread 1 rc_path 0 4095
  if le u_pl 0
    ret 90
  end
  u_fd = fopen rc_path 0 ulong u_pl 0 0
  if lt u_fd 0
    ret 90
  end
  u_tot = ulong 0
  while lt u_tot 2620252 bound 64
    u_n = read int u_fd rc_buf 0 65536
    if lt u_n 0
      u_z = fclose int u_fd
      ret 90
    end
    if eq u_n 0
      break
    end
    rv_ens_in add u_tot ulong u_n
    for u_i ulong ulong u_n bound 65536
      put rv_in add u_tot u_i get rc_buf u_i
    end
    u_tot = add u_tot ulong u_n
  end
  u_z = fclose int u_fd
  put rv_in_len 0 u_tot
  u_rc = rv_run_in
  if ne u_rc 0
    ret int u_rc
  end
  u_ol = argread 2 rc_path 0 4095
  if le u_ol 0
    ret 90
  end
  u_of = fopen rc_path 0 ulong u_ol 577 493
  if lt u_of 0
    ret 90
  end
  u_on = get rv_out_len 0
  u_p = ulong 0
  while lt u_p u_on bound 1048576
    u_k = write int u_of rv_out u_p sub u_on u_p
    if le u_k 0
      u_z = fclose int u_of
      ret 90
    end
    u_p = add u_p ulong u_k
  end
  u_z = fclose int u_of
  ret 0
end
OMEOF
  } > "$out_src"
  compile_om "$out_src" "$out_bin"
}

printf '=== seed/verified/run_v1.sh (%s) ===\n' "$HOST_DESC"
printf 'compiler: %s (sha256=%s)\n' "$OMC" "$(sha_of "$OMC")"

# 0. Policy check: pure seeded .om only under seed/verified/
BAD_LANG=$(find "$ROOT/seed/verified" -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' -o -name '*.rs' -o -name '*.lean' \) 2>/dev/null || true)
if [ -n "$BAD_LANG" ]; then
  printf 'FAIL: forbidden non-.om files under seed/verified/:\n%s\n' "$BAD_LANG" >&2
  exit 1
fi
printf '[PASS] policy check: 0 C/Python/Rust/Lean files under seed/verified/\n'

# 1. Strict omega-inspector scan on omc_v1.om and test_v1.om
if [ ! -x "$INSPECTOR" ]; then
  printf 'FAIL: omega-inspector not found: %s\n' "$INSPECTOR" >&2
  exit 1
fi
INSP_OMC=$("$INSPECTOR" scan --strict --json "$ROOT/seed/verified/omc_v1.om")
INSP_TEST=$("$INSPECTOR" scan --strict --json "$ROOT/seed/verified/test_v1.om")
printf 'inspector omc_v1.om:  %s\n' "$INSP_OMC"
printf 'inspector test_v1.om: %s\n' "$INSP_TEST"
for field in '"rc":0' '"decl_after_fn":0' '"unbounded_while":0' '"reg_over":0' '"param_over6":0' '"call_cycles":0'; do
  case "$INSP_OMC" in
    *"$field"*) ;;
    *) printf 'FAIL: omc_v1.om missing %s\n' "$field" >&2; exit 1 ;;
  esac
  case "$INSP_TEST" in
    *"$field"*) ;;
    *) printf 'FAIL: test_v1.om missing %s\n' "$field" >&2; exit 1 ;;
  esac
done
printf '[PASS] omega-inspector strict scan: rc=0 decl_after_fn=0 unbounded_while=0 reg_over=0 param_over6=0 call_cycles=0\n'

# 2. 2x bit-exact reproducible builds of omc_v1 and test_v1 + unmodified rv64_sim + rv64_lib CLI wrapper
compile_om "$ROOT/seed/verified/omc_v1.om" "$OUT/omc_v1"
compile_om "$ROOT/seed/verified/omc_v1.om" "$OUT/omc_v1.b"
cmp -s "$OUT/omc_v1" "$OUT/omc_v1.b" || { printf 'FAIL: omc_v1 2x build mismatch\n' >&2; exit 1; }
rm -f "$OUT/omc_v1.b"
printf '[PASS] 2x reproducible build omc_v1:  %s B  sha256=%s\n' "$(wc -c < "$OUT/omc_v1" | tr -d ' ')" "$(sha_of "$OUT/omc_v1")"

compile_test_v1 "$OUT/test_v1"
compile_test_v1 "$OUT/test_v1.b"
cmp -s "$OUT/test_v1" "$OUT/test_v1.b" || { printf 'FAIL: test_v1 2x build mismatch\n' >&2; exit 1; }
rm -f "$OUT/test_v1.b"
printf '[PASS] 2x reproducible build test_v1: %s B  sha256=%s\n' "$(wc -c < "$OUT/test_v1" | tr -d ' ')" "$(sha_of "$OUT/test_v1")"

compile_om "$ROOT/seed/rv64/rv64_sim.om" "$OUT/rv64_sim"
printf '[PASS] build seed/rv64/rv64_sim.om:   %s B  sha256=%s\n' "$(wc -c < "$OUT/rv64_sim" | tr -d ' ')" "$(sha_of "$OUT/rv64_sim")"

build_rv64_cli
printf '[PASS] build unmodified rv64_lib CLI: %s B  sha256=%s\n' "$(wc -c < "$OUT/rv64_cli" | tr -d ' ')" "$(sha_of "$OUT/rv64_cli")"

# 3. Built-in selftest (16/16)
timeout --kill-after=5s 60s "$OUT/omc_v1" selftest

# 4. Full pure-OM-2 test_v1 suite (66 edge + 18 refusals + 8 bad IR + deep 18x480 + 200 random)
timeout --kill-after=10s 120s "$OUT/test_v1" "$CASES"

# 5. 3-way OSC1IR v1 parity on ALL exported edge + random cases:
#    (a) omc_v1 emitted RV64IM ELF64 on unmodified rv64_sim.om
#    (b) omc_v1 emitted OSC1IR v1 -> unmodified rv64_lib.om -> unmodified rv64_sim.om
#    (c) omc_v1 compile-ir <case.ir> -> unmodified rv64_sim.om
PAR_PASS=0
PAR_TOTAL=0
while IFS=$(printf '\t') read -r ir_path elf_path exp_rc; do
  [ -n "$ir_path" ] || continue
  PAR_TOTAL=$((PAR_TOTAL + 1))

  v1_rc=0
  timeout 30s "$OUT/rv64_sim" "$elf_path" >/dev/null 2>&1 || v1_rc=$?
  [ "$v1_rc" -eq "$exp_rc" ] || { printf 'FAIL: omc_v1 ELF %s exit %s expected %s\n' "$elf_path" "$v1_rc" "$exp_rc" >&2; exit 1; }

  lib_elf="${ir_path}.lib.elf"
  timeout 30s "$OUT/rv64_cli" "$ir_path" "$lib_elf" >/dev/null 2>&1
  lib_rc=0
  timeout 30s "$OUT/rv64_sim" "$lib_elf" >/dev/null 2>&1 || lib_rc=$?
  [ "$lib_rc" -eq "$exp_rc" ] || { printf 'FAIL: rv64_lib ELF from %s exit %s expected %s\n' "$ir_path" "$lib_rc" "$exp_rc" >&2; exit 1; }

  cir_elf="${ir_path}.cir.elf"
  timeout 30s "$OUT/omc_v1" compile-ir "$ir_path" "$cir_elf" >/dev/null 2>&1
  cmp -s "$elf_path" "$cir_elf" || { printf 'FAIL: compile-ir != compile ELF for %s\n' "$ir_path" >&2; exit 1; }
  rm -f "$lib_elf" "$cir_elf"
  PAR_PASS=$((PAR_PASS + 1))
done < "$CASES/manifest.tsv"
[ "$PAR_TOTAL" -eq 106 ] || { printf 'FAIL: expected 106 exported parity cases (66 edge + 40 random), got %s\n' "$PAR_TOTAL" >&2; exit 1; }
printf '[PASS] 3-way OSC1IR v1 parity (omc_v1 ELF == unmodified rv64_lib/rv64_sim == compile-ir): %s/%s\n' "$PAR_PASS" "$PAR_TOTAL"

# 6. Deep 18x480 OSC1IR v1 stack guard verification (trap 6 exit 106 vs rv64_lib OOB fault 92)
timeout 30s "$OUT/omc_v1" compile-ir "$CASES/deep_stack.ir" "$CLI/deep_v1.elf"
DEEP_V1_RC=0
timeout 30s "$OUT/rv64_sim" "$CLI/deep_v1.elf" >/dev/null 2>&1 || DEEP_V1_RC=$?
[ "$DEEP_V1_RC" -eq 106 ] || { printf 'FAIL: deep_stack omc_v1 ELF expected exit 106 (trap 6), got %s\n' "$DEEP_V1_RC" >&2; exit 1; }

timeout 30s "$OUT/rv64_cli" "$CASES/deep_stack.ir" "$CLI/deep_lib.elf" >/dev/null 2>&1
DEEP_LIB_RC=0
timeout 30s "$OUT/rv64_sim" "$CLI/deep_lib.elf" >/dev/null 2>&1 || DEEP_LIB_RC=$?
[ "$DEEP_LIB_RC" -eq 92 ] || { printf 'FAIL: deep_stack unmodified rv64_lib ELF expected exit 92, got %s\n' "$DEEP_LIB_RC" >&2; exit 1; }
printf '[PASS] deep 18x480 stack guard: omc_v1=rc%s (trap 6), unmodified rv64_lib=rc%s (OOB fault)\n' "$DEEP_V1_RC" "$DEEP_LIB_RC"

# 7. CLI OSC1IR v1 refusal code parity 20..27 (omc_v1 compile-ir vs unmodified rv64_lib)
for code in 20 21 22 23 24 25 26 27; do
  bad_ir="$CASES/bad_${code}.ir"
  out_bad="$CLI/bad_${code}.elf"
  out_lib="$CLI/bad_${code}.lib.elf"
  rm -f "$out_bad" "$out_lib"
  v1_erc=0
  timeout 30s "$OUT/omc_v1" compile-ir "$bad_ir" "$out_bad" >/dev/null 2>&1 || v1_erc=$?
  [ "$v1_erc" -eq "$code" ] || { printf 'FAIL: omc_v1 compile-ir bad_%s.ir expected rc=%s got rc=%s\n' "$code" "$code" "$v1_erc" >&2; exit 1; }
  [ ! -e "$out_bad" ] || { printf 'FAIL: omc_v1 compile-ir bad_%s.ir wrote output file\n' "$code" >&2; exit 1; }
  lib_erc=0
  timeout 30s "$OUT/rv64_cli" "$bad_ir" "$out_lib" >/dev/null 2>&1 || lib_erc=$?
  [ "$lib_erc" -eq "$code" ] || { printf 'FAIL: rv64_lib bad_%s.ir expected rc=%s got rc=%s\n' "$code" "$code" "$lib_erc" >&2; exit 1; }
  [ ! -e "$out_lib" ] || { printf 'FAIL: rv64_lib bad_%s.ir wrote output file\n' "$code" >&2; exit 1; }
done
printf '[PASS] OSC1IR v1 refusal parity 20..27: 8/8 exact match (0 output files written)\n'

# 8. CLI print idempotency, compile==emit-ir->compile-ir, eval, cert + SHA-256 + verify-cert neg controls
cat <<'EOF' > "$CLI/sample.om1"
note Multi-function sample covering scalar types, calls, loop, and checked cast
fn clamp_u8 x i32 to u8
  if lt x i32 0
    ret 0
  end
  if gt x i32 255
    ret 255
  end
  ret u8 x
end
fn main to u8
  s = i32 0
  i = i32 1
  while le i i32 10 bound 20
    s = add s i
    i = add i i32 1
  end
  ret clamp_u8 s
end
EOF

EV_OUT=$(timeout 30s "$OUT/omc_v1" eval "$CLI/sample.om1")
[ "$EV_OUT" = "OK 55" ] || { printf 'FAIL: sample eval got "%s" expected "OK 55"\n' "$EV_OUT" >&2; exit 1; }
timeout 30s "$OUT/omc_v1" print "$CLI/sample.om1" > "$CLI/sample.c1.om1"
timeout 30s "$OUT/omc_v1" print "$CLI/sample.c1.om1" > "$CLI/sample.c2.om1"
cmp -s "$CLI/sample.c1.om1" "$CLI/sample.c2.om1" || { printf 'FAIL: print not idempotent\n' >&2; exit 1; }
timeout 30s "$OUT/omc_v1" emit-ir "$CLI/sample.om1" "$CLI/sample.ir"
timeout 30s "$OUT/omc_v1" compile-ir "$CLI/sample.ir" "$CLI/sample.cir.elf"
timeout 30s "$OUT/omc_v1" compile "$CLI/sample.om1" "$CLI/sample.elf"
cmp -s "$CLI/sample.cir.elf" "$CLI/sample.elf" || { printf 'FAIL: compile != emit-ir->compile-ir\n' >&2; exit 1; }
SAMPLE_RC=0
timeout 30s "$OUT/rv64_sim" "$CLI/sample.elf" >/dev/null 2>&1 || SAMPLE_RC=$?
[ "$SAMPLE_RC" -eq 55 ] || { printf 'FAIL: rv64_sim sample.elf exit %s expected 55\n' "$SAMPLE_RC" >&2; exit 1; }

timeout 30s "$OUT/omc_v1" cert "$CLI/sample.om1" "$CLI/cert.ir" "$CLI/cert.elf" "$CLI/cert.v1cert"
[ "$(awk '/^src_sha256 /{print $2}' "$CLI/cert.v1cert")" = "$(sha_of "$CLI/sample.om1")" ] || { printf 'FAIL: cert src_sha256 mismatch\n' >&2; exit 1; }
[ "$(awk '/^canon_sha256 /{print $2}' "$CLI/cert.v1cert")" = "$(sha_of "$CLI/sample.c1.om1")" ] || { printf 'FAIL: cert canon_sha256 mismatch\n' >&2; exit 1; }
[ "$(awk '/^ir_sha256 /{print $2}' "$CLI/cert.v1cert")" = "$(sha_of "$CLI/cert.ir")" ] || { printf 'FAIL: cert ir_sha256 mismatch\n' >&2; exit 1; }
[ "$(awk '/^elf_sha256 /{print $2}' "$CLI/cert.v1cert")" = "$(sha_of "$CLI/cert.elf")" ] || { printf 'FAIL: cert elf_sha256 mismatch\n' >&2; exit 1; }
VC_OUT=$(timeout 30s "$OUT/omc_v1" verify-cert "$CLI/sample.om1" "$CLI/cert.ir" "$CLI/cert.elf" "$CLI/cert.v1cert")
[ "$VC_OUT" = "VERIFY_CERT_V1_OK" ] || { printf 'FAIL: verify-cert got "%s"\n' "$VC_OUT" >&2; exit 1; }

# Negative cert controls: flip 1 byte in .om1, .ir, .elf, .v1cert
cp "$CLI/sample.om1" "$CLI/bad.om1"
printf 'x' | dd of="$CLI/bad.om1" bs=1 seek=0 count=1 conv=notrunc 2>/dev/null
timeout 30s "$OUT/omc_v1" verify-cert "$CLI/bad.om1" "$CLI/cert.ir" "$CLI/cert.elf" "$CLI/cert.v1cert" >/dev/null 2>&1 && { printf 'FAIL: cert accepted tampered .om1\n' >&2; exit 1; }

cp "$CLI/cert.ir" "$CLI/bad.ir"
printf '\000' | dd of="$CLI/bad.ir" bs=1 seek=0 count=1 conv=notrunc 2>/dev/null
timeout 30s "$OUT/omc_v1" verify-cert "$CLI/sample.om1" "$CLI/bad.ir" "$CLI/cert.elf" "$CLI/cert.v1cert" >/dev/null 2>&1 && { printf 'FAIL: cert accepted tampered .ir\n' >&2; exit 1; }

cp "$CLI/cert.elf" "$CLI/bad.elf"
printf '\007' | dd of="$CLI/bad.elf" bs=1 seek=68 count=1 conv=notrunc 2>/dev/null
timeout 30s "$OUT/omc_v1" verify-cert "$CLI/sample.om1" "$CLI/cert.ir" "$CLI/bad.elf" "$CLI/cert.v1cert" >/dev/null 2>&1 && { printf 'FAIL: cert accepted tampered .elf\n' >&2; exit 1; }

WX_RC=0
timeout 30s "$OUT/rv64_sim" "$CLI/bad.elf" >/dev/null 2>&1 || WX_RC=$?
[ "$WX_RC" -eq 91 ] || { printf 'FAIL: rv64_sim accepted W^X p_flags=7 (rc=%s)\n' "$WX_RC" >&2; exit 1; }

cp "$CLI/cert.v1cert" "$CLI/bad.v1cert"
printf '0' | dd of="$CLI/bad.v1cert" bs=1 seek=15 count=1 conv=notrunc 2>/dev/null
timeout 30s "$OUT/omc_v1" verify-cert "$CLI/sample.om1" "$CLI/cert.ir" "$CLI/cert.elf" "$CLI/bad.v1cert" >/dev/null 2>&1 && { printf 'FAIL: cert accepted tampered .v1cert\n' >&2; exit 1; }

# Cross-swap forged cert binding regression controls (caught by red-team #17)
printf 'fn main to u8\n  ret u8 1\nend\n' > "$CLI/swap_a.om1"
printf 'fn main to u8\n  ret u8 2\nend\n' > "$CLI/swap_b.om1"
timeout 30s "$OUT/omc_v1" cert "$CLI/swap_a.om1" "$CLI/swap_a.ir" "$CLI/swap_a.elf" "$CLI/swap_a.v1cert"
timeout 30s "$OUT/omc_v1" cert "$CLI/swap_b.om1" "$CLI/swap_b.ir" "$CLI/swap_b.elf" "$CLI/swap_b.v1cert"
{ sed -n '1,5p' "$CLI/swap_a.v1cert"; sed -n '6,14p' "$CLI/swap_b.v1cert"; sed -n '15,16p' "$CLI/swap_a.v1cert"; } > "$CLI/forged_ir_elf.v1cert"
SWAP1_RC=0
timeout 30s "$OUT/omc_v1" verify-cert "$CLI/swap_a.om1" "$CLI/swap_b.ir" "$CLI/swap_b.elf" "$CLI/forged_ir_elf.v1cert" >/dev/null 2>&1 || SWAP1_RC=$?
[ "$SWAP1_RC" -eq 16 ] || { printf 'FAIL: verify-cert accepted cross-swapped ir+elf cert (rc=%s expected 16)\n' "$SWAP1_RC" >&2; exit 1; }

{ sed -n '1,12p' "$CLI/swap_a.v1cert"; sed -n '13,14p' "$CLI/swap_b.v1cert"; sed -n '15,16p' "$CLI/swap_a.v1cert"; } > "$CLI/forged_elf.v1cert"
SWAP2_RC=0
timeout 30s "$OUT/omc_v1" verify-cert "$CLI/swap_a.om1" "$CLI/swap_a.ir" "$CLI/swap_b.elf" "$CLI/forged_elf.v1cert" >/dev/null 2>&1 || SWAP2_RC=$?
[ "$SWAP2_RC" -eq 16 ] || { printf 'FAIL: verify-cert accepted cross-swapped elf cert (rc=%s expected 16)\n' "$SWAP2_RC" >&2; exit 1; }

printf '[PASS] CLI print/eval/emit-ir/compile-ir/compile/cert/verify-cert + 4 tamper + 2 cross-swap refusals + W^X p_flags=7 (rc=%s)\n' "$WX_RC"

# 9. Deliberate mutation self-check (confirm our tests catch real bugs in omc_v1.om)
MUT_DIR="$OUT/mutants"
rm -rf "$MUT_DIR"
mkdir -p "$MUT_DIR"
check_mutant_caught() {
  mname="$1"
  msed="$2"
  mcmd="$3"
  sed "$msed" "$ROOT/seed/verified/omc_v1.om" > "$MUT_DIR/${mname}.om"
  if cmp -s "$MUT_DIR/${mname}.om" "$ROOT/seed/verified/omc_v1.om"; then
    printf 'FAIL: mutant %s produced identical source!\n' "$mname" >&2
    exit 1
  fi
  compile_om "$MUT_DIR/${mname}.om" "$MUT_DIR/${mname}"
  if sh -c "$mcmd" "$MUT_DIR/${mname}" >/dev/null 2>&1; then
    printf 'FAIL: mutant %s SURVIVED!\n' "$mname" >&2
    exit 1
  fi
  printf '[CAUGHT] mutant %s\n' "$mname"
}

check_mutant_caught "m1_no_stack_guard" 's/v1_rv_trap 6/v1_rv_emit 0x13/' \
  'timeout 30s "$1" compile-ir "'"$CASES/deep_stack.ir"'" "'"$MUT_DIR/m1.elf"'" && rc=0 && (timeout 30s "'"$OUT/rv64_sim"'" "'"$MUT_DIR/m1.elf"'" >/dev/null 2>&1 || rc=$?) && [ "$rc" -eq 106 ]'
check_mutant_caught "m2_rwx_pflags7" 's/v1_elf_put 68 5 4/v1_elf_put 68 7 4/' \
  'timeout 30s "$1" selftest'
check_mutant_caught "m3_drop_divz_trap" 's/v1_rv_trap 2/v1_rv_emit 0x13/' \
  'timeout 30s "$1" selftest'
check_mutant_caught "m4_drop_shift_trap" 's/v1_rv_trap 7/v1_rv_emit 0x13/' \
  'timeout 30s "$1" selftest'
check_mutant_caught "m5_drop_cast_trap" 's/v1_rv_chk_range V1_R_T0 get v1_rtypes u_d v1_is_sgn get v1_rtypes u_a 5/v1_rv_emit 0x13/' \
  'timeout 30s "$1" selftest'
check_mutant_caught "m6_drop_cert_crossbind" 's/if not v1_verify_cross_bind/if eq ulong 1 0/' \
  'rc=0; timeout 30s "$1" verify-cert "'"$CLI/swap_a.om1"'" "'"$CLI/swap_b.ir"'" "'"$CLI/swap_b.elf"'" "'"$CLI/forged_ir_elf.v1cert"'" >/dev/null 2>&1 || rc=$?; [ "$rc" -eq 16 ]'

printf '=== omc_v1 VERDICT: PASS (Full scalar OM-1 + calls, OSC1IR v1 3-way parity, stack guard trap 6, strict W^X, cross-bound cert, 6/6 mutants caught) ===\n'
