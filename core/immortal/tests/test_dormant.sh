#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# tests/test_dormant.sh -- End-to-End Verification for Computational Necessity & Dormant-Substrate Experiment (Steps A-D)
# Strictly READ-ONLY on /home/drakestapleton/work/omega_principia_1/ and /home/drakestapleton/work/arxiv-model/.
# Pure Seeded OM-2 ONLY, CPU_ISOLATED (taskset -c 0-5,9-12), zero GPU launches, < 25 MiB disk cap.
set -eu

REPO="/home/drakestapleton/workspace/omega-immortal"
OMC="/home/drakestapleton/omega-mv/seed/out/omc"
INSPECTOR="/home/drakestapleton/.local/bin/omega-inspector"
PIN_OMC="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"

CK="/home/drakestapleton/work/arxiv-model/run/gb10/ck.bin"
MERGES="/home/drakestapleton/work/arxiv-model/run/merges4096.bin"
HELD_TOK="/home/drakestapleton/work/arxiv-model/run/held.tok"
SPDIR="/home/drakestapleton/work/omega_principia_1/strands"
SP_MERGED="$SPDIR/merged_rh_ns_orth.sp"
SP_S1="$SPDIR/s1_rh_grh.sp"
SP_S2="$SPDIR/s2_ns_euler.sp"

PIN_CK="f9d54a025c6c8bbf80d95060726c781c0d273d049bb533269bd1b3a8f1dada3a"
PIN_MERGES="11e29e0978f5d5544eeab45dd6e58885d69b02dc2b5eb1dc09919e49efe925b1"
PIN_MERGED_SP="7c2834bb5e83d47bc20ca416b6120fc70e329094cceaad8bd54dbfd4bd6d5341"

RUN_DIR="/home/drakestapleton/work/omega-immortal-runs/dormant"
PROMPTS="$RUN_DIR/dormant_prompts.tsv"
BIN="$REPO/build/p_dormant_probe"
TGEOM="$REPO/build/tensor_geom"

PASS=0
FAIL=0

check_ok() {
  desc="$1"
  if eval "$2"; then
    echo "  PASS: $desc"
    PASS=$((PASS + 1))
  else
    echo "  FAIL: $desc"
    FAIL=$((FAIL + 1))
  fi
}

echo "=== 0. PRE-FLIGHT SAFETY, READ-ONLY PINS & ZERO LIVE WRITERS ==="
LIVE_W="$(pgrep -af 'omega_principia_1/rung2' | grep -v 'test_dormant' | grep -v 'pgrep' || true)"
check_ok "zero live writers on omega_principia_1/rung2" '[ -z "$LIVE_W" ]'

PRE_OMC="$(sha256sum "$OMC" | awk '{print $1}')"
PRE_CK="$(sha256sum "$CK" | awk '{print $1}')"
PRE_MERGES="$(sha256sum "$MERGES" | awk '{print $1}')"
PRE_SP="$(sha256sum "$SP_MERGED" | awk '{print $1}')"
check_ok "pinned omc SHA-256 matches" '[ "$PRE_OMC" = "$PIN_OMC" ]'
check_ok "pre-run ck.bin SHA-256 matches" '[ "$PRE_CK" = "$PIN_CK" ]'
check_ok "pre-run merges4096.bin SHA-256 matches" '[ "$PRE_MERGES" = "$PIN_MERGES" ]'
check_ok "pre-run merged_rh_ns_orth.sp SHA-256 matches" '[ "$PRE_SP" = "$PIN_MERGED_SP" ]'

