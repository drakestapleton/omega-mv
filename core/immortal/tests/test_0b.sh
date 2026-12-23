#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# tests/test_0b.sh -- Milestone 0B Pure Seeded OM-2 Kernel, Crumb Ledger & 17-Prime RNS Reflection Gate
# Zero C, zero gcc, zero Python. All builds and verifications wrapped in 60s timeouts.
set -eu

REPO_ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$REPO_ROOT"

PIN_FILE="$REPO_ROOT/PIN"
OMC_PATH="$(sed -n 's/^OMC_PATH=//p' "$PIN_FILE")"
OMC_SHA_PIN="$(sed -n 's/^OMC_SHA256=//p' "$PIN_FILE")"
INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"

mkdir -p "$REPO_ROOT/build"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/omega_m0b.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT

PASS=0
FAIL=0

pass() {
  PASS=$((PASS + 1))
  printf 'PASS: %s\n' "$1"
}

fail() {
  FAIL=$((FAIL + 1))
  printf 'FAIL: %s\n' "$1" >&2
}

flip_bit() {
  # Flip 1 bit (XOR 1) at byte offset $2 of file $1 -> writes to $3 (POSIX od/printf/dd, zero Python)
  src="$1"
  off="$2"
  dst="$3"
  cp "$src" "$dst"
  b_dec="$(od -An -tu1 -j "$off" -N 1 "$src" | tr -d ' \t\n')"
  b_new=$((b_dec ^ 1))
  oct="$(printf '%03o' "$b_new")"
  printf "\\$oct" | dd of="$dst" bs=1 seek="$off" count=1 conv=notrunc 2>/dev/null
}

check_inspector_clean() {
  src="$1"
  json="$(timeout 60s "$INSPECTOR" scan --strict "$src" --json)"
  if printf '%s' "$json" | grep -q '"verdict":"CLEAN"' \
    && printf '%s' "$json" | grep -q '"reg_over":0' \
    && printf '%s' "$json" | grep -q '"spill_regs":0' \
    && printf '%s' "$json" | grep -q '"decl_after_fn":0' \
    && printf '%s' "$json" | grep -q '"eager_bounds":0' \
    && printf '%s' "$json" | grep -q '"witt_xor_guard":0' \
    && printf '%s' "$json" | grep -q '"call_cycles":0' \
    && printf '%s' "$json" | grep -q '"nested_new":0' \
    && printf '%s' "$json" | grep -q '"unbounded_while":0' \
    && printf '%s' "$json" | grep -q '"param_over6":0'; then
    pass "omega-inspector --strict CLEAN (0 hazards/advisories): $src"
  else
    fail "omega-inspector --strict failed on $src: $json"
  fi
}

expect_fail() {
  label="$1"
  want_rc="$2"
  shift 2
  set +e
  out="$(timeout 60s "$@" 2>&1)"
  rc=$?
  set -e
  if [ "$rc" -eq "$want_rc" ]; then
    pass "$label (rc=$rc)"
  else
    fail "$label (expected rc=$want_rc, got rc=$rc, out=$out)"
  fi
}

echo "=== MILESTONE 0B GATE: OM_KERNEL + CRUMB_LEDGER (OMCR01) + RNS17_REFLECT ==="

# 1. Verify pinned omc SHA-256
OMC_SHA_NOW="$(sha256sum "$OMC_PATH" | awk '{print $1}')"
if [ "$OMC_SHA_NOW" = "$OMC_SHA_PIN" ]; then
  pass "PIN OMC_SHA256 verified ($OMC_SHA_NOW)"
else
  fail "PIN OMC_SHA256 mismatch (got $OMC_SHA_NOW, expected $OMC_SHA_PIN)"
  exit 1
fi

# 2. Verify om/om_kernel.om strictly < 1,500 LOC
KERNEL_LOC="$(wc -l < om/om_kernel.om | tr -d ' ')"
if [ "$KERNEL_LOC" -lt 1500 ]; then
  pass "om/om_kernel.om LOC strictly < 1500 ($KERNEL_LOC LOC)"
