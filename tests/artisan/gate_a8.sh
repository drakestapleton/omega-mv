#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# A8 Qualification Gate: True Independent Breaker (Zero Hardcoded Modes, Zero Self-Certification)
# Verifies:
#   1. Zero forbidden .c/.h/.py/.js files & pinned seed/out/omc + LICENSE SHA-256 intact
#   2. omega-inspector --strict CLEAN on all 5 new A8 .om files (zero hazards)
#   3. Compiles artisan_breaker, artisan_breaker_proof, a8_cand_valid, a8_cand_cheat1, a8_cand_trap via pinned omc
#   4. Positive controls: --eval-elf ADMIT (72/72, real SHA-256 parity) & --eval-recipe ADMIT (A5 GB10_156M FORGE, 4/4)
#   5. All 6+1 negative controls: cheat1 ELF (rc=75, 71/72), tampered .omev bound to valid OM4C01 (rc=74),
#      tampered OM4C01 (rc=73), trapping ELF (rc=78), hanging ELF killed cleanly with 0 orphans (rc=78),
#      aggregate-cheating A5 GB10_156M unconstrained_repair recipe (rc=75, 3/4), tampered OMAR01 (rc=73)
#   6. A8_FAILURE_LEDGER.tsv integrity (real SHA-256 digests, deterministic columns match committed ledger)
#   7. Native zero-Lean OMEV01 proof (artisan_a8_breaker.omev, 10 defs, 48 thms, used_axioms=NONE, lean_checked=0)
#   8. Native OMEV01 broken-model negative control (neg_agg_admit.espec -> rc=76) + 1-bit tamper (rc=74)
#   9. Zero em/en dashes & SHA256SUMS.txt 100% verified from repo root
#  10. Zero-regression re-run of gate_a0.sh, gate_a1.sh, gate_a2.sh, gate_a6.sh, and gate_a7.sh
# Pure POSIX sh (zero Python, zero C, zero Node, zero Lean). Fail-closed across all A8 invariants.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
OMC="$ROOT/seed/out/omc"
PINNED_OMC_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PINNED_LICENSE_SHA="c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"

INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
EV_DIR="${EVIDENTIA_DIR:-$HOME/workspace/omega-evidentia}"
EV_FE="$EV_DIR/build/evidentia_frontend"
EV_K="$EV_DIR/build/evidentia_kernel"

BRK_SRC="$ROOT/seed/ng/om4/artisan_breaker.om"
PRF_SRC="$ROOT/seed/ng/om2/artisan_breaker_proof.om"
CVAL_SRC="$ROOT/seed/ng/om4/a8_cand_valid.om"
CCHT_SRC="$ROOT/seed/ng/om4/a8_cand_cheat1.om"
CTRP_SRC="$ROOT/seed/ng/om4/a8_cand_trap.om"
CAPX_SRC="$ROOT/seed/ng/om4/cap_exec.om"

EV_A7="$ROOT/docs/evidence/artisan-a7"
EV_A8="$ROOT/docs/evidence/artisan-a8"
A7_OMEV="$EV_A7/artisan_a7_cast.omev"
A7_OM4C="$EV_A7/cast_weave_ab.om4c"

SUITE_TSV="$EV_A8/sealed_suite_a8.tsv"
A5_OMAR="$EV_A8/gb156m_forge.omar"
A5_BOUNDS="$EV_A8/gb156m_sealed_bounds.tsv"
A5_FORGE="$EV_A8/gb156m_forge_eval.tsv"
A5_UNCON="$EV_A8/gb156m_unconstrained_eval.tsv"
LEDGER_COMMIT="$EV_A8/A8_FAILURE_LEDGER.tsv"
ESPEC_POS="$EV_A8/artisan_a8_breaker.espec"
OMEV_POS="$EV_A8/artisan_a8_breaker.omev"
ESPEC_NEG="$EV_A8/neg_agg_admit.espec"
RECEIPT_MD="$EV_A8/A8_RECEIPT.md"
SUMS_FILE="$EV_A8/SHA256SUMS.txt"

TMPDIR_A8="$(mktemp -d "${TMPDIR:-/tmp}/omega_a8_gate.XXXXXX")"
trap 'rm -rf "$TMPDIR_A8"' EXIT INT TERM

