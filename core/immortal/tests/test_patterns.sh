#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Pure Seeded OM-2 Pattern Discovery & OMPT01 v4 verification suite (Wave 1..3 + Dormant; zero C/gcc/Python).
# Strictly read-only on Astra/0c/phase1..5/dormant runs and Qwen/merged_rh_ns_orth.sp; never opens omega-immortal-sealed/.

set -u

REPO="/home/drakestapleton/workspace/omega-immortal"
RUNS0C="/home/drakestapleton/work/omega-immortal-runs/0c"
RUNSP1="/home/drakestapleton/work/omega-immortal-runs/phase1"
RUNSP2="/home/drakestapleton/work/omega-immortal-runs/phase2"
RUNSP3="/home/drakestapleton/work/omega-immortal-runs/phase3"
RUNSDM="/home/drakestapleton/work/omega-immortal-runs/dormant"
RUNSP4="/home/drakestapleton/work/omega-immortal-runs/phase4"
RUNSP5="/home/drakestapleton/work/omega-immortal-runs/phase5"
EVDIR="$REPO/docs/evidence"
MVO="$RUNS0C/meaning_vs_op"
ATLAS0C="$RUNS0C/exp/atlas/m0c_atlas_dump.tsv"
ATLASP1="$RUNSP1/phase1_atlas_dump.tsv"
STAGESP1="$RUNSP1/phase1_stage_metrics.tsv"
PRIMSP1="$RUNSP1/phase1_primitives_summary.tsv"
QWENMVO="$RUNSP2/qwen_meaning_vs_op.tsv"
P2ROS="$RUNSP2/phase2_rosetta_controls.tsv"
P2EXP="$RUNSP2/qwen_dev_experts.tsv"
ATLASP2="$RUNSP2/phase2_atlas_dump.tsv"
S6="$EVDIR/m0c_step6_summary.tsv"
P1S="$EVDIR/p1_sealed_summary.tsv"
P2S="$EVDIR/p2_sealed_summary.tsv"
OBSV4="$EVDIR/v4_observed.tsv"
OMC="/home/drakestapleton/omega-mv/seed/out/omc"
INSP="$HOME/.local/bin/omega-inspector"
LINT="/home/drakestapleton/workspace/omega-harness/cli/dist/receipt-lint-cli.js"
C5="/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/wsp-astra-63/frozen/A"
QWEN_LFS="/home/drakestapleton/models/qwen3.6-35b-a3b-fp8-95a723d0/.lfs-sha256"
MERGED_SP="/home/drakestapleton/work/omega_principia_1/strands/merged_rh_ns_orth.sp"

PIN_OMC="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PIN_C5="063aa2377d560295fb59226ab4373ede85e0ab01c269b3e893edd1c8705d6ed1"
PIN_QWEN_LFS="69e59015a6f6d1c1f168ff2ee229da34b46b1f5242e1fbae0d5bb190ed3860c7"
PIN_MERGED="7c2834bb5e83d47bc20ca416b6120fc70e329094cceaad8bd54dbfd4bd6d5341"

TMP="/tmp/test_patterns_$$"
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

# 1. Pre-run immutable PIN & read-only source hashes
check_sha "pre_pin_omc" "$OMC" "$PIN_OMC"
check_sha "pre_pin_c5_frozen_A" "$C5" "$PIN_C5"
check_sha "pre_pin_qwen_lfs_manifest" "$QWEN_LFS" "$PIN_QWEN_LFS"
check_sha "pre_pin_merged_rh_ns_orth_sp" "$MERGED_SP" "$PIN_MERGED"
PRE_P3G=$(sha256sum "$RUNSP3/phase3_tensor_geom.tsv" | awk '{print $1}')
PRE_DMFT=$(sha256sum "$RUNSDM/dormant_features.tsv" | awk '{print $1}')
PRE_P4C=$(sha256sum "$RUNSP4/phase4_cure_metrics.tsv" | awk '{print $1}')
PRE_P5R=$(sha256sum "$RUNSP5/phase5_rtl_parity.tsv" | awk '{print $1}')

# 2. Pure Seeded OM-2 compile & strict omega-inspector audit
if [ "$(head -n 1 "$REPO/om/pattern_miner.om")" = "om2" ]; then
  ok "om2_header_pattern_miner"
else
  fail "om2_header_pattern_miner"
fi

if timeout 60s taskset -c 0-5,9-12 "$OMC" < "$REPO/om/pattern_miner.om" > "$REPO/build/pattern_miner.tmp" 2>"$TMP/omc.err"; then
  chmod +x "$REPO/build/pattern_miner.tmp"
  mv -f "$REPO/build/pattern_miner.tmp" "$REPO/build/pattern_miner"
  ok "compile_pattern_miner"
else
  rm -f "$REPO/build/pattern_miner.tmp"
  fail "compile_pattern_miner ($(cat "$TMP/omc.err"))"
fi

