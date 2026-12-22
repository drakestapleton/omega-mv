#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# A1 Qualification Gate: Literal Functional Weaving (M7 64-State Grid, OMAR01, Zero-Lean OMEV01)
# Pure POSIX sh (zero Python, zero C, zero Node, zero Lean). Fail-closed across all A1 invariants.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
OMC="$ROOT/seed/out/omc"
PINNED_OMC_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PINNED_LICENSE_SHA="c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"

INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
EV_DIR="${EVIDENTIA_DIR:-$HOME/workspace/omega-evidentia}"
EV_FE="$EV_DIR/build/evidentia_frontend"
EV_K="$EV_DIR/build/evidentia_kernel"

TACTIC_SRC="$ROOT/seed/ng/om2/artisan_tactic.om"
WEAVE_SRC="$ROOT/seed/ng/om4/artisan_weave.om"
CHK_SRC="$ROOT/seed/ng/om4/artisan_spec_check.om"

EV_A1="$ROOT/docs/evidence/artisan-a1"
ESPEC_POS="$EV_A1/artisan_a1_weave.espec"
OMEV_POS="$EV_A1/artisan_a1_weave.omev"
ESPEC_NEG1="$EV_A1/neg_false_commute.espec"
ESPEC_NEG2="$EV_A1/neg_broken_idempotence.espec"
GRID_TSV="$EV_A1/weave_64_grid.tsv"
RECEIPT_MD="$EV_A1/A1_RECEIPT.md"
SUMS_FILE="$EV_A1/SHA256SUMS.txt"

TMPDIR_A1="$(mktemp -d "${TMPDIR:-/tmp}/omega_a1_gate.XXXXXX")"
trap 'rm -rf "$TMPDIR_A1"' EXIT INT TERM

fail() {
  printf 'A1_GATE_FAIL: %s\n' "$1" >&2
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

# 1. Zero forbidden .c/.h/.py/.js files & pinned omc/LICENSE SHA-256 intact
FORBIDDEN="$(find "$ROOT/seed/ng/om2" "$ROOT/seed/ng/om4" "$ROOT/tests/artisan" -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' -o -name '*.js' \) 2>/dev/null || true)"
[ -z "$FORBIDDEN" ] || fail "forbidden C/Python/JS files found: $FORBIDDEN"
ACTUAL_OMC_SHA="$(shasum -a 256 "$OMC" | awk '{print $1}')"
[ "$ACTUAL_OMC_SHA" = "$PINNED_OMC_SHA" ] || fail "seed/out/omc SHA-256 mismatch"
ACTUAL_LIC_SHA="$(shasum -a 256 "$ROOT/LICENSE" | awk '{print $1}')"
[ "$ACTUAL_LIC_SHA" = "$PINNED_LICENSE_SHA" ] || fail "LICENSE SHA-256 mismatch"
printf '[1/9] PASS: zero forbidden C/Py/JS files and pinned omc/LICENSE intact\n'

# 2. omega-inspector strict scan CLEAN on artisan_tactic.om and artisan_weave.om
[ -x "$INSPECTOR" ] || fail "omega-inspector missing at $INSPECTOR"
for src in "$TACTIC_SRC" "$WEAVE_SRC"; do
  SCAN_JSON="$("$INSPECTOR" scan --strict --json "$src")" || fail "omega-inspector failed on $src"
  for pat in \
    '"rc":0' \
    '"verdict":"CLEAN"' \
    '"reg_over":0' \
    '"spill_regs":0' \
    '"param_over6":0' \
    '"decl_after_fn":0' \
    '"nested_new":0' \
    '"long_ident":0' \
    '"eager_bounds":0' \
    '"unbounded_while":0' \
    '"witt_xor_guard":0' \
    '"call_cycles":0' \
    '"zeon_retry_trap":0' \
    '"err16_syntax":0' \
    '"err11_ambig":0' \
    '"err9_params":0' \
    '"err25_target":0'
  do
    case "$SCAN_JSON" in
      *"$pat"*) ;;
      *) fail "omega-inspector check failed ($pat) on $src: $SCAN_JSON" ;;
    esac
  done
