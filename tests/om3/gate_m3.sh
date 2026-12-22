#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# M3 Qualification Gate: OM-3 Observation-Directed Compiler, 12-Stage Mobius/Zeta Bounds & OM3C01
# Pure POSIX sh (zero C, zero Python). Fail-closed across all M3 invariants.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
OMC="$ROOT/seed/out/omc"
PINNED_OMC_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PINNED_LICENSE_SHA="c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"

INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
RECEIPT_LINT="${OMEGA_RECEIPT_LINT:-$HOME/workspace/omega-harness/cli/dist/receipt-lint-cli.js}"
LEAN_BIN="${LEAN_BIN:-$(command -v lean 2>/dev/null || echo "$HOME/.elan/bin/lean")}"

OBS_SRC="$ROOT/seed/ng/om3/obs_mask.om"
BND_SRC="$ROOT/seed/ng/om3/bounds.om"
OM3C_SRC="$ROOT/seed/ng/om3/om3c.om"
SPEC_MD="$ROOT/spec/omegese-om3.md"
LEAN_SRC="$ROOT/proofs/om3_om4/MobiusZetaBounds.lean"
BENCH_TSV="$ROOT/docs/evidence/om3-m3/M3_BENCHMARK.tsv"
RECEIPT_MD="$ROOT/docs/evidence/om3-m3/M3_RECEIPT.md"
SUMS_FILE="$ROOT/docs/evidence/om3-m3/SHA256SUMS.txt"

TMPDIR_M3="$(mktemp -d "${TMPDIR:-/tmp}/omega_m3_gate.XXXXXX")"
trap 'rm -rf "$TMPDIR_M3"' EXIT INT TERM

fail() {
  printf 'M3_GATE_FAIL: %s\n' "$1" >&2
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
printf '[1/9] PASS: zero forbidden C/Py and pinned omc/LICENSE SHA-256 intact\n'

# 2. omega-inspector strict scan CLEAN on obs_mask.om, bounds.om, om3c.om
[ -x "$INSPECTOR" ] || fail "omega-inspector missing at $INSPECTOR"
for src in "$OBS_SRC" "$BND_SRC" "$OM3C_SRC"; do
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
printf '[2/9] PASS: omega-inspector CLEAN on obs_mask.om, bounds.om, and om3c.om\n'

# 3. Compile & verify obs_mask.om (selftest + --neg-unsafe-elim rc=76)
OBS_BIN="$TMPDIR_M3/obs_mask"
"$OMC" < "$OBS_SRC" > "$OBS_BIN" || fail "omc failed on $OBS_SRC"
chmod +x "$OBS_BIN"
OBS_OUT="$("$OBS_BIN" --selftest)" || fail "obs_mask --selftest failed"
case "$OBS_OUT" in
  *'OM3_OBS_MASK_PASS checks=4/4'*) ;;
  *) fail "unexpected obs_mask output: $OBS_OUT" ;;
esac
expect_rc 76 "$OBS_BIN" --neg-unsafe-elim
printf '[3/9] PASS: obs_mask.om selftest (4/4) & backward sign-prop refusal (rc=76)\n'

# 4. Compile & verify bounds.om (365/365/729 unit cert + 730/728 double-unit trap rc=75)
BND_BIN="$TMPDIR_M3/bounds"
"$OMC" < "$BND_SRC" > "$BND_BIN" || fail "omc failed on $BND_SRC"
chmod +x "$BND_BIN"
BND_OUT="$("$BND_BIN" --selftest)" || fail "bounds --selftest failed"
case "$BND_OUT" in
  *'unit_max_p=365 unit_max_n=365 unit_max_ralg=729 double_p=730 double_n=728'*) ;;
  *) fail "unexpected bounds output: $BND_OUT" ;;
esac
expect_rc 75 "$BND_BIN" --neg-double-unit
printf '[4/9] PASS: bounds.om unit cert (365/365/729) & double-unit overflow trap (730/728, rc=75)\n'

# 5. Compile & verify om3c.om + standalone emitted orig/elim binaries + OM3C01 tamper + observer/domain blocks
OM3C_BIN="$TMPDIR_M3/om3c"
"$OMC" < "$OM3C_SRC" > "$OM3C_BIN" || fail "omc failed on $OM3C_SRC"
chmod +x "$OM3C_BIN"
C_OUT="$("$OM3C_BIN" --selftest)" || fail "om3c --selftest failed"
case "$C_OUT" in
  *'OM3C_SELFTEST_PASS checks=6/6'*) ;;
  *) fail "unexpected om3c output: $C_OUT" ;;
esac
"$OM3C_BIN" --emit-orig "$TMPDIR_M3/orig.om" >/dev/null || fail "om3c --emit-orig failed"
"$OM3C_BIN" --compile-net-unit "$TMPDIR_M3/elim.om" "$TMPDIR_M3/elim.om3c" >/dev/null || fail "om3c --compile-net-unit failed"
VER_C="$("$OM3C_BIN" --verify-cert "$TMPDIR_M3/elim.om3c")" || fail "om3c --verify-cert failed"
case "$VER_C" in
  *'OM3C01_VERIFY_OK rewrite_id=1 bound_p=365 bound_ralg=729'*) ;;
  *) fail "unexpected cert verify output: $VER_C" ;;
esac
cp "$TMPDIR_M3/elim.om3c" "$TMPDIR_M3/elim_bad.om3c"
printf '\377' | dd of="$TMPDIR_M3/elim_bad.om3c" bs=1 seek=20 count=1 conv=notrunc 2>/dev/null
expect_rc 61 "$OM3C_BIN" --verify-cert "$TMPDIR_M3/elim_bad.om3c"
expect_rc 76 "$OM3C_BIN" --neg-obs-block
expect_rc 75 "$OM3C_BIN" --neg-domain-ovf