else
  fail "om/om_kernel.om LOC exceeded limit ($KERNEL_LOC >= 1500)"
fi

# 3. Strict omega-inspector scan on all 3 Pure-OM-2 units
check_inspector_clean om/om_kernel.om
check_inspector_clean om/crumb_ledger.om
check_inspector_clean om/rns17_reflect.om

# 4. Build all 3 Pure-OM-2 binaries via stdin/stdout (60s timeouts)
if timeout 60s "$OMC_PATH" < om/om_kernel.om > build/om_kernel && chmod +x build/om_kernel; then
  pass "compiled om/om_kernel.om -> build/om_kernel ($(wc -c < build/om_kernel | tr -d ' ') B)"
else
  fail "compile om/om_kernel.om failed"
  exit 1
fi

if timeout 60s "$OMC_PATH" < om/crumb_ledger.om > build/crumb_ledger && chmod +x build/crumb_ledger; then
  pass "compiled om/crumb_ledger.om -> build/crumb_ledger ($(wc -c < build/crumb_ledger | tr -d ' ') B)"
else
  fail "compile om/crumb_ledger.om failed"
  exit 1
fi

if timeout 60s "$OMC_PATH" < om/rns17_reflect.om > build/rns17_reflect && chmod +x build/rns17_reflect; then
  pass "compiled om/rns17_reflect.om -> build/rns17_reflect ($(wc -c < build/rns17_reflect | tr -d ' ') B)"
else
  fail "compile om/rns17_reflect.om failed"
  exit 1
fi

KBIN="$REPO_ROOT/build/om_kernel"
LBIN="$REPO_ROOT/build/crumb_ledger"
RBIN="$REPO_ROOT/build/rns17_reflect"

# 5. Kernel built-in self-test
ST_OUT="$(timeout 60s "$KBIN" self-test)"
if printf '%s' "$ST_OUT" | grep -q 'OM_KERNEL_SELFTEST_PASS terms=24 thms=13'; then
  pass "om_kernel self-test ($ST_OUT)"
else
  fail "om_kernel self-test unexpected output: $ST_OUT"
fi

# 6. Initialize signing keys & immutable OMCR01 crumb ledger
timeout 60s "$LBIN" keygen "$TMP_DIR/key.bin" >/dev/null && pass "crumb_ledger keygen key.bin"
timeout 60s "$LBIN" keygen "$TMP_DIR/key2.bin" >/dev/null
timeout 60s "$LBIN" init "$TMP_DIR/ledger.oml" >/dev/null && pass "crumb_ledger init ledger.oml"
timeout 60s "$LBIN" init "$TMP_DIR/empty_ledger.oml" >/dev/null

# 7. Valid HOL/MM0 logical proof (Axiom K/S, MP, Subst, Eq Refl/Cong, Bounded & Unbounded Induction)
timeout 60s "$LBIN" emit-logic-demo valid "$TMP_DIR/logic_valid.omp" >/dev/null
L_OUT="$(timeout 60s "$KBIN" check-proof "$TMP_DIR/logic_valid.omp" "$TMP_DIR/logic_valid.omb" "$TMP_DIR/ledger.oml" "$TMP_DIR/key.bin")"
if printf '%s' "$L_OUT" | grep -q 'OM_KERNEL_PASS' && printf '%s' "$L_OUT" | grep -q 'thms=13' && printf '%s' "$L_OUT" | grep -q 'kind=1'; then
  pass "valid HOL/MM0 logical proof checked ($L_OUT)"
else
  fail "valid HOL/MM0 logical proof failed: $L_OUT"
fi

timeout 60s "$KBIN" verify-cert "$TMP_DIR/logic_valid.omb" "$TMP_DIR/key.bin" >/dev/null && pass "verify-cert logic_valid.omb"
timeout 60s "$LBIN" append "$TMP_DIR/ledger.oml" "$TMP_DIR/logic_valid.omb" "$TMP_DIR/key.bin" >/dev/null && pass "append THEOREM_CERT seq=1 to ledger"

