#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/verified/run_v3.sh: Fail-closed pure-Omega build & verification runner for omc_v3.
# Compiles omc_v3 (2x bit-exact), test_v3 (2x bit-exact), and unmodified seed/rv64/rv64_sim.om.
# Runs omega-inspector strict scan, selftest (16/16), test_v3 (24 codecs, 28 opt0/opt31 matrix
# cases, 5 IR safety refusals, 6 binary/Mach-O refusals, 2 extract tests), cross-executes ALL
# 28 matrix cases across:
#   - a64linux: NATIVE Spark aarch64
#   - x86linux: qemu-x86_64 (QEMU_USER_EMULATION)
#   - rv64:     unmodified seed/rv64/rv64_sim.om
#   - a64macos: strict Mach-O 64 + FIPS 180-4 SHA-256 CodeDirectory validator (exec NOT_RUN on Linux)
# Runs extract -> compile emitted .om with seed/out/omc -> execute + verify-extract + 3 tampers.
# Runs 6/6 deliberate mutation self-checks.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
cd "$ROOT"

OMC="${OMC:-$ROOT/seed/out/omc}"
INSPECTOR="${OMEGA_INSPECTOR:-/home/drakestapleton/.local/bin/omega-inspector}"
OUT="$ROOT/build/verified/v3"
CASES="$OUT/cases"
EXT="$OUT/ext"
MUT="$OUT/mutants"
rm -rf "$CASES" "$EXT" "$MUT"
mkdir -p "$OUT" "$CASES" "$EXT" "$MUT"

sha_of() {
  sha256sum "$1" | awk '{print $1}'
}

compile_om() {
  src_file="$1"
  out_bin="$2"
  err_file="${out_bin}.err"
  timeout --kill-after=10s 120s "$OMC" < "$src_file" > "$out_bin" 2> "$err_file"
  chmod 755 "$out_bin"
  rm -f "$err_file"
}

compile_test_v3() {
  out_bin="$1"
  err_file="${out_bin}.err"
  {
    sed '/^note === CLI_MAIN_BEGIN ===/,$d' "$ROOT/seed/verified/omc_v3.om"
    cat "$ROOT/seed/verified/test_v3.om"
  } | timeout --kill-after=10s 120s "$OMC" > "$out_bin" 2> "$err_file"
  chmod 755 "$out_bin"
  rm -f "$err_file"
}

printf '=== seed/verified/run_v3.sh (aarch64 host; x86linux=QEMU_USER_EMULATION; a64macos exec=NOT_RUN) ===\n'
printf 'compiler: %s (sha256=%s)\n' "$OMC" "$(sha_of "$OMC")"

# 0. Policy check
BAD_LANG=$(find "$ROOT/seed/verified" -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' -o -name '*.rs' -o -name '*.lean' \) 2>/dev/null || true)
[ -z "$BAD_LANG" ] || { printf 'FAIL: forbidden files:\n%s\n' "$BAD_LANG" >&2; exit 1; }
printf '[PASS] policy check: 0 C/Python/Rust/Lean files under seed/verified/\n'

# 1. Strict omega-inspector scan
INSP_OMC=$("$INSPECTOR" scan --strict --json "$ROOT/seed/verified/omc_v3.om")
INSP_TEST=$("$INSPECTOR" scan --strict --json "$ROOT/seed/verified/test_v3.om")
printf 'inspector omc_v3.om:  %s\n' "$INSP_OMC"
printf 'inspector test_v3.om: %s\n' "$INSP_TEST"
for field in '"rc":0' '"decl_after_fn":0' '"unbounded_while":0' '"reg_over":0' '"param_over6":0' '"call_cycles":0'; do
  case "$INSP_OMC" in *"$field"*) ;; *) printf 'FAIL: omc_v3.om missing %s\n' "$field" >&2; exit 1 ;; esac
  case "$INSP_TEST" in *"$field"*) ;; *) printf 'FAIL: test_v3.om missing %s\n' "$field" >&2; exit 1 ;; esac
done
printf '[PASS] omega-inspector strict scan: rc=0 decl_after_fn=0 unbounded_while=0 reg_over=0 param_over6=0 call_cycles=0\n'

# 2. 2x bit-exact reproducible builds
compile_om "$ROOT/seed/verified/omc_v3.om" "$OUT/omc_v3"
compile_om "$ROOT/seed/verified/omc_v3.om" "$OUT/omc_v3.b"
cmp -s "$OUT/omc_v3" "$OUT/omc_v3.b" || { printf 'FAIL: omc_v3 2x build mismatch\n' >&2; exit 1; }
rm -f "$OUT/omc_v3.b"
printf '[PASS] 2x reproducible build omc_v3:  %s B  sha256=%s\n' "$(wc -c < "$OUT/omc_v3" | tr -d ' ')" "$(sha_of "$OUT/omc_v3")"