echo "=== 1. STATIC HAZARD SCAN & BIT-EXACT PURE-OM-2 COMPILATION ==="
SCAN_JSON="$("$INSPECTOR" scan "$REPO/om/p_dormant_probe.om" --strict --json)"
echo "$SCAN_JSON"
check_ok "omega-inspector scan --strict CLEAN" 'printf "%s" "$SCAN_JSON" | grep -q "\"verdict\":\"CLEAN\""'
check_ok "omega-inspector reg_over=0 param_over6=0 decl_after_fn=0" 'printf "%s" "$SCAN_JSON" | grep -q "\"reg_over\":0" && printf "%s" "$SCAN_JSON" | grep -q "\"param_over6\":0" && printf "%s" "$SCAN_JSON" | grep -q "\"decl_after_fn\":0"'

"$OMC" < "$REPO/om/p_dormant_probe.om" > "$REPO/build/p_dormant_probe.b1"
"$OMC" < "$REPO/om/p_dormant_probe.om" > "$REPO/build/p_dormant_probe.b2"
H1="$(sha256sum "$REPO/build/p_dormant_probe.b1" | awk '{print $1}')"
H2="$(sha256sum "$REPO/build/p_dormant_probe.b2" | awk '{print $1}')"
chmod +x "$REPO/build/p_dormant_probe.b1"
mv -f "$REPO/build/p_dormant_probe.b1" "$BIN"
rm -f "$REPO/build/p_dormant_probe.b2"
check_ok "pinned omc bit-exact reproducible build" '[ "$H1" = "$H2" ]'

echo "=== 2. STEP A: STRUCTURAL AUDIT, SIBLING FORENSICS, BIT-EXACT IDENTITY & RESIDUAL-DCE ==="
A_OUT="$(taskset -c 0-5,9-12 "$BIN" audit-sp "$CK" "$SP_MERGED" merged_rh_ns_orth)"
check_ok "merged_rh_ns_orth W_O is EXACT_ZERO (0/147456)" 'printf "%s\n" "$A_OUT" | grep -q "merged_rh_ns_orth	8	W_O	147456	0	0	0.000000	0.000000.*EXACT_ZERO"'
check_ok "merged_rh_ns_orth W_down is EXACT_ZERO (0/589824)" 'printf "%s\n" "$A_OUT" | grep -q "merged_rh_ns_orth	8	W_down	589824	0	0	0.000000	0.000000.*EXACT_ZERO"'
check_ok "merged_rh_ns_orth gf is PARENT_BIT_EQ (384/384, 0 ULP)" 'printf "%s\n" "$A_OUT" | grep -q "merged_rh_ns_orth	99	gf	384	384	384.*0.000000	0.000000	384	PARENT_BIT_EQ"'
check_ok "merged_rh_ns_orth zero biases/skip & zero nonfinite weights" 'printf "%s\n" "$A_OUT" | grep -q "ABSENT_ZERO_BIAS_SKIP" && printf "%s\n" "$A_OUT" | grep -q "nonfinite_weights=0" && printf "%s\n" "$A_OUT" | grep -q "structural_identity=YES"'

A_S1="$(taskset -c 0-5,9-12 "$BIN" audit-sp "$CK" "$SP_S1" s1_rh_grh)"
check_ok "NC1: active sibling s1_rh_grh reports structural_identity=NO" 'printf "%s\n" "$A_S1" | grep -q "structural_identity=NO"'

CMP_S1="$(taskset -c 0-5,9-12 "$BIN" compare-sp "$CK" "$SP_MERGED" "$SP_S1" merged s1)"
check_ok "origin forensics: TIES threshold signature linf_diff=0.022089/0.022090" 'printf "%s\n" "$CMP_S1" | grep -q "merged_vs_s1	W_Q.*0.022089"'

ID_OK="$(taskset -c 0-5,9-12 "$BIN" eval-identity "$CK" "$SP_MERGED" "$HELD_TOK" 1)"
echo "$ID_OK"
check_ok "live eval-identity on merged_rh_ns_orth is BIT_EXACT_IDENTITY (0 diffs, 0 nonfinite)" 'printf "%s\n" "$ID_OK" | grep -q "hidden_bit_diffs=0	logit_bit_diffs=0	argmax_diffs=0	max_abs_logit_diff=0.000000.*attn_nonfinite=0	ffn_nonfinite=0	verdict=BIT_EXACT_IDENTITY"'

