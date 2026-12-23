#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Milestone 0C verification suite (Pure Seeded OM-2 + POSIX sh, zero Python/C/gcc).
# Never writes inside /home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/
# and never reads /home/drakestapleton/work/omega-immortal-sealed/.

set -u

REPO="/home/drakestapleton/workspace/omega-immortal"
RUNS="/home/drakestapleton/work/omega-immortal-runs/0c"
EXP="$RUNS/exp"
TMP="$RUNS/test_0c_tmp"
OMC="/home/drakestapleton/omega-mv/seed/out/omc"
INSP="$HOME/.local/bin/omega-inspector"

ASTRA="/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV"
C5="$ASTRA/wsp-astra-63/frozen/A"
C4="$ASTRA/loop/models/c4/student.omc1"
C3="$ASTRA/loop/models/c3/student.omc1"
RSI="$ASTRA/loop/bin/rsi-raw"
MERGES="$ASTRA/data/merges4096.bin"
Z5P="$ASTRA/wsp-bind-64/cell/library/Z5P.words"
Z3P="$ASTRA/wsp-bind-64/cell/library/Z3P.words"

PIN_OMC="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PIN_C5="063aa2377d560295fb59226ab4373ede85e0ab01c269b3e893edd1c8705d6ed1"
PIN_C4="20646070ce982f7990e2a1c95943940b37f6a7206cbd6361336814ff32a45656"
PIN_C3="43ab0a7994db0d7e1ae50e4bdf2978e1fc47233e916758fc55a2e17905f63a9f"
PIN_RSI="bfa23dd2b1bcfc550d99a7c44d4fde07a644071b3dc056ccb336d0e4fc747ed9"
PIN_MERGES="4fd61161e6903eb75b0c0ba427b010ab5de4977e1a920be788366f811446c996"

PASS=0
FAIL=0

ok() {
  PASS=$((PASS + 1))
  printf "PASS  %s\n" "$1"
}

fail() {
  FAIL=$((FAIL + 1))
  printf "FAIL  %s\n" "$1"
}

check_sha() {
  label="$1"
  path="$2"
  want="$3"
  got=$(sha256sum "$path" 2>/dev/null | awk '{print $1}')
  if [ "$got" = "$want" ]; then
    ok "$label ($got)"
  else
    fail "$label (got=$got want=$want)"
  fi
}

flip_byte() {
  src="$1"
  dst="$2"
  off="$3"
  cp "$src" "$dst"
  b=$(od -An -tu1 -j "$off" -N 1 "$src" | tr -d ' \n')
  nb=$(( (b + 1) % 256 ))
  oct=$(printf "%03o" "$nb")
  printf "\\$oct" | dd of="$dst" bs=1 seek="$off" count=1 conv=notrunc 2>/dev/null
}

rm -rf "$TMP"
mkdir -p "$TMP" "$REPO/build"

# 1. Immutable parent & toolchain PIN checks BEFORE run
check_sha "pre_pin_omc" "$OMC" "$PIN_OMC"
check_sha "pre_pin_c5_frozen_A" "$C5" "$PIN_C5"
check_sha "pre_pin_c4" "$C4" "$PIN_C4"
check_sha "pre_pin_c3" "$C3" "$PIN_C3"
check_sha "pre_pin_rsi_raw" "$RSI" "$PIN_RSI"
check_sha "pre_pin_merges4096" "$MERGES" "$PIN_MERGES"

