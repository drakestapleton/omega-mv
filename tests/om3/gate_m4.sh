#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# M4 Qualification Gate: Discrete Exterior Witness Calculus (Case 270 & General 6D Identities)
# Pure POSIX sh (zero C, zero Python). Fail-closed across all M4 invariants.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
OMC="$ROOT/seed/out/omc"
PINNED_OMC_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PINNED_LICENSE_SHA="c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"

INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
RECEIPT_LINT="${OMEGA_RECEIPT_LINT:-$HOME/workspace/omega-harness/cli/dist/receipt-lint-cli.js}"
LEAN_BIN="${LEAN_BIN:-$(command -v lean 2>/dev/null || echo "$HOME/.elan/bin/lean")}"
CORTEX_GIT="${CORTEX_GIT:-$HOME/git/cortex.git}"

DEC_SRC="$ROOT/seed/ng/om3/dec_witness.om"
LEAN_SRC="$ROOT/proofs/om3_om4/Case270Calculus.lean"
RECEIPT_MD="$ROOT/docs/evidence/om3-m4/M4_RECEIPT.md"
SUMS_FILE="$ROOT/docs/evidence/om3-m4/SHA256SUMS.txt"

TMPDIR_M4="$(mktemp -d "${TMPDIR:-/tmp}/omega_m4_gate.XXXXXX")"
trap 'rm -rf "$TMPDIR_M4"' EXIT INT TERM

fail() {
  printf 'M4_GATE_FAIL: %s\n' "$1" >&2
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

# 1. Zero forbidden .c/.h/.py in seed/ng/om3/ & pinned omc/LICENSE intact
FORBIDDEN="$(find "$ROOT/seed/ng/om3" -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' \) 2>/dev/null || true)"
[ -z "$FORBIDDEN" ] || fail "forbidden C/Python files in seed/ng/om3/: $FORBIDDEN"
ACTUAL_OMC_SHA="$(shasum -a 256 "$OMC" | awk '{print $1}')"
[ "$ACTUAL_OMC_SHA" = "$PINNED_OMC_SHA" ] || fail "seed/out/omc SHA-256 mismatch"
ACTUAL_LIC_SHA="$(shasum -a 256 "$ROOT/LICENSE" | awk '{print $1}')"
[ "$ACTUAL_LIC_SHA" = "$PINNED_LICENSE_SHA" ] || fail "LICENSE SHA-256 mismatch"
printf '[1/8] PASS: zero forbidden C/Py and pinned omc/LICENSE SHA-256 intact\n'

# 2. Read-only cross-check of Case 270 mask in Cortex bare repo
[ -d "$CORTEX_GIT" ] || fail "missing Cortex bare repo at $CORTEX_GIT"
CORTEX_ROW="$(git --git-dir="$CORTEX_GIT" show HEAD:evidence/lattice/rules/case270.tsv)" || fail "unable to read case270.tsv from Cortex"
case "$CORTEX_ROW" in
  *'00aa00aaaaaaaaaa'*) ;;
  *) fail "Cortex case270.tsv missing expected mask 00aa00aaaaaaaaaa" ;;
esac
printf '[2/8] PASS: Cortex read-only cross-check confirmed Case 270 mask 00aa00aaaaaaaaaa\n'

# 3. omega-inspector strict scan CLEAN on seed/ng/om3/dec_witness.om
[ -x "$INSPECTOR" ] || fail "omega-inspector missing at $INSPECTOR"
SCAN_JSON="$("$INSPECTOR" scan --strict --json "$DEC_SRC")" || fail "omega-inspector failed on $DEC_SRC"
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
printf '[3/8] PASS: omega-inspector CLEAN on seed/ng/om3/dec_witness.om\n'

# 4. Compile & verify dec_witness.om (all 11 Case 270 numbers, general 6D identities, reductions, OM3C01, neg controls)
DEC_BIN="$TMPDIR_M4/dec_witness"
"$OMC" < "$DEC_SRC" > "$DEC_BIN" || fail "omc failed on $DEC_SRC"
chmod +x "$DEC_BIN"
DEC_OUT="$("$DEC_BIN" --selftest)" || fail "dec_witness --selftest failed"
case "$DEC_OUT" in
  *'v=64 e=192 f=240 pos=24 bnd=40 nz_lap=56 nz_circ=0 opp_ep=142 opp_ed=100 ep_p=360 ep_n=360 ed_p=100 ed_n=100 general_6d=8/8'*) ;;
  *) fail "unexpected dec_witness selftest output: $DEC_OUT" ;;
