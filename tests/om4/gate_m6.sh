#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# M6 Qualification Gate: First Portable OM-4 Capability Across 4 Independent Realizations
# Realization 1: Lean 4.36.0 formal proof (proofs/om3_om4/BoolDistPortable.lean)
# Realization 2: Pure Seeded OM-2 bitwise (seed/ng/om4/cap_bool_dist.om)
# Realization 3: Directly engineered zero-gradient ReLU/threshold circuit (seed/ng/om4/cap_bool_dist.om)
# Realization 4: Open Verilog RTL (rtl/bool_dist_cap.v via iverilog/vvp, verilator, yosys)
# Pure POSIX sh (zero C, zero Python). Fail-closed across all M6 invariants.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
OMC="$ROOT/seed/out/omc"
PINNED_OMC_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PINNED_LICENSE_SHA="c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"

INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
RECEIPT_LINT="${OMEGA_RECEIPT_LINT:-$HOME/workspace/omega-harness/cli/dist/receipt-lint-cli.js}"
LEAN_BIN="${LEAN_BIN:-$(command -v lean 2>/dev/null || echo "$HOME/.elan/bin/lean")}"

CAP_SRC="$ROOT/seed/ng/om4/cap_bool_dist.om"
CHK_SRC="$ROOT/seed/ng/om4/cap_check.om"
CAP_SPEC="$ROOT/docs/evidence/om4-m6/bool_dist.om4cap"
LEAN_SRC="$ROOT/proofs/om3_om4/BoolDistPortable.lean"
RTL_DUT="$ROOT/rtl/bool_dist_cap.v"
RTL_TB="$ROOT/rtl/tb_bool_dist_cap.v"
RECEIPT_MD="$ROOT/docs/evidence/om4-m6/M6_RECEIPT.md"
SUMS_FILE="$ROOT/docs/evidence/om4-m6/SHA256SUMS.txt"

TMPDIR_M6="$(mktemp -d "${TMPDIR:-/tmp}/omega_m6_gate.XXXXXX")"
TMPDIR_ISO="$(mktemp -d "${TMPDIR:-/tmp}/omega_m6_iso.XXXXXX")"
trap 'rm -rf "$TMPDIR_M6" "$TMPDIR_ISO"' EXIT INT TERM

fail() {
  printf 'M6_GATE_FAIL: %s\n' "$1" >&2
  exit 1
}

expect_rc() {
  exp="$1"
  shift
  set +e
  "$@" >/dev/null 2>&1
  got="$?"
  set -e
  if [ "$got" -ne "$exp" ]; then
    fail "expected rc=$exp got rc=$got for: $*"
  fi
}

# 1. Zero forbidden .c/.h/.py in seed/ng/om4/ & pinned omc/LICENSE intact
FORBIDDEN="$(find "$ROOT/seed/ng/om4" -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' \) 2>/dev/null || true)"
[ -z "$FORBIDDEN" ] || fail "forbidden C/Python files in seed/ng/om4/: $FORBIDDEN"
ACTUAL_OMC_SHA="$(shasum -a 256 "$OMC" | awk '{print $1}')"
[ "$ACTUAL_OMC_SHA" = "$PINNED_OMC_SHA" ] || fail "seed/out/omc SHA-256 mismatch"
ACTUAL_LIC_SHA="$(shasum -a 256 "$ROOT/LICENSE" | awk '{print $1}')"
[ "$ACTUAL_LIC_SHA" = "$PINNED_LICENSE_SHA" ] || fail "LICENSE SHA-256 mismatch"
printf '[1/9] PASS: zero forbidden C/Py in seed/ng/om4/ and pinned omc/LICENSE intact\n'

# 2. omega-inspector strict scan CLEAN on seed/ng/om4/cap_bool_dist.om
[ -x "$INSPECTOR" ] || fail "omega-inspector missing at $INSPECTOR"
SCAN_JSON="$("$INSPECTOR" scan --strict --json "$CAP_SRC")" || fail "omega-inspector failed on $CAP_SRC"
for pat in \
  '"verdict":"CLEAN"' \
  '"call_cycles":0' \
  '"reg_over":0' \
  '"decl_after_fn":0' \
  '"unbounded_while":0' \
  '"nested_new":0'
do
  case "$SCAN_JSON" in
    *"$pat"*) ;;
    *) fail "omega-inspector check failed ($pat): $SCAN_JSON" ;;
  esac
