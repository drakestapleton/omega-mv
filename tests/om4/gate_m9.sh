#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# tests/om4/gate_m9.sh -- Deterministic gate for Milestone 9
# (Closed-Loop Self-Improvement Experiment + External Breaker + OM4D02 Shards)
set -eu

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$REPO_ROOT"

OMC="$REPO_ROOT/seed/out/omc"
INSPECTOR="/home/drakestapleton/.local/bin/omega-inspector"
RECEIPT_LINT="/home/drakestapleton/workspace/omega-harness/cli/dist/receipt-lint-cli.js"

PINNED_OMC_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PINNED_LIC_SHA="c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"

TMPDIR_M9="$(mktemp -d /tmp/gate_m9.XXXXXX)"
cleanup() {
  rm -rf "$TMPDIR_M9"
}
trap cleanup EXIT INT TERM

echo "=== M9 Gate 1/8: Pure-OM hygiene, frozen omc & LICENSE ==="
FORBIDDEN="$(find seed/ng/om2 seed/ng/om3 seed/ng/om4 -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' \) 2>/dev/null || true)"
if [ -n "$FORBIDDEN" ]; then
  echo "FAIL: forbidden C/Python files found: $FORBIDDEN" >&2
  exit 1
fi
GOT_OMC_SHA="$(sha256sum "$OMC" | awk '{print $1}')"
if [ "$GOT_OMC_SHA" != "$PINNED_OMC_SHA" ]; then
  echo "FAIL: pinned omc SHA mismatch: got $GOT_OMC_SHA" >&2
  exit 1
fi
GOT_LIC_SHA="$(sha256sum "$REPO_ROOT/LICENSE" | awk '{print $1}')"
if [ "$GOT_LIC_SHA" != "$PINNED_LIC_SHA" ]; then
  echo "FAIL: LICENSE SHA mismatch: got $GOT_LIC_SHA" >&2
  exit 1
fi
echo "PASS [1/8]: pure-OM hygiene, pinned omc & LICENSE verified"

echo "=== M9 Gate 2/8: omega-inspector CLEAN on external_breaker.om & self_improve_loop.om ==="
for src in seed/ng/om4/external_breaker.om seed/ng/om4/self_improve_loop.om; do
  SCAN_OUT="$("$INSPECTOR" scan --strict --json "$src")"
  printf '%s\n' "$SCAN_OUT"
  printf '%s\n' "$SCAN_OUT" | grep -q '"verdict":"CLEAN"'
  printf '%s\n' "$SCAN_OUT" | grep -q '"call_cycles":0'
  printf '%s\n' "$SCAN_OUT" | grep -q '"reg_over":0'
  printf '%s\n' "$SCAN_OUT" | grep -q '"decl_after_fn":0'
  printf '%s\n' "$SCAN_OUT" | grep -q '"unbounded_while":0'
  printf '%s\n' "$SCAN_OUT" | grep -q '"nested_new":0'
done
echo "PASS [2/8]: omega-inspector strict CLEAN on both M9 .om sources"

echo "=== M9 Gate 3/8: Standalone external_breaker.om compile, selftest & negative controls ==="
timeout --kill-after=10s 60s "$OMC" < seed/ng/om4/external_breaker.om > "$TMPDIR_M9/external_breaker"
chmod +x "$TMPDIR_M9/external_breaker"
BRK_SZ="$(stat -c '%s' "$TMPDIR_M9/external_breaker")"
if [ "$BRK_SZ" -ge 65536 ]; then
  echo "FAIL: external_breaker size $BRK_SZ >= 65536" >&2
  exit 1
fi
BRK_OUT="$("$TMPDIR_M9/external_breaker" --selftest)"
printf '%s\n' "$BRK_OUT"
printf '%s\n' "$BRK_OUT" | grep -q 'M9_EXTERNAL_BREAKER_PASS checks=8/8'

