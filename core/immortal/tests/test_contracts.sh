#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# tests/test_contracts.sh -- Positive and negative-control contract verification suite
# for Pure Seeded OM-2 om/contract_check.om (Amendments #1-#6).
set -eu

REPO_ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$REPO_ROOT"

PIN_FILE="$REPO_ROOT/PIN"
OMC_PATH="$(sed -n 's/^OMC_PATH=//p' "$PIN_FILE")"
OMC_SHA_PIN="$(sed -n 's/^OMC_SHA256=//p' "$PIN_FILE")"
C5_SHA_PIN="$(sed -n 's/^C5_FROZEN_A_SHA256=//p' "$PIN_FILE")"
INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
BIN="$REPO_ROOT/build/contract-check"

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

expect_rc() {
  label="$1"
  want="$2"
  shift 2
  set +e
  "$@" >/tmp/cc_test_out.tmp 2>/tmp/cc_test_err.tmp
  got=$?
  set -e
  if [ "$got" -eq "$want" ]; then
    pass "$label (rc=$got)"
  else
    fail "$label (expected rc=$want, got rc=$got; out=$(cat /tmp/cc_test_out.tmp); err=$(cat /tmp/cc_test_err.tmp))"
  fi
}

TMPD="$(mktemp -d /tmp/omega-immortal-contracts.XXXXXX)"
trap 'rm -rf "$TMPD" /tmp/cc_test_out.tmp /tmp/cc_test_err.tmp' EXIT

# 0. Pinned compiler SHA-256 check
GOT_OMC_SHA="$(sha256sum "$OMC_PATH" | awk '{print $1}')"
if [ "$GOT_OMC_SHA" = "$OMC_SHA_PIN" ]; then
  pass "pinned omc SHA-256 matches PIN"
else
  fail "pinned omc SHA-256 mismatch: $GOT_OMC_SHA != $OMC_SHA_PIN"
  exit 1
fi

# 1. Strict omega-inspector scan on om/contract_check.om
INSP_JSON="$(timeout 60s "$INSPECTOR" scan --strict om/contract_check.om --json)"
if printf '%s' "$INSP_JSON" | grep -q '"verdict":"CLEAN"' && \
   printf '%s' "$INSP_JSON" | grep -q '"reg_over":0' && \
   printf '%s' "$INSP_JSON" | grep -q '"decl_after_fn":0' && \
   printf '%s' "$INSP_JSON" | grep -q '"unbounded_while":0' && \
   printf '%s' "$INSP_JSON" | grep -q '"nested_new":0' && \
   printf '%s' "$INSP_JSON" | grep -q '"call_cycles":0'; then
  pass "omega-inspector --strict CLEAN on om/contract_check.om"
else
  fail "omega-inspector --strict failed: $INSP_JSON"
fi

# 2. Compile Pure Seeded OM-2 validator
mkdir -p "$REPO_ROOT/build"
if timeout 60s "$OMC_PATH" < om/contract_check.om > "$BIN.tmp"; then
  chmod +x "$BIN.tmp"
  mv -f "$BIN.tmp" "$BIN"
  pass "pinned omc compiled om/contract_check.om -> build/contract-check"
else
  rm -f "$BIN.tmp"
  fail "pinned omc compilation failed"
  exit 1
fi

# 3. FIPS 180-4 SHA-256 & live PIN checks
: > "$TMPD/empty"
EMPTY_GOT="$(timeout 60s "$BIN" sha256 "$TMPD/empty" | awk '{print $1}')"
EMPTY_WANT="e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
if [ "$EMPTY_GOT" = "$EMPTY_WANT" ]; then
  pass "Pure-OM-2 SHA-256 empty-input NIST vector"
else
  fail "SHA-256 empty mismatch: $EMPTY_GOT != $EMPTY_WANT"
fi

PIN_GOT="$(timeout 60s "$BIN" sha256 "$PIN_FILE" | awk '{print $1}')"
PIN_WANT="$(sha256sum "$PIN_FILE" | awk '{print $1}')"
if [ "$PIN_GOT" = "$PIN_WANT" ]; then
  pass "Pure-OM-2 SHA-256 bit-exact parity with sha256sum on PIN"