done
printf '[2/9] PASS: omega-inspector CLEAN on seed/ng/om4/cap_bool_dist.om\n'

# 3. Validate bool_dist.om4cap via M5 cap_check.om & verify proof_sha256 matches BoolDistPortable.lean
CHK_BIN="$TMPDIR_M6/cap_check"
"$OMC" < "$CHK_SRC" > "$CHK_BIN" || fail "omc failed on $CHK_SRC"
chmod +x "$CHK_BIN"
LEAN_SHA="$(shasum -a 256 "$LEAN_SRC" | awk '{print $1}')"
grep -q "^proof_sha256=$LEAN_SHA$" "$CAP_SPEC" || fail "bool_dist.om4cap proof_sha256 does not match $LEAN_SRC ($LEAN_SHA)"
CHK_OUT="$("$CHK_BIN" --check "$CAP_SPEC")" || fail "cap_check failed on $CAP_SPEC"
case "$CHK_OUT" in
  *'OM4_CAP_VALID objs=10/10 fields=14/14'*) ;;
  *) fail "unexpected cap_check output: $CHK_OUT" ;;
esac
printf '[3/9] PASS: bool_dist.om4cap validated (10obj/14fld) & bound to BoolDistPortable.lean\n'

# 4. Realizations 2 & 3 (Pure-OM-2 + Engineered Zero-Gradient ReLU Circuit) & distinguishing negative
CAP_BIN="$TMPDIR_M6/cap_bool_dist"
"$OMC" < "$CAP_SRC" > "$CAP_BIN" || fail "omc failed on $CAP_SRC"
chmod +x "$CAP_BIN"
BD_OUT="$("$CAP_BIN" --selftest)" || fail "cap_bool_dist --selftest failed"
case "$BD_OUT" in
  *'r2_om2_1bit=8/8 r2_om2_64bit=256/256 r3_neural_1bit=8/8 r3_neural_8bit=256/256 neg_rejected=1'*) ;;
  *) fail "unexpected cap_bool_dist selftest output: $BD_OUT" ;;
esac
expect_rc 75 "$CAP_BIN" --neg-distinguishing
printf '[4/9] PASS: Realizations 2 (OM-2) & 3 (Zero-Gradient ReLU) PASS + distinguishing neg (rc=75)\n'

# 5. Disconnected reconstruction in isolated mktemp -d (ONLY 128B OM4C01 present; zero neural weights/Cortex)
"$CAP_BIN" --emit-om4c "$TMPDIR_ISO/bool_dist.om4c" >/dev/null || fail "--emit-om4c failed"
RECON_OUT="$(cd "$TMPDIR_ISO" && "$CAP_BIN" --reconstruct bool_dist.om4c recon.om >/dev/null && "$OMC" < recon.om > recon_bin && chmod +x recon_bin && ./recon_bin)" \
  || fail "disconnected reconstruction failed"
case "$RECON_OUT" in
  *'OM4_RECONSTRUCTED_PASS finite_1bit=8/8 unseen_8bit=256/256 unseen_nested_3in=16/16 opposing_neg_rejected=2/2'*) ;;
  *) fail "unexpected disconnected reconstruction output: $RECON_OUT" ;;
esac
cp "$TMPDIR_ISO/bool_dist.om4c" "$TMPDIR_ISO/bad.om4c"
printf '\377' | dd of="$TMPDIR_ISO/bad.om4c" bs=1 seek=44 count=1 conv=notrunc 2>/dev/null
expect_rc 61 "$CAP_BIN" --reconstruct "$TMPDIR_ISO/bad.om4c" "$TMPDIR_ISO/nope.om"
printf '[5/9] PASS: disconnected OM4C01 reconstruction (finite 8/8 + unseen 256+16 + 2 negs) & tamper (rc=61)\n'