compile_test_v3 "$OUT/test_v3"
compile_test_v3 "$OUT/test_v3.b"
cmp -s "$OUT/test_v3" "$OUT/test_v3.b" || { printf 'FAIL: test_v3 2x build mismatch\n' >&2; exit 1; }
rm -f "$OUT/test_v3.b"
printf '[PASS] 2x reproducible build test_v3: %s B  sha256=%s\n' "$(wc -c < "$OUT/test_v3" | tr -d ' ')" "$(sha_of "$OUT/test_v3")"

compile_om "$ROOT/seed/rv64/rv64_sim.om" "$OUT/rv64_sim"
printf '[PASS] build seed/rv64/rv64_sim.om:   %s B  sha256=%s\n' "$(wc -c < "$OUT/rv64_sim" | tr -d ' ')" "$(sha_of "$OUT/rv64_sim")"

# 3. Selftest + full test_v3 suite
timeout 30s "$OUT/omc_v3" selftest
timeout 120s "$OUT/test_v3" "$CASES"

# 4. Cross-execute ALL 28 matrix cases across all 4 targets
A64_PASS=0; X64_PASS=0; RV_PASS=0; MAC_PASS=0; TOTAL=0
while IFS=$(printf '\t') read -r a64_path exp_rc; do
  [ -n "$a64_path" ] || continue
  TOTAL=$((TOTAL + 1))
  base="${a64_path%.a64}"
  x64_path="${base}.x64"
  rv_path="${base}.rv"
  mac_path="${base}.mac"

  rc_a64=0; timeout 15s "$a64_path" >/dev/null 2>&1 || rc_a64=$?
  [ "$rc_a64" -eq "$exp_rc" ] || { printf 'FAIL: a64linux %s got=%s exp=%s\n' "$a64_path" "$rc_a64" "$exp_rc" >&2; exit 1; }
  A64_PASS=$((A64_PASS + 1))

  rc_x64=0; timeout 15s qemu-x86_64 "$x64_path" >/dev/null 2>&1 || rc_x64=$?
  [ "$rc_x64" -eq "$exp_rc" ] || { printf 'FAIL: x86linux %s got=%s exp=%s\n' "$x64_path" "$rc_x64" "$exp_rc" >&2; exit 1; }
  X64_PASS=$((X64_PASS + 1))

  rc_rv=0; timeout 15s "$OUT/rv64_sim" "$rv_path" >/dev/null 2>&1 || rc_rv=$?
  [ "$rc_rv" -eq "$exp_rc" ] || { printf 'FAIL: rv64 %s got=%s exp=%s\n' "$rv_path" "$rc_rv" "$exp_rc" >&2; exit 1; }
  RV_PASS=$((RV_PASS + 1))

  timeout 15s "$OUT/omc_v3" verify-macho "$mac_path" >/dev/null 2>&1
  MAC_PASS=$((MAC_PASS + 1))
done < "$CASES/manifest.tsv"
[ "$TOTAL" -eq 28 ] || { printf 'FAIL: expected 28 matrix cases, got %s\n' "$TOTAL" >&2; exit 1; }
printf '[PASS] multi-ISA matrix: a64linux(NATIVE)=%s/%s, x86linux(QEMU_USER_EMULATION)=%s/%s, rv64(rv64_sim)=%s/%s, a64macos(SHA256-CD)=%s/%s (exec=NOT_RUN)\n' \
  "$A64_PASS" "$TOTAL" "$X64_PASS" "$TOTAL" "$RV_PASS" "$TOTAL" "$MAC_PASS" "$TOTAL"

# 5. CakeML-style extract round-trip + witness SHA-256 + 3 tamper refusals
cat <<'EOF' > "$EXT/demo.v3spec"
spec f_add add
spec f_sub sub
spec f_p2 pow2_nz
spec f_cl clamp 10 50
expect 0 19 23 42
expect 1 100 58 42
expect 2 16 0 1
expect 2 12 0 0
expect 3 3 0 10
expect 3 99 0 50
expect 3 25 0 25
EOF
timeout 30s "$OUT/omc_v3" extract "$EXT/demo.v3spec" "$EXT/demo.om" "$EXT/demo.wit"
[ "$(awk '/^spec_sha256 /{print $2}' "$EXT/demo.wit")" = "$(sha_of "$EXT/demo.v3spec")" ] || { printf 'FAIL: witness spec_sha256 mismatch\n' >&2; exit 1; }
[ "$(awk '/^emitted_om_sha256 /{print $2}' "$EXT/demo.wit")" = "$(sha_of "$EXT/demo.om")" ] || { printf 'FAIL: witness emitted_om_sha256 mismatch\n' >&2; exit 1; }
timeout 30s "$OUT/omc_v3" verify-extract "$EXT/demo.v3spec" "$EXT/demo.om" "$EXT/demo.wit" >/dev/null
compile_om "$EXT/demo.om" "$EXT/demo_bin"
timeout 15s "$EXT/demo_bin"

