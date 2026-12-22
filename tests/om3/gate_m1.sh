#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# M1 Qualification Gate: Unified Native Witness Arithmetic (OMWN01/OMWD01, RNS17+256-bit limbs)
# Pure POSIX sh (zero C, zero Python). Fail-closed across all M1 invariants.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
OMC="$ROOT/seed/out/omc"
PINNED_OMC_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PINNED_LICENSE_SHA="c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"

INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
RECEIPT_LINT="${OMEGA_RECEIPT_LINT:-$HOME/workspace/omega-harness/cli/dist/receipt-lint-cli.js}"
LEAN_BIN="${LEAN_BIN:-$(command -v lean 2>/dev/null || echo "$HOME/.elan/bin/lean")}"

WIT_SRC="$ROOT/seed/ng/om3/witness.om"
RNS_SRC="$ROOT/seed/ng/om3/rns_bigint.om"
SPEC_MD="$ROOT/spec/OMWN01_WITNESS.md"
LEAN_SRC="$ROOT/proofs/om3_om4/WitnessV13.lean"
RECEIPT_MD="$ROOT/docs/evidence/om3-m1/M1_RECEIPT.md"
SUMS_FILE="$ROOT/docs/evidence/om3-m1/SHA256SUMS.txt"

TMPDIR_M1="$(mktemp -d "${TMPDIR:-/tmp}/omega_m1_gate.XXXXXX")"
trap 'rm -rf "$TMPDIR_M1"' EXIT INT TERM

fail() {
  printf 'M1_GATE_FAIL: %s\n' "$1" >&2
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

# 1. Zero forbidden .c / .h / .py files in seed/ng/om3/
FORBIDDEN="$(find "$ROOT/seed/ng/om3" -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' \) 2>/dev/null || true)"
if [ -n "$FORBIDDEN" ]; then
  fail "forbidden C/Python files found in seed/ng/om3/: $FORBIDDEN"
fi
printf '[1/8] PASS: zero forbidden .c/.h/.py in seed/ng/om3/\n'

# 2. Pinned seed/out/omc and LICENSE SHA-256 intact
ACTUAL_OMC_SHA="$(shasum -a 256 "$OMC" | awk '{print $1}')"
[ "$ACTUAL_OMC_SHA" = "$PINNED_OMC_SHA" ] || fail "seed/out/omc SHA-256 mismatch"
ACTUAL_LIC_SHA="$(shasum -a 256 "$ROOT/LICENSE" | awk '{print $1}')"
[ "$ACTUAL_LIC_SHA" = "$PINNED_LICENSE_SHA" ] || fail "LICENSE SHA-256 mismatch"
printf '[2/8] PASS: pinned seed/out/omc and LICENSE SHA-256 intact\n'

# 3. omega-inspector strict scan CLEAN on witness.om and rns_bigint.om
[ -x "$INSPECTOR" ] || fail "omega-inspector missing at $INSPECTOR"
for src in "$WIT_SRC" "$RNS_SRC"; do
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
      *) fail "omega-inspector failed ($pat) on $src: $SCAN_JSON" ;;
    esac
  done
done
printf '[3/8] PASS: omega-inspector CLEAN on witness.om and rns_bigint.om\n'

# 4. Compile & verify seed/ng/om3/witness.om (selftest, OMWN01 emit/verify/tamper, all negative controls)
WIT_BIN="$TMPDIR_M1/witness"
"$OMC" < "$WIT_SRC" > "$WIT_BIN" || fail "omc failed on $WIT_SRC"
chmod +x "$WIT_BIN"
WIT_OUT="$("$WIT_BIN" --selftest)" || fail "witness --selftest failed"
case "$WIT_OUT" in
  *'OM3_WITNESS_PASS checks=7/7'*) ;;
  *) fail "unexpected witness --selftest output: $WIT_OUT" ;;
esac
VEC="$TMPDIR_M1/vec.omwn"
VEC_BAD="$TMPDIR_M1/vec_bad.omwn"
"$WIT_BIN" --emit-omwn "$VEC" >/dev/null || fail "witness --emit-omwn failed"
VER_OUT="$("$WIT_BIN" --verify-omwn "$VEC")" || fail "witness --verify-omwn failed"
case "$VER_OUT" in
  *'OMWN01_VERIFY_OK bytes=144 p=7 n=3 ralg=2 rtrunc=5'*) ;;
  *) fail "unexpected verify output: $VER_OUT" ;;
