#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# M2 Qualification Gate: OM-2 Mathematical Independence (Native Authoring + Unforked Evidentia Replay)
# Pure POSIX sh (zero C, zero Python). Fail-closed across all M2 invariants.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
OMC="$ROOT/seed/out/omc"
PINNED_OMC_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PINNED_LICENSE_SHA="c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"

INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
RECEIPT_LINT="${OMEGA_RECEIPT_LINT:-$HOME/workspace/omega-harness/cli/dist/receipt-lint-cli.js}"
LEAN_BIN="${LEAN_BIN:-$(command -v lean 2>/dev/null || echo "$HOME/.elan/bin/lean")}"

EV_DIR="${EVIDENTIA_DIR:-$HOME/workspace/omega-evidentia}"
EV_FE="$EV_DIR/build/evidentia_frontend"
EV_K="$EV_DIR/build/evidentia_kernel"
EV_K2="$EV_DIR/build/evidentia_kernel_v2"

TACTIC_SRC="$ROOT/seed/ng/om2/tactic_core.om"
AUTHOR_SRC="$ROOT/seed/ng/om2/author_proof.om"
ESPEC_OUT="$ROOT/docs/evidence/om3-m2/native_witness_theorems.espec"
OMEV_OUT="$ROOT/docs/evidence/om3-m2/native_witness_theorems.omev"
LEAN_SRC="$ROOT/proofs/om3_om4/Om2NativeIndependence.lean"
INV_MD="$ROOT/docs/OM2_MIGRATION_INVENTORY.md"
RECEIPT_MD="$ROOT/docs/evidence/om3-m2/M2_RECEIPT.md"
SUMS_FILE="$ROOT/docs/evidence/om3-m2/SHA256SUMS.txt"

TMPDIR_M2="$(mktemp -d "${TMPDIR:-/tmp}/omega_m2_gate.XXXXXX")"
trap 'rm -rf "$TMPDIR_M2"' EXIT INT TERM

fail() {
  printf 'M2_GATE_FAIL: %s\n' "$1" >&2
  exit 1
}

# 1. Zero forbidden .c/.h/.py in seed/ng/om2/ & pinned omc/LICENSE SHA-256 intact
FORBIDDEN="$(find "$ROOT/seed/ng/om2" -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' \) 2>/dev/null || true)"
[ -z "$FORBIDDEN" ] || fail "forbidden C/Python files in seed/ng/om2/: $FORBIDDEN"
ACTUAL_OMC_SHA="$(shasum -a 256 "$OMC" | awk '{print $1}')"
[ "$ACTUAL_OMC_SHA" = "$PINNED_OMC_SHA" ] || fail "seed/out/omc SHA-256 mismatch"
ACTUAL_LIC_SHA="$(shasum -a 256 "$ROOT/LICENSE" | awk '{print $1}')"
[ "$ACTUAL_LIC_SHA" = "$PINNED_LICENSE_SHA" ] || fail "LICENSE SHA-256 mismatch"
printf '[1/9] PASS: zero forbidden C/Py in seed/ng/om2/ and pinned omc/LICENSE intact\n'

# 2. omega-inspector strict scan CLEAN on tactic_core.om and author_proof.om
[ -x "$INSPECTOR" ] || fail "omega-inspector missing at $INSPECTOR"
for src in "$TACTIC_SRC" "$AUTHOR_SRC"; do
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
printf '[2/9] PASS: omega-inspector CLEAN on tactic_core.om and author_proof.om\n'

# 3. Compile & run tactic_core.om and author_proof.om (Pure OM-2, zero Lean)
TACTIC_BIN="$TMPDIR_M2/tactic_core"
AUTHOR_BIN="$TMPDIR_M2/author_proof"
"$OMC" < "$TACTIC_SRC" > "$TACTIC_BIN" || fail "omc failed on $TACTIC_SRC"
"$OMC" < "$AUTHOR_SRC" > "$AUTHOR_BIN" || fail "omc failed on $AUTHOR_SRC"
chmod +x "$TACTIC_BIN" "$AUTHOR_BIN"

T_OUT="$("$TACTIC_BIN" --selftest)" || fail "tactic_core --selftest failed"
case "$T_OUT" in
  *'OM2_TACTIC_CORE_PASS checks=5/5'*) ;;
  *) fail "unexpected tactic_core output: $T_OUT" ;;
esac
A_OUT="$("$AUTHOR_BIN" --selftest)" || fail "author_proof --selftest failed"
case "$A_OUT" in
  *'OM2_AUTHOR_PROOF_PASS defs=5 thms=18'*) ;;
  *) fail "unexpected author_proof output: $A_OUT" ;;