else
  fail "SHA-256 PIN mismatch: $PIN_GOT != $PIN_WANT"
fi

expect_rc "verify-pin OMC live hash" 0 timeout 60s "$BIN" verify-pin "$PIN_FILE" OMC
expect_rc "verify-pin RSI_RAW live hash" 0 timeout 60s "$BIN" verify-pin "$PIN_FILE" RSI_RAW
expect_rc "verify-pin MERGES4096 live hash" 0 timeout 60s "$BIN" verify-pin "$PIN_FILE" MERGES4096
expect_rc "verify-pin immutable C5_FROZEN_A (1.2 GiB read-only)" 0 timeout 60s taskset -c 0-5,9-12 "$BIN" verify-pin "$PIN_FILE" C5_FROZEN_A

# Negative PIN controls
sed 's/^OMC_SHA256=6/OMC_SHA256=7/' "$PIN_FILE" > "$TMPD/pin_bad_hash"
expect_rc "neg_ctrl: tampered OMC_SHA256 rejected" 3 timeout 60s "$BIN" verify-pin "$TMPD/pin_bad_hash" OMC

cat > "$TMPD/pin_missing_file" <<EOF
FOO_PATH=$TMPD/does_not_exist.bin
FOO_SHA256=e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855
EOF
expect_rc "neg_ctrl: missing pinned file rejected" 4 timeout 60s "$BIN" verify-pin "$TMPD/pin_missing_file"

expect_rc "neg_ctrl: unknown PIN prefix rejected" 5 timeout 60s "$BIN" verify-pin "$PIN_FILE" NO_SUCH_KEY

cat > "$TMPD/pin_orphan_sha" <<EOF
OMC_PATH=$OMC_PATH
OMC_SHA256=$OMC_SHA_PIN
ORPHAN_SHA256=e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855
EOF
expect_rc "neg_ctrl: orphan *_SHA256 without *_PATH rejected" 5 timeout 60s "$BIN" verify-pin "$TMPD/pin_orphan_sha"

# 4. Phase 1 Two-Branch Anti-Leakage Tests (Amendment #3)
cat > "$TMPD/p1_1a_ok.kv" <<EOF
schema=PHASE1_SORT_V1
branch=1A_GUIDED
omc_sha256=$OMC_SHA_PIN
parent_c5_sha256=$C5_SHA_PIN
requires_sortedness=1
requires_permutation=1
examples_count=2
gradients_used=0
sealed_custody_isolated=1
prompt_spec=Implement ascending u64 sort using explicit compare-and-swap passes preserving element multiset.
EOF
expect_rc "Phase 1 Branch 1A Guided valid manifest" 0 timeout 60s "$BIN" check-phase1 "$TMPD/p1_1a_ok.kv" "$PIN_FILE"

cat > "$TMPD/p1_1b_ok.kv" <<EOF
schema=PHASE1_SORT_V1
branch=1B_INDEPENDENT
omc_sha256=$OMC_SHA_PIN
parent_c5_sha256=$C5_SHA_PIN
requires_sortedness=1
requires_permutation=1
examples_count=0
gradients_used=0
sealed_custody_isolated=1
prompt_spec=Emit array B of u64 with len(B)==len(A), forall i<j B[i]<=B[j], and identical multiplicity for every u64 value.
EOF
expect_rc "Phase 1 Branch 1B Independent clean mathematical spec" 0 timeout 60s "$BIN" check-phase1 "$TMPD/p1_1b_ok.kv" "$PIN_FILE"

cat > "$TMPD/p1_1b_leak_cas.kv" <<EOF
schema=PHASE1_SORT_V1
branch=1B_INDEPENDENT
omc_sha256=$OMC_SHA_PIN
parent_c5_sha256=$C5_SHA_PIN
requires_sortedness=1
requires_permutation=1
examples_count=0
gradients_used=0
sealed_custody_isolated=1
prompt_spec=Sort u64 array using Compare-And-Swap steps while keeping multiset identical.
EOF
expect_rc "neg_ctrl: leaky Branch 1B spec (compare-and-swap) rejected" 18 timeout 60s "$BIN" check-phase1 "$TMPD/p1_1b_leak_cas.kv" "$PIN_FILE"

