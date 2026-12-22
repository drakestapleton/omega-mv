#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# M0 Qualification Gate for Omega Four-Generation Program (Arithmetic Doctrine v1.3)
# Pure POSIX sh (zero C, zero Python). Verifies all M0 invariants fail-closed.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
OMC="$ROOT/seed/out/omc"
PINNED_OMC_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PINNED_LICENSE_SHA="c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"

INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
RECEIPT_LINT="${OMEGA_RECEIPT_LINT:-$HOME/workspace/omega-harness/cli/dist/receipt-lint-cli.js}"
LEAN_BIN="${LEAN_BIN:-$(command -v lean 2>/dev/null || echo "$HOME/.elan/bin/lean")}"

OM_SRC="$ROOT/seed/ng/om3/m0_falsify.om"
LEAN_SRC="$ROOT/proofs/om3_om4/DoctrineV13M0.lean"
DOC_V13="$ROOT/docs/ARITHMETIC_DOCTRINE_V1_3.md"
RECEIPT_MD="$ROOT/docs/evidence/om3-m0/M0_RECEIPT.md"
SUMS_FILE="$ROOT/docs/evidence/om3-m0/SHA256SUMS.txt"

TMPDIR_M0="$(mktemp -d "${TMPDIR:-/tmp}/omega_m0_gate.XXXXXX")"
trap 'rm -rf "$TMPDIR_M0"' EXIT INT TERM

fail() {
  printf 'M0_GATE_FAIL: %s\n' "$1" >&2
  exit 1
}

# 1. Zero forbidden .c / .h / .py files in seed/ng/om3/
FORBIDDEN="$(find "$ROOT/seed/ng/om3" -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' \) 2>/dev/null || true)"
if [ -n "$FORBIDDEN" ]; then
  fail "forbidden C/Python files found in seed/ng/om3/: $FORBIDDEN"
fi
printf '[1/8] PASS: zero forbidden .c/.h/.py in seed/ng/om3/\n'

# 2. Frozen pinned seed/out/omc and LICENSE SHA-256 untouched
ACTUAL_OMC_SHA="$(shasum -a 256 "$OMC" | awk '{print $1}')"
if [ "$ACTUAL_OMC_SHA" != "$PINNED_OMC_SHA" ]; then
  fail "seed/out/omc SHA-256 mismatch: got $ACTUAL_OMC_SHA expected $PINNED_OMC_SHA"
fi
ACTUAL_LIC_SHA="$(shasum -a 256 "$ROOT/LICENSE" | awk '{print $1}')"
if [ "$ACTUAL_LIC_SHA" != "$PINNED_LICENSE_SHA" ]; then
  fail "LICENSE SHA-256 mismatch: got $ACTUAL_LIC_SHA expected $PINNED_LICENSE_SHA"
fi
printf '[2/8] PASS: pinned seed/out/omc and LICENSE SHA-256 intact\n'

# 3. omega-inspector strict scan CLEAN on seed/ng/om3/m0_falsify.om
[ -x "$INSPECTOR" ] || fail "omega-inspector not found or not executable at $INSPECTOR"
SCAN_JSON="$("$INSPECTOR" scan --strict --json "$OM_SRC")" || fail "omega-inspector returned non-zero"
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
    *) fail "omega-inspector check failed ($pat missing): $SCAN_JSON" ;;
  esac
done
printf '[3/8] PASS: omega-inspector CLEAN on seed/ng/om3/m0_falsify.om\n'

# 4. Compile & execute Pure Seeded OM-2 m0_falsify.om (+ negative control)
BIN_M0="$TMPDIR_M0/m0_falsify"
"$OMC" < "$OM_SRC" > "$BIN_M0" || fail "pinned omc failed to compile $OM_SRC"
chmod +x "$BIN_M0"
OM_OUT="$("$BIN_M0")" || fail "m0_falsify exited non-zero"
case "$OM_OUT" in
  *'M0_FALSIFY_PASS checks=8/8'*) ;;
  *) fail "unexpected m0_falsify output: $OM_OUT" ;;