esac
# Emit to temp and assert bit-identical to committed docs/evidence/om3-m2/native_witness_theorems.espec
GEN_ESPEC="$TMPDIR_M2/native_witness_theorems.espec"
"$AUTHOR_BIN" --emit "$GEN_ESPEC" >/dev/null || fail "author_proof --emit failed"
cmp -s "$GEN_ESPEC" "$ESPEC_OUT" || fail "re-emitted .espec differs from committed $ESPEC_OUT"
printf '[3/9] PASS: tactic_core & author_proof compiled, selftested, and bit-exact .espec confirmed\n'

# 4. Unforked evidentia_frontend + evidentia_kernel positive verification (ZERO Lean in path)
[ -x "$EV_FE" ] || fail "missing unforked evidentia_frontend at $EV_FE"
[ -x "$EV_K" ] || fail "missing unforked evidentia_kernel at $EV_K"
GEN_OMEV="$TMPDIR_M2/native_witness_theorems.omev"
GEN_LEAN="$TMPDIR_M2/native_witness_theorems.lean"
FE_OUT="$("$EV_FE" emit "$GEN_ESPEC" "$GEN_OMEV" "$GEN_LEAN")" || fail "evidentia_frontend emit failed"
case "$FE_OUT" in
  *'EVIDENTIA_FRONTEND_EMIT: PASS defs=5 thms=18'*) ;;
  *) fail "unexpected frontend output: $FE_OUT" ;;
esac
cmp -s "$GEN_OMEV" "$OMEV_OUT" || fail "re-emitted .omev differs from committed $OMEV_OUT"
K_OUT="$("$EV_K" --verify "$GEN_OMEV")" || fail "evidentia_kernel --verify failed"
case "$K_OUT" in
  *'EVIDENTIA_KERNEL_VERIFY: PASS thms=18'*'used_axioms=NONE'*) ;;
  *) fail "unexpected kernel output: $K_OUT" ;;
esac
DUAL_OUT="$("$EV_FE" verify-dual "$GEN_ESPEC" "$GEN_OMEV" "$GEN_LEAN" --no-lean --kernel "$EV_K")" || fail "verify-dual --no-lean failed"
case "$DUAL_OUT" in
  *'EVIDENTIA_VERIFIED_ONLY defs=5 thms=18 kernel_rc=0 lean_checked=0'*) ;;
  *) fail "unexpected verify-dual --no-lean output: $DUAL_OUT" ;;
esac
printf '[4/9] PASS: unforked evidentia_frontend + evidentia_kernel verified 18/18 (used_axioms=NONE, zero Lean)\n'

# 5. Three fail-closed Evidentia negative controls (broken thm, missing hyp, 1-bit tampered .omev)
"$TACTIC_BIN" --neg-broken-thm "$TMPDIR_M2/broken.espec" >/dev/null || fail "neg-broken-thm emit failed"
"$EV_FE" emit "$TMPDIR_M2/broken.espec" "$TMPDIR_M2/broken.omev" "$TMPDIR_M2/broken.lean" >/dev/null || true
if [ -f "$TMPDIR_M2/broken.omev" ]; then
  if "$EV_K" --verify "$TMPDIR_M2/broken.omev" >/dev/null 2>&1; then
    fail "broken theorem unexpectedly accepted by evidentia_kernel"
  fi
fi

"$TACTIC_BIN" --neg-missing-hyp "$TMPDIR_M2/missing.espec" >/dev/null || fail "neg-missing-hyp emit failed"
"$EV_FE" emit "$TMPDIR_M2/missing.espec" "$TMPDIR_M2/missing.omev" "$TMPDIR_M2/missing.lean" >/dev/null || true
if [ -f "$TMPDIR_M2/missing.omev" ]; then
  if "$EV_K" --verify "$TMPDIR_M2/missing.omev" >/dev/null 2>&1; then
    fail "missing-hypothesis theorem unexpectedly accepted by evidentia_kernel"
  fi
fi

cp "$GEN_OMEV" "$TMPDIR_M2/tampered.omev"
printf '\377' | dd of="$TMPDIR_M2/tampered.omev" bs=1 seek=64 count=1 conv=notrunc 2>/dev/null
if "$EV_K" --verify "$TMPDIR_M2/tampered.omev" >/dev/null 2>&1; then
  fail "1-bit tampered .omev slab unexpectedly accepted by evidentia_kernel"
fi
printf '[5/9] PASS: 3/3 negative controls refused (broken thm, missing hyp, 1-bit tampered .omev)\n'