# 2. Pure Seeded OM-2 compilation + omega-inspector --strict CLEAN gate across all 7 M0C sources
for mod in cortex_ir atlas_omia p0c_meaning_vs_op p0c_extract p0c_reconstruct p0c_compose p0c_transfer; do
  src="$REPO/om/$mod.om"
  bin="$REPO/build/$mod"
  first=$(head -n 1 "$src" 2>/dev/null)
  if [ "$first" != "om2" ]; then
    fail "om2_header_$mod (got=$first)"
    continue
  fi
  if timeout 60s taskset -c 0-5,9-12 "$OMC" < "$src" > "$bin.tmp" 2>"$TMP/$mod.err"; then
    chmod +x "$bin.tmp"
    mv -f "$bin.tmp" "$bin"
    ok "compile_$mod"
  else
    rm -f "$bin.tmp"
    fail "compile_$mod ($(cat "$TMP/$mod.err"))"
  fi
  if timeout 60s "$INSP" scan --strict "$src" --json > "$TMP/$mod.insp.json" 2>&1; then
    if grep -q '"verdict":"CLEAN"' "$TMP/$mod.insp.json" && \
       grep -q '"reg_over":0' "$TMP/$mod.insp.json" && \
       grep -q '"decl_after_fn":0' "$TMP/$mod.insp.json"; then
      ok "inspector_strict_clean_$mod"
    else
      fail "inspector_strict_clean_$mod ($(cat "$TMP/$mod.insp.json"))"
    fi
  else
    fail "inspector_strict_clean_$mod (rc!=0)"
  fi
done

# 3. OMUM01 Semantic Identity, Witness, and Astra Z5P/Z3P read-only interop
FP623=$("$REPO/build/cortex_ir" fingerprint-demo 623)
if printf "%s\n" "$FP623" | grep -q "SEMANTIC_ID_MATCH	YES" && \
   printf "%s\n" "$FP623" | grep -q "RIVAL_DISTINCT	YES" && \
   printf "%s\n" "$FP623" | grep -q "94318b8e3f80a147c363b906044481ae0c9502563332d428e9741e25336cd84c" && \
   printf "%s\n" "$FP623" | grep -q "WITNESS	m=623	a=16	b=0	tgt=0	riv=16	diff=16"; then
  ok "omum01_semantic_id_m623_and_witness"
else
  fail "omum01_semantic_id_m623_and_witness ($FP623)"
fi

FP2=$("$REPO/build/cortex_ir" fingerprint-demo 2)
if printf "%s\n" "$FP2" | grep -q "WITNESS	m=2	a=1	b=0	tgt=0	riv=1	diff=1"; then
  ok "omum01_astra_canonical_witness_m2"
else
  fail "omum01_astra_canonical_witness_m2 ($FP2)"
fi

if "$REPO/build/cortex_ir" bind-words "$EXP/omum/m1.omum01" "$TMP/m1_z5p.omum01" 11 1229 43 "$Z5P" >/dev/null 2>&1 && \
   "$REPO/build/cortex_ir" verify "$TMP/m1_z5p.omum01" >/dev/null 2>&1 && \
   "$REPO/build/cortex_ir" inspect "$TMP/m1_z5p.omum01" | grep -q "BINDING	layer=11	neuron=1229	bits_up=28635	bits_down=29505	locked=43"; then
  ok "omum01_astra_z5p_words_bind_verify"
else
  fail "omum01_astra_z5p_words_bind_verify"
fi

if "$REPO/build/cortex_ir" bind-words "$EXP/omum/m1.omum01" "$TMP/m1_z3p.omum01" 11 3612 48 "$Z3P" >/dev/null 2>&1 && \
   "$REPO/build/cortex_ir" verify "$TMP/m1_z3p.omum01" >/dev/null 2>&1 && \
   "$REPO/build/cortex_ir" inspect "$TMP/m1_z3p.omum01" | grep -q "BINDING	layer=11	neuron=3612	bits_up=28909	bits_down=29393	locked=48"; then
  ok "omum01_astra_z3p_words_bind_verify"
else
  fail "omum01_astra_z3p_words_bind_verify"
fi

# 4. Verify all 7 live OMUM01 contracts & bindings from Milestone 0C Steps 1-5
for omf in m1 m2 m1_rebuilt_c5 m2_rebuilt_c5 composed_c5 m2_transfer_c3 m1_transfer_c4; do
  if "$REPO/build/cortex_ir" verify "$EXP/omum/$omf.omum01" >/dev/null 2>&1; then
    ok "live_omum01_verify_$omf"
  else
    fail "live_omum01_verify_$omf"
  fi
done