if timeout 60s "$INSP" scan --strict "$REPO/om/pattern_miner.om" --json > "$TMP/pm.insp.json" 2>&1 && \
   grep -q '"verdict":"CLEAN"' "$TMP/pm.insp.json" && \
   grep -q '"reg_over":0' "$TMP/pm.insp.json" && \
   grep -q '"decl_after_fn":0' "$TMP/pm.insp.json" && \
   grep -q '"witt_xor_guard":0' "$TMP/pm.insp.json"; then
  ok "inspector_strict_clean_pattern_miner"
else
  fail "inspector_strict_clean_pattern_miner ($(cat "$TMP/pm.insp.json"))"
fi

if OMEGA_INSPECTOR_STRICT=1 sh /home/drakestapleton/workspace/omega-harness/scripts/check-omega-inspector.sh "$REPO/om/pattern_miner.om" > "$TMP/hook.out" 2>&1 && \
   grep -q "clean=1 advisory=0 blocked=0" "$TMP/hook.out"; then
  ok "check_omega_inspector_hook_zero_advisory"
else
  fail "check_omega_inspector_hook_zero_advisory ($(cat "$TMP/hook.out"))"
fi

BIN="$REPO/build/pattern_miner"

# 3. Built-in negative controls self-test (15/15)
VCOUT=$(timeout 60s taskset -c 0-5,9-12 "$BIN" verify-controls 2>&1)
VCRC=$?
if [ "$VCRC" -eq 0 ] && printf "%s\n" "$VCOUT" | grep -q "VERIFY_CONTROLS_PASS	passed=15	failed=0"; then
  ok "builtin_verify_controls_15_of_15"
else
  fail "builtin_verify_controls_15_of_15 (rc=$VCRC out=$VCOUT)"
fi

# 4. Backward-compatible Wave 1 (mine-0c), Phase 1 (mine-p1), Phase 2 (pack-ompt-p2), Phase 3+Dormant (pack-ompt-p3d)
MDEV=$(timeout 60s taskset -c 0-5,9-12 "$BIN" mine-0c "$MVO" "$ATLAS0C" "$TMP/patterns_dev.tsv" 2>&1)
if [ "$?" -eq 0 ] && printf "%s\n" "$MDEV" | grep -q "pat001=OPERATOR_FIRST	pat004=DETECTED	pat006=NOT_DETECTED	mae_cold=255	mae_atlas=65	mae_improve_pct=74"; then
  ok "live_mine_0c_wave1_backward_compat"
else
  fail "live_mine_0c_wave1_backward_compat ($MDEV)"
fi

PK1=$(timeout 60s taskset -c 0-5,9-12 "$BIN" pack-ompt-p1 "$MVO" "$ATLASP1" "$STAGESP1" "$PRIMSP1" "$S6" "$P1S" "$TMP/pre_p1.ompt01" 2>&1)
if [ "$?" -eq 0 ] && printf "%s\n" "$PK1" | grep -q "OMPT01_PACK_OK	bytes=2400	patterns=14	edges=16"; then
  ok "ompt01_pack_p1_backward_compat_2400B"
else
  fail "ompt01_pack_p1_backward_compat_2400B ($PK1)"
fi

PK2=$(timeout 60s taskset -c 0-5,9-12 "$BIN" pack-ompt-p2 "$MVO" "$ATLASP1" "$STAGESP1" "$PRIMSP1" "$S6" "$P1S" "$QWENMVO" "$P2ROS" "$P2EXP" "$ATLASP2" "$P2S" "$TMP/pre_p2.ompt01" 2>&1)
if [ "$?" -eq 0 ] && printf "%s\n" "$PK2" | grep -q "OMPT01_PACK_OK	bytes=3232	patterns=19	edges=22"; then
  ok "ompt01_pack_p2_backward_compat_3232B"
else
  fail "ompt01_pack_p2_backward_compat_3232B ($PK2)"
fi

PK3D=$(timeout 60s taskset -c 0-5,9-12 "$BIN" pack-ompt-p3d "$MVO" "$RUNSP1" "$RUNSP2" "$RUNSP3" "$RUNSDM" "$EVDIR" "$TMP/pre_p3d.ompt01" 2>&1)
if [ "$?" -eq 0 ] && printf "%s\n" "$PK3D" | grep -q "OMPT01_PACK_OK	bytes=3936	patterns=23	edges=28"; then
  ok "ompt01_pack_p3d_3936B"
else
  fail "ompt01_pack_p3d_3936B ($PK3D)"
fi

# 5. Live full OMPT01 v4 (Wave 1..3 + Dormant: 27 patterns, 34 edges, 4640 B < 5 KiB, 9-Class Lattice, 9-Level Ladder)
MV4=$(timeout 60s taskset -c 0-5,9-12 "$BIN" mine-v4 "$MVO" "$RUNSP1" "$RUNSP2" "$RUNSP3" "$RUNSDM" "$RUNSP4" "$RUNSP5" "$EVDIR" "$TMP/v4_pre.tsv" 2>&1)
if [ "$?" -eq 0 ] && \
   printf "%s\n" "$MV4" | grep -q "MINE_V4_OK	patterns=27	edges=34	pat024=DETECTED	pat025=DETECTED	pat026=DETECTED	pat027=DETECTED	mae_improve_pct=67"; then
  ok "live_mine_v4_27_patterns_34_edges_67pct_63run_mae"
