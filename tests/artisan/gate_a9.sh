#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# A9 Part 1 Qualification Gate: Symbolic Blind Autonomous Discovery (Pure Seeded OM-2)
# Verifies:
#   1. Zero forbidden .c/.h/.py/.js files & pinned seed/out/omc + LICENSE SHA-256 intact
#   2. omega-inspector --strict CLEAN on seed/ng/om4/artisan_discover.om and generated winner .om
#   3. Compiles artisan_discover, artisan_breaker, artisan_spec_check, cap_exec via pinned omc + selftest
#   4. Unscripted blind grammar search over 15 depth 1..3 ASTs using ONLY 12-point public_train_a9.tsv
#      (6 real compiled ELFs REJECTED blind rc=75, 3 ADMITTED blind rc=0 72/72, cost 3->2, 3956->3912 B)
#   5. Deterministic parity of A9_SYMBOLIC_LEDGER.tsv, A9_DISCOVERY_SUMMARY.tsv, winner .om/.espec/.omev/.om4c/.omar
#   6. Independent zero-Lean evidentia_kernel + verify-dual --no-lean (17/17 thms, used_axioms=NONE, lean_checked=0)
#      and artisan_spec_check --verify-omar (op=13 SYNTHESIZE, 128B)
#   7. Fail-closed negative controls: unsatisfiable train TSV (rc=75, no .omar), corrupt/missing train (rc=11),
#      tampered winner .omar (rc=73), 1-bit tampered winner .omev (rc=74)
#   8. Zero em/en dashes & SHA256SUMS.txt 100% verified from repo root
#   9. Zero-regression re-run of tests/artisan/gate_a8.sh (which also checks A0/A1/A2/A6/A7)
# Pure POSIX sh (zero Python, zero C, zero Node, zero Lean).
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
OMC="$ROOT/seed/out/omc"
PINNED_OMC_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PINNED_LICENSE_SHA="c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"

INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
EV_DIR="${EVIDENTIA_DIR:-$HOME/workspace/omega-evidentia}"
EV_FE="$EV_DIR/build/evidentia_frontend"
EV_K="$EV_DIR/build/evidentia_kernel"

DISC_SRC="$ROOT/seed/ng/om4/artisan_discover.om"
BRK_SRC="$ROOT/seed/ng/om4/artisan_breaker.om"
SPEC_SRC="$ROOT/seed/ng/om4/artisan_spec_check.om"
CAPX_SRC="$ROOT/seed/ng/om4/cap_exec.om"

SUITE_A8="$ROOT/docs/evidence/artisan-a8/sealed_suite_a8.tsv"
EV_A9="$ROOT/docs/evidence/artisan-a9"
TRAIN_TSV="$EV_A9/public_train_a9.tsv"
LEDGER_COM="$EV_A9/A9_SYMBOLIC_LEDGER.tsv"
SUMMARY_COM="$EV_A9/A9_DISCOVERY_SUMMARY.tsv"
WIN_OM_COM="$EV_A9/discovered_symbolic.om"
WIN_ESP_COM="$EV_A9/discovered_symbolic.espec"
WIN_OMEV_COM="$EV_A9/discovered_symbolic.omev"
WIN_OM4C_COM="$EV_A9/discovered_symbolic.om4c"
WIN_OMAR_COM="$EV_A9/discovered_symbolic.omar"
RECEIPT_MD="$EV_A9/A9_RECEIPT.md"
SUMS_FILE="$EV_A9/SHA256SUMS.txt"

TMPD="$(mktemp -d "${TMPDIR:-/tmp}/omega_a9_gate.XXXXXX")"
trap 'rm -rf "$TMPD"' EXIT INT TERM