ID_NC="$(taskset -c 0-5,9-12 "$BIN" eval-identity "$CK" "$SP_S1" "$HELD_TOK" 1)"
echo "$ID_NC"
check_ok "NC2: eval-identity on non-identity s1_rh_grh catches NON_IDENTITY" 'printf "%s\n" "$ID_NC" | grep -q "verdict=NON_IDENTITY"'

DCE_OK="$(taskset -c 0-5,9-12 "$BIN" residual-dce "$CK" "$SP_MERGED" 17 8 3)"
echo "$DCE_OK"
check_ok "residual-dce reduces S:17->16, L_min:49->46, W_shared:42->40" 'printf "%s\n" "$DCE_OK" | grep -q "S_in=17	S_eff=16	P=8	C=3	B=3	L_min_in=49	L_min_eff=46	W_shared_in=42	W_shared_eff=40	dce_eligible=1"'

DCE_NC="$(taskset -c 0-5,9-12 "$BIN" residual-dce "$CK" "$SP_S1" 17 8 3)"
check_ok "NC3: residual-dce refuses non-identity s1_rh_grh (dce_eligible=0)" 'printf "%s\n" "$DCE_NC" | grep -q "S_in=17	S_eff=17.*L_min_eff=49.*dce_eligible=0"'

if [ -x "$TGEOM" ]; then
  TG17="$("$TGEOM" plan-schedule 8 2 17 17 8 3)"
  TG16="$("$TGEOM" plan-schedule 8 2 16 16 8 3)"
  check_ok "cross-check tensor_geom plan-schedule L_min 49->46" 'printf "%s\n" "$TG17" | grep -q "L_min=49" && printf "%s\n" "$TG16" | grep -q "L_min=46"'
fi

# NC4: 1-bit tamper on transient .sp copy must fail payload FNV-1a verification (original untouched!)
TMP_TAMPER="$RUN_DIR/_tmp_nc_tamper.sp"
cp "$SP_MERGED" "$TMP_TAMPER"
printf '\001' | dd of="$TMP_TAMPER" bs=1 seek=100 count=1 conv=notrunc 2>/dev/null
A_TAMP="$(taskset -c 0-5,9-12 "$BIN" audit-sp "$CK" "$TMP_TAMPER" tamper_nc)"
rm -f "$TMP_TAMPER"
check_ok "NC4: 1-bit tamper on transient .sp copy caught (payload_fnv_ok=0)" 'printf "%s\n" "$A_TAMP" | grep -q "payload_fnv_ok=0"'

echo "=== 3. STEP B: INTERNAL FEATURE AUDIT BEFORE W_O & W_D (80 ZERO-CONFOUND PROMPTS) ==="
B_OUT="$(taskset -c 0-5,9-12 "$BIN" audit-features "$CK" "$SP_MERGED" "$MERGES" "$PROMPTS")"
printf "%s\n" "$B_OUT" | grep -v "^PROMPT_FEAT"
check_ok "Step B FFN_PRE_WD alive, high-rank, zero output leak -> CLASS_2_DORMANT" 'printf "%s\n" "$B_OUT" | grep -q "TAXONOMY_VERDICT	max_delta_out_l2=0.000000.*class_id=2	class_name=CLASS_2_DORMANT"'
check_ok "Step B Task 0 Boolean equiv 100% linear separability in ATTN & FFN" 'printf "%s\n" "$B_OUT" | grep -q "LINEAR_SEP	task=0.*attn_probe_held=1000.*ffn_probe_held=1000"'