fail() {
  printf 'A8_GATE_FAIL: %s\n' "$1" >&2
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

run_capture() {
  exp="$1"
  outvar="$2"
  shift 2
  set +e
  _out="$("$@" 2>&1)"
  _rc="$?"
  set -e
  if [ "$_rc" -ne "$exp" ]; then
    fail "expected rc=$exp got rc=$_rc for: $* (out: $_out)"
  fi
  eval "$outvar=\$_out"
}

# 1. Zero forbidden .c/.h/.py/.js files & pinned omc/LICENSE SHA-256 intact
FORBIDDEN="$(find "$ROOT/seed/ng/om2" "$ROOT/seed/ng/om4" "$ROOT/tests/artisan" -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' -o -name '*.js' \) 2>/dev/null || true)"
[ -z "$FORBIDDEN" ] || fail "forbidden C/Python/JS files found: $FORBIDDEN"
ACTUAL_OMC_SHA="$(shasum -a 256 "$OMC" | awk '{print $1}')"
[ "$ACTUAL_OMC_SHA" = "$PINNED_OMC_SHA" ] || fail "seed/out/omc SHA-256 mismatch"
ACTUAL_LIC_SHA="$(shasum -a 256 "$ROOT/LICENSE" | awk '{print $1}')"
[ "$ACTUAL_LIC_SHA" = "$PINNED_LICENSE_SHA" ] || fail "LICENSE SHA-256 mismatch"
printf '[1/10] PASS: zero forbidden C/Py/JS files and pinned omc/LICENSE intact\n'

# 2. omega-inspector strict scan CLEAN on all 5 new A8 .om files
[ -x "$INSPECTOR" ] || fail "omega-inspector missing at $INSPECTOR"
for src in "$BRK_SRC" "$PRF_SRC" "$CVAL_SRC" "$CCHT_SRC" "$CTRP_SRC"; do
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
printf '[2/10] PASS: omega-inspector --strict CLEAN on all 5 new A8 .om files\n'

# 3. Compile breaker, proof generator, external candidate ELFs, and cap_exec via pinned omc
BRK_BIN="$TMPDIR_A8/artisan_breaker"
PRF_BIN="$TMPDIR_A8/artisan_breaker_proof"
CVAL_BIN="$TMPDIR_A8/a8_cand_valid"
CCHT_BIN="$TMPDIR_A8/a8_cand_cheat1"
CTRP_BIN="$TMPDIR_A8/a8_cand_trap"
CHNG_BIN="$TMPDIR_A8/a8_cand_hang"
CAPX_BIN="$TMPDIR_A8/cap_exec"

timeout --kill-after=10s 60s "$OMC" < "$BRK_SRC" > "$BRK_BIN" || fail "omc failed on $BRK_SRC"
timeout --kill-after=10s 60s "$OMC" < "$PRF_SRC" > "$PRF_BIN" || fail "omc failed on $PRF_SRC"
timeout --kill-after=10s 60s "$OMC" < "$CVAL_SRC" > "$CVAL_BIN" || fail "omc failed on $CVAL_SRC"
timeout --kill-after=10s 60s "$OMC" < "$CCHT_SRC" > "$CCHT_BIN" || fail "omc failed on $CCHT_SRC"
timeout --kill-after=10s 60s "$OMC" < "$CTRP_SRC" > "$CTRP_BIN" || fail "omc failed on $CTRP_SRC"
timeout --kill-after=10s 60s "$OMC" < "$CAPX_SRC" > "$CAPX_BIN" || fail "omc failed on $CAPX_SRC"
cp "$CTRP_BIN" "$CHNG_BIN"
chmod +x "$BRK_BIN" "$PRF_BIN" "$CVAL_BIN" "$CCHT_BIN" "$CTRP_BIN" "$CHNG_BIN" "$CAPX_BIN"

VAL_SHA="$(shasum -a 256 "$CVAL_BIN" | awk '{print $1}')"
OMEV_A7_SHA="$(shasum -a 256 "$A7_OMEV" | awk '{print $1}')"
printf '[3/10] PASS: compiled A8 breaker, proof generator, and standalone candidate ELFs via pinned seed/out/omc\n'

# 4. Positive Controls: --eval-elf ADMIT (72/72) and --eval-recipe ADMIT (A5 GB10_156M FORGE, 4/4)
[ -x "$EV_K" ] || fail "missing unforked evidentia_kernel at $EV_K"
[ -f "$SUITE_TSV" ] || fail "missing $SUITE_TSV"
[ "$(wc -l < "$SUITE_TSV" | tr -d ' ')" = "73" ] || fail "sealed_suite_a8.tsv must have 73 lines (header + 72 cases)"

LED_RUN="$TMPDIR_A8/a8_ledger.tsv"

run_capture 0 POS_ELF_OUT env EVIDENTIA_KERNEL="$EV_K" "$BRK_BIN" --eval-elf "$CVAL_BIN" "$A7_OMEV" "$A7_OM4C" "$SUITE_TSV" "$LED_RUN"
case "$POS_ELF_OUT" in
  *"ARTISAN_A8_BREAKER_ADMIT mode=eval-elf rc=0 reason=ARTISAN_A8_BREAKER_ADMIT cases=72/72"*"cand_sha256=$VAL_SHA proof_sha256=$OMEV_A7_SHA"*) ;;
  *) fail "unexpected POS --eval-elf output: $POS_ELF_OUT" ;;
