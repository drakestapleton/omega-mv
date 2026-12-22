#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# A2 Qualification Gate: Crossing Calculus (M7 64-State Braid Commutator, DEC Loop, Witness, OMAR01, Zero-Lean OMEV01)
# Pure POSIX sh (zero Python, zero C, zero Node, zero Lean). Fail-closed across all A2 invariants.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
OMC="$ROOT/seed/out/omc"
PINNED_OMC_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PINNED_LICENSE_SHA="c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"

INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
EV_DIR="${EVIDENTIA_DIR:-$HOME/workspace/omega-evidentia}"
EV_FE="$EV_DIR/build/evidentia_frontend"
EV_K="$EV_DIR/build/evidentia_kernel"

BRAID_SRC="$ROOT/seed/ng/om4/artisan_braid.om"
PROOF_SRC="$ROOT/seed/ng/om2/artisan_braid_proof.om"
CHK_SRC="$ROOT/seed/ng/om4/artisan_spec_check.om"

EV_A2="$ROOT/docs/evidence/artisan-a2"
ESPEC_POS="$EV_A2/artisan_a2_crossing.espec"
OMEV_POS="$EV_A2/artisan_a2_crossing.omev"
ESPEC_NEG1="$EV_A2/neg_false_commute_m7.espec"
ESPEC_NEG2="$EV_A2/neg_false_norm_zero.espec"
CROSS_TSV="$EV_A2/braid_64_crossing.tsv"
CE_TSV="$EV_A2/braid_counterexamples.tsv"
RECEIPT_MD="$EV_A2/A2_RECEIPT.md"
SUMS_FILE="$EV_A2/SHA256SUMS.txt"

TMPDIR_A2="$(mktemp -d "${TMPDIR:-/tmp}/omega_a2_gate.XXXXXX")"
trap 'rm -rf "$TMPDIR_A2"' EXIT INT TERM

fail() {
  printf 'A2_GATE_FAIL: %s\n' "$1" >&2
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

# 2. omega-inspector strict scan CLEAN on artisan_braid.om and artisan_braid_proof.om
[ -x "$INSPECTOR" ] || fail "omega-inspector missing at $INSPECTOR"
for src in "$BRAID_SRC" "$PROOF_SRC"; do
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
printf '[2/9] PASS: omega-inspector --strict CLEAN on artisan_braid.om and artisan_braid_proof.om (0 hazards, 0 spills)\n'

# 3. Compile artisan_braid, artisan_braid_proof, and artisan_spec_check via pinned seed/out/omc
BRAID_BIN="$TMPDIR_A2/artisan_braid"
PROOF_BIN="$TMPDIR_A2/artisan_braid_proof"
CHK_BIN="$TMPDIR_A2/artisan_spec_check"
timeout --kill-after=10s 60s "$OMC" < "$BRAID_SRC" > "$BRAID_BIN" || fail "omc failed on $BRAID_SRC"
timeout --kill-after=10s 60s "$OMC" < "$PROOF_SRC" > "$PROOF_BIN" || fail "omc failed on $PROOF_SRC"
timeout --kill-after=10s 60s "$OMC" < "$CHK_SRC" > "$CHK_BIN" || fail "omc failed on $CHK_SRC"
chmod +x "$BRAID_BIN" "$PROOF_BIN" "$CHK_BIN"
printf '[3/9] PASS: compiled artisan_braid, artisan_braid_proof, and artisan_spec_check with pinned omc\n'

# 4. Run artisan_braid twice, check exact crossing counts, (4,4) witness, DEC loop, Witness, orth, TSVs & 2x OMAR01
B_ST="$("$BRAID_BIN" --selftest)" || fail "artisan_braid --selftest failed"
EXP_METRICS="ARTISAN_A2_BRAID_PASS states=64 zero_cross=39 nonzero_cross=25 dec_loop_exact=64/64 (4,4)->K=(-1,1) norm2=2 wit_cancel25=1256 orth_zero_cross=64/64 orth_nonzero_cross=0/64"
[ "$B_ST" = "$EXP_METRICS" ] || fail "unexpected artisan_braid --selftest output: $B_ST"

OUT1="$TMPDIR_A2/run1"
OUT2="$TMPDIR_A2/run2"
mkdir -p "$OUT1" "$OUT2"
RUN1="$("$BRAID_BIN" --run "$OUT1")" || fail "artisan_braid --run pass 1 failed"
RUN2="$("$BRAID_BIN" --run "$OUT2")" || fail "artisan_braid --run pass 2 failed"
[ "$RUN1" = "$RUN2" ] || fail "non-deterministic artisan_braid --run output"
case "$RUN1" in
  *"$EXP_METRICS"*) ;;
  *) fail "missing expected metrics in --run output: $RUN1" ;;
esac