done
printf '[2/9] PASS: omega-inspector --strict CLEAN on artisan_tactic.om and artisan_weave.om (0 hazards, 0 spills)\n'

# 3. Compile artisan_tactic, artisan_weave, and artisan_spec_check via pinned seed/out/omc
TACTIC_BIN="$TMPDIR_A1/artisan_tactic"
WEAVE_BIN="$TMPDIR_A1/artisan_weave"
CHK_BIN="$TMPDIR_A1/artisan_spec_check"
timeout --kill-after=10s 60s "$OMC" < "$TACTIC_SRC" > "$TACTIC_BIN" || fail "omc failed on $TACTIC_SRC"
timeout --kill-after=10s 60s "$OMC" < "$WEAVE_SRC" > "$WEAVE_BIN" || fail "omc failed on $WEAVE_SRC"
timeout --kill-after=10s 60s "$OMC" < "$CHK_SRC" > "$CHK_BIN" || fail "omc failed on $CHK_SRC"
chmod +x "$TACTIC_BIN" "$WEAVE_BIN" "$CHK_BIN"
printf '[3/9] PASS: compiled artisan_tactic, artisan_weave, and artisan_spec_check with pinned omc\n'

# 4. Run artisan_weave twice, check exact 64/39/25 metrics, (4,4) witness, deterministic TSV & 3x OMAR01 capsules
W_ST="$("$WEAVE_BIN" --selftest)" || fail "artisan_weave --selftest failed"
EXP_METRICS="ARTISAN_A1_WEAVE_PASS states=64 agree=39 distinct3=25 idemp_par=64/64 idemp_ab=64/64 idemp_ba=64/64 (4,4)->par=(-2,-2) ab=(-1,0) ba=(0,-1)"
[ "$W_ST" = "$EXP_METRICS" ] || fail "unexpected artisan_weave --selftest output: $W_ST"

OUT1="$TMPDIR_A1/run1"
OUT2="$TMPDIR_A1/run2"
mkdir -p "$OUT1" "$OUT2"
RUN1="$("$WEAVE_BIN" --run "$OUT1")" || fail "artisan_weave --run pass 1 failed"
RUN2="$("$WEAVE_BIN" --run "$OUT2")" || fail "artisan_weave --run pass 2 failed"
[ "$RUN1" = "$RUN2" ] || fail "non-deterministic artisan_weave --run output"
case "$RUN1" in
  *"$EXP_METRICS"*) ;;
  *) fail "missing expected metrics in --run output: $RUN1" ;;
esac

cmp -s "$OUT1/weave_64_grid.tsv" "$OUT2/weave_64_grid.tsv" || fail "non-deterministic weave_64_grid.tsv"
cmp -s "$OUT1/weave_64_grid.tsv" "$GRID_TSV" || fail "weave_64_grid.tsv differs from committed $GRID_TSV"
TSV_LINES="$(wc -l < "$OUT1/weave_64_grid.tsv" | tr -d ' ')"
[ "$TSV_LINES" = "65" ] || fail "expected 65 lines (header + 64 rows) in weave_64_grid.tsv, got $TSV_LINES"

for cap in weave_par.omar weave_ab.omar weave_ba.omar; do
  f1="$OUT1/$cap"
  f2="$OUT2/$cap"
  fc="$EV_A1/$cap"
  [ -f "$f1" ] || fail "missing capsule $f1"
  sz="$(wc -c < "$f1" | tr -d ' ')"
  [ "$sz" = "128" ] || fail "capsule $cap size $sz != 128"
  cmp -s "$f1" "$f2" || fail "capsule $cap non-deterministic across runs"
  cmp -s "$f1" "$fc" || fail "capsule $cap differs from committed $fc"
  vout="$("$CHK_BIN" --verify-omar "$f1")" || fail "artisan_spec_check --verify-omar failed on $cap"
  case "$vout" in
    *'OMAR01_VERIFY_OK bytes=128 op=1 obs=183 wit=63 ret=7'*) ;;
    *) fail "unexpected verify-omar output on $cap: $vout" ;;
  esac