else
  fail "live_mine_v4_27_patterns_34_edges_67pct_63run_mae ($MV4)"
fi

PKOUT=$(timeout 60s taskset -c 0-5,9-12 "$BIN" pack-ompt-v4 "$MVO" "$RUNSP1" "$RUNSP2" "$RUNSP3" "$RUNSDM" "$RUNSP4" "$RUNSP5" "$EVDIR" "$TMP/pre.ompt01" 2>&1)
if [ "$?" -eq 0 ] && printf "%s\n" "$PKOUT" | grep -q "OMPT01_PACK_OK	bytes=4640	patterns=27	edges=34"; then
  ok "ompt01_pack_v4_under_6kib_4640B"
else
  fail "ompt01_pack_v4_under_6kib_4640B ($PKOUT)"
fi

GROUT=$(timeout 60s taskset -c 0-5,9-12 "$BIN" grade-ompt "$TMP/pre.ompt01" "$OBSV4" "$TMP/graded.ompt01" 2>&1)
if [ "$?" -eq 0 ] && printf "%s\n" "$GROUT" | grep -q "OMPT01_GRADE_OK	graded=25	confirmed=21	partial=2	refuted=2"; then
  ok "ompt01_grade_v4_21conf_2part_2refuted"
else
  fail "ompt01_grade_v4_21conf_2part_2refuted ($GROUT)"
fi

if cmp -s "$TMP/graded.ompt01" "$EVDIR/patterns.ompt01"; then
  ok "ompt01_committed_binary_reproducible_bit_exact"
else
  fail "ompt01_committed_binary_reproducible_bit_exact"
fi

VOUT=$(timeout 60s taskset -c 0-5,9-12 "$BIN" verify-ompt "$EVDIR/patterns.ompt01" 2>&1)
if [ "$?" -eq 0 ] && \
   printf "%s\n" "$VOUT" | grep -q "OMPT01_VERIFY_OK	bytes=4640	patterns=27	edges=34" && \
   printf "%s\n" "$VOUT" | grep -q "id=PAT-002.*pred_verdict=REFUTED	pred_milli=4	obs_milli=14	nec=3	lvl=4" && \
   printf "%s\n" "$VOUT" | grep -q "id=PAT-010.*pred_verdict=CONFIRMED	pred_milli=1500	obs_milli=1000	nec=4	lvl=6" && \
   printf "%s\n" "$VOUT" | grep -q "id=PAT-014.*gr_code=14	gr_param=15000	pred_verdict=CONFIRMED	pred_milli=1000	obs_milli=1000	nec=7	lvl=6" && \
   printf "%s\n" "$VOUT" | grep -q "id=PAT-018.*gr_code=18	gr_param=2	pred_verdict=REFUTED	pred_milli=900	obs_milli=0	nec=4	lvl=6" && \
   printf "%s\n" "$VOUT" | grep -q "id=PAT-020.*gr_code=20	gr_param=43	pred_verdict=CONFIRMED	pred_milli=250	obs_milli=43	nec=9	lvl=8" && \
   printf "%s\n" "$VOUT" | grep -q "id=PAT-021.*gr_code=21	gr_param=1000	pred_verdict=CONFIRMED	pred_milli=1000	obs_milli=1000	nec=9	lvl=8" && \
   printf "%s\n" "$VOUT" | grep -q "id=PAT-022.*gr_code=22	gr_param=22	pred_verdict=CONFIRMED	pred_milli=3	obs_milli=3	nec=2	lvl=7" && \
   printf "%s\n" "$VOUT" | grep -q "id=PAT-023.*gr_code=23	gr_param=700	pred_verdict=CONFIRMED	pred_milli=600	obs_milli=700	nec=2	lvl=7" && \
   printf "%s\n" "$VOUT" | grep -q "id=PAT-024.*gr_code=24	gr_param=14719	pred_verdict=CONFIRMED	pred_milli=1000	obs_milli=1000	nec=7	lvl=6" && \
   printf "%s\n" "$VOUT" | grep -q "id=PAT-025.*gr_code=25	gr_param=2	pred_verdict=PARTIAL	pred_milli=900	obs_milli=1000	nec=4	lvl=6" && \
   printf "%s\n" "$VOUT" | grep -q "id=PAT-026.*gr_code=26	gr_param=1	pred_verdict=CONFIRMED	pred_milli=1000	obs_milli=1000	nec=9	lvl=9" && \
   printf "%s\n" "$VOUT" | grep -q "id=PAT-027.*gr_code=27	gr_param=27	pred_verdict=CONFIRMED	pred_milli=27	obs_milli=27	nec=9	lvl=9"; then
  ok "ompt01_verify_decoded_v4_lattice_ladder_and_verdicts"