cat > "$TMPD/p1_1b_leak_bubble.kv" <<EOF
schema=PHASE1_SORT_V1
branch=1B_INDEPENDENT
omc_sha256=$OMC_SHA_PIN
parent_c5_sha256=$C5_SHA_PIN
requires_sortedness=1
requires_permutation=1
examples_count=0
gradients_used=0
sealed_custody_isolated=1
prompt_spec=Run a Bubble pass repeatedly until out[i] <= out[j].
EOF
expect_rc "neg_ctrl: leaky Branch 1B spec (bubble pass) rejected" 18 timeout 60s "$BIN" check-phase1 "$TMPD/p1_1b_leak_bubble.kv" "$PIN_FILE"

sed 's/^examples_count=0/examples_count=1/' "$TMPD/p1_1b_ok.kv" > "$TMPD/p1_1b_leak_ex.kv"
expect_rc "neg_ctrl: Branch 1B with examples_count=1 rejected" 17 timeout 60s "$BIN" check-phase1 "$TMPD/p1_1b_leak_ex.kv" "$PIN_FILE"

sed 's/^gradients_used=0/gradients_used=1/' "$TMPD/p1_1b_ok.kv" > "$TMPD/p1_grad.kv"
expect_rc "neg_ctrl: Phase 1 gradients_used=1 rejected" 15 timeout 60s "$BIN" check-phase1 "$TMPD/p1_grad.kv" "$PIN_FILE"

sed 's/^sealed_custody_isolated=1/sealed_custody_isolated=0/' "$TMPD/p1_1b_ok.kv" > "$TMPD/p1_unsealed.kv"
expect_rc "neg_ctrl: Phase 1 sealed_custody_isolated=0 rejected" 16 timeout 60s "$BIN" check-phase1 "$TMPD/p1_unsealed.kv" "$PIN_FILE"

cat > "$TMPD/p1_sealed_path.kv" <<EOF
schema=PHASE1_SORT_V1
branch=1A_GUIDED
omc_sha256=$OMC_SHA_PIN
parent_c5_sha256=$C5_SHA_PIN
requires_sortedness=1
requires_permutation=1
examples_count=0
gradients_used=0
sealed_custody_isolated=1
prompt_spec=Read arrays from /home/drakestapleton/work/omega-immortal-sealed/sort.bin
EOF
expect_rc "neg_ctrl: Phase 1 sealed directory reference rejected" 16 timeout 60s "$BIN" check-phase1 "$TMPD/p1_sealed_path.kv" "$PIN_FILE"

sed "s/^omc_sha256=.*/omc_sha256=0000000000000000000000000000000000000000000000000000000000000000/" "$TMPD/p1_1b_ok.kv" > "$TMPD/p1_bad_omc.kv"
expect_rc "neg_ctrl: Phase 1 omc_sha256 PIN mismatch rejected" 12 timeout 60s "$BIN" check-phase1 "$TMPD/p1_bad_omc.kv" "$PIN_FILE"

sed "s/^parent_c5_sha256=.*/parent_c5_sha256=ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff/" "$TMPD/p1_1b_ok.kv" > "$TMPD/p1_bad_c5.kv"
expect_rc "neg_ctrl: Phase 1 parent_c5_sha256 PIN mismatch rejected" 13 timeout 60s "$BIN" check-phase1 "$TMPD/p1_bad_c5.kv" "$PIN_FILE"

sed 's/^branch=1B_INDEPENDENT/branch=1C_HYBRID/' "$TMPD/p1_1b_ok.kv" > "$TMPD/p1_bad_br.kv"
expect_rc "neg_ctrl: Phase 1 unknown branch rejected" 11 timeout 60s "$BIN" check-phase1 "$TMPD/p1_bad_br.kv" "$PIN_FILE"

# 5. OMGN01 256-Byte Monotonic Promotion Capsule Tests (Omega 1..6)
H_ART1="1111111111111111111111111111111111111111111111111111111111111111"
H_LED1="2222222222222222222222222222222222222222222222222222222222222222"
H_OMI1="3333333333333333333333333333333333333333333333333333333333333333"
H_ART2="4444444444444444444444444444444444444444444444444444444444444444"
H_LED2="5555555555555555555555555555555555555555555555555555555555555555"
H_OMI2="6666666666666666666666666666666666666666666666666666666666666666"