done

cp "$OUT1/weave_par.omar" "$TMPDIR_A1/weave_par_tampered.omar"
printf '\377' | dd of="$TMPDIR_A1/weave_par_tampered.omar" bs=1 seek=52 count=1 conv=notrunc 2>/dev/null
expect_rc 73 "$CHK_BIN" --verify-omar "$TMPDIR_A1/weave_par_tampered.omar"
printf '[4/9] PASS: artisan_weave 64/39/25, 64/64 x3 idemp, (4,4) separation, deterministic TSV & 3/3 OMAR01 verified\n'

# 5. artisan_weave negative control (--neg-broken-weave -> rc=75)
expect_rc 75 "$WEAVE_BIN" --neg-broken-weave
printf '[5/9] PASS: artisan_weave --neg-broken-weave refused with rc=75\n'

# 6. Native Zero-Lean OMEV01 proof emission & verification via artisan_tactic + unforked Evidentia
[ -x "$EV_FE" ] || fail "missing unforked evidentia_frontend at $EV_FE"
[ -x "$EV_K" ] || fail "missing unforked evidentia_kernel at $EV_K"

T_ST="$("$TACTIC_BIN" --selftest)" || fail "artisan_tactic --selftest failed"
case "$T_ST" in
  *'ARTISAN_A1_TACTIC_PASS checks=6/6 states=64 idemp=192/192 agree=39 distinct3=25 defs=15 thms=64'*) ;;
  *) fail "unexpected artisan_tactic --selftest output: $T_ST" ;;
esac

GEN_ESPEC="$TMPDIR_A1/artisan_a1_weave.espec"
GEN_OMEV="$TMPDIR_A1/artisan_a1_weave.omev"
GEN_LEAN="$TMPDIR_A1/artisan_a1_weave_unused.lean"
"$TACTIC_BIN" --emit "$GEN_ESPEC" >/dev/null || fail "artisan_tactic --emit failed"
cmp -s "$GEN_ESPEC" "$ESPEC_POS" || fail "re-emitted artisan_a1_weave.espec differs from committed $ESPEC_POS"

FE_OUT="$(timeout --kill-after=10s 60s "$EV_FE" emit "$GEN_ESPEC" "$GEN_OMEV" "$GEN_LEAN")" || fail "evidentia_frontend emit failed"
case "$FE_OUT" in
  *'EVIDENTIA_FRONTEND_EMIT: PASS defs=15 thms=64'*) ;;
  *) fail "unexpected evidentia_frontend emit output: $FE_OUT" ;;
esac
cmp -s "$GEN_OMEV" "$OMEV_POS" || fail "re-emitted artisan_a1_weave.omev differs from committed $OMEV_POS"

K_OUT="$(timeout --kill-after=10s 60s "$EV_K" --verify "$GEN_OMEV")" || fail "evidentia_kernel --verify failed"
case "$K_OUT" in
  *'EVIDENTIA_KERNEL_VERIFY: PASS thms=64'*'used_axioms=NONE'*) ;;
  *) fail "unexpected evidentia_kernel --verify output: $K_OUT" ;;
esac

DUAL_OUT="$(timeout --kill-after=10s 60s "$EV_FE" verify-dual "$GEN_ESPEC" "$GEN_OMEV" "$GEN_LEAN" --no-lean --kernel "$EV_K")" || fail "verify-dual --no-lean failed"
case "$DUAL_OUT" in
  *'EVIDENTIA_VERIFIED_ONLY defs=15 thms=64 kernel_rc=0 lean_checked=0'*) ;;
  *) fail "unexpected verify-dual --no-lean output: $DUAL_OUT" ;;