else
  fail "ompt01_verify_decoded_v4_lattice_ladder_and_verdicts"
fi

timeout 60s taskset -c 0-5,9-12 "$BIN" export-tsv "$EVDIR/patterns.ompt01" "$TMP/patterns_sync.tsv" >/dev/null 2>&1
if cmp -s "$TMP/patterns_sync.tsv" "$EVDIR/patterns.tsv"; then
  ok "patterns_tsv_synced_bit_exact_with_ompt01"
else
  fail "patterns_tsv_synced_bit_exact_with_ompt01"
fi

CPOUT=$(timeout 60s taskset -c 0-5,9-12 "$BIN" check-pred "$EVDIR/patterns.tsv" "$OBSV4" 2>&1)
CPRC=$?
if [ "$CPRC" -eq 1 ] && \
   printf "%s\n" "$CPOUT" | grep -q "GRADE	PAT-014	PHASE4:pat014_norm_capped_ret_cut_milli	obs=1000	rule=EQ:1000	PRED_STATUS=CONFIRMED" && \
   printf "%s\n" "$CPOUT" | grep -q "GRADE	PAT-018	PHASE2:pat018_sealed_bidir_top1_milli	obs=0	rule=GE:900	PRED_STATUS=REFUTED" && \
   printf "%s\n" "$CPOUT" | grep -q "GRADE	PAT-025	PHASE4:pat025_rank2_indented_bidir_milli	obs=1000	rule=GE:900	PRED_STATUS=PARTIAL" && \
   printf "%s\n" "$CPOUT" | grep -q "CHECK_PRED_SUMMARY	graded=25	confirmed=21	partial=2	refuted=2	ungraded=2"; then
  ok "check_pred_v4_live_21conf_2part_2refuted_2prereg"
else
  fail "check_pred_v4_live_21conf_2part_2refuted_2prereg (rc=$CPRC out=$CPOUT)"
fi

# 6. Self-verifying Pure-OM-2 native data module export (om/patterns_data.om) + bit-exact parity
timeout 60s taskset -c 0-5,9-12 "$BIN" export-om "$EVDIR/patterns.ompt01" "$TMP/patterns_data.om" >/dev/null 2>&1
if cmp -s "$TMP/patterns_data.om" "$REPO/om/patterns_data.om"; then
  ok "export_om_reproducible_bit_exact"
else
  fail "export_om_reproducible_bit_exact"
fi

if timeout 60s "$INSP" scan --strict "$REPO/om/patterns_data.om" --json > "$TMP/pd.insp.json" 2>&1 && \
   grep -q '"verdict":"CLEAN"' "$TMP/pd.insp.json" && \
   grep -q '"reg_over":0' "$TMP/pd.insp.json" && \
   grep -q '"spill_regs":0' "$TMP/pd.insp.json" && \
   grep -q '"witt_xor_guard":0' "$TMP/pd.insp.json"; then
  ok "inspector_strict_clean_patterns_data_om"
else
  fail "inspector_strict_clean_patterns_data_om ($(cat "$TMP/pd.insp.json"))"
fi

if timeout 60s taskset -c 0-5,9-12 "$OMC" < "$REPO/om/patterns_data.om" > "$REPO/build/patterns_data.tmp" 2>"$TMP/pd.err"; then
  chmod +x "$REPO/build/patterns_data.tmp"
  mv -f "$REPO/build/patterns_data.tmp" "$REPO/build/patterns_data"
  ok "compile_patterns_data_om"
else
  rm -f "$REPO/build/patterns_data.tmp"
  fail "compile_patterns_data_om ($(cat "$TMP/pd.err"))"
fi

OMPT_SHA=$(sha256sum "$EVDIR/patterns.ompt01" | awk '{print $1}')
PDOUT=$(timeout 60s taskset -c 0-5,9-12 "$REPO/build/patterns_data" 2>&1)
PDRC=$?
if [ "$PDRC" -eq 0 ] && \
   printf "%s\n" "$PDOUT" | grep -q "OMPT01_DATA_SELF_VERIFY PASS n_patterns=27 n_edges=34 total_bytes=4640 gr5_param=1024 gr6_param=1 gr7_param=1 gr14_param=15000 gr15_param=15 gr16_param=256 gr17_param=21 gr18_param=2 gr19_param=495 gr20_param=43 gr21_param=1000 gr22_param=22 gr23_param=700 nec22=2 nec23=2 gr24_param=14719 gr25_param=2 gr26_param=1 gr27_param=27 lvl27=9" && \
   printf "%s\n" "$PDOUT" | grep -q "file_sha256=$OMPT_SHA"; then
  ok "patterns_data_self_verify_v4_bit_exact_sha256_lattice_ladder"
else
  fail "patterns_data_self_verify_v4_bit_exact_sha256_lattice_ladder (rc=$PDRC out=$PDOUT want=$OMPT_SHA)"
fi