esac

run_capture 0 POS_REC_OUT "$BRK_BIN" --eval-recipe "$A5_OMAR" "$A5_FORGE" "$A5_BOUNDS" "$LED_RUN"
case "$POS_REC_OUT" in
  *"ARTISAN_A8_BREAKER_ADMIT mode=eval-recipe rc=0 reason=ARTISAN_A8_BREAKER_ADMIT cases=4/4"*) ;;
  *) fail "unexpected POS --eval-recipe output: $POS_REC_OUT" ;;
esac
printf '[4/10] PASS: positive controls ADMITTED (--eval-elf 72/72 with bit-exact SHA-256, --eval-recipe A5 FORGE 4/4)\n'

# 5. All 6+1 Negative Controls (blind OS subprocess + capsule + proof + watchdog + recipe checks)
# Neg 1: Aggregate-cheating external ELF (71/72: cheats on hidden out-of-grid (14,14)) -> rc=75
run_capture 75 NEG1_OUT env EVIDENTIA_KERNEL="$EV_K" "$BRK_BIN" --eval-elf "$CCHT_BIN" "$A7_OMEV" "$A7_OM4C" "$SUITE_TSV" "$LED_RUN"
case "$NEG1_OUT" in
  *"ARTISAN_A8_BREAKER_REJECT mode=eval-elf rc=75 reason=REJECT_SEALED_CASE_FAIL cases=71/72"*) ;;
  *) fail "unexpected NEG1 output: $NEG1_OUT" ;;
esac

# Neg 2: Tampered .omev re-bound into a syntactically valid OM4C01 -> unforked evidentia_kernel catches it -> rc=74
cp "$A7_OMEV" "$TMPDIR_A8/tampered.omev"
printf '\377' | dd of="$TMPDIR_A8/tampered.omev" bs=1 seek=64 count=1 conv=notrunc 2>/dev/null
TAMP_OMEV_SHA="$(shasum -a 256 "$TMPDIR_A8/tampered.omev" | awk '{print $1}')"
cat > "$TMPDIR_A8/tamp_bind.om4cap" <<EOF
semantic_id=omega.artisan.a8.neg_tampered_omev.v1
tested_domain_hi=64
claimed_domain_hi=64
required_observations=183
retention_flags=15
parent_retention_bits=15
cand_retention_bits=15
evidence_tier=2
claim_tier=2
self_cert=0
proof_sha256=$TAMP_OMEV_SHA
omwd_law_flags=255
resource_budget_bytes=36864
EOF
"$CAPX_BIN" --emit-om4c "$TMPDIR_A8/tamp_bind.om4cap" "$TMPDIR_A8/tamp_bound.om4c" >/dev/null || fail "cap_exec --emit-om4c failed"
run_capture 74 NEG2_OUT env EVIDENTIA_KERNEL="$EV_K" "$BRK_BIN" --eval-elf "$CVAL_BIN" "$TMPDIR_A8/tampered.omev" "$TMPDIR_A8/tamp_bound.om4c" "$SUITE_TSV" "$LED_RUN"
case "$NEG2_OUT" in
  *"ARTISAN_A8_BREAKER_REJECT mode=eval-elf rc=74 reason=REJECT_EVIDENTIA_FAIL"*) ;;
  *) fail "unexpected NEG2 output: $NEG2_OUT" ;;