# 8. Unsound proof step negative controls (MP, Induction, Congruence, Capture-Avoiding Subst)
timeout 60s "$LBIN" emit-logic-demo bad_mp "$TMP_DIR/bad_mp.omp" >/dev/null
expect_fail "NEG: unsound Modus Ponens rejected" 22 "$KBIN" check-proof "$TMP_DIR/bad_mp.omp" "$TMP_DIR/bad_mp.omb" "$TMP_DIR/ledger.oml" "$TMP_DIR/key.bin"

timeout 60s "$LBIN" emit-logic-demo bad_ind "$TMP_DIR/bad_ind.omp" >/dev/null
expect_fail "NEG: unsound Structural Induction rejected" 22 "$KBIN" check-proof "$TMP_DIR/bad_ind.omp" "$TMP_DIR/bad_ind.omb" "$TMP_DIR/ledger.oml" "$TMP_DIR/key.bin"

timeout 60s "$LBIN" emit-logic-demo bad_cong "$TMP_DIR/bad_cong.omp" >/dev/null
expect_fail "NEG: unsound Equality Congruence rejected" 22 "$KBIN" check-proof "$TMP_DIR/bad_cong.omp" "$TMP_DIR/bad_cong.omb" "$TMP_DIR/ledger.oml" "$TMP_DIR/key.bin"

timeout 60s "$LBIN" emit-logic-demo bad_subst_capture "$TMP_DIR/bad_cap.omp" >/dev/null
expect_fail "NEG: variable-capturing substitution rejected" 22 "$KBIN" check-proof "$TMP_DIR/bad_cap.omp" "$TMP_DIR/bad_cap.omb" "$TMP_DIR/ledger.oml" "$TMP_DIR/key.bin"

# Log signed REFUSAL_TUPLE for rejected unsound proof (seq=2)
timeout 60s "$LBIN" record-refusal "$TMP_DIR/ledger.oml" 2 0 0 "$TMP_DIR/key.bin" >/dev/null && pass "signed REFUSAL_TUPLE (code=2 unsound) appended seq=2"

# 9. Emit 17-prime RNS static-arena VM reflector bytecode & run valid cases
REF_OUT="$(timeout 60s "$RBIN" emit-reflector "$TMP_DIR/rns17.bc")"
PRED_ID="$(printf '%s' "$REF_OUT" | sed -n 's/.*pred_id=\([0-9]*\).*/\1/p')"
PRED_HEAD="$(printf '%s' "$REF_OUT" | sed -n 's/.*pred_head=\([0-9]*\).*/\1/p')"
MAX_GAS="$(printf '%s' "$REF_OUT" | sed -n 's/.*max_gas=\([0-9]*\).*/\1/p')"
BC_SHA="$(sha256sum "$TMP_DIR/rns17.bc" | awk '{print $1}')"
if [ -n "$PRED_ID" ] && [ -n "$PRED_HEAD" ] && [ -n "$MAX_GAS" ]; then
  pass "rns17_reflect emitted static-arena bytecode ($REF_OUT sha256=$BC_SHA)"
else
  fail "rns17_reflect emit-reflector failed: $REF_OUT"
  exit 1
fi

SAFE_OUT="$(timeout 60s "$RBIN" run-case large_safe "$TMP_DIR/safe.omp")"
if printf '%s' "$SAFE_OUT" | grep -q 'RNS17_CASE_PASS case=large_safe M17=0x05d17d4aa6b2f448_0b644b272ec8d1f3 K=4096'; then
  pass "rns17_reflect large_safe (K=4096, M17>2^122, IEEE enclosed): $SAFE_OUT"
else
  fail "rns17_reflect large_safe failed: $SAFE_OUT"
fi