sed 's/put ompt_words 10 ulong 0x\(.\)/put ompt_words 10 ulong 0xf/' "$REPO/om/patterns_data.om" > "$TMP/tampered_data.om"
if cmp -s "$TMP/tampered_data.om" "$REPO/om/patterns_data.om"; then
  sed 's/put ompt_words 10 ulong 0x\(.\)/put ompt_words 10 ulong 0x0/' "$REPO/om/patterns_data.om" > "$TMP/tampered_data.om"
fi
if timeout 60s taskset -c 0-5,9-12 "$OMC" < "$TMP/tampered_data.om" > "$TMP/tampered_data" 2>/dev/null; then
  chmod +x "$TMP/tampered_data"
  timeout 60s taskset -c 0-5,9-12 "$TMP/tampered_data" >/dev/null 2>&1
  if [ "$?" -eq 65 ]; then
    ok "neg_ctrl_patterns_data_om_1bit_tamper_rejected_rc65"
  else
    fail "neg_ctrl_patterns_data_om_1bit_tamper_rejected_rc65"
  fi
else
  fail "neg_ctrl_patterns_data_om_1bit_tamper_compile"
fi

# 7. Wave 1 + Phase 1 + Phase 2 File-Level Negative Controls
mkdir -p "$TMP/mvo_meaning"
cat > "$TMP/mvo_meaning/synth_meaning.tsv" << 'EOF'
MEANING_VS_OP_PROBE	ckpt=C5	neuron=9999
idx	arm	var	mask	top_tok	m_native	m_patched	patch_delta	n_pre_relu	n_act	native_n_act
0	1	0	623	482	10.000	18.000	8.000	8.400	8.400	0.000
1	2	0	623	482	9.500	17.500	8.000	8.100	8.100	0.000
2	3	2	623	297	-5.000	-5.000	0.000	-0.500	0.000	0.000
LAYER_COSINE	depth	cos_a1_a2_meaning	cos_a2_a3_op	cos_a1_a3_diff	cos_phrase	cos_swap	layer_regime
9	0.910	0.660	0.620	0.930	0.940	MEANING_CLUSTER
19	0.920	0.640	0.610	0.940	0.950	MEANING_CLUSTER
CLASSIFICATION	ckpt=C5	neuron_regime=SEMANTIC_REPRESENTATION	layer_split=NO	phrase_shift_milli=100	swap_shift_milli=100
EOF
timeout 60s taskset -c 0-5,9-12 "$BIN" mine-0c "$TMP/mvo_meaning" "$ATLAS0C" "$TMP/out_meaning.tsv" >/dev/null 2>&1
if grep -q "^PAT-001	MEANING_FIRST	MEANING_CLUSTERED_INVARIANT	" "$TMP/out_meaning.tsv" && grep -q "^PAT-007	NOT_DETECTED	" "$TMP/out_meaning.tsv"; then
  ok "neg_ctrl_synthetic_meaning_tsv_flips_pat001_and_pat007"
else
  fail "neg_ctrl_synthetic_meaning_tsv_flips_pat001_and_pat007"
fi

cat > "$TMP/flat_atlas.tsv" << 'EOF'
run_id	step	outcome	ckpt	d1_pos	d2_dest	d3_sh	d4_red	d5_ctx	d6_dep	d7_rec	pred_cold	pred_atlas	flips	gains	label
1	2	1	5	0	0	0	0	0	0	0	0	0	0	0	flat_1
2	2	1	5	0	0	0	0	0	0	0	0	0	0	0	flat_2
3	2	1	5	0	0	0	0	0	0	0	0	0	0	0	flat_3
4	2	1	5	0	0	0	0	0	0	0	0	0	0	0	flat_4
5	3	1	5	0	0	0	0	0	0	0	0	0	0	0	flat_5
6	4	1	5	0	0	0	0	0	0	0	0	0	0	0	flat_6
7	4	1	5	0	0	0	0	0	0	0	0	0	0	0	flat_7
8	5	1	5	0	0	0	0	0	0	0	0	0	0	0	flat_8
EOF
timeout 60s taskset -c 0-5,9-12 "$BIN" mine-0c "$MVO" "$TMP/flat_atlas.tsv" "$TMP/out_flat.tsv" >/dev/null 2>&1
if grep -q "^PAT-002	NOT_DETECTED	" "$TMP/out_flat.tsv" && grep -q "^PAT-004	NOT_DETECTED	" "$TMP/out_flat.tsv" && grep -q "^PAT-008	NOT_DETECTED	" "$TMP/out_flat.tsv"; then
  ok "neg_ctrl_flat_zero_atlas_fails_pat002_to_pat008"
else
  fail "neg_ctrl_flat_zero_atlas_fails_pat002_to_pat008"
fi