# Compile BOTH emitted Pure-OM-2 programs with pinned omc & test runtime parity + double-unit trap
"$OMC" < "$TMPDIR_M3/orig.om" > "$TMPDIR_M3/orig_bin" || fail "omc failed on emitted orig.om"
"$OMC" < "$TMPDIR_M3/elim.om" > "$TMPDIR_M3/elim_bin" || fail "omc failed on emitted elim.om"
chmod +x "$TMPDIR_M3/orig_bin" "$TMPDIR_M3/elim_bin"
printf '\000\001\002\000\001\002\000\001\002\000\001\002\000\001\002\000\001\002\000\001\002\000\001\002\000\001\002\000\001\002\000\001\002\000\001\002\000\001\002\000\001\002\000\001\002\000\001\002\000\001\002\000\001\002\000\001\002\000\001\002\000\001\002\000' > "$TMPDIR_M3/in_unit.bin"
"$TMPDIR_M3/orig_bin" < "$TMPDIR_M3/in_unit.bin" > "$TMPDIR_M3/out_orig.bin" || fail "orig_bin failed on unit input"
"$TMPDIR_M3/elim_bin" < "$TMPDIR_M3/in_unit.bin" > "$TMPDIR_M3/out_elim.bin" || fail "elim_bin failed on unit input"
cmp -s "$TMPDIR_M3/out_orig.bin" "$TMPDIR_M3/out_elim.bin" || fail "orig_bin vs elim_bin output mismatch"
dd if=/dev/zero bs=1 count=64 2>/dev/null | tr '\000' '\003' > "$TMPDIR_M3/in_double.bin"
set +e
"$TMPDIR_M3/orig_bin" < "$TMPDIR_M3/in_double.bin" >/dev/null 2>&1
DBL_RC=$?
set -e
[ "$DBL_RC" -eq 75 ] || fail "orig_bin expected rc=75 on double-unit input, got $DBL_RC"
printf '[5/9] PASS: om3c.om standalone orig/elim parity, zero-preflight elim, OM3C01 tamper (61), obs (76), dom (75)\n'

# 6. Live benchmark sanity & committed M3_BENCHMARK.tsv present
[ -f "$BENCH_TSV" ] || fail "missing $BENCH_TSV"
B_LIVE="$("$OM3C_BIN" --bench)" || fail "om3c --bench failed"
case "$B_LIVE" in
  *'bench_iterations'*) ;;
  *) fail "unexpected --bench output" ;;
esac
grep -q 'runtime_parity_fnv64	0xb179d99a69f8cb43' "$BENCH_TSV" || fail "M3_BENCHMARK.tsv missing expected parity digest"
printf '[6/9] PASS: om3c --bench live run & committed M3_BENCHMARK.tsv verified\n'

# 7. Lean 4 proof verification (0 sorry, 0 native_decide, std axioms, >= 6 neg_ctrl_*)
[ -f "$LEAN_SRC" ] || fail "missing $LEAN_SRC"
[ -x "$LEAN_BIN" ] || fail "missing lean at $LEAN_BIN"
LEAN_OUT="$TMPDIR_M3/lean_m3.txt"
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
[ "$NC_CNT" -ge 6 ] || fail "expected >= 6 neg_ctrl_* theorems in $LEAN_SRC, found $NC_CNT"
printf '[7/9] PASS: Lean 4 MobiusZetaBounds.lean verified (0 sorry, 0 native_decide, %s neg_ctrl_*)\n' "$NC_CNT"

# 8. receipt-lint-cli.js 0 errors, zero em/en dashes, spec Sections 1-2 intact
[ -f "$SPEC_MD" ] || fail "missing $SPEC_MD"
[ -f "$RECEIPT_MD" ] || fail "missing $RECEIPT_MD"
[ -f "$RECEIPT_LINT" ] || fail "missing receipt-lint-cli.js"
grep -q '^## 1\. Host words in function mode' "$SPEC_MD" || fail "spec/omegese-om3.md Section 1 missing"
grep -q '^## 2\. Zero-Pointer Linear Silicon Capability' "$SPEC_MD" || fail "spec/omegese-om3.md Section 2 missing"
grep -q '^## 3\. Observation-Directed Compiler' "$SPEC_MD" || fail "spec/omegese-om3.md Section 3 missing"
node "$RECEIPT_LINT" "$RECEIPT_MD" >/dev/null \
  || { node "$RECEIPT_LINT" "$RECEIPT_MD" >&2; fail "receipt-lint-cli.js failed"; }
EN_DASH="$(printf '\342\200\223')"
EM_DASH="$(printf '\342\200\224')"
for f in "$SPEC_MD" "$RECEIPT_MD"; do
  if LC_ALL=C grep -q "$EN_DASH" "$f" || LC_ALL=C grep -q "$EM_DASH" "$f"; then
    fail "em/en dash detected in $f"
  fi
done
printf '[8/9] PASS: receipt-lint-cli.js 0 errors, zero em/en dashes, spec Sections 1-3 intact\n'

# 9. SHA256SUMS.txt verification from repo root
[ -f "$SUMS_FILE" ] || fail "missing $SUMS_FILE"
(cd "$ROOT" && shasum -a 256 -c docs/evidence/om3-m3/SHA256SUMS.txt >/dev/null) \
  || { (cd "$ROOT" && shasum -a 256 -c docs/evidence/om3-m3/SHA256SUMS.txt >&2); fail "SHA256SUMS.txt check failed"; }
printf '[9/9] PASS: shasum -a 256 -c docs/evidence/om3-m3/SHA256SUMS.txt 100%% OK\n'

printf 'M3_GATE_PASS checks=9/9\n'