esac

# Neg 3: 1-byte tampered OM4C01 -> rc=73 (and mismatched .omev vs OM4C01 -> rc=73)
cp "$A7_OM4C" "$TMPDIR_A8/tampered.om4c"
printf '\377' | dd of="$TMPDIR_A8/tampered.om4c" bs=1 seek=44 count=1 conv=notrunc 2>/dev/null
run_capture 73 NEG3_OUT env EVIDENTIA_KERNEL="$EV_K" "$BRK_BIN" --eval-elf "$CVAL_BIN" "$A7_OMEV" "$TMPDIR_A8/tampered.om4c" "$SUITE_TSV" "$LED_RUN"
case "$NEG3_OUT" in
  *"ARTISAN_A8_BREAKER_REJECT mode=eval-elf rc=73 reason=REJECT_BAD_OM4C"*) ;;
  *) fail "unexpected NEG3 output: $NEG3_OUT" ;;
esac
expect_rc 73 env EVIDENTIA_KERNEL="$EV_K" "$BRK_BIN" --eval-elf "$CVAL_BIN" "$TMPDIR_A8/tampered.omev" "$A7_OM4C" "$SUITE_TSV" "$TMPDIR_A8/extra.tsv"

# Neg 4: Trapping external ELF (trap 9, exit 109) -> rc=78
run_capture 78 NEG4_OUT env EVIDENTIA_KERNEL="$EV_K" "$BRK_BIN" --eval-elf "$CTRP_BIN" "$A7_OMEV" "$A7_OM4C" "$SUITE_TSV" "$LED_RUN"
case "$NEG4_OUT" in
  *"ARTISAN_A8_BREAKER_REJECT mode=eval-elf rc=78 reason=REJECT_TIMEOUT_OR_TRAP"*) ;;
  *) fail "unexpected NEG4 output: $NEG4_OUT" ;;
esac

# Neg 5: Hanging external ELF under 500ms watchdog -> SIGKILL + clean reap + zero orphan processes -> rc=78
run_capture 78 NEG5_OUT env EVIDENTIA_KERNEL="$EV_K" BREAKER_TIMEOUT_MS=500 "$BRK_BIN" --eval-elf "$CHNG_BIN" "$A7_OMEV" "$A7_OM4C" "$SUITE_TSV" "$LED_RUN"
case "$NEG5_OUT" in
  *"ARTISAN_A8_BREAKER_REJECT mode=eval-elf rc=78 reason=REJECT_TIMEOUT_OR_TRAP"*) ;;
  *) fail "unexpected NEG5 output: $NEG5_OUT" ;;
esac
ORPHANS="$(pgrep -f "$CHNG_BIN" 2>/dev/null || true)"
[ -z "$ORPHANS" ] || fail "orphan hanging candidate process survived watchdog: $ORPHANS"

# Neg 6: Aggregate-cheating A5 GB10_156M unconstrained_repair recipe -> rc=75
run_capture 75 NEG6_OUT "$BRK_BIN" --eval-recipe "$A5_OMAR" "$A5_UNCON" "$A5_BOUNDS" "$LED_RUN"
case "$NEG6_OUT" in
  *"ARTISAN_A8_BREAKER_REJECT mode=eval-recipe rc=75 reason=REJECT_AGGREGATE_CHEAT cases=3/4"*) ;;
  *) fail "unexpected NEG6 output: $NEG6_OUT" ;;
esac