esac
printf '[6/9] PASS: unforked evidentia_kernel verified 64/64 A1 weave theorems (used_axioms=NONE, lean_checked=0)\n'

# 7. Native OMEV01 broken-model negative controls (rc=76) + 1-bit tamper (rc=74)
GEN_NEG1="$TMPDIR_A1/neg_false_commute.espec"
GEN_NEG2="$TMPDIR_A1/neg_broken_idempotence.espec"
"$TACTIC_BIN" --neg-false-commute "$GEN_NEG1" >/dev/null || fail "neg-false-commute emit failed"
"$TACTIC_BIN" --neg-broken-idempotence "$GEN_NEG2" >/dev/null || fail "neg-broken-idempotence emit failed"
cmp -s "$GEN_NEG1" "$ESPEC_NEG1" || fail "re-emitted neg_false_commute.espec differs from committed $ESPEC_NEG1"
cmp -s "$GEN_NEG2" "$ESPEC_NEG2" || fail "re-emitted neg_broken_idempotence.espec differs from committed $ESPEC_NEG2"

timeout --kill-after=10s 60s "$EV_FE" emit "$GEN_NEG1" "$TMPDIR_A1/neg1.omev" "$TMPDIR_A1/neg1.lean" >/dev/null || fail "neg1 emit failed"
expect_rc 76 "$EV_K" --verify "$TMPDIR_A1/neg1.omev"

timeout --kill-after=10s 60s "$EV_FE" emit "$GEN_NEG2" "$TMPDIR_A1/neg2.omev" "$TMPDIR_A1/neg2.lean" >/dev/null || fail "neg2 emit failed"
expect_rc 76 "$EV_K" --verify "$TMPDIR_A1/neg2.omev"

cp "$GEN_OMEV" "$TMPDIR_A1/tampered.omev"
printf '\377' | dd of="$TMPDIR_A1/tampered.omev" bs=1 seek=64 count=1 conv=notrunc 2>/dev/null
expect_rc 74 "$EV_K" --verify "$TMPDIR_A1/tampered.omev"
printf '[7/9] PASS: 3/3 OMEV01 negative controls refused (false commute rc=76, broken idemp rc=76, 1-bit tamper rc=74)\n'

# 8. Zero em/en dashes in A1_RECEIPT.md & SHA256SUMS.txt 100% verified from repo root
[ -f "$RECEIPT_MD" ] || fail "missing $RECEIPT_MD"
EN_DASH="$(printf '\342\200\223')"
EM_DASH="$(printf '\342\200\224')"
if LC_ALL=C grep -q "$EN_DASH" "$RECEIPT_MD" || LC_ALL=C grep -q "$EM_DASH" "$RECEIPT_MD"; then
  fail "em/en dash detected in $RECEIPT_MD"
fi
[ -f "$SUMS_FILE" ] || fail "missing $SUMS_FILE"
(cd "$ROOT" && shasum -a 256 -c docs/evidence/artisan-a1/SHA256SUMS.txt >/dev/null) \
  || { (cd "$ROOT" && shasum -a 256 -c docs/evidence/artisan-a1/SHA256SUMS.txt >&2); fail "SHA256SUMS.txt verification failed"; }
printf '[8/9] PASS: zero em/en dashes and SHA256SUMS.txt 100%% verified from repo root\n'

# 9. Zero-regression re-run of Milestone A0 gate
timeout --kill-after=10s 120s sh "$ROOT/tests/artisan/gate_a0.sh" >/dev/null || fail "gate_a0.sh regression detected"
printf '[9/9] PASS: tests/artisan/gate_a0.sh zero-regression PASS\n'

printf 'A1_GATE_PASS checks=9/9\n'