# 5. OMUM01 fail-closed negative controls (1-bit flip, truncation, >128B prefix overflow)
flip_byte "$EXP/omum/m1_rebuilt_c5.omum01" "$TMP/m1_tamper.omum01" 500
"$REPO/build/cortex_ir" verify "$TMP/m1_tamper.omum01" >/dev/null 2>&1
rc=$?
if [ "$rc" -eq 65 ]; then
  ok "neg_ctrl_omum01_1bit_tamper_rejected"
else
  fail "neg_ctrl_omum01_1bit_tamper_rejected (rc=$rc)"
fi

dd if="$EXP/omum/m1.omum01" of="$TMP/m1_trunc.omum01" bs=1 count=1000 2>/dev/null
"$REPO/build/cortex_ir" verify "$TMP/m1_trunc.omum01" >/dev/null 2>&1
rc=$?
if [ "$rc" -eq 65 ]; then
  ok "neg_ctrl_omum01_truncation_rejected"
else
  fail "neg_ctrl_omum01_truncation_rejected (rc=$rc)"
fi

printf "1\t1\t266\t297\tnote test|fn solve a ulong to ulong|\t%s\n" \
  "01234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890" \
  > "$TMP/overflow_probe.tsv"
"$REPO/build/cortex_ir" build "$TMP/overflow.omum01" 2 0 1 266 297 10000 "$PIN_C5" overflow-test "$TMP/overflow_probe.tsv" "$EXP/omum/m2_neurons.tsv" >/dev/null 2>&1
rc=$?
if [ "$rc" -eq 65 ]; then
  ok "neg_ctrl_omum01_prefix_overflow_rejected"
else
  fail "neg_ctrl_omum01_prefix_overflow_rejected (rc=$rc)"
fi

# 6. Verdict integrity gate (all 15 live dev scores PASS + truncated & misgraded negative controls REJECTED)
ALL_VERD_OK=1
for d in c5_base c4_base c3_base dmg_m1_v2 dmg_m2_v2 dmg_both dmg_rand68 recon_m1 recon_m1_negE recon_m2 comp_naive comp_omia c4_dmg_m1 c4_transfer_m1 c3_transfer_m2; do
  if ! "$REPO/build/cortex_ir" check-verdict "$EXP/eval/$d/score.txt" 24 "$EXP/eval/$d" "$EXP/dev/tasks.om" >/dev/null 2>&1; then
    ALL_VERD_OK=0
    fail "live_verdict_check_$d"
  fi
done
if [ "$ALL_VERD_OK" -eq 1 ]; then
  ok "live_verdict_check_all_15_dev_evals"
fi

head -n 10 "$EXP/eval/c5_base/score.txt" > "$TMP/trunc_score.txt"
"$REPO/build/cortex_ir" check-verdict "$TMP/trunc_score.txt" 24 "$EXP/eval/c5_base" "$EXP/dev/tasks.om" >/dev/null 2>&1
rc=$?
if [ "$rc" -eq 65 ]; then
  ok "neg_ctrl_truncated_verdict_rejected"
else
  fail "neg_ctrl_truncated_verdict_rejected (rc=$rc)"
fi

sed 's/^R d-1 mask_outer_and wrong$/R d-1 mask_outer_and pass/' "$EXP/eval/dmg_m1_v2/score.txt" > "$TMP/misgraded_m1.txt"
"$REPO/build/cortex_ir" check-verdict "$TMP/misgraded_m1.txt" 24 "$EXP/eval/dmg_m1_v2" "$EXP/dev/tasks.om" >/dev/null 2>&1
rc=$?
if [ "$rc" -eq 65 ]; then
  ok "neg_ctrl_misgraded_m1_answer_rejected"
else
  fail "neg_ctrl_misgraded_m1_answer_rejected (rc=$rc)"
fi

sed 's/^R d-7 array_count wrong$/R d-7 array_count pass/' "$EXP/eval/dmg_m2_v2/score.txt" > "$TMP/misgraded_m2.txt"
"$REPO/build/cortex_ir" check-verdict "$TMP/misgraded_m2.txt" 24 "$EXP/eval/dmg_m2_v2" "$EXP/dev/tasks.om" >/dev/null 2>&1
rc=$?
if [ "$rc" -eq 65 ]; then
  ok "neg_ctrl_misgraded_m2_answer_rejected"