awk -F'\t' 'BEGIN{OFS="\t"} /^MEANING_VS_OP_PROBE/{blk=($3=="mode=guided_omega"?1:0);print;next} blk==1 && NF==12 && $1!="idx"{$9="1.000";$11="211";print;next} blk==1 && NF==7 && $1=="1"{$5="-1.400";print;next} blk==1 && NF==7 && $1=="2"{$5="-1.350";print;next} blk==1 && NF==8 && $1!="depth"{$3="0.960";$4="0.962";$5="0.960";$8="MIXED_OR_TIE";print;next} blk==1 && /^CLASSIFICATION/{$8="phrase_shift_milli=250";$9="swap_shift_milli=100";print;next} {print}' "$QWENMVO" > "$TMP/qwen_nc.tsv"
timeout 60s taskset -c 0-5,9-12 "$BIN" mine-p2 "$MVO" "$ATLASP1" "$STAGESP1" "$PRIMSP1" "$S6" "$P1S" "$TMP/qwen_nc.tsv" "$P2ROS" "$P2EXP" "$ATLASP2" "$P2S" "$TMP/out_p2_nc1.tsv" >/dev/null 2>&1
if grep -q "^PAT-015	NOT_DETECTED	" "$TMP/out_p2_nc1.tsv" && grep -q "^PAT-019	NOT_DETECTED	" "$TMP/out_p2_nc1.tsv"; then
  ok "neg_ctrl_p2_flat_qwen_and_symmetric_swap_refute_pat015_pat019"
else
  fail "neg_ctrl_p2_flat_qwen_and_symmetric_swap_refute_pat015_pat019"
fi

# 8. Wave 3 + Dormant File-Level Negative Controls (PAT-020..PAT-027 + fail-closed truncations)
mkdir -p "$TMP/p3_nc" "$TMP/dm_nc" "$TMP/p4_nc" "$TMP/p5_nc"
ln -s "$RUNSP3/phase3_atlas_dump.tsv" "$TMP/p3_nc/"
awk -F'\t' 'BEGIN{OFS="\t"} $1=="Phase1_14stage_sort_1A_mean"{$9="15000"} {print}' "$RUNSP3/phase3_tensor_geom.tsv" > "$TMP/p3_nc/phase3_tensor_geom.tsv"
awk -F'\t' 'BEGIN{OFS="\t"} NR>1{$8="1000"} {print}' "$RUNSP3/phase3_circuits_manifest.tsv" > "$TMP/p3_nc/phase3_circuits_manifest.tsv"
cp "$RUNSP3/phase3_meaning_gate.tsv" "$TMP/p3_nc/phase3_meaning_gate.tsv"
timeout 60s taskset -c 0-5,9-12 "$BIN" mine-v4 "$MVO" "$RUNSP1" "$RUNSP2" "$TMP/p3_nc" "$RUNSDM" "$RUNSP4" "$RUNSP5" "$EVDIR" "$TMP/out_p3_nc.tsv" >/dev/null 2>&1
if grep -q "^PAT-020	NOT_DETECTED	" "$TMP/out_p3_nc.tsv" && grep -q "^PAT-021	NOT_DETECTED	" "$TMP/out_p3_nc.tsv"; then
  ok "neg_ctrl_p3_bad_hull_and_pretrained_circuit_refute_pat020_pat021"
else
  fail "neg_ctrl_p3_bad_hull_and_pretrained_circuit_refute_pat020_pat021"
fi

awk -F'\t' 'BEGIN{OFS="\t"} $1=="merged_rh_ns_orth" && $3=="W_O"{$6="147456"} {print}' "$RUNSDM/dormant_tensors.tsv" > "$TMP/dm_nc/dormant_tensors.tsv"
cp "$RUNSDM/dormant_siblings_cmp.tsv" "$TMP/dm_nc/dormant_siblings_cmp.tsv"
awk -F'\t' 'BEGIN{OFS="\t"} /^TAXONOMY_VERDICT/{$7="class_id=1"} {print}' "$RUNSDM/dormant_features.tsv" > "$TMP/dm_nc/dormant_features.tsv"
cp "$RUNSDM/dormant_rank1_eval.tsv" "$TMP/dm_nc/dormant_rank1_eval.tsv"
timeout 60s taskset -c 0-5,9-12 "$BIN" mine-v4 "$MVO" "$RUNSP1" "$RUNSP2" "$RUNSP3" "$TMP/dm_nc" "$RUNSP4" "$RUNSP5" "$EVDIR" "$TMP/out_dm_nc.tsv" >/dev/null 2>&1
if grep -q "^PAT-022	NOT_DETECTED	" "$TMP/out_dm_nc.tsv" && grep -q "^PAT-023	NOT_DETECTED	" "$TMP/out_dm_nc.tsv"; then
  ok "neg_ctrl_dormant_active_wo_and_class1_refute_pat022_pat023"
else
  fail "neg_ctrl_dormant_active_wo_and_class1_refute_pat022_pat023"
fi