esac
cp "$VEC" "$VEC_BAD"
printf '\377' | dd of="$VEC_BAD" bs=1 seek=20 count=1 conv=notrunc 2>/dev/null
expect_rc 61 "$WIT_BIN" --verify-omwn "$VEC_BAD"
expect_rc 75 "$WIT_BIN" --neg-overflow
expect_rc 66 "$WIT_BIN" --neg-overflow --adapter-loom
expect_rc 76 "$WIT_BIN" --neg-observer
expect_rc 61 "$WIT_BIN" --neg-tamper
expect_rc 78 "$WIT_BIN" --neg-reassoc
printf '[4/8] PASS: witness.om selftest, OMWN01/OMWD01 roundtrip+tamper (rc=61), adapters (75/66/76/78)\n'

# 5. Compile & verify seed/ng/om3/rns_bigint.om (selftest + wrap/exhaustion negative controls)
RNS_BIN="$TMPDIR_M1/rns_bigint"
"$OMC" < "$RNS_SRC" > "$RNS_BIN" || fail "omc failed on $RNS_SRC"
chmod +x "$RNS_BIN"
RNS_OUT="$("$RNS_BIN" --selftest)" || fail "rns_bigint --selftest failed"
case "$RNS_OUT" in
  *'OM3_RNS_BIGINT_PASS checks=6/6'*) ;;
  *) fail "unexpected rns_bigint --selftest output: $RNS_OUT" ;;
esac
expect_rc 77 "$RNS_BIN" --rns17-only
expect_rc 77 "$RNS_BIN" --neg-rns17-wrap
expect_rc 77 "$RNS_BIN" --neg-limb-exhaust
printf '[5/8] PASS: rns_bigint.om selftest (6/6) + pre-op wrap & 256-bit exhaustion guards (rc=77)\n'

# 6. Lean 4 proof verification (0 sorry, 0 native_decide, std axioms, neg_ctrl_*)
[ -f "$LEAN_SRC" ] || fail "missing $LEAN_SRC"
[ -x "$LEAN_BIN" ] || fail "lean binary missing at $LEAN_BIN"
LEAN_OUT="$TMPDIR_M1/lean_m1.txt"
timeout --kill-after=10s 120s "$LEAN_BIN" -DwarningAsError=true "$LEAN_SRC" > "$LEAN_OUT" 2>&1 \
  || { cat "$LEAN_OUT" >&2; fail "lean -DwarningAsError=true failed on $LEAN_SRC"; }
if grep -E '(^|[^[:alnum:]_])(sorryAx|native_decide|Lean\.ofReduceBool|Lean\.trustCompiler)([^[:alnum:]_]|$)' "$LEAN_OUT" >/dev/null; then
  cat "$LEAN_OUT" >&2
  fail "forbidden axiom or native_decide in Lean output"
fi
if grep -E '^[[:space:]]*[^-].*\b(sorry|native_decide)\b' "$LEAN_SRC" | grep -v '^[[:space:]]*--' >/dev/null; then
  fail "forbidden sorry or native_decide in $LEAN_SRC"
fi
if ! grep -q 'neg_ctrl_' "$LEAN_SRC"; then
  fail "no neg_ctrl_* controls in $LEAN_SRC"
fi
printf '[6/8] PASS: Lean 4 WitnessV13.lean verified (0 sorry, 0 native_decide, neg_ctrl_* present)\n'

# 7. receipt-lint-cli.js 0 errors & zero em/en dashes
[ -f "$SPEC_MD" ] || fail "missing $SPEC_MD"
[ -f "$RECEIPT_MD" ] || fail "missing $RECEIPT_MD"
[ -f "$RECEIPT_LINT" ] || fail "missing receipt-lint-cli.js"
node "$RECEIPT_LINT" "$RECEIPT_MD" >/dev/null \
  || { node "$RECEIPT_LINT" "$RECEIPT_MD" >&2; fail "receipt-lint-cli.js failed"; }
EN_DASH="$(printf '\342\200\223')"
EM_DASH="$(printf '\342\200\224')"
for f in "$SPEC_MD" "$RECEIPT_MD"; do
  if LC_ALL=C grep -q "$EN_DASH" "$f" || LC_ALL=C grep -q "$EM_DASH" "$f"; then
    fail "em/en dash detected in $f"
  fi
done
printf '[7/8] PASS: receipt-lint-cli.js 0 errors & zero em/en dashes\n'

# 8. SHA256SUMS.txt check from repo root
[ -f "$SUMS_FILE" ] || fail "missing $SUMS_FILE"
(cd "$ROOT" && shasum -a 256 -c docs/evidence/om3-m1/SHA256SUMS.txt >/dev/null) \
  || { (cd "$ROOT" && shasum -a 256 -c docs/evidence/om3-m1/SHA256SUMS.txt >&2); fail "SHA256SUMS.txt check failed"; }
printf '[8/8] PASS: shasum -a 256 -c docs/evidence/om3-m1/SHA256SUMS.txt 100%% OK\n'

printf 'M1_GATE_PASS checks=8/8\n'