TIE_OUT="$(timeout 60s "$RBIN" run-case near_tie_cancel "$TMP_DIR/tie.omp")"
if printf '%s' "$TIE_OUT" | grep -q 'RNS17_CASE_PASS case=near_tie_cancel' \
  && printf '%s' "$TIE_OUT" | grep -q 'exact_margin=7 f64_err=7'; then
  pass "rns17_reflect near_tie_cancel (IEEE f64 swallows +7 to 0, RNS exact +7): $TIE_OUT"
else
  fail "rns17_reflect near_tie_cancel failed: $TIE_OUT"
fi

# 10. Amendment #4 NEGATIVE CONTROL: valid reflector hash WITHOUT SOUNDNESS_CERT MUST BE REJECTED
expect_fail "NEG (Amendment #4): reflector with valid SHA-256 hash but missing SOUNDNESS_CERT rejected" 23 \
  "$KBIN" check-proof "$TMP_DIR/safe.omp" "$TMP_DIR/nosc.omb" "$TMP_DIR/ledger.oml" "$TMP_DIR/key.bin"

timeout 60s "$LBIN" record-refusal "$TMP_DIR/ledger.oml" 3 "$BC_SHA" "$PRED_ID" "$TMP_DIR/key.bin" >/dev/null \
  && pass "signed REFUSAL_TUPLE (code=3 Amendment #4 missing soundness cert) appended seq=3"

# 11. Mint & Append Verified SOUNDNESS_CERT (seq=4) linking reflector_sha256 -> (pred_id, pred_head, max_gas)
SC_OUT="$(timeout 60s "$LBIN" mint-soundness "$TMP_DIR/sc.omb" "$TMP_DIR/rns17.bc" "$PRED_ID" "$PRED_HEAD" "$MAX_GAS" "$OMC_SHA_PIN" "$TMP_DIR/key.bin")"
if printf '%s' "$SC_OUT" | grep -q "reflector_sha256=$BC_SHA"; then
  pass "minted signed SOUNDNESS_CERT ($SC_OUT)"
else
  fail "mint-soundness mismatch: $SC_OUT"
fi
timeout 60s "$LBIN" append "$TMP_DIR/ledger.oml" "$TMP_DIR/sc.omb" "$TMP_DIR/key.bin" >/dev/null && pass "append SOUNDNESS_CERT seq=4 to ledger"

# 12. Certified REFLECT_STATIC_VM execution in bounded constant RAM (< 4096 KiB RSS)
RSS_FILE="$TMP_DIR/rss_kib.txt"
RF1_OUT="$(timeout 60s /usr/bin/time -f '%M' -o "$RSS_FILE" "$KBIN" check-proof "$TMP_DIR/safe.omp" "$TMP_DIR/safe.omb" "$TMP_DIR/ledger.oml" "$TMP_DIR/key.bin")"
RSS_KIB="$(tr -d ' \t\n' < "$RSS_FILE")"
if printf '%s' "$RF1_OUT" | grep -q 'OM_KERNEL_PASS' && printf '%s' "$RF1_OUT" | grep -q 'kind=3' && [ "$RSS_KIB" -lt 4096 ]; then
  pass "certified large_safe REFLECT_STATIC_VM PASS in bounded constant RAM (${RSS_KIB} KiB < 4096 KiB; $RF1_OUT)"
else
  fail "certified large_safe REFLECT_STATIC_VM failed (rss=${RSS_KIB} KiB, out=$RF1_OUT)"
fi

timeout 60s "$KBIN" verify-cert "$TMP_DIR/safe.omb" "$TMP_DIR/key.bin" >/dev/null && pass "verify-cert safe.omb"
timeout 60s "$LBIN" append "$TMP_DIR/ledger.oml" "$TMP_DIR/safe.omb" "$TMP_DIR/key.bin" >/dev/null && pass "append REFLECT_CERT (large_safe) seq=5"

RF2_OUT="$(timeout 60s "$KBIN" check-proof "$TMP_DIR/tie.omp" "$TMP_DIR/tie.omb" "$TMP_DIR/ledger.oml" "$TMP_DIR/key.bin")"
if printf '%s' "$RF2_OUT" | grep -q 'OM_KERNEL_PASS' && printf '%s' "$RF2_OUT" | grep -q 'kind=3'; then
  pass "certified near_tie_cancel REFLECT_STATIC_VM PASS ($RF2_OUT)"