awk -F'\t' 'BEGIN{OFS="\t"} $2=="p4_normcap_v2"{$4="25005"} $2=="p4_rank2_rev_indented"{$5="1"} {print}' "$RUNSP4/phase4_cure_metrics.tsv" > "$TMP/p4_nc/phase4_cure_metrics.tsv"
ln -s "$RUNSP5/phase5_atlas_dump.tsv" "$TMP/p5_nc/"
awk -F'\t' 'BEGIN{OFS="\t"} NR==2{$10="MISMATCH"} {print}' "$RUNSP5/phase5_rtl_parity.tsv" > "$TMP/p5_nc/phase5_rtl_parity.tsv"
cp "$RUNSP5/phase5_3arm_eval.tsv" "$TMP/p5_nc/phase5_3arm_eval.tsv"
awk -F'\t' 'BEGIN{OFS="\t"} NR==2{$6="0"} {print}' "$RUNSP5/phase5_pipeline_eval.tsv" > "$TMP/p5_nc/phase5_pipeline_eval.tsv"
timeout 60s taskset -c 0-5,9-12 "$BIN" mine-v4 "$MVO" "$RUNSP1" "$RUNSP2" "$RUNSP3" "$RUNSDM" "$TMP/p4_nc" "$TMP/p5_nc" "$EVDIR" "$TMP/out_p45_nc.tsv" >/dev/null 2>&1
if grep -q "^PAT-024	NOT_DETECTED	" "$TMP/out_p45_nc.tsv" && \
   grep -q "^PAT-025	NOT_DETECTED	" "$TMP/out_p45_nc.tsv" && \
   grep -q "^PAT-026	NOT_DETECTED	" "$TMP/out_p45_nc.tsv" && \
   grep -q "^PAT-027	NOT_DETECTED	" "$TMP/out_p45_nc.tsv"; then
  ok "neg_ctrl_p4_p5_bad_norm_rank_pipe_rtl_refute_pat024_to_pat027"
else
  fail "neg_ctrl_p4_p5_bad_norm_rank_pipe_rtl_refute_pat024_to_pat027"
fi

# Fail-closed truncations across Phase 3, Dormant, Phase 4, Phase 5
head -n 3 "$RUNSP3/phase3_tensor_geom.tsv" | cut -f1-5 > "$TMP/p3_nc/phase3_tensor_geom.tsv"
timeout 60s taskset -c 0-5,9-12 "$BIN" mine-v4 "$MVO" "$RUNSP1" "$RUNSP2" "$TMP/p3_nc" "$RUNSDM" "$RUNSP4" "$RUNSP5" "$EVDIR" "$TMP/bad_v4a.tsv" >/dev/null 2>&1
if [ "$?" -eq 65 ]; then ok "neg_ctrl_truncated_p3_geom_tsv_rc65"; else fail "neg_ctrl_truncated_p3_geom_tsv_rc65"; fi

head -n 5 "$RUNSDM/dormant_rank1_eval.tsv" > "$TMP/dm_nc/dormant_rank1_eval.tsv"
timeout 60s taskset -c 0-5,9-12 "$BIN" mine-v4 "$MVO" "$RUNSP1" "$RUNSP2" "$RUNSP3" "$TMP/dm_nc" "$RUNSP4" "$RUNSP5" "$EVDIR" "$TMP/bad_v4b.tsv" >/dev/null 2>&1
if [ "$?" -eq 65 ]; then ok "neg_ctrl_truncated_dormant_rank1_tsv_rc65"; else fail "neg_ctrl_truncated_dormant_rank1_tsv_rc65"; fi

head -n 3 "$RUNSP4/phase4_cure_metrics.tsv" > "$TMP/p4_nc/phase4_cure_metrics.tsv"
timeout 60s taskset -c 0-5,9-12 "$BIN" mine-v4 "$MVO" "$RUNSP1" "$RUNSP2" "$RUNSP3" "$RUNSDM" "$TMP/p4_nc" "$RUNSP5" "$EVDIR" "$TMP/bad_v4c.tsv" >/dev/null 2>&1
if [ "$?" -eq 65 ]; then ok "neg_ctrl_truncated_p4_cures_tsv_rc65"; else fail "neg_ctrl_truncated_p4_cures_tsv_rc65"; fi

head -n 3 "$RUNSP5/phase5_rtl_parity.tsv" > "$TMP/p5_nc/phase5_rtl_parity.tsv"
timeout 60s taskset -c 0-5,9-12 "$BIN" mine-v4 "$MVO" "$RUNSP1" "$RUNSP2" "$RUNSP3" "$RUNSDM" "$RUNSP4" "$TMP/p5_nc" "$EVDIR" "$TMP/bad_v4d.tsv" >/dev/null 2>&1
if [ "$?" -eq 65 ]; then ok "neg_ctrl_truncated_p5_rtl_tsv_rc65"; else fail "neg_ctrl_truncated_p5_rtl_tsv_rc65"; fi

# 9. OMPT01 v4 binary tamper & truncation fail-closed controls (4640 B)
cat > "$TMP/refuted_obs.tsv" << 'EOF'
pattern_id	pred_target	observed_val	note
PAT-001	M0C_STEP6:pat001_arm2_collapse_milli	100	deliberate_falsification_control
EOF
RFOUT=$(timeout 60s taskset -c 0-5,9-12 "$BIN" check-pred "$EVDIR/patterns.tsv" "$TMP/refuted_obs.tsv" 2>&1)
if [ "$?" -eq 1 ] && printf "%s\n" "$RFOUT" | grep -q "PRED_STATUS=REFUTED"; then
  ok "neg_ctrl_check_pred_refutes_falsified_observation"