cmp -s "$OUT1/braid_64_crossing.tsv" "$OUT2/braid_64_crossing.tsv" || fail "non-deterministic braid_64_crossing.tsv"
cmp -s "$OUT1/braid_64_crossing.tsv" "$CROSS_TSV" || fail "braid_64_crossing.tsv differs from committed $CROSS_TSV"
ALL_LINES="$(wc -l < "$OUT1/braid_64_crossing.tsv" | tr -d ' ')"
[ "$ALL_LINES" = "65" ] || fail "expected 65 lines (header + 64 rows) in braid_64_crossing.tsv, got $ALL_LINES"

cmp -s "$OUT1/braid_counterexamples.tsv" "$OUT2/braid_counterexamples.tsv" || fail "non-deterministic braid_counterexamples.tsv"
cmp -s "$OUT1/braid_counterexamples.tsv" "$CE_TSV" || fail "braid_counterexamples.tsv differs from committed $CE_TSV"
CE_LINES="$(wc -l < "$OUT1/braid_counterexamples.tsv" | tr -d ' ')"
[ "$CE_LINES" = "26" ] || fail "expected 26 lines (header + 25 rows) in braid_counterexamples.tsv, got $CE_LINES"

for cap in braid_m7.omar braid_orth.omar; do
  f1="$OUT1/$cap"
  f2="$OUT2/$cap"
  fc="$EV_A2/$cap"
  [ -f "$f1" ] || fail "missing capsule $f1"
  sz="$(wc -c < "$f1" | tr -d ' ')"
  [ "$sz" = "128" ] || fail "capsule $cap size $sz != 128"
  cmp -s "$f1" "$f2" || fail "capsule $cap non-deterministic across runs"
  cmp -s "$f1" "$fc" || fail "capsule $cap differs from committed $fc"
  vout="$("$CHK_BIN" --verify-omar "$f1")" || fail "artisan_spec_check --verify-omar failed on $cap"
  case "$vout" in
    *'OMAR01_VERIFY_OK bytes=128 op=2 obs=247 wit=63 ret=7'*) ;;
    *) fail "unexpected verify-omar output on $cap: $vout" ;;
  esac
done

cp "$OUT1/braid_m7.omar" "$TMPDIR_A2/braid_m7_tampered.omar"
printf '\377' | dd of="$TMPDIR_A2/braid_m7_tampered.omar" bs=1 seek=52 count=1 conv=notrunc 2>/dev/null
expect_rc 73 "$CHK_BIN" --verify-omar "$TMPDIR_A2/braid_m7_tampered.omar"
printf '[4/9] PASS: artisan_braid 39/25 crossing, 64/64 DEC, (4,4) K=(-1,1) norm2=2, orth 64/64, TSVs & 2/2 OMAR01 verified\n'

# 5. artisan_braid negative control (--neg-fake-commute -> rc=75)
expect_rc 75 "$BRAID_BIN" --neg-fake-commute
printf '[5/9] PASS: artisan_braid --neg-fake-commute refused with rc=75 (and 1-byte tampered .omar rc=73)\n'

# 6. Native Zero-Lean OMEV01 proof emission & verification via artisan_braid_proof + unforked Evidentia
[ -x "$EV_FE" ] || fail "missing unforked evidentia_frontend at $EV_FE"
[ -x "$EV_K" ] || fail "missing unforked evidentia_kernel at $EV_K"

P_ST="$("$PROOF_BIN" --selftest)" || fail "artisan_braid_proof --selftest failed"
case "$P_ST" in
  *'ARTISAN_A2_PROOF_PASS checks=6/6 states=64 zero=39 nonzero=25 dec=64/64 orth_zero=64/64 defs=13 thms=64'*) ;;
  *) fail "unexpected artisan_braid_proof --selftest output: $P_ST" ;;
esac

GEN_ESPEC="$TMPDIR_A2/artisan_a2_crossing.espec"
GEN_OMEV="$TMPDIR_A2/artisan_a2_crossing.omev"
GEN_LEAN="$TMPDIR_A2/artisan_a2_crossing_unused.lean"
"$PROOF_BIN" --emit "$GEN_ESPEC" >/dev/null || fail "artisan_braid_proof --emit failed"
cmp -s "$GEN_ESPEC" "$ESPEC_POS" || fail "re-emitted artisan_a2_crossing.espec differs from committed $ESPEC_POS"

FE_OUT="$(timeout --kill-after=10s 60s "$EV_FE" emit "$GEN_ESPEC" "$GEN_OMEV" "$GEN_LEAN")" || fail "evidentia_frontend emit failed"
case "$FE_OUT" in
  *'EVIDENTIA_FRONTEND_EMIT: PASS defs=13 thms=64'*) ;;
  *) fail "unexpected evidentia_frontend emit output: $FE_OUT" ;;
esac
cmp -s "$GEN_OMEV" "$OMEV_POS" || fail "re-emitted artisan_a2_crossing.omev differs from committed $OMEV_POS"