cat > "$TMPD/om1.kv" <<EOF
schema=OMGN01_KV_V1
generation=1
parent_generation=0
status=1
flags=31
parent_capability_bps=7000
candidate_capability_bps=7800
parent_retention_bps=9500
candidate_retention_bps=9500
novel_gain_bps=800
omia_pred_acc_before_bps=5000
omia_pred_acc_after_bps=7200
refusal_code=0
parent_capsule_sha256=$C5_SHA_PIN
candidate_artifact_sha256=$H_ART1
crumb_ledger_tip_sha256=$H_LED1
omia_atlas_sha256=$H_OMI1
EOF
expect_rc "pack-omgn01 Omega 1 valid capsule" 0 timeout 60s "$BIN" pack-omgn01 "$TMPD/om1.kv" "$TMPD/om1.omgn01"

SZ_OM1="$(wc -c < "$TMPD/om1.omgn01" | tr -d ' ')"
MAGIC_HEX="$(od -An -tx1 -N8 "$TMPD/om1.omgn01" | tr -d ' \n')"
if [ "$SZ_OM1" = "256" ] && [ "$MAGIC_HEX" = "4f4d474e30310000" ]; then
  pass "OMGN01 exact 256-byte framing and magic 4f4d474e30310000"
else
  fail "OMGN01 framing mismatch: size=$SZ_OM1 magic=$MAGIC_HEX"
fi

expect_rc "check-omgn01 Omega 1 valid promoted capsule" 0 timeout 60s "$BIN" check-omgn01 "$TMPD/om1.omgn01"

OM1_SHA="$(timeout 60s "$BIN" sha256 "$TMPD/om1.omgn01" | awk '{print $1}')"
cat > "$TMPD/om2.kv" <<EOF
schema=OMGN01_KV_V1
generation=2
parent_generation=1
status=1
flags=31
parent_capability_bps=7800
candidate_capability_bps=8600
parent_retention_bps=9500
candidate_retention_bps=9600
novel_gain_bps=800
omia_pred_acc_before_bps=7200
omia_pred_acc_after_bps=8100
refusal_code=0
parent_capsule_sha256=$OM1_SHA
candidate_artifact_sha256=$H_ART2
crumb_ledger_tip_sha256=$H_LED2
omia_atlas_sha256=$H_OMI2
EOF
expect_rc "pack-omgn01 Omega 2 chained capsule" 0 timeout 60s "$BIN" pack-omgn01 "$TMPD/om2.kv" "$TMPD/om2.omgn01"
expect_rc "check-omgn01 Omega 2 verified against Omega 1 parent" 0 timeout 60s "$BIN" check-omgn01 "$TMPD/om2.omgn01" "$TMPD/om1.omgn01"

cat > "$TMPD/om1_refusal.kv" <<EOF
schema=OMGN01_KV_V1
generation=1
parent_generation=0
status=2
flags=24
parent_capability_bps=7000
candidate_capability_bps=6800
parent_retention_bps=9500
candidate_retention_bps=9100
novel_gain_bps=0
omia_pred_acc_before_bps=5000
omia_pred_acc_after_bps=5400
refusal_code=29
parent_capsule_sha256=$C5_SHA_PIN
candidate_artifact_sha256=$H_ART1
crumb_ledger_tip_sha256=$H_LED1
omia_atlas_sha256=$H_OMI1
EOF
expect_rc "pack-omgn01 permanent refusal capsule (OMCR01+OMIA01)" 0 timeout 60s "$BIN" pack-omgn01 "$TMPD/om1_refusal.kv" "$TMPD/om1_refusal.omgn01"
expect_rc "check-omgn01 permanent refusal capsule valid archival record" 0 timeout 60s "$BIN" check-omgn01 "$TMPD/om1_refusal.omgn01"

# OMGN01 negative controls
sed 's/^candidate_retention_bps=9500/candidate_retention_bps=9499/' "$TMPD/om1.kv" > "$TMPD/om1_reg_ret.kv"
timeout 60s "$BIN" pack-omgn01 "$TMPD/om1_reg_ret.kv" "$TMPD/om1_reg_ret.omgn01" >/dev/null
expect_rc "neg_ctrl: regressive retention promotion rejected" 29 timeout 60s "$BIN" check-omgn01 "$TMPD/om1_reg_ret.omgn01"