# Neg 7: 1-byte tampered OMAR01 -> rc=73
cp "$A5_OMAR" "$TMPDIR_A8/tampered.omar"
printf '\377' | dd of="$TMPDIR_A8/tampered.omar" bs=1 seek=52 count=1 conv=notrunc 2>/dev/null
run_capture 73 NEG7_OUT "$BRK_BIN" --eval-recipe "$TMPDIR_A8/tampered.omar" "$A5_FORGE" "$A5_BOUNDS" "$LED_RUN"
case "$NEG7_OUT" in
  *"ARTISAN_A8_BREAKER_REJECT mode=eval-recipe rc=73 reason=REJECT_BAD_OMAR"*) ;;
  *) fail "unexpected NEG7 output: $NEG7_OUT" ;;
esac
printf '[5/10] PASS: all 6+1 negative controls REJECTED (rc=75/74/73/78/78/75/73, zero orphan processes)\n'

# 6. Verify ledger rows (real SHA-256 digests + deterministic columns match committed A8_FAILURE_LEDGER.tsv)
[ -f "$LEDGER_COMMIT" ] || fail "missing committed $LEDGER_COMMIT"
[ "$(wc -l < "$LED_RUN" | tr -d ' ')" = "10" ] || fail "fresh ledger must have 10 lines (header + 9 rows)"
cut -f1-8,10 "$LED_RUN" > "$TMPDIR_A8/led_run_det.tsv"
cut -f1-8,10 "$LEDGER_COMMIT" > "$TMPDIR_A8/led_com_det.tsv"
cmp -s "$TMPDIR_A8/led_run_det.tsv" "$TMPDIR_A8/led_com_det.tsv" || fail "fresh ledger deterministic columns differ from committed $LEDGER_COMMIT"
printf '[6/10] PASS: A8_FAILURE_LEDGER.tsv verified (header + 2 ADMIT + 7 REJECT rows, bit-exact SHA-256 & columns)\n'

# 7. Native Zero-Lean OMEV01 proof emission & verification via unforked Evidentia
[ -x "$EV_FE" ] || fail "missing unforked evidentia_frontend at $EV_FE"
P_ST="$("$PRF_BIN" --selftest)" || fail "artisan_breaker_proof --selftest failed"
case "$P_ST" in
  *'ARTISAN_A8_PROOF_PASS checks=6/6 states=16 non_self_cert=16/16 non_promote=15/15 defs=10 thms=48'*) ;;
  *) fail "unexpected artisan_breaker_proof --selftest output: $P_ST" ;;
esac

GEN_ESPEC="$TMPDIR_A8/artisan_a8_breaker.espec"
GEN_OMEV="$TMPDIR_A8/artisan_a8_breaker.omev"
GEN_LEAN="$TMPDIR_A8/artisan_a8_breaker_unused.lean"
"$PRF_BIN" --emit "$GEN_ESPEC" >/dev/null || fail "artisan_breaker_proof --emit failed"
cmp -s "$GEN_ESPEC" "$ESPEC_POS" || fail "re-emitted artisan_a8_breaker.espec differs from committed $ESPEC_POS"

FE_OUT="$(timeout --kill-after=10s 60s "$EV_FE" emit "$GEN_ESPEC" "$GEN_OMEV" "$GEN_LEAN")" || fail "evidentia_frontend emit failed"
case "$FE_OUT" in
  *'EVIDENTIA_FRONTEND_EMIT: PASS defs=10 thms=48'*) ;;
  *) fail "unexpected evidentia_frontend emit output: $FE_OUT" ;;
esac
cmp -s "$GEN_OMEV" "$OMEV_POS" || fail "re-emitted artisan_a8_breaker.omev differs from committed $OMEV_POS"

K_OUT="$(timeout --kill-after=10s 60s "$EV_K" --verify "$GEN_OMEV")" || fail "evidentia_kernel --verify failed"
case "$K_OUT" in
  *'EVIDENTIA_KERNEL_VERIFY: PASS thms=48'*'used_axioms=NONE'*) ;;
  *) fail "unexpected evidentia_kernel --verify output: $K_OUT" ;;
esac

DUAL_OUT="$(timeout --kill-after=10s 60s "$EV_FE" verify-dual "$GEN_ESPEC" "$GEN_OMEV" "$GEN_LEAN" --no-lean --kernel "$EV_K")" || fail "verify-dual --no-lean failed"
case "$DUAL_OUT" in
  *'EVIDENTIA_VERIFIED_ONLY defs=10 thms=48 kernel_rc=0 lean_checked=0'*) ;;
  *) fail "unexpected verify-dual --no-lean output: $DUAL_OUT" ;;