esac
R_S="$("$DEC_BIN" --reduce signed)" || fail "--reduce signed failed"
R_EP="$("$DEC_BIN" --reduce endpoint)" || fail "--reduce endpoint failed"
R_ED="$("$DEC_BIN" --reduce edge)" || fail "--reduce edge failed"
R_LIN="$("$DEC_BIN" --reduce lineage)" || fail "--reduce lineage failed"
case "$R_S" in *'value=0'*) ;; *) fail "bad --reduce signed: $R_S" ;; esac
case "$R_EP" in *'endpoint_p=360 endpoint_n=360'*) ;; *) fail "bad --reduce endpoint: $R_EP" ;; esac
case "$R_ED" in *'edge_p=100 edge_n=100'*) ;; *) fail "bad --reduce edge: $R_ED" ;; esac
case "$R_LIN" in *'faces=240 ep_p=360 ed_p=100'*) ;; *) fail "bad --reduce lineage: $R_LIN" ;; esac

"$DEC_BIN" --emit-cert "$TMPDIR_M4/dec.om3c" >/dev/null || fail "--emit-cert failed"
"$DEC_BIN" --verify-cert "$TMPDIR_M4/dec.om3c" >/dev/null || fail "--verify-cert failed"
cp "$TMPDIR_M4/dec.om3c" "$TMPDIR_M4/dec_bad.om3c"
printf '\377' | dd of="$TMPDIR_M4/dec_bad.om3c" bs=1 seek=20 count=1 conv=notrunc 2>/dev/null
expect_rc 61 "$DEC_BIN" --verify-cert "$TMPDIR_M4/dec_bad.om3c"
expect_rc 76 "$DEC_BIN" --neg-nonexact-flow
expect_rc 75 "$DEC_BIN" --neg-bitflip-case270
printf '[4/8] PASS: dec_witness.om Case 270 (11/11), general 6D (8/8), reductions, OM3C01 (61), neg controls (76/75)\n'

# 5. Lean 4 proof verification (0 sorry, 0 native_decide, std axioms, >= 5 neg_ctrl_*)
[ -f "$LEAN_SRC" ] || fail "missing $LEAN_SRC"
[ -x "$LEAN_BIN" ] || fail "missing lean at $LEAN_BIN"
LEAN_OUT="$TMPDIR_M4/lean_m4.txt"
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
printf '[5/8] PASS: Lean 4 Case270Calculus.lean verified (0 sorry, 0 native_decide, %s neg_ctrl_*)\n' "$NC_CNT"

# 6. receipt-lint-cli.js 0 errors on M4 receipt
[ -f "$RECEIPT_MD" ] || fail "missing $RECEIPT_MD"
[ -f "$RECEIPT_LINT" ] || fail "missing receipt-lint-cli.js"
node "$RECEIPT_LINT" "$RECEIPT_MD" >/dev/null \
  || { node "$RECEIPT_LINT" "$RECEIPT_MD" >&2; fail "receipt-lint-cli.js failed"; }
printf '[6/8] PASS: receipt-lint-cli.js 0 errors on M4_RECEIPT.md\n'

# 7. Zero em/en dashes in M4 receipt
EN_DASH="$(printf '\342\200\223')"
EM_DASH="$(printf '\342\200\224')"
if LC_ALL=C grep -q "$EN_DASH" "$RECEIPT_MD" || LC_ALL=C grep -q "$EM_DASH" "$RECEIPT_MD"; then
  fail "em/en dash detected in $RECEIPT_MD"
fi
printf '[7/8] PASS: zero em/en dashes in M4_RECEIPT.md\n'

# 8. SHA256SUMS.txt verification from repo root
[ -f "$SUMS_FILE" ] || fail "missing $SUMS_FILE"
(cd "$ROOT" && shasum -a 256 -c docs/evidence/om3-m4/SHA256SUMS.txt >/dev/null) \
  || { (cd "$ROOT" && shasum -a 256 -c docs/evidence/om3-m4/SHA256SUMS.txt >&2); fail "SHA256SUMS.txt check failed"; }
printf '[8/8] PASS: shasum -a 256 -c docs/evidence/om3-m4/SHA256SUMS.txt 100%% OK\n'

printf 'M4_GATE_PASS checks=8/8\n'