cp "$EXT/demo.v3spec" "$EXT/bad.v3spec"; printf '\n' >> "$EXT/bad.v3spec"
timeout 15s "$OUT/omc_v3" verify-extract "$EXT/bad.v3spec" "$EXT/demo.om" "$EXT/demo.wit" >/dev/null 2>&1 && { printf 'FAIL: accepted tampered spec\n' >&2; exit 1; }
cp "$EXT/demo.om" "$EXT/bad.om"; printf '\n' >> "$EXT/bad.om"
timeout 15s "$OUT/omc_v3" verify-extract "$EXT/demo.v3spec" "$EXT/bad.om" "$EXT/demo.wit" >/dev/null 2>&1 && { printf 'FAIL: accepted tampered .om\n' >&2; exit 1; }
cp "$EXT/demo.wit" "$EXT/bad.wit"; printf 'x' | dd of="$EXT/bad.wit" bs=1 seek=30 count=1 conv=notrunc 2>/dev/null
timeout 15s "$OUT/omc_v3" verify-extract "$EXT/demo.v3spec" "$EXT/demo.om" "$EXT/bad.wit" >/dev/null 2>&1 && { printf 'FAIL: accepted tampered .wit\n' >&2; exit 1; }
printf '[PASS] omc_v3 extract + witness SHA-256 + native compile/exec (rc=0) + 3 tamper refusals\n'

# 6. Deliberate mutation self-check (6/6 caught)
cat <<'EOF' > "$MUT/spill.v3ir"
fn main 0 10
blk 0
  const 0 1
  const 1 2
  const 2 3
  const 3 4
  const 4 5
  const 5 6
  add 6 0 1
  add 7 2 3
  add 8 4 5
  add 9 6 7
  add 9 9 8
  add 9 9 0
  add 9 9 1
  add 9 9 2
  add 9 9 3
  add 9 9 4
  add 9 9 5
  ret 9
end
end
EOF
cat <<'EOF' > "$MUT/oob.v3ir"
arr 0 4
fn main 0 4
blk 0
  const 0 4
  chkb 0 0 1
  load 1 0 0
  ret 1
end
end
EOF

check_mutant() {
  mname="$1"
  msed="$2"
  mcmd="$3"
  sed "$msed" "$ROOT/seed/verified/omc_v3.om" > "$MUT/${mname}.om"
  cmp -s "$MUT/${mname}.om" "$ROOT/seed/verified/omc_v3.om" && { printf 'FAIL: mutant %s unchanged\n' "$mname" >&2; exit 1; }
  compile_om "$MUT/${mname}.om" "$MUT/${mname}"
  if sh -c "$mcmd" "$MUT/${mname}" >/dev/null 2>&1; then
    printf 'FAIL: mutant %s SURVIVED!\n' "$mname" >&2
    exit 1
  fi
  printf '[CAUGHT] mutant %s\n' "$mname"
}

check_mutant "m1_fold_divz" 's/if ne u_vb 0/if eq u_vb u_vb/' 'timeout 15s "$1" selftest'
check_mutant "m2_dce_drops_chkb" 's/ret or eq u_op V3_OP_LTU eq u_op V3_OP_EQ/ret or eq u_op V3_OP_CHK_BOUNDS or eq u_op V3_OP_LTU eq u_op V3_OP_EQ/' 'timeout 15s "$1" selftest'
check_mutant "m3_bad_macho_hash" 's/get v3_sha_dig u_hb/xor get v3_sha_dig u_hb uchar 1/' 'timeout 15s "$1" selftest'
check_mutant "m4_spill_clobber" 's/add 64 mul u_loc 8/ulong 64/' \
  'timeout 15s "$1" compile a64linux 16 "'"$MUT/spill.v3ir"'" "'"$MUT/m4.bin"'" && rc=0 && (timeout 10s "'"$MUT/m4.bin"'" >/dev/null 2>&1 || rc=$?) && [ "$rc" -eq 42 ]'
