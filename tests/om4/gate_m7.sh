#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# M7 Qualification Gate: Engineered Intelligence, Conditional Idempotence & Neuralese Receiver Benchmark
# Pure POSIX sh (zero C, zero Python). Fail-closed across all M7 invariants.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
OMC="$ROOT/seed/out/omc"
PINNED_OMC_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PINNED_LICENSE_SHA="c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"
PINNED_STRAND_SHA="7c2834bb5e83d47bc20ca416b6120fc70e329094cceaad8bd54dbfd4bd6d5341"
STRAND_FILE="/home/drakestapleton/work/omega_principia_1/strands/merged_rh_ns_orth.sp"

INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
RECEIPT_LINT="${OMEGA_RECEIPT_LINT:-$HOME/workspace/omega-harness/cli/dist/receipt-lint-cli.js}"
LEAN_BIN="${LEAN_BIN:-$(command -v lean 2>/dev/null || echo "$HOME/.elan/bin/lean")}"

EXT_SRC="$ROOT/seed/ng/om4/cortex_extract.om"
NB_SRC="$ROOT/seed/ng/om4/neuralese_bench.om"
CAP_EXE_SRC="$ROOT/seed/ng/om4/cap_exec.om"
LEAN_SRC="$ROOT/proofs/om3_om4/EngineeredIntelM7.lean"
BENCH_TSV="$ROOT/docs/evidence/om4-m7/M7_NEURALESE_BENCH.tsv"
RECEIPT_MD="$ROOT/docs/evidence/om4-m7/M7_RECEIPT.md"
SUMS_FILE="$ROOT/docs/evidence/om4-m7/SHA256SUMS.txt"

TMPDIR_M7="$(mktemp -d "${TMPDIR:-/tmp}/omega_m7_gate.XXXXXX")"
trap 'rm -rf "$TMPDIR_M7"' EXIT INT TERM

fail() {
  printf 'M7_GATE_FAIL: %s\n' "$1" >&2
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

# 1. Zero forbidden .c/.h/.py in seed/ng/om4/ & pinned omc/LICENSE/strand intact
FORBIDDEN="$(find "$ROOT/seed/ng/om4" -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' \) 2>/dev/null || true)"
[ -z "$FORBIDDEN" ] || fail "forbidden C/Python files in seed/ng/om4/: $FORBIDDEN"
ACTUAL_OMC_SHA="$(shasum -a 256 "$OMC" | awk '{print $1}')"
[ "$ACTUAL_OMC_SHA" = "$PINNED_OMC_SHA" ] || fail "seed/out/omc SHA-256 mismatch"
ACTUAL_LIC_SHA="$(shasum -a 256 "$ROOT/LICENSE" | awk '{print $1}')"
[ "$ACTUAL_LIC_SHA" = "$PINNED_LICENSE_SHA" ] || fail "LICENSE SHA-256 mismatch"
if [ -f "$STRAND_FILE" ]; then
  ACTUAL_STR_SHA="$(shasum -a 256 "$STRAND_FILE" | awk '{print $1}')"
  [ "$ACTUAL_STR_SHA" = "$PINNED_STRAND_SHA" ] || fail "frozen strand SHA-256 drifted: $ACTUAL_STR_SHA"
fi
printf '[1/8] PASS: zero forbidden C/Py and pinned omc/LICENSE/frozen-strand intact\n'

# 2. omega-inspector strict scan CLEAN on cortex_extract.om and neuralese_bench.om
[ -x "$INSPECTOR" ] || fail "omega-inspector missing at $INSPECTOR"
for src in "$EXT_SRC" "$NB_SRC"; do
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
printf '[2/8] PASS: omega-inspector CLEAN on cortex_extract.om and neuralese_bench.om\n'

# 3. Compile & verify cortex_extract.om (idempotence 64/64 + OM4C01 verify via cap_exec + neg controls rc=75)
EXT_BIN="$TMPDIR_M7/cortex_extract"
CAP_BIN="$TMPDIR_M7/cap_exec"
"$OMC" < "$EXT_SRC" > "$EXT_BIN" || fail "omc failed on $EXT_SRC"
"$OMC" < "$CAP_EXE_SRC" > "$CAP_BIN" || fail "omc failed on $CAP_EXE_SRC"
chmod +x "$EXT_BIN" "$CAP_BIN"
EXT_OUT="$("$EXT_BIN" --selftest)" || fail "cortex_extract --selftest failed"
case "$EXT_OUT" in
  *'OM4_CORTEX_EXTRACT_PASS strand_ro=OLLMSP01 coupling_nonpos=4/4 radius_ok=4/4 idemp_states=64/64 coalition_min=1 om4c01=128B'*) ;;
  *) fail "unexpected cortex_extract output: $EXT_OUT" ;;