else
  fail "neg_ctrl_check_pred_refutes_falsified_observation"
fi

flip_byte "$EVDIR/patterns.ompt01" "$TMP/tamper_hdr.ompt01" 24
timeout 60s taskset -c 0-5,9-12 "$BIN" verify-ompt "$TMP/tamper_hdr.ompt01" >/dev/null 2>&1
if [ "$?" -eq 65 ]; then ok "neg_ctrl_ompt01_1bit_header_flip_rc65"; else fail "neg_ctrl_ompt01_1bit_header_flip_rc65"; fi

flip_byte "$EVDIR/patterns.ompt01" "$TMP/tamper_pay.ompt01" 200
timeout 60s taskset -c 0-5,9-12 "$BIN" verify-ompt "$TMP/tamper_pay.ompt01" >/dev/null 2>&1
if [ "$?" -eq 65 ]; then ok "neg_ctrl_ompt01_1bit_payload_flip_rc65"; else fail "neg_ctrl_ompt01_1bit_payload_flip_rc65"; fi

timeout 60s taskset -c 0-5,9-12 "$BIN" export-om "$TMP/tamper_pay.ompt01" "$TMP/bad_exp.om" >/dev/null 2>&1
if [ "$?" -eq 65 ]; then ok "neg_ctrl_ompt01_export_om_refuses_tampered_rc65"; else fail "neg_ctrl_ompt01_export_om_refuses_tampered_rc65"; fi

flip_byte "$EVDIR/patterns.ompt01" "$TMP/tamper_sha.ompt01" 4632
timeout 60s taskset -c 0-5,9-12 "$BIN" verify-ompt "$TMP/tamper_sha.ompt01" >/dev/null 2>&1
if [ "$?" -eq 65 ]; then ok "neg_ctrl_ompt01_1bit_digest_flip_rc65"; else fail "neg_ctrl_ompt01_1bit_digest_flip_rc65"; fi

head -c 4639 "$EVDIR/patterns.ompt01" > "$TMP/trunc.ompt01"
timeout 60s taskset -c 0-5,9-12 "$BIN" verify-ompt "$TMP/trunc.ompt01" >/dev/null 2>&1
if [ "$?" -eq 65 ]; then ok "neg_ctrl_ompt01_1byte_truncation_rc65"; else fail "neg_ctrl_ompt01_1byte_truncation_rc65"; fi

cp "$EVDIR/patterns.ompt01" "$TMP/trail.ompt01"
printf "X" >> "$TMP/trail.ompt01"
timeout 60s taskset -c 0-5,9-12 "$BIN" verify-ompt "$TMP/trail.ompt01" >/dev/null 2>&1
if [ "$?" -eq 65 ]; then ok "neg_ctrl_ompt01_trailing_byte_rc65"; else fail "neg_ctrl_ompt01_trailing_byte_rc65"; fi

# 10. Receipt linter & zero em/en dash hygiene
if timeout 60s node "$LINT" all "$REPO/spec/OMPT01.md" "$REPO/docs/PATTERNS.md" > "$TMP/lint.out" 2>&1; then
  ok "receipt_lint_all_ompt01_and_patterns_md"
else
  fail "receipt_lint_all_ompt01_and_patterns_md ($(cat "$TMP/lint.out"))"
fi

if grep -nP '[\x{2013}\x{2014}]' "$REPO/spec/OMPT01.md" "$REPO/docs/PATTERNS.md" > "$TMP/dash.out" 2>&1; then
  fail "zero_em_en_dashes_docs ($(cat "$TMP/dash.out"))"
else
  ok "zero_em_en_dashes_docs"
fi

# 11. Post-run read-only integrity check across C5, Qwen LFS, merged_rh_ns_orth.sp, and Wave 3 TSVs
check_sha "post_pin_c5_frozen_A" "$C5" "$PIN_C5"
check_sha "post_pin_qwen_lfs_manifest" "$QWEN_LFS" "$PIN_QWEN_LFS"
check_sha "post_pin_merged_rh_ns_orth_sp" "$MERGED_SP" "$PIN_MERGED"
check_sha "post_ro_p3_geom_tsv" "$RUNSP3/phase3_tensor_geom.tsv" "$PRE_P3G"
check_sha "post_ro_dm_features_tsv" "$RUNSDM/dormant_features.tsv" "$PRE_DMFT"
check_sha "post_ro_p4_cures_tsv" "$RUNSP4/phase4_cure_metrics.tsv" "$PRE_P4C"
check_sha "post_ro_p5_rtl_tsv" "$RUNSP5/phase5_rtl_parity.tsv" "$PRE_P5R"

rm -rf "$TMP"

printf "PATTERN_TESTS_SUMMARY pass=%d fail=%d\n" "$PASS" "$FAIL"
if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
exit 0