set +e
"$TMPDIR_M9/external_breaker" --neg-self-accept >/dev/null
RC_SELF=$?
"$TMPDIR_M9/external_breaker" --eval-attempt0 >/dev/null
RC_ATT0=$?
"$TMPDIR_M9/external_breaker" --eval-cycle1 >/dev/null
RC_C1=$?
"$TMPDIR_M9/external_breaker" --eval-attempt1 >/dev/null
RC_ATT1=$?
"$TMPDIR_M9/external_breaker" --eval-cycle2 >/dev/null
RC_C2=$?
"$TMPDIR_M9/external_breaker" --eval-cycle2-nodep >/dev/null
RC_NODEP=$?
set -e
if [ "$RC_SELF" -ne 76 ] || [ "$RC_ATT0" -ne 73 ] || [ "$RC_C1" -ne 0 ] || [ "$RC_ATT1" -ne 76 ] || [ "$RC_C2" -ne 0 ] || [ "$RC_NODEP" -ne 76 ]; then
  echo "FAIL: external_breaker exit codes mismatch ($RC_SELF/$RC_ATT0/$RC_C1/$RC_ATT1/$RC_C2/$RC_NODEP)" >&2
  exit 1
fi
echo "PASS [3/8]: external_breaker ($BRK_SZ B) selftest + 6/6 authority/breaker controls verified"

echo "=== M9 Gate 4/8: Closed-loop self_improve_loop.om execution (N=20,000, real fork/execprog) ==="
timeout --kill-after=10s 60s "$OMC" < seed/ng/om4/self_improve_loop.om > "$TMPDIR_M9/self_improve_loop"
chmod +x "$TMPDIR_M9/self_improve_loop"
LOOP_SZ="$(stat -c '%s' "$TMPDIR_M9/self_improve_loop")"
if [ "$LOOP_SZ" -ge 65536 ]; then
  echo "FAIL: self_improve_loop size $LOOP_SZ >= 65536" >&2
  exit 1
fi

LOOP_OUT="$(timeout --kill-after=10s 60s "$TMPDIR_M9/self_improve_loop" --run \
  "$TMPDIR_M9/external_breaker" \
  "$TMPDIR_M9/bench.tsv" \
  "$TMPDIR_M9/ledger.tsv" \
  "$TMPDIR_M9/shards.tsv")"
printf '%s\n' "$LOOP_OUT"
printf '%s\n' "$LOOP_OUT" | grep -q 'M9_SELF_IMPROVE_PASS n=20000 rejected=2 admitted=2 parity=BIT_EXACT'

cmp -s "$TMPDIR_M9/ledger.tsv" docs/evidence/om4-m9/M9_FAILURE_LEDGER.tsv
cmp -s "$TMPDIR_M9/shards.tsv" docs/evidence/om4-m9/om3_om4_program_shards.tsv

# Verify live run benchmark parity matches committed benchmark parity and shows monotonic speedup
BASE_FNV="$(awk -F'\t' '$1=="baseline_2stage" {print $9}' "$TMPDIR_M9/bench.tsv")"
C1_FNV="$(awk -F'\t' '$1=="cycle1_only" {print $9}' "$TMPDIR_M9/bench.tsv")"
C2_FNV="$(awk -F'\t' '$1=="cycle1_plus_cycle2" {print $9}' "$TMPDIR_M9/bench.tsv")"
COMMIT_FNV="$(awk -F'\t' '$1=="baseline_2stage" {print $9}' docs/evidence/om4-m9/M9_SELF_IMPROVE_BENCH.tsv)"
if [ "$BASE_FNV" != "$C1_FNV" ] || [ "$BASE_FNV" != "$C2_FNV" ] || [ "$BASE_FNV" != "$COMMIT_FNV" ]; then
  echo "FAIL: benchmark parity FNV mismatch ($BASE_FNV/$C1_FNV/$C2_FNV vs $COMMIT_FNV)" >&2
  exit 1
fi
C2_DEP="$(awk -F'\t' '$1=="cycle1_plus_cycle2" {print $11}' docs/evidence/om4-m9/M9_SELF_IMPROVE_BENCH.tsv)"
C1_CAP="$(awk -F'\t' '$1=="cycle1_only" {print $10}' docs/evidence/om4-m9/M9_SELF_IMPROVE_BENCH.tsv)"
if [ "$C2_DEP" != "$C1_CAP" ] || [ "$C1_CAP" = "0x0000000000000000" ]; then
  echo "FAIL: Cycle 2 does not import Cycle 1 admitted capability digest ($C2_DEP vs $C1_CAP)" >&2
  exit 1