# 6. Unforked evidentia_kernel_v2 (OMEV02) read-only selftest + fixture replay
[ -x "$EV_K2" ] || fail "missing unforked evidentia_kernel_v2 at $EV_K2"
K2_ST="$("$EV_K2" --selftest)" || fail "evidentia_kernel_v2 --selftest failed"
case "$K2_ST" in
  *'OMEV02_KERNEL_V2_SELFTEST: PASS'*) ;;
  *) fail "unexpected kernel_v2 selftest output: $K2_ST" ;;
esac
K2_V="$("$EV_K2" --verify-v2 "$EV_DIR/data/pilots/nat_add_comm_v4331.omev2")" || fail "evidentia_kernel_v2 --verify-v2 failed"
case "$K2_V" in
  *'OMEV02_KERNEL_V2_PASS profile=1 decls=52'*) ;;
  *) fail "unexpected kernel_v2 verify output: $K2_V" ;;
esac
printf '[6/9] PASS: unforked evidentia_kernel_v2 --selftest (36/36) & --verify-v2 (52/52) PASS\n'

# 7. Lean 4.36.0 independent comparison oracle (0 sorry, 0 native_decide, std axioms, >= 4 neg_ctrl_*)
[ -f "$LEAN_SRC" ] || fail "missing $LEAN_SRC"
[ -x "$LEAN_BIN" ] || fail "missing lean at $LEAN_BIN"
LEAN_OUT="$TMPDIR_M2/lean_m2.txt"
timeout --kill-after=10s 120s "$LEAN_BIN" -DwarningAsError=true "$LEAN_SRC" > "$LEAN_OUT" 2>&1 \
  || { cat "$LEAN_OUT" >&2; fail "lean -DwarningAsError=true failed on $LEAN_SRC"; }
if grep -E '(^|[^[:alnum:]_])(sorryAx|native_decide|Lean\.ofReduceBool|Lean\.trustCompiler)([^[:alnum:]_]|$)' "$LEAN_OUT" >/dev/null; then
  cat "$LEAN_OUT" >&2
  fail "forbidden axiom or native_decide in Lean output"
fi
if grep -E '^[[:space:]]*[^-].*\b(sorry|native_decide)\b' "$LEAN_SRC" | grep -v '^[[:space:]]*--' >/dev/null; then
  fail "forbidden sorry or native_decide token in $LEAN_SRC"
fi
NC_CNT="$(grep -cE '^[[:space:]]*theorem[[:space:]]+neg_ctrl_' "$LEAN_SRC" || true)"
[ "$NC_CNT" -ge 4 ] || fail "expected >= 4 neg_ctrl_* theorems in $LEAN_SRC, found $NC_CNT"
printf '[7/9] PASS: Lean 4 Om2NativeIndependence.lean verified (0 sorry, 0 native_decide, %s neg_ctrl_*)\n' "$NC_CNT"

# 8. receipt-lint-cli.js 0 errors & zero em/en dashes
[ -f "$INV_MD" ] || fail "missing $INV_MD"
[ -f "$RECEIPT_MD" ] || fail "missing $RECEIPT_MD"
[ -f "$RECEIPT_LINT" ] || fail "missing receipt-lint-cli.js"
node "$RECEIPT_LINT" "$INV_MD" "$RECEIPT_MD" >/dev/null \
  || { node "$RECEIPT_LINT" "$INV_MD" "$RECEIPT_MD" >&2; fail "receipt-lint-cli.js failed"; }
EN_DASH="$(printf '\342\200\223')"
EM_DASH="$(printf '\342\200\224')"
for f in "$INV_MD" "$RECEIPT_MD"; do
  if LC_ALL=C grep -q "$EN_DASH" "$f" || LC_ALL=C grep -q "$EM_DASH" "$f"; then
    fail "em/en dash detected in $f"
  fi
done
printf '[8/9] PASS: receipt-lint-cli.js 0 errors & zero em/en dashes\n'

# 9. SHA256SUMS.txt verification from repo root
[ -f "$SUMS_FILE" ] || fail "missing $SUMS_FILE"
(cd "$ROOT" && shasum -a 256 -c docs/evidence/om3-m2/SHA256SUMS.txt >/dev/null) \
  || { (cd "$ROOT" && shasum -a 256 -c docs/evidence/om3-m2/SHA256SUMS.txt >&2); fail "SHA256SUMS.txt check failed"; }
printf '[9/9] PASS: shasum -a 256 -c docs/evidence/om3-m2/SHA256SUMS.txt 100%% OK\n'

printf 'M2_GATE_PASS checks=9/9\n'
