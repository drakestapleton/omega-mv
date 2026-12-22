#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# A0 Qualification Gate: Omega Artisan Operation Inventory & Contracts (OMAR01)
# Pure POSIX sh (zero Python, zero C, zero Node, zero Lean). Fail-closed across all A0 invariants.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
OMC="$ROOT/seed/out/omc"
PINNED_OMC_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PINNED_LICENSE_SHA="c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"

INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
EV_DIR="${EVIDENTIA_DIR:-$HOME/workspace/omega-evidentia}"
EV_FE="$EV_DIR/build/evidentia_frontend"
EV_K="$EV_DIR/build/evidentia_kernel"

SPEC_MD="$ROOT/spec/omega-artisan-a0.md"
OPS_TSV="$ROOT/spec/artisan-ops.tsv"
CHK_SRC="$ROOT/seed/ng/om4/artisan_spec_check.om"
ESPEC_POS="$ROOT/docs/evidence/artisan-a0/artisan_a0_contracts.espec"
OMEV_POS="$ROOT/docs/evidence/artisan-a0/artisan_a0_contracts.omev"
ESPEC_NEG1="$ROOT/docs/evidence/artisan-a0/neg_broken_arity.espec"
ESPEC_NEG2="$ROOT/docs/evidence/artisan-a0/neg_broken_agg_to_indiv.espec"
RECEIPT_MD="$ROOT/docs/evidence/artisan-a0/A0_RECEIPT.md"
SUMS_FILE="$ROOT/docs/evidence/artisan-a0/SHA256SUMS.txt"

TMPDIR_A0="$(mktemp -d "${TMPDIR:-/tmp}/omega_a0_gate.XXXXXX")"
trap 'rm -rf "$TMPDIR_A0"' EXIT INT TERM

fail() {
  printf 'A0_GATE_FAIL: %s\n' "$1" >&2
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

# 1. Zero forbidden .c/.h/.py in seed/ng/om4/ and tests/artisan/ & pinned omc/LICENSE intact
FORBIDDEN="$(find "$ROOT/seed/ng/om4" "$ROOT/tests/artisan" -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' -o -name '*.js' \) 2>/dev/null || true)"
[ -z "$FORBIDDEN" ] || fail "forbidden C/Python/JS files found: $FORBIDDEN"
ACTUAL_OMC_SHA="$(shasum -a 256 "$OMC" | awk '{print $1}')"
[ "$ACTUAL_OMC_SHA" = "$PINNED_OMC_SHA" ] || fail "seed/out/omc SHA-256 mismatch"
ACTUAL_LIC_SHA="$(shasum -a 256 "$ROOT/LICENSE" | awk '{print $1}')"
[ "$ACTUAL_LIC_SHA" = "$PINNED_LICENSE_SHA" ] || fail "LICENSE SHA-256 mismatch"
printf '[1/8] PASS: zero forbidden C/Py/JS files and pinned omc/LICENSE intact\n'

# 2. omega-inspector strict scan CLEAN on artisan_spec_check.om
[ -x "$INSPECTOR" ] || fail "omega-inspector missing at $INSPECTOR"
SCAN_JSON="$("$INSPECTOR" scan --strict --json "$CHK_SRC")" || fail "omega-inspector failed on $CHK_SRC"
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
    *) fail "omega-inspector check failed ($pat): $SCAN_JSON" ;;
  esac
done
printf '[2/8] PASS: omega-inspector --strict CLEAN (0 hazards, 0 eager_bounds, 0 reg_over, 0 spills)\n'

# 3. Compile artisan_spec_check.om with pinned omc (timeout 60s) & run positive checks
CHK_BIN="$TMPDIR_A0/artisan_spec_check"
timeout --kill-after=10s 60s "$OMC" < "$CHK_SRC" > "$CHK_BIN" || fail "omc failed on $CHK_SRC"
chmod +x "$CHK_BIN"

ST_OUT="$("$CHK_BIN" --selftest)" || fail "artisan_spec_check --selftest failed"
case "$ST_OUT" in
  *'ARTISAN_A0_SELFTEST_PASS checks=6/6 ops=13 omar01=128B neg_rc=71/72/73/74'*) ;;
  *) fail "unexpected selftest output: $ST_OUT" ;;
esac

TSV_OUT="$("$CHK_BIN" --check-tsv "$OPS_TSV")" || fail "artisan_spec_check --check-tsv failed"
case "$TSV_OUT" in
  *'ARTISAN_TSV_VALID ops=13 opmask=0x3ffe obs_floor=177 wit_floor=47 indiv=STRICT'*) ;;
  *) fail "unexpected check-tsv output: $TSV_OUT" ;;
esac
printf '[3/8] PASS: artisan_spec_check compiled & validated all 13 operations in spec/artisan-ops.tsv\n'