esac
# Negative control: mutated interval check must fail non-zero
BIN_NEG="$TMPDIR_M0/m0_falsify_neg"
sed 's/if ne lhs_lo 4/if ne lhs_lo 5/' "$OM_SRC" | "$OMC" > "$BIN_NEG" || fail "omc failed on negative control"
chmod +x "$BIN_NEG"
if "$BIN_NEG" >/dev/null 2>&1; then
  fail "negative control variant unexpectedly exited 0"
fi
printf '[4/8] PASS: m0_falsify compiled & executed (%s) + negative control rejected\n' "$OM_OUT"

# 5. Lean 4 proof verification (0 sorry, 0 native_decide, standard core axioms, neg_ctrl_*)
[ -f "$LEAN_SRC" ] || fail "missing Lean proof: $LEAN_SRC"
[ -x "$LEAN_BIN" ] || fail "lean binary not found at $LEAN_BIN"
LEAN_OUT="$TMPDIR_M0/lean_out.txt"
timeout --kill-after=10s 120s "$LEAN_BIN" -DwarningAsError=true "$LEAN_SRC" > "$LEAN_OUT" 2>&1 \
  || { cat "$LEAN_OUT" >&2; fail "lean -DwarningAsError=true failed on $LEAN_SRC"; }
if grep -E '(^|[^[:alnum:]_])(sorryAx|native_decide|Lean\.ofReduceBool|Lean\.trustCompiler)([^[:alnum:]_]|$)' "$LEAN_OUT" >/dev/null; then
  cat "$LEAN_OUT" >&2
  fail "forbidden axiom or native_decide detected in Lean output"
fi
if grep -E '^[[:space:]]*[^-].*\b(sorry|native_decide)\b' "$LEAN_SRC" | grep -v '^[[:space:]]*--' >/dev/null; then
  fail "forbidden sorry or native_decide token detected in $LEAN_SRC"
fi
if ! grep -q 'neg_ctrl_' "$LEAN_SRC"; then
  fail "no neg_ctrl_* broken-model negative controls found in $LEAN_SRC"
fi
printf '[5/8] PASS: Lean 4 verification passed (0 sorry, 0 native_decide, neg_ctrl_* present)\n'

# 6. receipt-lint-cli.js 0 errors on doctrine & receipt
[ -f "$DOC_V13" ] || fail "missing $DOC_V13"
[ -f "$RECEIPT_MD" ] || fail "missing $RECEIPT_MD"
[ -f "$RECEIPT_LINT" ] || fail "missing receipt-lint-cli.js at $RECEIPT_LINT"
node "$RECEIPT_LINT" "$DOC_V13" "$RECEIPT_MD" >/dev/null \
  || { node "$RECEIPT_LINT" "$DOC_V13" "$RECEIPT_MD" >&2; fail "receipt-lint-cli.js failed"; }
printf '[6/8] PASS: receipt-lint-cli.js 0 errors on doctrine & M0 receipt\n'

# 7. Zero em dashes (U+2014) or en dashes (U+2013) in doctrine & receipt
EN_DASH="$(printf '\342\200\223')"
EM_DASH="$(printf '\342\200\224')"
for f in "$DOC_V13" "$RECEIPT_MD"; do
  if LC_ALL=C grep -q "$EN_DASH" "$f" || LC_ALL=C grep -q "$EM_DASH" "$f"; then
    fail "em/en dash detected in $f"
  fi
done
printf '[7/8] PASS: zero em/en dashes in doctrine & M0 receipt\n'

# 8. SHA256SUMS.txt verification from repo root
[ -f "$SUMS_FILE" ] || fail "missing $SUMS_FILE"
(cd "$ROOT" && shasum -a 256 -c docs/evidence/om3-m0/SHA256SUMS.txt >/dev/null) \
  || { (cd "$ROOT" && shasum -a 256 -c docs/evidence/om3-m0/SHA256SUMS.txt >&2); fail "SHA256SUMS.txt check failed"; }
printf '[8/8] PASS: shasum -a 256 -c docs/evidence/om3-m0/SHA256SUMS.txt 100%% OK\n'

printf 'M0_GATE_PASS checks=8/8\n'