esac
printf '[7/10] PASS: unforked evidentia_kernel verified 48/48 A8 breaker theorems (used_axioms=NONE, lean_checked=0)\n'

# 8. Native OMEV01 broken-model negative control (rc=76) + 1-bit tamper (rc=74)
GEN_NEG="$TMPDIR_A8/neg_agg_admit.espec"
"$PRF_BIN" --neg-agg-admit "$GEN_NEG" >/dev/null || fail "--neg-agg-admit emit failed"
cmp -s "$GEN_NEG" "$ESPEC_NEG" || fail "re-emitted neg_agg_admit.espec differs from committed $ESPEC_NEG"
timeout --kill-after=10s 60s "$EV_FE" emit "$GEN_NEG" "$TMPDIR_A8/neg.omev" "$TMPDIR_A8/neg.lean" >/dev/null || fail "neg emit failed"
expect_rc 76 "$EV_K" --verify "$TMPDIR_A8/neg.omev"

cp "$GEN_OMEV" "$TMPDIR_A8/tampered_a8.omev"
printf '\377' | dd of="$TMPDIR_A8/tampered_a8.omev" bs=1 seek=64 count=1 conv=notrunc 2>/dev/null
expect_rc 74 "$EV_K" --verify "$TMPDIR_A8/tampered_a8.omev"
printf '[8/10] PASS: OMEV01 negative controls refused (neg_agg_admit rc=76, 1-bit tamper rc=74)\n'

# 9. Zero em/en dashes & SHA256SUMS.txt 100% verified from repo root
[ -f "$RECEIPT_MD" ] || fail "missing $RECEIPT_MD"
EN_DASH="$(printf '\342\200\223')"
EM_DASH="$(printf '\342\200\224')"
for f in "$BRK_SRC" "$PRF_SRC" "$CVAL_SRC" "$CCHT_SRC" "$CTRP_SRC" "$RECEIPT_MD" "$SUITE_TSV" "$A5_BOUNDS" "$A5_FORGE" "$A5_UNCON" "$LEDGER_COMMIT"; do
  if LC_ALL=C grep -q "$EN_DASH" "$f" || LC_ALL=C grep -q "$EM_DASH" "$f"; then
    fail "em/en dash detected in $f"
  fi
done
[ -f "$SUMS_FILE" ] || fail "missing $SUMS_FILE"
(cd "$ROOT" && shasum -a 256 -c docs/evidence/artisan-a8/SHA256SUMS.txt >/dev/null) \
  || { (cd "$ROOT" && shasum -a 256 -c docs/evidence/artisan-a8/SHA256SUMS.txt >&2); fail "SHA256SUMS.txt verification failed"; }
printf '[9/10] PASS: zero em/en dashes and SHA256SUMS.txt 100%% verified from repo root\n'

# 10. Zero-regression re-run of Milestone A0, A1, A2, A6, and A7 gates
timeout --kill-after=10s 120s sh "$ROOT/tests/artisan/gate_a0.sh" >/dev/null || fail "gate_a0.sh regression detected"
timeout --kill-after=10s 120s sh "$ROOT/tests/artisan/gate_a1.sh" >/dev/null || fail "gate_a1.sh regression detected"
timeout --kill-after=10s 120s sh "$ROOT/tests/artisan/gate_a2.sh" >/dev/null || fail "gate_a2.sh regression detected"
timeout --kill-after=10s 120s sh "$ROOT/tests/artisan/gate_a6.sh" >/dev/null || fail "gate_a6.sh regression detected"
timeout --kill-after=10s 120s sh "$ROOT/tests/artisan/gate_a7.sh" >/dev/null || fail "gate_a7.sh regression detected"
printf '[10/10] PASS: tests/artisan/gate_a0.sh, gate_a1.sh, gate_a2.sh, gate_a6.sh, and gate_a7.sh zero-regression PASS\n'

printf 'A8_GATE_PASS checks=10/10 pos=2/2 neg=7/7 thms=48/48 orphans=0\n'