# 4. Emit all 13 OMAR01 128-byte capsules twice and verify deterministic bit-exact round-trip
CAP_DIR1="$TMPDIR_A0/caps1"
CAP_DIR2="$TMPDIR_A0/caps2"
mkdir -p "$CAP_DIR1" "$CAP_DIR2"
EMIT1="$("$CHK_BIN" --emit-all "$OPS_TSV" "$CAP_DIR1")" || fail "emit-all pass 1 failed"
EMIT2="$("$CHK_BIN" --emit-all "$OPS_TSV" "$CAP_DIR2")" || fail "emit-all pass 2 failed"
[ "$EMIT1" = "$EMIT2" ] || fail "non-deterministic emit-all output: $EMIT1 vs $EMIT2"
case "$EMIT1" in
  *'OMAR01_EMIT_ALL_PASS count=13 bytes_each=128 chain_fnv64=0x'*) ;;
  *) fail "unexpected emit-all output: $EMIT1" ;;
esac

for n in 01 02 03 04 05 06 07 08 09 10 11 12 13; do
  f1="$CAP_DIR1/op_${n}.omar"
  f2="$CAP_DIR2/op_${n}.omar"
  [ -f "$f1" ] || fail "missing capsule $f1"
  sz="$(wc -c < "$f1" | tr -d ' ')"
  [ "$sz" = "128" ] || fail "capsule $f1 size $sz != 128"
  cmp -s "$f1" "$f2" || fail "capsule op_${n}.omar non-deterministic across runs"
  vout="$("$CHK_BIN" --verify-omar "$f1")" || fail "verify-omar failed on $f1"
  case "$vout" in
    *'OMAR01_VERIFY_OK bytes=128 op='*) ;;
    *) fail "unexpected verify-omar output on $f1: $vout" ;;
  esac
done
printf '[4/8] PASS: 13/13 OMAR01 128-byte capsules emitted, verified, and bit-exact deterministic\n'

# 5. Built-in CLI negative controls + external mutated TSV & tampered/truncated OMAR01 controls
expect_rc 71 "$CHK_BIN" --neg-unknown-op
expect_rc 72 "$CHK_BIN" --neg-zero-preserve
expect_rc 73 "$CHK_BIN" --neg-tamper-omar
expect_rc 74 "$CHK_BIN" --neg-bad-tsv

# External mutated TSV: unknown opcode 0 (rc=71) and opcode 14 (rc=71)
sed 's/^1	WEAVE/0	WEAVE/' "$OPS_TSV" > "$TMPDIR_A0/bad_op0.tsv"
expect_rc 71 "$CHK_BIN" --check-tsv "$TMPDIR_A0/bad_op0.tsv"
sed 's/^13	SYNTHESIZE/14	SYNTHESIZE/' "$OPS_TSV" > "$TMPDIR_A0/bad_op14.tsv"
expect_rc 71 "$CHK_BIN" --check-tsv "$TMPDIR_A0/bad_op14.tsv"

# External mutated TSV: zero obs_mask_req (rc=72) and aggregate-only retention_mode=1 (rc=72)
awk -F '\t' 'BEGIN{OFS="\t"} NR==2{$7=0} {print}' "$OPS_TSV" > "$TMPDIR_A0/bad_obs0.tsv"
expect_rc 72 "$CHK_BIN" --check-tsv "$TMPDIR_A0/bad_obs0.tsv"
awk -F '\t' 'BEGIN{OFS="\t"} NR==2{$9=1} {print}' "$OPS_TSV" > "$TMPDIR_A0/bad_agg_only.tsv"
expect_rc 72 "$CHK_BIN" --check-tsv "$TMPDIR_A0/bad_agg_only.tsv"

# External mutated TSV: duplicate opcode (rc=74) and invalid arity min > max (rc=74)
sed 's/^2	BRAID/1	BRAID/' "$OPS_TSV" > "$TMPDIR_A0/bad_dup_op.tsv"
expect_rc 74 "$CHK_BIN" --check-tsv "$TMPDIR_A0/bad_dup_op.tsv"
awk -F '\t' 'BEGIN{OFS="\t"} NR==2{$3=6; $4=2} {print}' "$OPS_TSV" > "$TMPDIR_A0/bad_arity.tsv"
expect_rc 74 "$CHK_BIN" --check-tsv "$TMPDIR_A0/bad_arity.tsv"

# External tampered 1-byte OMAR01 (rc=73) and truncated 64-byte OMAR01 (rc=73)
cp "$CAP_DIR1/op_01.omar" "$TMPDIR_A0/op_01_tampered.omar"
printf '\377' | dd of="$TMPDIR_A0/op_01_tampered.omar" bs=1 seek=52 count=1 conv=notrunc 2>/dev/null
expect_rc 73 "$CHK_BIN" --verify-omar "$TMPDIR_A0/op_01_tampered.omar"
dd if="$CAP_DIR1/op_01.omar" of="$TMPDIR_A0/op_01_trunc.omar" bs=1 count=64 2>/dev/null
expect_rc 73 "$CHK_BIN" --verify-omar "$TMPDIR_A0/op_01_trunc.omar"
printf '[5/8] PASS: 12/12 negative controls refused (71 unknown op, 72 zero/agg-only preserve, 73 tamper/trunc, 74 dup/bad arity)\n'