# 6. Realization 4: Open Verilog RTL (iverilog/vvp, verilator --lint-only -Wall, yosys)
[ -f "$RTL_DUT" ] || fail "missing $RTL_DUT"
[ -f "$RTL_TB" ] || fail "missing $RTL_TB"
timeout --kill-after=10s 120s verilator --lint-only -Wall "$RTL_DUT" || fail "verilator lint failed"
timeout --kill-after=10s 120s iverilog -g2005 -Wall -o "$TMPDIR_M6/tb_bool_dist.vvp" "$RTL_DUT" "$RTL_TB" || fail "iverilog failed"
RTL_OUT="$(timeout --kill-after=10s 120s vvp "$TMPDIR_M6/tb_bool_dist.vvp")" || fail "vvp failed"
case "$RTL_OUT" in
  *'RTL_BOOL_DIST_PASS finite_1bit=8/8 unseen_8bit=256/256 nested=16/16 neg_rejected=1'*) ;;
  *) fail "unexpected RTL simulation output: $RTL_OUT" ;;
esac
timeout --kill-after=10s 120s yosys -q -p "read_verilog $RTL_DUT; synth -top bool_dist_cap; stat" >/dev/null || fail "yosys synth failed"
printf '[6/9] PASS: Realization 4 Open RTL verified (verilator 0 warnings, iverilog/vvp PASS, yosys synth PASS)\n'

# 7. Realization 1: Lean 4.36.0 proof verification (0 sorry, 0 native_decide, std axioms, >= 5 neg_ctrl_*)
[ -f "$LEAN_SRC" ] || fail "missing $LEAN_SRC"
[ -x "$LEAN_BIN" ] || fail "missing lean at $LEAN_BIN"
LEAN_OUT="$TMPDIR_M6/lean_m6.txt"
timeout --kill-after=10s 120s "$LEAN_BIN" -DwarningAsError=true "$LEAN_SRC" > "$LEAN_OUT" 2>&1 \
  || { cat "$LEAN_OUT" >&2; fail "lean -DwarningAsError=true failed on $LEAN_SRC"; }
if grep -E '(^|[^[:alnum:]_])(sorryAx|native_decide|Lean\.ofReduceBool|Lean\.trustCompiler)([^[:alnum:]_]|$)' "$LEAN_OUT" >/dev/null; then
  cat "$LEAN_OUT" >&2
  fail "forbidden axiom or native_decide in Lean output"
fi
if grep -E '^[[:space:]]*[^-].*\b(sorry|native_decide)\b' "$LEAN_SRC" | grep -v '^[[:space:]]*--' >/dev/null; then
  fail "forbidden sorry or native_decide in $LEAN_SRC"
fi
NC_CNT="$(grep -cE '^[[:space:]]*theorem[[:space:]]+neg_ctrl_' "$LEAN_SRC" || true)"
[ "$NC_CNT" -ge 5 ] || fail "expected >= 5 neg_ctrl_* theorems in $LEAN_SRC, found $NC_CNT"
printf '[7/9] PASS: Realization 1 Lean 4 BoolDistPortable.lean verified (0 sorry, 0 native_decide, %s neg_ctrl_*)\n' "$NC_CNT"

# 8. receipt-lint-cli.js 0 errors & zero em/en dashes
[ -f "$RECEIPT_MD" ] || fail "missing $RECEIPT_MD"
[ -f "$RECEIPT_LINT" ] || fail "missing receipt-lint-cli.js"
node "$RECEIPT_LINT" "$RECEIPT_MD" >/dev/null \
  || { node "$RECEIPT_LINT" "$RECEIPT_MD" >&2; fail "receipt-lint-cli.js failed"; }
EN_DASH="$(printf '\342\200\223')"
EM_DASH="$(printf '\342\200\224')"
if LC_ALL=C grep -q "$EN_DASH" "$RECEIPT_MD" || LC_ALL=C grep -q "$EM_DASH" "$RECEIPT_MD"; then
  fail "em/en dash detected in $RECEIPT_MD"
fi
printf '[8/9] PASS: receipt-lint-cli.js 0 errors & zero em/en dashes\n'

# 9. SHA256SUMS.txt verification from repo root
[ -f "$SUMS_FILE" ] || fail "missing $SUMS_FILE"
(cd "$ROOT" && shasum -a 256 -c docs/evidence/om4-m6/SHA256SUMS.txt >/dev/null) \
  || { (cd "$ROOT" && shasum -a 256 -c docs/evidence/om4-m6/SHA256SUMS.txt >&2); fail "SHA256SUMS.txt check failed"; }
printf '[9/9] PASS: shasum -a 256 -c docs/evidence/om4-m6/SHA256SUMS.txt 100%% OK\n'

printf 'M6_GATE_PASS checks=9/9 realizations=4/4\n'