fi
echo "PASS [4/8]: self_improve_loop ($LOOP_SZ B) live N=20,000 bit-exact parity + Cycle 2 builds on Cycle 1"

echo "=== M9 Gate 5/8: Failure ledger & OM4D02 12-column shard integrity ==="
grep -q 'fail_0_obs_drop' docs/evidence/om4-m9/M9_FAILURE_LEDGER.tsv
grep -q 'fail_1_nonexact_fold' docs/evidence/om4-m9/M9_FAILURE_LEDGER.tsv
grep -q 'CONTRADICTED' docs/evidence/om4-m9/om3_om4_program_shards.tsv
grep -q 'REJECTED_ARCHIVE' docs/evidence/om4-m9/om3_om4_program_shards.tsv
BAD_COLS="$(awk -F'\t' 'NF != 12 {print NR ":" NF}' docs/evidence/om4-m9/om3_om4_program_shards.tsv)"
if [ -n "$BAD_COLS" ]; then
  echo "FAIL: om3_om4_program_shards.tsv non-12-column rows: $BAD_COLS" >&2
  exit 1
fi
echo "PASS [5/8]: preserved failure ledger & 12-column OM4D02 shard validated"

echo "=== M9 Gate 6/8: Lean 4 formal proofs (proofs/om3_om4/SelfImproveM9.lean) ==="
timeout --kill-after=10s 120s lean -DwarningAsError=true proofs/om3_om4/SelfImproveM9.lean > "$TMPDIR_M9/lean.out"
if grep -Eq '\bsorry\b|\badmit\b|native_decide' proofs/om3_om4/SelfImproveM9.lean; then
  echo "FAIL: forbidden sorry/admit/native_decide in SelfImproveM9.lean" >&2
  exit 1
fi
NEG_CNT="$(grep -c '^theorem neg_ctrl_' proofs/om3_om4/SelfImproveM9.lean)"
if [ "$NEG_CNT" -lt 5 ]; then
  echo "FAIL: expected >= 5 neg_ctrl_* theorems, got $NEG_CNT" >&2
  exit 1
fi
if grep -Eq 'sorryAx|Lean\.ofReduceBool|Lean\.trustCompiler' "$TMPDIR_M9/lean.out"; then
  echo "FAIL: non-standard axiom detected in SelfImproveM9.lean" >&2
  exit 1
fi
cmp -s "$TMPDIR_M9/lean.out" docs/evidence/om4-m9/lean4_axioms.txt
echo "PASS [6/8]: Lean 4 SelfImproveM9.lean PASS (0 sorry, 0 native_decide, neg_ctrl=$NEG_CNT, axioms match)"

echo "=== M9 Gate 7/8: Receipt linter & zero em/en dashes ==="
node "$RECEIPT_LINT" docs/evidence/om4-m9/M9_RECEIPT.md
EM_EN_HITS="$(LC_ALL=C grep -rnE "$(printf '\342\200\224|\342\200\223')" \
  seed/ng/om4/external_breaker.om \
  seed/ng/om4/self_improve_loop.om \
  proofs/om3_om4/SelfImproveM9.lean \
  tests/om4/gate_m9.sh \
  tests/om3/gate_all_m0_m9.sh \
  docs/evidence/om4-m9/M9_RECEIPT.md \
  docs/evidence/om4-m9/M9_SELF_IMPROVE_BENCH.tsv \
  docs/evidence/om4-m9/M9_FAILURE_LEDGER.tsv \
  docs/evidence/om4-m9/om3_om4_program_shards.tsv \
  docs/evidence/om4-m9/lean4_axioms.txt || true)"
if [ -n "$EM_EN_HITS" ]; then
  echo "FAIL: em/en dashes detected:" >&2
  printf '%s\n' "$EM_EN_HITS" >&2
  exit 1
fi
echo "PASS [7/8]: receipt-lint-cli.js 0 errors and 0 em/en dashes"

echo "=== M9 Gate 8/8: SHA256SUMS integrity ==="
shasum -a 256 -c docs/evidence/om4-m9/SHA256SUMS.txt
echo "PASS [8/8]: docs/evidence/om4-m9/SHA256SUMS.txt OK"
echo "M9_GATE_PASS checks=8/8 parity_fnv64=$BASE_FNV"