esac
"$EXT_BIN" --emit-om4c "$TMPDIR_M7/ext.om4c" >/dev/null || fail "--emit-om4c failed"
"$CAP_BIN" --verify-om4c "$TMPDIR_M7/ext.om4c" >/dev/null || fail "cap_exec --verify-om4c failed on extracted capsule"
cp "$TMPDIR_M7/ext.om4c" "$TMPDIR_M7/ext_bad.om4c"
printf '\377' | dd of="$TMPDIR_M7/ext_bad.om4c" bs=1 seek=44 count=1 conv=notrunc 2>/dev/null
expect_rc 61 "$CAP_BIN" --verify-om4c "$TMPDIR_M7/ext_bad.om4c"
expect_rc 75 "$EXT_BIN" --neg-pos-cii
expect_rc 75 "$EXT_BIN" --neg-oversized-r
printf '[3/8] PASS: cortex_extract.om idempotence (64/64), OM4C01 verify/tamper (61), neg controls (75/75)\n'

# 4. Compile & verify neuralese_bench.om (selftest, live bench, M7_NEURALESE_BENCH.tsv, 3 neg controls 76/72/73)
NB_BIN="$TMPDIR_M7/neuralese_bench"
"$OMC" < "$NB_SRC" > "$NB_BIN" || fail "omc failed on $NB_SRC"
chmod +x "$NB_BIN"
NB_OUT="$("$NB_BIN" --selftest)" || fail "neuralese_bench --selftest failed"
case "$NB_OUT" in
  *'OM4_NEURALESE_BENCH_PASS checks=6/6'*) ;;
  *) fail "unexpected neuralese_bench output: $NB_OUT" ;;
esac
[ -f "$BENCH_TSV" ] || fail "missing $BENCH_TSV"
B_LIVE="$("$NB_BIN" --bench)" || fail "neuralese_bench --bench failed"
case "$B_LIVE" in
  *'om4c01_128b'*) ;;
  *) fail "unexpected bench output" ;;
esac
grep -q '^ctrl_1b	1	' "$BENCH_TSV" || fail "M7_NEURALESE_BENCH.tsv missing 1-byte control row"
grep -q '^nl4_nle1_78b	78	' "$BENCH_TSV" || fail "M7_NEURALESE_BENCH.tsv missing NL4 78B row"
grep -q '^om4c01_128b	128	' "$BENCH_TSV" || fail "M7_NEURALESE_BENCH.tsv missing OM4C01 128B row"
expect_rc 76 "$NB_BIN" --neg-unverified-proposal
expect_rc 72 "$NB_BIN" --neg-sealed-peek
expect_rc 73 "$NB_BIN" --neg-indiv-regress
printf '[4/8] PASS: neuralese_bench.om selftest, bench TSV, and 3 neg controls (76/72/73)\n'

# 5. Lean 4 proof verification (0 sorry, 0 native_decide, std axioms, >= 5 neg_ctrl_*)
[ -f "$LEAN_SRC" ] || fail "missing $LEAN_SRC"
[ -x "$LEAN_BIN" ] || fail "missing lean at $LEAN_BIN"
LEAN_OUT="$TMPDIR_M7/lean_m7.txt"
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
printf '[5/8] PASS: Lean 4 EngineeredIntelM7.lean verified (0 sorry, 0 native_decide, %s neg_ctrl_*)\n' "$NC_CNT"

# 6. receipt-lint-cli.js 0 errors on M7_RECEIPT.md
[ -f "$RECEIPT_MD" ] || fail "missing $RECEIPT_MD"
[ -f "$RECEIPT_LINT" ] || fail "missing receipt-lint-cli.js"
node "$RECEIPT_LINT" "$RECEIPT_MD" >/dev/null \
  || { node "$RECEIPT_LINT" "$RECEIPT_MD" >&2; fail "receipt-lint-cli.js failed"; }
printf '[6/8] PASS: receipt-lint-cli.js 0 errors on M7_RECEIPT.md\n'

# 7. Zero em/en dashes in M7_RECEIPT.md
EN_DASH="$(printf '\342\200\223')"
EM_DASH="$(printf '\342\200\224')"
if LC_ALL=C grep -q "$EN_DASH" "$RECEIPT_MD" || LC_ALL=C grep -q "$EM_DASH" "$RECEIPT_MD"; then
  fail "em/en dash detected in $RECEIPT_MD"
fi
printf '[7/8] PASS: zero em/en dashes in M7_RECEIPT.md\n'

# 8. SHA256SUMS.txt verification from repo root
[ -f "$SUMS_FILE" ] || fail "missing $SUMS_FILE"
(cd "$ROOT" && shasum -a 256 -c docs/evidence/om4-m7/SHA256SUMS.txt >/dev/null) \
  || { (cd "$ROOT" && shasum -a 256 -c docs/evidence/om4-m7/SHA256SUMS.txt >&2); fail "SHA256SUMS.txt check failed"; }
printf '[8/8] PASS: shasum -a 256 -c docs/evidence/om4-m7/SHA256SUMS.txt 100%% OK\n'

printf 'M7_GATE_PASS checks=8/8\n'