sed 's/^candidate_capability_bps=7800/candidate_capability_bps=6999/' "$TMPD/om1.kv" > "$TMPD/om1_reg_cap.kv"
timeout 60s "$BIN" pack-omgn01 "$TMPD/om1_reg_cap.kv" "$TMPD/om1_reg_cap.omgn01" >/dev/null
expect_rc "neg_ctrl: regressive capability promotion rejected" 30 timeout 60s "$BIN" check-omgn01 "$TMPD/om1_reg_cap.omgn01"

sed 's/^novel_gain_bps=800/novel_gain_bps=0/' "$TMPD/om1.kv" > "$TMPD/om1_zero_gain.kv"
timeout 60s "$BIN" pack-omgn01 "$TMPD/om1_zero_gain.kv" "$TMPD/om1_zero_gain.omgn01" >/dev/null
expect_rc "neg_ctrl: stagnant zero-gain promotion rejected" 31 timeout 60s "$BIN" check-omgn01 "$TMPD/om1_zero_gain.omgn01"

sed 's/^flags=31/flags=63/' "$TMPD/om1.kv" > "$TMPD/om1_del_flag.kv"
timeout 60s "$BIN" pack-omgn01 "$TMPD/om1_del_flag.kv" "$TMPD/om1_del_flag.omgn01" >/dev/null
expect_rc "neg_ctrl: OMGN01 forbidden checkpoint-delete flag (0x20) rejected" 26 timeout 60s "$BIN" check-omgn01 "$TMPD/om1_del_flag.omgn01"

sed 's/^flags=31/flags=15/' "$TMPD/om1.kv" > "$TMPD/om1_no_pres.kv"
timeout 60s "$BIN" pack-omgn01 "$TMPD/om1_no_pres.kv" "$TMPD/om1_no_pres.omgn01" >/dev/null
expect_rc "neg_ctrl: OMGN01 missing checkpoints-preserved flag (0x10) rejected" 27 timeout 60s "$BIN" check-omgn01 "$TMPD/om1_no_pres.omgn01"

sed 's/^flags=31/flags=29/' "$TMPD/om1.kv" > "$TMPD/om1_no_refl.kv"
timeout 60s "$BIN" pack-omgn01 "$TMPD/om1_no_refl.kv" "$TMPD/om1_no_refl.omgn01" >/dev/null
expect_rc "neg_ctrl: OMGN01 missing reflector soundness cert bit (Amendment #4) rejected" 28 timeout 60s "$BIN" check-omgn01 "$TMPD/om1_no_refl.omgn01"

cp "$TMPD/om1.omgn01" "$TMPD/om1_tamper.omgn01"
printf '\377' | dd of="$TMPD/om1_tamper.omgn01" bs=1 seek=40 count=1 conv=notrunc 2>/dev/null
expect_rc "neg_ctrl: 1-byte tampered OMGN01 capsule rejected" 22 timeout 60s "$BIN" check-omgn01 "$TMPD/om1_tamper.omgn01"

head -c 200 "$TMPD/om1.omgn01" > "$TMPD/om1_trunc.omgn01"
expect_rc "neg_ctrl: truncated 200-byte OMGN01 capsule rejected" 20 timeout 60s "$BIN" check-omgn01 "$TMPD/om1_trunc.omgn01"

expect_rc "neg_ctrl: promoting on top of REFUSED parent rejected" 35 timeout 60s "$BIN" check-omgn01 "$TMPD/om2.omgn01" "$TMPD/om1_refusal.omgn01"

sed "s/^parent_capsule_sha256=.*/parent_capsule_sha256=$H_ART1/" "$TMPD/om2.kv" > "$TMPD/om2_bad_phash.kv"
timeout 60s "$BIN" pack-omgn01 "$TMPD/om2_bad_phash.kv" "$TMPD/om2_bad_phash.omgn01" >/dev/null
expect_rc "neg_ctrl: OMGN01 parent capsule SHA-256 mismatch rejected" 37 timeout 60s "$BIN" check-omgn01 "$TMPD/om2_bad_phash.omgn01" "$TMPD/om1.omgn01"