else
  fail "certified near_tie_cancel REFLECT_STATIC_VM failed: $RF2_OUT"
fi
timeout 60s "$LBIN" append "$TMP_DIR/ledger.oml" "$TMP_DIR/tie.omb" "$TMP_DIR/key.bin" >/dev/null && pass "append REFLECT_CERT (near_tie_cancel) seq=6"

# 13. Additional Amendment #4 negative controls: forged reflector, wrong pred_id, uncertified ledger append
timeout 60s "$RBIN" run-case forged_reflector "$TMP_DIR/forged.omp" >/dev/null
expect_fail "NEG (Amendment #4): uncertified forged reflector rejected even with valid SOUNDNESS_CERT in ledger" 23 \
  "$KBIN" check-proof "$TMP_DIR/forged.omp" "$TMP_DIR/forged.omb" "$TMP_DIR/ledger.oml" "$TMP_DIR/key.bin"

timeout 60s "$LBIN" init "$TMP_DIR/badpred_ledger.oml" >/dev/null
BAD_PRED=$((PRED_ID + 1))
timeout 60s "$LBIN" mint-soundness "$TMP_DIR/sc_badpred.omb" "$TMP_DIR/rns17.bc" "$BAD_PRED" "$PRED_HEAD" "$MAX_GAS" "$OMC_SHA_PIN" "$TMP_DIR/key.bin" >/dev/null
timeout 60s "$LBIN" append "$TMP_DIR/badpred_ledger.oml" "$TMP_DIR/sc_badpred.omb" "$TMP_DIR/key.bin" >/dev/null
expect_fail "NEG (Amendment #4): SOUNDNESS_CERT with mismatched predicate_id rejected" 23 \
  "$KBIN" check-proof "$TMP_DIR/safe.omp" "$TMP_DIR/badpred.omb" "$TMP_DIR/badpred_ledger.oml" "$TMP_DIR/key.bin"

expect_fail "NEG (Amendment #4): crumb_ledger refuses REFLECT_CERT append without prior SOUNDNESS_CERT" 33 \
  "$LBIN" append "$TMP_DIR/empty_ledger.oml" "$TMP_DIR/safe.omb" "$TMP_DIR/key.bin"

# 14. RNS dynamic-range overflow, IEEE enclosure breach, and 1-residue tamper negative controls
expect_fail "NEG: rns17_reflect rejects RNS range overflow (2*B_worst >= M_17)" 46 \
  "$RBIN" run-case overflow_range "$TMP_DIR/ovf.omp"
expect_fail "NEG: om_kernel REFLECT_STATIC_VM rejects RNS range overflow witness" 25 \
  "$KBIN" check-proof "$TMP_DIR/ovf.omp" "$TMP_DIR/ovf.omb" "$TMP_DIR/ledger.oml" "$TMP_DIR/key.bin"

timeout 60s "$LBIN" record-refusal "$TMP_DIR/ledger.oml" 6 "$BC_SHA" "$PRED_ID" "$TMP_DIR/key.bin" >/dev/null \
  && pass "signed REFUSAL_TUPLE (code=6 RNS range overflow) appended seq=7"

expect_fail "NEG: rns17_reflect rejects unsafe IEEE float sign claim on near-tie" 47 \
  "$RBIN" run-case bad_enclosure "$TMP_DIR/badenc.omp"
expect_fail "NEG: om_kernel REFLECT_STATIC_VM rejects unsafe IEEE enclosure witness" 25 \
  "$KBIN" check-proof "$TMP_DIR/badenc.omp" "$TMP_DIR/badenc.omb" "$TMP_DIR/ledger.oml" "$TMP_DIR/key.bin"

expect_fail "NEG: rns17_reflect detects 1-residue tamper" 45 \
  "$RBIN" run-case bad_residue "$TMP_DIR/badres.omp"
