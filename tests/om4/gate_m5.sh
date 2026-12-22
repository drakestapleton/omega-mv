#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# M5 Qualification Gate: OM-4 Capability Language (omega.profile.4 & OM4C01)
# Pure POSIX sh (zero C, zero Python). Fail-closed across all M5 invariants.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
OMC="$ROOT/seed/out/omc"
PINNED_OMC_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PINNED_LICENSE_SHA="c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"

INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
RECEIPT_LINT="${OMEGA_RECEIPT_LINT:-$HOME/workspace/omega-harness/cli/dist/receipt-lint-cli.js}"
LEAN_BIN="${LEAN_BIN:-$(command -v lean 2>/dev/null || echo "$HOME/.elan/bin/lean")}"

CHK_SRC="$ROOT/seed/ng/om4/cap_check.om"
EXE_SRC="$ROOT/seed/ng/om4/cap_exec.om"
SPEC_MD="$ROOT/spec/omegese-om4.md"
SAMPLE_CAP="$ROOT/docs/evidence/om4-m5/sample_w4_add.om4cap"
M2_OMEV="$ROOT/docs/evidence/om3-m2/native_witness_theorems.omev"
LEAN_SRC="$ROOT/proofs/om3_om4/Om4CapabilityLaw.lean"
RECEIPT_MD="$ROOT/docs/evidence/om4-m5/M5_RECEIPT.md"
SUMS_FILE="$ROOT/docs/evidence/om4-m5/SHA256SUMS.txt"

TMPDIR_M5="$(mktemp -d "${TMPDIR:-/tmp}/omega_m5_gate.XXXXXX")"
trap 'rm -rf "$TMPDIR_M5"' EXIT INT TERM

fail() {
  printf 'M5_GATE_FAIL: %s\n' "$1" >&2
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
printf '[1/8] PASS: zero forbidden C/Py in seed/ng/om4/ and pinned omc/LICENSE intact\n'

# 2. omega-inspector strict scan CLEAN on cap_check.om and cap_exec.om
[ -x "$INSPECTOR" ] || fail "omega-inspector missing at $INSPECTOR"
for src in "$CHK_SRC" "$EXE_SRC"; do
  SCAN_JSON="$("$INSPECTOR" scan --strict --json "$src")" || fail "omega-inspector failed on $src"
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
      *) fail "omega-inspector check failed ($pat) on $src: $SCAN_JSON" ;;
    esac
  done
done
printf '[2/8] PASS: omega-inspector CLEAN on cap_check.om and cap_exec.om\n'

# 3. Compile & verify cap_check.om (sample .om4cap bound to M2 OMEV01 + 4 negative controls 73/74/73/76)
CHK_BIN="$TMPDIR_M5/cap_check"
"$OMC" < "$CHK_SRC" > "$CHK_BIN" || fail "omc failed on $CHK_SRC"
chmod +x "$CHK_BIN"
CHK_ST="$("$CHK_BIN" --selftest)" || fail "cap_check --selftest failed"
case "$CHK_ST" in
  *'OM4_CAP_CHECK_SELFTEST_PASS checks=5/5'*) ;;
  *) fail "unexpected cap_check selftest output: $CHK_ST" ;;
esac
# Confirm sample_w4_add.om4cap binds exact SHA-256 of M2 native_witness_theorems.omev
M2_SHA="$(shasum -a 256 "$M2_OMEV" | awk '{print $1}')"
grep -q "^proof_sha256=$M2_SHA$" "$SAMPLE_CAP" || fail "sample_w4_add.om4cap proof_sha256 does not match M2 .omev ($M2_SHA)"
CHK_OK="$("$CHK_BIN" --check "$SAMPLE_CAP")" || fail "cap_check --check failed on $SAMPLE_CAP"
case "$CHK_OK" in
  *'OM4_CAP_VALID objs=10/10 fields=14/14 obs=255 evidence_tier=2 claim_tier=2'*) ;;
  *) fail "unexpected cap_check --check output: $CHK_OK" ;;
esac
expect_rc 73 "$CHK_BIN" --neg-emp-promote
expect_rc 74 "$CHK_BIN" --neg-domain-extend
expect_rc 73 "$CHK_BIN" --neg-indiv-regress
expect_rc 76 "$CHK_BIN" --neg-self-cert
printf '[3/8] PASS: cap_check.om validated 10obj/14fld + M2 proof binding + 4 neg controls (73/74/73/76)\n'

# 4. Compile & verify cap_exec.om (OM4C01 128B emit/verify/tamper rc=61 + lowered Pure-OM-2 compile & replay)
EXE_BIN="$TMPDIR_M5/cap_exec"
"$OMC" < "$EXE_SRC" > "$EXE_BIN" || fail "omc failed on $EXE_SRC"
chmod +x "$EXE_BIN"
EXE_ST="$("$EXE_BIN" --selftest)" || fail "cap_exec --selftest failed"
case "$EXE_ST" in
  *'OM4_CAP_EXEC_SELFTEST_PASS checks=4/4'*) ;;
  *) fail "unexpected cap_exec selftest output: $EXE_ST" ;;