echo "=== 4. STEPS C & D: REVERSIBLE RANK-1 WIRING, 21 NEG CONTROLS & BIT-EXACT ROLLBACK ==="
CD_OUT="$(taskset -c 0-5,9-12 "$BIN" wire-rank1 "$CK" "$SP_MERGED" "$MERGES" "$PROMPTS" 0 "$RUN_DIR/_tmp_test_delta.omrd01" "$RUN_DIR/_tmp_test_t0")"
rm -f "$RUN_DIR/_tmp_test_delta.omrd01"
printf "%s\n" "$CD_OUT" | grep -E "^(TOP_DORMANT_NEURON|arm|baseline_zero_wd|rank1_single_feat|ctrl_sign_flip|ablation_multifeat_k4|disk_uncached_r1|ROLLBACK_AUDIT)"
check_ok "Step C/D rank1_single_feat positive shift + 0 retention flips + 0.000000 retention drift" 'printf "%s\n" "$CD_OUT" | grep -q "^rank1_single_feat	1	481	4.000000.*	900	500	600	400	0.039336	0.032983	1000	0	0.000000	0.000000"'
check_ok "NC5: ctrl_sign_flip reverses margin symmetrically (-0.226531, held_pos=200)" 'printf "%s\n" "$CD_OUT" | grep -q "^ctrl_sign_flip	1	481	-4.000000.*	300	200	400	-0.226531"'
RD_BEAT="$(printf "%s\n" "$CD_OUT" | awk -F'\t' '$1 ~ /^ctrl_rand_dir_/ && ($10 + 0) < 0.039336 { c++ } END { print c+0 }')"
check_ok "NC6: rank1_single_feat beats 10/10 matched-norm random direction controls" '[ "$RD_BEAT" -eq 10 ]'
check_ok "Step C/D bidirectional rank-1 k=4 lifts held_acc 400->700 with 0.000000 retention drift" 'printf "%s\n" "$CD_OUT" | grep -q "^ablation_multifeat_k4	4	481	4.000000.*	700	400	1000	0.061618	-1.164757	1000	0	0.000000	0.000000"'
check_ok "Step D disk uncached parity (0 bit diffs) & bit-exact rollback (bit_exact_rollback=1)" 'printf "%s\n" "$CD_OUT" | grep -q "bit_exact_rollback=1	disk_uncached_bit_diffs=0	delta_bytes=3136"'

echo "=== 5. POST-RUN READ-ONLY INVARIANT & COMPACT DISK FOOTPRINT CHECK ==="
POST_CK="$(sha256sum "$CK" | awk '{print $1}')"
POST_MERGES="$(sha256sum "$MERGES" | awk '{print $1}')"
POST_SP="$(sha256sum "$SP_MERGED" | awk '{print $1}')"
check_ok "post-run ck.bin SHA-256 unchanged" '[ "$POST_CK" = "$PIN_CK" ]'
check_ok "post-run merges4096.bin SHA-256 unchanged" '[ "$POST_MERGES" = "$PIN_MERGES" ]'
check_ok "post-run merged_rh_ns_orth.sp SHA-256 unchanged" '[ "$POST_SP" = "$PIN_MERGED_SP" ]'

LEFTOVER_SP="$(find "$RUN_DIR" -maxdepth 2 -name '*.sp' | wc -l)"
check_ok "zero transient .sp files left in runs/dormant" '[ "$LEFTOVER_SP" -eq 0 ]'

DISK_KB="$(du -sk "$RUN_DIR" | awk '{print $1}')"
echo "  runs/dormant disk usage: ${DISK_KB} KiB (cap: 25600 KiB)"
check_ok "runs/dormant compact (< 25 MiB)" '[ "$DISK_KB" -lt 25600 ]'

check_ok "all 3 canonical TSVs present" '[ -s "$RUN_DIR/dormant_tensors.tsv" ] && [ -s "$RUN_DIR/dormant_features.tsv" ] && [ -s "$RUN_DIR/dormant_rank1_eval.tsv" ]'

echo "=== DORMANT_TEST_SUMMARY PASS=$PASS FAIL=$FAIL ==="
if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
exit 0