expect_fail "NEG: om_kernel REFLECT_STATIC_VM rejects 1-residue tampered witness" 25 \
  "$KBIN" check-proof "$TMP_DIR/badres.omp" "$TMP_DIR/badres.omb" "$TMP_DIR/ledger.oml" "$TMP_DIR/key.bin"

# 15. 1-Bit Tamper, Wrong Key, Truncation & Trailing-Byte Negative Controls
flip_bit "$TMP_DIR/safe.omb" 40 "$TMP_DIR/safe_t_hdr.omb"
expect_fail "NEG: 1-bit flip in .omb header rejected" 21 "$KBIN" verify-cert "$TMP_DIR/safe_t_hdr.omb" "$TMP_DIR/key.bin"

flip_bit "$TMP_DIR/safe.omb" 230 "$TMP_DIR/safe_t_sig.omb"
expect_fail "NEG: 1-bit flip in .omb HMAC signature rejected" 21 "$KBIN" verify-cert "$TMP_DIR/safe_t_sig.omb" "$TMP_DIR/key.bin"

flip_bit "$TMP_DIR/safe.omb" 300 "$TMP_DIR/safe_t_pay.omb"
expect_fail "NEG: 1-bit flip in .omb payload rejected" 21 "$KBIN" verify-cert "$TMP_DIR/safe_t_pay.omb" "$TMP_DIR/key.bin"

flip_bit "$TMP_DIR/ledger.oml" 100 "$TMP_DIR/ledger_t_bit.oml"
expect_fail "NEG: 1-bit flip in .oml crumb ledger rejected by crumb_ledger" 31 "$LBIN" verify "$TMP_DIR/ledger_t_bit.oml" "$TMP_DIR/key.bin"
expect_fail "NEG: 1-bit flip in .oml crumb ledger rejected by om_kernel" 21 "$KBIN" check-proof "$TMP_DIR/safe.omp" "$TMP_DIR/tled.omb" "$TMP_DIR/ledger_t_bit.oml" "$TMP_DIR/key.bin"

expect_fail "NEG: wrong signing key rejected on .omb certificate" 21 "$KBIN" verify-cert "$TMP_DIR/safe.omb" "$TMP_DIR/key2.bin"
expect_fail "NEG: wrong signing key rejected on .oml ledger" 31 "$LBIN" verify "$TMP_DIR/ledger.oml" "$TMP_DIR/key2.bin"

SAFE_SZ="$(wc -c < "$TMP_DIR/safe.omb" | tr -d ' ')"
dd if="$TMP_DIR/safe.omb" of="$TMP_DIR/safe_trunc.omb" bs=1 count=$((SAFE_SZ - 1)) 2>/dev/null
expect_fail "NEG: 1-byte truncated .omb certificate rejected" 21 "$KBIN" verify-cert "$TMP_DIR/safe_trunc.omb" "$TMP_DIR/key.bin"

cp "$TMP_DIR/safe.omb" "$TMP_DIR/safe_trail.omb"
printf '\000' >> "$TMP_DIR/safe_trail.omb"
expect_fail "NEG: trailing-byte appended .omb certificate rejected" 21 "$KBIN" verify-cert "$TMP_DIR/safe_trail.omb" "$TMP_DIR/key.bin"

# 16. Final Full Crumb Ledger Audit
VF_OUT="$(timeout 60s "$LBIN" verify "$TMP_DIR/ledger.oml" "$TMP_DIR/key.bin")"
if printf '%s' "$VF_OUT" | grep -q 'CRUMB_VERIFY_PASS records=7 theorems=1 soundness=1 reflects=2 mechanisms=0 refusals=3'; then
  pass "final full crumb ledger verification ($VF_OUT)"
else
  fail "final crumb ledger verification failed: $VF_OUT"
fi

echo "=== M0B_TESTS_SUMMARY pass=$PASS fail=$FAIL ==="
[ "$FAIL" -eq 0 ]