esac
CAP_BIN="$TMPDIR_M5/sample.om4c"
CAP_BAD="$TMPDIR_M5/sample_bad.om4c"
"$EXE_BIN" --emit-om4c "$SAMPLE_CAP" "$CAP_BIN" >/dev/null || fail "cap_exec --emit-om4c failed"
VER_OUT="$("$EXE_BIN" --verify-om4c "$CAP_BIN")" || fail "cap_exec --verify-om4c failed"
case "$VER_OUT" in
  *'OM4C01_VERIFY_OK bytes=128 obs=255 evidence=2 claim=2'*) ;;
  *) fail "unexpected verify-om4c output: $VER_OUT" ;;
esac
cp "$CAP_BIN" "$CAP_BAD"
printf '\377' | dd of="$CAP_BAD" bs=1 seek=44 count=1 conv=notrunc 2>/dev/null
expect_rc 61 "$EXE_BIN" --verify-om4c "$CAP_BAD"

LOW_OM="$TMPDIR_M5/lowered.om"
LOW_BIN="$TMPDIR_M5/lowered_bin"
"$EXE_BIN" --lower-om2 "$SAMPLE_CAP" "$LOW_OM" >/dev/null || fail "cap_exec --lower-om2 failed"
"$OMC" < "$LOW_OM" > "$LOW_BIN" || fail "pinned omc failed on lowered Pure-OM-2 source"
chmod +x "$LOW_BIN"
REP_OUT="$("$LOW_BIN")" || fail "lowered executable replay failed"
case "$REP_OUT" in
  *'OM4_CAP_REPLAY_PASS cap=w4_add_conservation total_a=17 total_b=17 total_sum=34 net_sum=-1'*) ;;
  *) fail "unexpected lowered replay output: $REP_OUT" ;;
esac
printf '[4/8] PASS: cap_exec.om OM4C01 128B emit/verify/tamper (61) & lowered Pure-OM-2 replay PASS\n'

# 5. Lean 4 proof verification (0 sorry, 0 native_decide, std axioms, >= 6 neg_ctrl_*)
[ -f "$LEAN_SRC" ] || fail "missing $LEAN_SRC"
[ -x "$LEAN_BIN" ] || fail "missing lean at $LEAN_BIN"
LEAN_OUT="$TMPDIR_M5/lean_m5.txt"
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
[ "$NC_CNT" -ge 6 ] || fail "expected >= 6 neg_ctrl_* theorems in $LEAN_SRC, found $NC_CNT"
printf '[5/8] PASS: Lean 4 Om4CapabilityLaw.lean verified (0 sorry, 0 native_decide, %s neg_ctrl_*)\n' "$NC_CNT"

# 6. receipt-lint-cli.js 0 errors on spec/omegese-om4.md & M5_RECEIPT.md
[ -f "$SPEC_MD" ] || fail "missing $SPEC_MD"
[ -f "$RECEIPT_MD" ] || fail "missing $RECEIPT_MD"
[ -f "$RECEIPT_LINT" ] || fail "missing receipt-lint-cli.js"
node "$RECEIPT_LINT" "$SPEC_MD" "$RECEIPT_MD" >/dev/null \
  || { node "$RECEIPT_LINT" "$SPEC_MD" "$RECEIPT_MD" >&2; fail "receipt-lint-cli.js failed"; }
printf '[6/8] PASS: receipt-lint-cli.js 0 errors on omegese-om4.md & M5_RECEIPT.md\n'

# 7. Zero em/en dashes in spec & receipt
EN_DASH="$(printf '\342\200\223')"
EM_DASH="$(printf '\342\200\224')"
for f in "$SPEC_MD" "$RECEIPT_MD"; do
  if LC_ALL=C grep -q "$EN_DASH" "$f" || LC_ALL=C grep -q "$EM_DASH" "$f"; then
    fail "em/en dash detected in $f"
  fi
done
printf '[7/8] PASS: zero em/en dashes in omegese-om4.md & M5_RECEIPT.md\n'

# 8. SHA256SUMS.txt verification from repo root
[ -f "$SUMS_FILE" ] || fail "missing $SUMS_FILE"
(cd "$ROOT" && shasum -a 256 -c docs/evidence/om4-m5/SHA256SUMS.txt >/dev/null) \
  || { (cd "$ROOT" && shasum -a 256 -c docs/evidence/om4-m5/SHA256SUMS.txt >&2); fail "SHA256SUMS.txt check failed"; }
printf '[8/8] PASS: shasum -a 256 -c docs/evidence/om4-m5/SHA256SUMS.txt 100%% OK\n'

printf 'M5_GATE_PASS checks=8/8\n'