fail() {
  printf 'A9_GATE_FAIL: %s\n' "$1" >&2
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

check_inspector() {
  src="$1"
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
}

# 1. Zero forbidden files & pinned omc/LICENSE SHA-256 intact
FORBIDDEN="$(find "$ROOT/seed/ng/om2" "$ROOT/seed/ng/om4" "$ROOT/tests/artisan" -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' -o -name '*.js' \) 2>/dev/null || true)"
[ -z "$FORBIDDEN" ] || fail "forbidden C/Python/JS files found: $FORBIDDEN"
ACTUAL_OMC_SHA="$(shasum -a 256 "$OMC" | awk '{print $1}')"
[ "$ACTUAL_OMC_SHA" = "$PINNED_OMC_SHA" ] || fail "seed/out/omc SHA-256 mismatch"
ACTUAL_LIC_SHA="$(shasum -a 256 "$ROOT/LICENSE" | awk '{print $1}')"
[ "$ACTUAL_LIC_SHA" = "$PINNED_LICENSE_SHA" ] || fail "LICENSE SHA-256 mismatch"
printf '[1/9] PASS: zero forbidden C/Py/JS files and pinned omc/LICENSE intact\n'

# 2. omega-inspector strict scan CLEAN on artisan_discover.om (+ blindness source check)
[ -x "$INSPECTOR" ] || fail "omega-inspector missing at $INSPECTOR"
check_inspector "$DISC_SRC"
if grep -q 'fopen g_p2' "$DISC_SRC"; then
  fail "artisan_discover.om must never open sealed_suite_a8.tsv (g_p2)"
fi
printf '[2/9] PASS: omega-inspector --strict CLEAN on artisan_discover.om (0 hazards, zero sealed-suite open)\n'

# 3. Compile tools via pinned seed/out/omc and run selftest
DISC_BIN="$TMPD/artisan_discover"
BRK_BIN="$TMPD/artisan_breaker"
SPEC_BIN="$TMPD/artisan_spec_check"
CAPX_BIN="$TMPD/cap_exec"

timeout --kill-after=10s 60s "$OMC" < "$DISC_SRC" > "$DISC_BIN" || fail "omc failed on $DISC_SRC"
timeout --kill-after=10s 60s "$OMC" < "$BRK_SRC" > "$BRK_BIN" || fail "omc failed on $BRK_SRC"
timeout --kill-after=10s 60s "$OMC" < "$SPEC_SRC" > "$SPEC_BIN" || fail "omc failed on $SPEC_SRC"
timeout --kill-after=10s 60s "$OMC" < "$CAPX_SRC" > "$CAPX_BIN" || fail "omc failed on $CAPX_SRC"
chmod +x "$DISC_BIN" "$BRK_BIN" "$SPEC_BIN" "$CAPX_BIN"

ST_OUT="$(timeout --kill-after=10s 60s "$DISC_BIN" --selftest)" || fail "artisan_discover --selftest failed"
case "$ST_OUT" in
  'ARTISAN_A9_DISCOVER_SELFTEST_PASS grammar=15 train_pts=12 pruned=6 shortlisted=9 omar01=128B') ;;
  *) fail "unexpected --selftest output: $ST_OUT" ;;
esac
printf '[3/9] PASS: compiled artisan_discover + A8 tools via pinned omc (%s)\n' "$ST_OUT"

# 4. Run full unscripted blind discovery loop against A8 artisan_breaker
[ -x "$EV_FE" ] || fail "missing evidentia_frontend at $EV_FE"
[ -x "$EV_K" ] || fail "missing evidentia_kernel at $EV_K"
[ -f "$TRAIN_TSV" ] || fail "missing $TRAIN_TSV"
[ "$(wc -l < "$TRAIN_TSV" | tr -d ' ')" = "13" ] || fail "public_train_a9.tsv must have 13 lines (header + 12 points)"
[ -f "$SUITE_A8" ] || fail "missing $SUITE_A8"

WORK_RUN="$TMPD/work"
LED_RUN="$TMPD/A9_SYMBOLIC_LEDGER.tsv"
SUM_RUN="$TMPD/A9_DISCOVERY_SUMMARY.tsv"
OMAR_RUN="$TMPD/discovered_symbolic.omar"
mkdir -p "$WORK_RUN"

DISC_OUT="$(OMC_BIN="$OMC" EV_FE_BIN="$EV_FE" EV_K_BIN="$EV_K" CAP_EXEC_BIN="$CAPX_BIN" BREAKER_BIN="$BRK_BIN" \
  timeout --kill-after=10s 60s "$DISC_BIN" --discover \
  "$TRAIN_TSV" "$WORK_RUN" "$SUITE_A8" "$LED_RUN" "$SUM_RUN" "$OMAR_RUN")" || fail "artisan_discover --discover failed"
case "$DISC_OUT" in
  'ARTISAN_A9_DISCOVER_PASS explored=15 shortlisted=9 rejected_blind=6 admitted_blind=3 winner_id=4 win_cost=2 base_cost=3 win_elf_bytes=3912 base_elf_bytes=3956 omar_fnv64=0x'*) ;;
  *) fail "unexpected --discover output: $DISC_OUT" ;;