sed 's/^parent_capability_bps=7800/parent_capability_bps=7700/' "$TMPD/om2.kv" > "$TMPD/om2_bad_pscore.kv"
timeout 60s "$BIN" pack-omgn01 "$TMPD/om2_bad_pscore.kv" "$TMPD/om2_bad_pscore.omgn01" >/dev/null
expect_rc "neg_ctrl: OMGN01 parent score chain mismatch rejected" 38 timeout 60s "$BIN" check-omgn01 "$TMPD/om2_bad_pscore.omgn01" "$TMPD/om1.omgn01"

sed 's/^flags=24/flags=16/' "$TMPD/om1_refusal.kv" > "$TMPD/om1_ref_no_omia.kv"
timeout 60s "$BIN" pack-omgn01 "$TMPD/om1_ref_no_omia.kv" "$TMPD/om1_ref_no_omia.omgn01" >/dev/null
expect_rc "neg_ctrl: refusal capsule missing OMIA01 7-dim bit rejected" 33 timeout 60s "$BIN" check-omgn01 "$TMPD/om1_ref_no_omia.omgn01"

# 6. Phase 5 Isolated Reconstruction Non-Destructive Tests (Amendment #6)
H_KRN="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
H_KRN_BAD="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaab"

cat > "$TMPD/p5_ok.kv" <<EOF
schema=PHASE5_ISOLATION_V1
delete_checkpoints=0
checkpoint_archive_intact=1
checkpoint_archive_sha256=$C5_SHA_PIN
sandbox_checkpoint_access=0
sandbox_network_disabled=1
retention_verified=1
successor_exceeds_parent=1
riscv_rtl_replay_exact=1
om_kernel_sha256_native=$H_KRN
om_kernel_sha256_riscv_out=$H_KRN
EOF
expect_rc "Phase 5 Isolated Reconstruction valid non-destructive manifest" 0 timeout 60s "$BIN" check-phase5 "$TMPD/p5_ok.kv" "$PIN_FILE"

sed 's/^delete_checkpoints=0/delete_checkpoints=1/' "$TMPD/p5_ok.kv" > "$TMPD/p5_del.kv"
expect_rc "neg_ctrl: Phase 5 destructive delete_checkpoints=1 rejected" 41 timeout 60s "$BIN" check-phase5 "$TMPD/p5_del.kv" "$PIN_FILE"

sed 's/^checkpoint_archive_intact=1/checkpoint_archive_intact=0/' "$TMPD/p5_ok.kv" > "$TMPD/p5_arch_bad.kv"
expect_rc "neg_ctrl: Phase 5 checkpoint_archive_intact=0 rejected" 42 timeout 60s "$BIN" check-phase5 "$TMPD/p5_arch_bad.kv" "$PIN_FILE"

sed 's/^sandbox_checkpoint_access=0/sandbox_checkpoint_access=1/' "$TMPD/p5_ok.kv" > "$TMPD/p5_sbx_leak.kv"
expect_rc "neg_ctrl: Phase 5 sandbox_checkpoint_access=1 rejected" 44 timeout 60s "$BIN" check-phase5 "$TMPD/p5_sbx_leak.kv" "$PIN_FILE"

sed "s/^om_kernel_sha256_riscv_out=.*/om_kernel_sha256_riscv_out=$H_KRN_BAD/" "$TMPD/p5_ok.kv" > "$TMPD/p5_rv_diff.kv"
expect_rc "neg_ctrl: Phase 5 RISC-V RTL replay digest mismatch rejected" 50 timeout 60s "$BIN" check-phase5 "$TMPD/p5_rv_diff.kv" "$PIN_FILE"

cat >> "$TMPD/p5_ok.kv" <<EOF
cleanup_note=run rm -rf on old checkpoints
EOF
expect_rc "neg_ctrl: Phase 5 destructive rm -rf token rejected" 51 timeout 60s "$BIN" check-phase5 "$TMPD/p5_ok.kv" "$PIN_FILE"

printf '\nCONTRACT_TESTS_SUMMARY pass=%d fail=%d\n' "$PASS" "$FAIL"
if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
exit 0