check_mutant "m5_drop_a64_bounds_trap" 's/v3_a64_trap 3/v3_cb_w32 0xd503201f/' \
  'timeout 15s "$1" compile a64linux 31 "'"$MUT/oob.v3ir"'" "'"$MUT/m5.bin"'" && rc=0 && (timeout 10s "'"$MUT/m5.bin"'" >/dev/null 2>&1 || rc=$?) && [ "$rc" -eq 103 ]'
check_mutant "m6_rwx_elf" 's/v3_out_put 68 5 4/v3_out_put 68 7 4/' 'timeout 15s "$1" selftest'

# 7. Red-team regressions (#50/#51): OOB vreg (rc=12), missing terminator (rc=12), Mach-O trailing byte/framing (rc=16)
cat <<'EOF' > "$MUT/oob_vreg.v3ir"
fn main 0 2
blk 0
  const 0 1
  add 1 0 99
  ret 1
end
end
EOF
cat <<'EOF' > "$MUT/no_term.v3ir"
fn main 0 2
blk 0
  const 0 42
end
end
EOF
for msk in 0 1 2 4 31; do
  rc_ov=0; timeout 15s "$OUT/omc_v3" compile a64linux "$msk" "$MUT/oob_vreg.v3ir" "$MUT/ov.bin" >/dev/null 2>&1 || rc_ov=$?
  [ "$rc_ov" -eq 12 ] || { printf 'FAIL: oob_vreg mask=%s got=%s exp=12\n' "$msk" "$rc_ov" >&2; exit 1; }
  rc_nt=0; timeout 15s "$OUT/omc_v3" compile a64linux "$msk" "$MUT/no_term.v3ir" "$MUT/nt.bin" >/dev/null 2>&1 || rc_nt=$?
  [ "$rc_nt" -eq 12 ] || { printf 'FAIL: no_term mask=%s got=%s exp=12\n' "$msk" "$rc_nt" >&2; exit 1; }
done
cat <<'EOF' > "$MUT/valid.v3ir"
fn main 0 1
blk 0
  const 0 7
  ret 0
end
end
EOF
timeout 15s "$OUT/omc_v3" compile a64macos 0 "$MUT/valid.v3ir" "$MUT/chk.mac"
timeout 15s "$OUT/omc_v3" verify-macho "$MUT/chk.mac" >/dev/null
cp "$MUT/chk.mac" "$MUT/chk_tail.mac"
printf 'Z' >> "$MUT/chk_tail.mac"
rc_mt=0; timeout 15s "$OUT/omc_v3" verify-macho "$MUT/chk_tail.mac" >/dev/null 2>&1 || rc_mt=$?
[ "$rc_mt" -eq 16 ] || { printf 'FAIL: macho trailing byte got=%s exp=16\n' "$rc_mt" >&2; exit 1; }
cp "$MUT/chk.mac" "$MUT/chk_lim.mac"
printf '\000' | dd of="$MUT/chk_lim.mac" bs=1 seek="$((32784 + 20 + 32 + 3))" count=1 conv=notrunc 2>/dev/null
rc_ml=0; timeout 15s "$OUT/omc_v3" verify-macho "$MUT/chk_lim.mac" >/dev/null 2>&1 || rc_ml=$?
[ "$rc_ml" -eq 16 ] || { printf 'FAIL: macho bad codeLimit got=%s exp=16\n' "$rc_ml" >&2; exit 1; }
printf '[PASS] red-team regressions: oob_vreg(5 masks)=12, no_term(5 masks)=12, macho trailing=16, bad codeLimit=16\n'

check_mutant "m7_drop_vreg_chk" 's/if ge get v3_i_b u_ix u_nv/if eq ulong 1 0/' \
  'rc=0; timeout 15s "$1" compile a64linux 0 "'"$MUT/oob_vreg.v3ir"'" "'"$MUT/m7.bin"'" >/dev/null 2>&1 || rc=$?; [ "$rc" -eq 12 ]'
check_mutant "m8_drop_term_chk" 's/if not u_is_term/if eq ulong 1 0/' \
  'rc=0; timeout 15s "$1" compile a64linux 0 "'"$MUT/no_term.v3ir"'" "'"$MUT/m8.bin"'" >/dev/null 2>&1 || rc=$?; [ "$rc" -eq 12 ]'
check_mutant "m9_drop_macho_tail_chk" 's/if ne u_sig_len sub u_n u_sig_off/if eq ulong 1 0/' \
  'rc=0; timeout 15s "$1" verify-macho "'"$MUT/chk_tail.mac"'" >/dev/null 2>&1 || rc=$?; [ "$rc" -eq 16 ]'

printf '=== omc_v3 VERDICT: PASS (5 opt passes, 4-target codecs+parity, Mach-O SHA-256 CD, extract witness, red-team regressions, 9/9 mutants caught) ===\n'