K_OUT="$(timeout --kill-after=10s 60s "$EV_K" --verify "$GEN_OMEV")" || fail "evidentia_kernel --verify failed"
case "$K_OUT" in
  *'EVIDENTIA_KERNEL_VERIFY: PASS thms=64'*'used_axioms=NONE'*) ;;
  *) fail "unexpected evidentia_kernel --verify output: $K_OUT" ;;
esac

DUAL_OUT="$(timeout --kill-after=10s 60s "$EV_FE" verify-dual "$GEN_ESPEC" "$GEN_OMEV" "$GEN_LEAN" --no-lean --kernel "$EV_K")" || fail "verify-dual --no-lean failed"
case "$DUAL_OUT" in
  *'EVIDENTIA_VERIFIED_ONLY defs=13 thms=64 kernel_rc=0 lean_checked=0'*) ;;
  *) fail "unexpected verify-dual --no-lean output: $DUAL_OUT" ;;
esac
printf '[6/9] PASS: unforked evidentia_kernel verified 64/64 A2 crossing theorems (used_axioms=NONE, lean_checked=0)\n'

# 7. Native OMEV01 broken-model negative controls (rc=76) + 1-bit tamper (rc=74)
GEN_NEG1="$TMPDIR_A2/neg_false_commute_m7.espec"
GEN_NEG2="$TMPDIR_A2/neg_false_norm_zero.espec"
"$PROOF_BIN" --neg-false-commute-m7 "$GEN_NEG1" >/dev/null || fail "neg-false-commute-m7 emit failed"
"$PROOF_BIN" --neg-false-norm-zero "$GEN_NEG2" >/dev/null || fail "neg-false-norm-zero emit failed"
cmp -s "$GEN_NEG1" "$ESPEC_NEG1" || fail "re-emitted neg_false_commute_m7.espec differs from committed $ESPEC_NEG1"
cmp -s "$GEN_NEG2" "$ESPEC_NEG2" || fail "re-emitted neg_false_norm_zero.espec differs from committed $ESPEC_NEG2"

timeout --kill-after=10s 60s "$EV_FE" emit "$GEN_NEG1" "$TMPDIR_A2/neg1.omev" "$TMPDIR_A2/neg1.lean" >/dev/null || fail "neg1 emit failed"
expect_rc 76 "$EV_K" --verify "$TMPDIR_A2/neg1.omev"

timeout --kill-after=10s 60s "$EV_FE" emit "$GEN_NEG2" "$TMPDIR_A2/neg2.omev" "$TMPDIR_A2/neg2.lean" >/dev/null || fail "neg2 emit failed"
expect_rc 76 "$EV_K" --verify "$TMPDIR_A2/neg2.omev"

cp "$GEN_OMEV" "$TMPDIR_A2/tampered.omev"
printf '\377' | dd of="$TMPDIR_A2/tampered.omev" bs=1 seek=64 count=1 conv=notrunc 2>/dev/null
expect_rc 74 "$EV_K" --verify "$TMPDIR_A2/tampered.omev"
printf '[7/9] PASS: 3/3 OMEV01 negative controls refused (false commute rc=76, false norm2=0 rc=76, 1-bit tamper rc=74)\n'

# 8. Zero em/en dashes in A2_RECEIPT.md & SHA256SUMS.txt 100% verified from repo root
[ -f "$RECEIPT_MD" ] || fail "missing $RECEIPT_MD"
EN_DASH="$(printf '\342\200\223')"
EM_DASH="$(printf '\342\200\224')"
if LC_ALL=C grep -q "$EN_DASH" "$RECEIPT_MD" || LC_ALL=C grep -q "$EM_DASH" "$RECEIPT_MD"; then
  fail "em/en dash detected in $RECEIPT_MD"
fi
[ -f "$SUMS_FILE" ] || fail "missing $SUMS_FILE"
(cd "$ROOT" && shasum -a 256 -c docs/evidence/artisan-a2/SHA256SUMS.txt >/dev/null) \
  || { (cd "$ROOT" && shasum -a 256 -c docs/evidence/artisan-a2/SHA256SUMS.txt >&2); fail "SHA256SUMS.txt verification failed"; }
printf '[8/9] PASS: zero em/en dashes and SHA256SUMS.txt 100%% verified from repo root\n'

# 9. Zero-regression re-run of Milestone A0 and Milestone A1 gates
timeout --kill-after=10s 120s sh "$ROOT/tests/artisan/gate_a0.sh" >/dev/null || fail "gate_a0.sh regression detected"
timeout --kill-after=10s 120s sh "$ROOT/tests/artisan/gate_a1.sh" >/dev/null || fail "gate_a1.sh regression detected"
printf '[9/9] PASS: tests/artisan/gate_a0.sh and tests/artisan/gate_a1.sh zero-regression PASS\n'

printf 'A2_GATE_PASS checks=9/9\n'