# 6. Native Zero-Lean OMEV01 proof slab emission & verification via unforked Evidentia
[ -x "$EV_FE" ] || fail "missing unforked evidentia_frontend at $EV_FE"
[ -x "$EV_K" ] || fail "missing unforked evidentia_kernel at $EV_K"
GEN_OMEV="$TMPDIR_A0/artisan_a0_contracts.omev"
GEN_LEAN="$TMPDIR_A0/artisan_a0_contracts_unused.lean"
FE_OUT="$(timeout --kill-after=10s 60s "$EV_FE" emit "$ESPEC_POS" "$GEN_OMEV" "$GEN_LEAN")" || fail "evidentia_frontend emit failed"
case "$FE_OUT" in
  *'EVIDENTIA_FRONTEND_EMIT: PASS defs=3 thms=16'*) ;;
  *) fail "unexpected evidentia_frontend output: $FE_OUT" ;;
esac
cmp -s "$GEN_OMEV" "$OMEV_POS" || fail "re-emitted .omev differs from committed $OMEV_POS"

K_OUT="$(timeout --kill-after=10s 60s "$EV_K" --verify "$GEN_OMEV")" || fail "evidentia_kernel --verify failed"
case "$K_OUT" in
  *'EVIDENTIA_KERNEL_VERIFY: PASS thms=16'*'used_axioms=NONE'*) ;;
  *) fail "unexpected evidentia_kernel output: $K_OUT" ;;
esac

DUAL_OUT="$(timeout --kill-after=10s 60s "$EV_FE" verify-dual "$ESPEC_POS" "$GEN_OMEV" "$GEN_LEAN" --no-lean --kernel "$EV_K")" || fail "verify-dual --no-lean failed"
case "$DUAL_OUT" in
  *'EVIDENTIA_VERIFIED_ONLY defs=3 thms=16 kernel_rc=0 lean_checked=0'*) ;;
  *) fail "unexpected verify-dual --no-lean output: $DUAL_OUT" ;;
esac
printf '[6/8] PASS: unforked evidentia_kernel verified 16/16 A0 contract theorems (used_axioms=NONE, lean_checked=0)\n'

# 7. Native OMEV01 broken-model negative controls (rc=76) + 1-bit slab tamper (rc=74)
timeout --kill-after=10s 60s "$EV_FE" emit "$ESPEC_NEG1" "$TMPDIR_A0/neg1.omev" "$TMPDIR_A0/neg1.lean" >/dev/null || fail "neg1 emit failed"
expect_rc 76 "$EV_K" --verify "$TMPDIR_A0/neg1.omev"
timeout --kill-after=10s 60s "$EV_FE" emit "$ESPEC_NEG2" "$TMPDIR_A0/neg2.omev" "$TMPDIR_A0/neg2.lean" >/dev/null || fail "neg2 emit failed"
expect_rc 76 "$EV_K" --verify "$TMPDIR_A0/neg2.omev"
cp "$GEN_OMEV" "$TMPDIR_A0/tampered.omev"
printf '\377' | dd of="$TMPDIR_A0/tampered.omev" bs=1 seek=64 count=1 conv=notrunc 2>/dev/null
expect_rc 74 "$EV_K" --verify "$TMPDIR_A0/tampered.omev"
printf '[7/8] PASS: 3/3 OMEV01 negative controls refused (broken arity rc=76, agg-to-indiv rc=76, 1-bit tamper rc=74)\n'

# 8. Zero em/en dashes in spec & receipt + SHA256SUMS.txt 100% verified from repo root
EN_DASH="$(printf '\342\200\223')"
EM_DASH="$(printf '\342\200\224')"
for f in "$SPEC_MD" "$RECEIPT_MD"; do
  [ -f "$f" ] || fail "missing markdown file $f"
  if LC_ALL=C grep -q "$EN_DASH" "$f" || LC_ALL=C grep -q "$EM_DASH" "$f"; then
    fail "em/en dash detected in $f"
  fi
done
[ -f "$SUMS_FILE" ] || fail "missing $SUMS_FILE"
(cd "$ROOT" && shasum -a 256 -c docs/evidence/artisan-a0/SHA256SUMS.txt >/dev/null) \
  || { (cd "$ROOT" && shasum -a 256 -c docs/evidence/artisan-a0/SHA256SUMS.txt >&2); fail "SHA256SUMS.txt verification failed"; }
printf '[8/8] PASS: zero em/en dashes and SHA256SUMS.txt 100%% verified from repo root\n'

printf 'A0_GATE_PASS checks=8/8\n'