else
  fail "neg_ctrl_misgraded_m2_answer_rejected (rc=$rc)"
fi

# 7. OMIA01 Explicit Cumulative Interference Atlas (verify + predictive gain + negative controls)
ATLAS="$EXP/atlas/m0c_atlas.omia01"
if "$REPO/build/atlas_omia" verify "$ATLAS" >/dev/null 2>&1; then
  ok "omia01_live_atlas_verify"
else
  fail "omia01_live_atlas_verify"
fi

CAL=$("$REPO/build/atlas_omia" calibration "$ATLAS" 6 2>&1)
rc=$?
if [ "$rc" -eq 0 ] && \
   printf "%s\n" "$CAL" | grep -q "status=IMPROVED" && \
   printf "%s\n" "$CAL" | grep -q "success=7	partial=6	null=3	failure=2"; then
  ok "omia01_calibration_improved_and_all_4_outcome_classes"
else
  fail "omia01_calibration_improved_and_all_4_outcome_classes (rc=$rc out=$CAL)"
fi

flip_byte "$ATLAS" "$TMP/atlas_tamper_hdr.omia01" 40
"$REPO/build/atlas_omia" verify "$TMP/atlas_tamper_hdr.omia01" >/dev/null 2>&1
rc=$?
if [ "$rc" -eq 65 ]; then
  ok "neg_ctrl_omia01_header_1bit_tamper_rejected"
else
  fail "neg_ctrl_omia01_header_1bit_tamper_rejected (rc=$rc)"
fi

flip_byte "$ATLAS" "$TMP/atlas_tamper_rec.omia01" 300
"$REPO/build/atlas_omia" verify "$TMP/atlas_tamper_rec.omia01" >/dev/null 2>&1
rc=$?
if [ "$rc" -eq 65 ]; then
  ok "neg_ctrl_omia01_record_1bit_tamper_rejected"
else
  fail "neg_ctrl_omia01_record_1bit_tamper_rejected (rc=$rc)"
fi

dd if="$ATLAS" of="$TMP/atlas_trunc.omia01" bs=1 count=500 2>/dev/null
"$REPO/build/atlas_omia" verify "$TMP/atlas_trunc.omia01" >/dev/null 2>&1
rc=$?
if [ "$rc" -eq 65 ]; then
  ok "neg_ctrl_omia01_truncation_rejected"
else
  fail "neg_ctrl_omia01_truncation_rejected (rc=$rc)"
fi

# 8. Meaning-vs-Outermost-Operator-vs-Surface-Syntax outputs verified
if grep -q "CLASSIFICATION	ckpt=C5	neuron_regime=OUTERMOST_OPERATOR_SPELLING	layer_split=NO" "$RUNS/meaning_vs_op/c5_n1229.tsv" && \
   grep -q "CLASSIFICATION	ckpt=C3	neuron_regime=OUTERMOST_OPERATOR_SPELLING	layer_split=NO" "$RUNS/meaning_vs_op/c3_n3612.tsv"; then
  ok "meaning_vs_op_c5_and_c3_verdicts_present"
else
  fail "meaning_vs_op_c5_and_c3_verdicts_present"
fi

# 9. Tokenizer helper sanity check (Pure OM-2 p0c_extract tokid)
TK_AND=$("$REPO/build/p0c_extract" tokid "$MERGES" " and" | awk '{print $2}')
TK_S=$("$REPO/build/p0c_extract" tokid "$MERGES" " s" | awk '{print $2}')
if [ "$TK_AND" = "482" ] && [ "$TK_S" = "266" ]; then
  ok "p0c_extract_tokid_and482_s266"
else
  fail "p0c_extract_tokid_and482_s266 (and=$TK_AND s=$TK_S)"
fi

# 10. Immutable parent PIN checks AFTER all tests
check_sha "post_pin_c5_frozen_A" "$C5" "$PIN_C5"
check_sha "post_pin_c4" "$C4" "$PIN_C4"
check_sha "post_pin_c3" "$C3" "$PIN_C3"

rm -rf "$TMP"

printf "M0C_TESTS_SUMMARY pass=%d fail=%d\n" "$PASS" "$FAIL"
if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
exit 0