esac

REJ_ROWS="$(awk -F'\t' 'NR>1 && $2=="REJECT" && $3==75 && $4=="REJECT_SEALED_CASE_FAIL" {c++} END{print c+0}' "$LED_RUN")"
ADM_ROWS="$(awk -F'\t' 'NR>1 && $2=="ADMIT" && $3==0 && $7==72 && $8==72 {c++} END{print c+0}' "$LED_RUN")"
[ "$REJ_ROWS" -ge 2 ] || fail "expected >=2 blind REJECT rows, got $REJ_ROWS"
[ "$ADM_ROWS" -ge 1 ] || fail "expected >=1 blind ADMIT 72/72 rows, got $ADM_ROWS"
check_inspector "$WORK_RUN/cand_4.om"
printf '[4/9] PASS: blind discovery verified (explored=15, shortlisted=9, rejected_blind=%s, admitted_blind=%s, cost 3->2, elf 3956->3912 B)\n' "$REJ_ROWS" "$ADM_ROWS"

# 5. Deterministic parity against committed evidence artifacts
cut -f1-8,10 "$LED_RUN" > "$TMPD/led_run_det.tsv"
cut -f1-8,10 "$LEDGER_COM" > "$TMPD/led_com_det.tsv"
cmp -s "$TMPD/led_run_det.tsv" "$TMPD/led_com_det.tsv" || fail "A9_SYMBOLIC_LEDGER.tsv deterministic columns mismatch"

cut -f1-10,12 "$SUM_RUN" > "$TMPD/sum_run_det.tsv"
cut -f1-10,12 "$SUMMARY_COM" > "$TMPD/sum_com_det.tsv"
cmp -s "$TMPD/sum_run_det.tsv" "$TMPD/sum_com_det.tsv" || fail "A9_DISCOVERY_SUMMARY.tsv deterministic columns mismatch"

cmp -s "$WORK_RUN/cand_4.om" "$WIN_OM_COM" || fail "generated winner .om differs from committed $WIN_OM_COM"
cmp -s "$WORK_RUN/cand_4.espec" "$WIN_ESP_COM" || fail "generated winner .espec differs from committed $WIN_ESP_COM"
cmp -s "$WORK_RUN/cand_4.omev" "$WIN_OMEV_COM" || fail "generated winner .omev differs from committed $WIN_OMEV_COM"
cmp -s "$WORK_RUN/cand_4.om4c" "$WIN_OM4C_COM" || fail "generated winner .om4c differs from committed $WIN_OM4C_COM"
cmp -s "$OMAR_RUN" "$WIN_OMAR_COM" || fail "generated winner .omar differs from committed $WIN_OMAR_COM"
printf '[5/9] PASS: bit-exact deterministic parity across ledger, summary, winner .om/.espec/.omev/.om4c/.omar\n'

# 6. Independent zero-Lean Evidentia & OMAR01 verification of winner artifacts
OMAR_VER="$("$SPEC_BIN" --verify-omar "$OMAR_RUN")" || fail "artisan_spec_check rejected winner .omar"
case "$OMAR_VER" in
  'OMAR01_VERIFY_OK bytes=128 op=13 obs=255 wit=63 ret=15') ;;
  *) fail "unexpected OMAR01 verify output: $OMAR_VER" ;;
esac

K_OUT="$(timeout --kill-after=10s 60s "$EV_K" --verify "$WORK_RUN/cand_4.omev")" || fail "evidentia_kernel failed on winner .omev"
case "$K_OUT" in
  *'EVIDENTIA_KERNEL_VERIFY: PASS thms=17'*'used_axioms=NONE'*) ;;
  *) fail "unexpected evidentia_kernel output: $K_OUT" ;;
esac

DUAL_OUT="$(timeout --kill-after=10s 60s "$EV_FE" verify-dual "$WORK_RUN/cand_4.espec" "$WORK_RUN/cand_4.omev" "$WORK_RUN/cand_4_unused.lean" --no-lean --kernel "$EV_K")" || fail "verify-dual --no-lean failed"
case "$DUAL_OUT" in
  *'EVIDENTIA_VERIFIED_ONLY defs=6 thms=17 kernel_rc=0 lean_checked=0'*) ;;
  *) fail "unexpected verify-dual output: $DUAL_OUT" ;;
esac
printf '[6/9] PASS: independent winner OMAR01 (op=13 128B) + zero-Lean OMEV01 (17/17 thms, used_axioms=NONE, lean_checked=0)\n'

# 7. Fail-closed negative controls
cat > "$TMPD/unsat_train.tsv" <<EOF
sample_id	x0	x1	y0	y1
u0	-2	-2	99	99
u1	-2	0	99	99
u2	0	-2	99	99
u3	0	0	99	99
u4	-2	2	99	99
u5	0	4	99	99
u6	2	-2	99	99
u7	4	0	99	99
u8	6	-2	99	99
u9	2	2	99	99
u10	2	4	99	99
u11	4	4	99	99
EOF
mkdir -p "$TMPD/work_unsat"
expect_rc 75 env OMC_BIN="$OMC" EV_FE_BIN="$EV_FE" EV_K_BIN="$EV_K" CAP_EXEC_BIN="$CAPX_BIN" BREAKER_BIN="$BRK_BIN" \
  "$DISC_BIN" --discover "$TMPD/unsat_train.tsv" "$TMPD/work_unsat" "$SUITE_A8" "$TMPD/unsat_led.tsv" "$TMPD/unsat_sum.tsv" "$TMPD/unsat_win.omar"
[ ! -f "$TMPD/unsat_win.omar" ] || fail "unsatisfiable train run must not emit winner .omar"

expect_rc 11 env OMC_BIN="$OMC" EV_FE_BIN="$EV_FE" EV_K_BIN="$EV_K" CAP_EXEC_BIN="$CAPX_BIN" BREAKER_BIN="$BRK_BIN" \
  "$DISC_BIN" --discover "$TMPD/does_not_exist.tsv" "$TMPD/work_unsat" "$SUITE_A8" "$TMPD/miss_led.tsv" "$TMPD/miss_sum.tsv" "$TMPD/miss_win.omar"

cp "$OMAR_RUN" "$TMPD/tamper_win.omar"
printf '\377' | dd of="$TMPD/tamper_win.omar" bs=1 seek=52 count=1 conv=notrunc 2>/dev/null
expect_rc 73 "$SPEC_BIN" --verify-omar "$TMPD/tamper_win.omar"

cp "$WORK_RUN/cand_4.omev" "$TMPD/tamper_win.omev"
printf '\377' | dd of="$TMPD/tamper_win.omev" bs=1 seek=64 count=1 conv=notrunc 2>/dev/null
expect_rc 74 "$EV_K" --verify "$TMPD/tamper_win.omev"
printf '[7/9] PASS: all 4 negative controls refused (unsat rc=75, missing rc=11, tampered .omar rc=73, tampered .omev rc=74)\n'

# 8. Zero em/en dashes & SHA256SUMS.txt 100% verified from repo root
[ -f "$RECEIPT_MD" ] || fail "missing $RECEIPT_MD"
EN_DASH="$(printf '\342\200\223')"
EM_DASH="$(printf '\342\200\224')"
for f in "$DISC_SRC" "$RECEIPT_MD" "$TRAIN_TSV" "$LEDGER_COM" "$SUMMARY_COM" "$WIN_OM_COM" "$WIN_ESP_COM"; do
  if LC_ALL=C grep -q "$EN_DASH" "$f" || LC_ALL=C grep -q "$EM_DASH" "$f"; then
    fail "em/en dash detected in $f"
  fi
done
[ -f "$SUMS_FILE" ] || fail "missing $SUMS_FILE"
(cd "$ROOT" && shasum -a 256 -c docs/evidence/artisan-a9/SHA256SUMS.txt >/dev/null) \
  || { (cd "$ROOT" && shasum -a 256 -c docs/evidence/artisan-a9/SHA256SUMS.txt >&2); fail "SHA256SUMS.txt verification failed"; }
printf '[8/9] PASS: zero em/en dashes and SHA256SUMS.txt 100%% verified from repo root\n'

# 9. Zero-regression re-run of gate_a8.sh (which itself re-runs A0/A1/A2/A6/A7)
timeout --kill-after=10s 120s sh "$ROOT/tests/artisan/gate_a8.sh" >/dev/null || fail "gate_a8.sh regression detected"
printf '[9/9] PASS: tests/artisan/gate_a8.sh (+ A0/A1/A2/A6/A7) zero-regression PASS\n'

printf 'A9_PART1_GATE_PASS checks=9/9 explored=15 shortlisted=9 rejected_blind=6 admitted_blind=3 win_cost=2 base_cost=3 thms=17/17\n'
