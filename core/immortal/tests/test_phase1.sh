#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Phase 1 verification suite (Pure Seeded OM-2 + POSIX sh, zero Python/C/gcc).
# Never writes inside /home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/
# and never reads /home/drakestapleton/work/omega-immortal-sealed/.

set -u

REPO="/home/drakestapleton/workspace/omega-immortal"
P1="/home/drakestapleton/work/omega-immortal-runs/phase1"
DEV0C="/home/drakestapleton/work/omega-immortal-runs/0c/exp/dev"
TMP="$P1/test_phase1_tmp"
OMC="/home/drakestapleton/omega-mv/seed/out/omc"
INSP="$HOME/.local/bin/omega-inspector"

ASTRA="/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV"
C5="$ASTRA/wsp-astra-63/frozen/A"
RSI="$ASTRA/loop/bin/rsi-raw"
MERGES="$ASTRA/data/merges4096.bin"

PIN_OMC="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PIN_C5="063aa2377d560295fb59226ab4373ede85e0ab01c269b3e893edd1c8705d6ed1"
PIN_RSI="bfa23dd2b1bcfc550d99a7c44d4fde07a644071b3dc056ccb336d0e4fc747ed9"
PIN_MERGES="4fd61161e6903eb75b0c0ba427b010ab5de4977e1a920be788366f811446c996"

SEM_ID_8="915284e861d84865fffbb8ad7b5defc7cc71b72b52a26ba5d1136fddfe0beaa4"
SEM_ID_32="748f07b4a3fcfad00da78c997d455b925960997341a3a16a79c012f2f724f54a"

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
check_sha "pre_pin_rsi_raw" "$RSI" "$PIN_RSI"
check_sha "pre_pin_merges4096" "$MERGES" "$PIN_MERGES"

# 2. Pure Seeded OM-2 compilation + omega-inspector --strict CLEAN on Phase 1 owned sources
for mod in cortex_ir p1_primitives p1_sort_synth; do
  src="$REPO/om/$mod.om"
  bin="$TMP/$mod"
  if timeout 60s "$OMC" < "$src" > "$bin" 2>"$TMP/$mod.err"; then
    chmod +x "$bin"
    ok "compile_$mod"
  else
    fail "compile_$mod ($(cat "$TMP/$mod.err"))"
  fi
  if timeout 60s "$INSP" scan --strict "$src" --json > "$TMP/$mod.insp" 2>&1 && grep -q '"verdict":"CLEAN"' "$TMP/$mod.insp"; then
    ok "inspector_clean_$mod"
  else
    fail "inspector_clean_$mod ($(cat "$TMP/$mod.insp"))"
  fi
done

# 3. Wave 1 PAT-005 guardrail: OMUM01 v2 >= 1024 B prefix horizon + overflow negative control
for prim in iteration array_index comparison conditional_branch memory_mutation; do
  f="$P1/primitives/$prim.omum01"
  if out=$("$TMP/cortex_ir" verify "$f" 2>&1) && echo "$out" | grep -q "OMUM01_VERIFY_OK" && \
     ins=$("$TMP/cortex_ir" inspect "$f" 2>&1) && echo "$ins" | grep -q "ver=2" && echo "$ins" | grep -q "prefix_cap=1024"; then
    ok "prim_omum01_v2_$prim"
  else
    fail "prim_omum01_v2_$prim"
  fi
done

PFX512=$(printf 'a%.0s' $(seq 1 512))
PFX1025=$(printf 'a%.0s' $(seq 1 1025))
printf "1\t0\t867\t300\tnote synthetic 512b horizon test|fn solve a edit ulong 8 n ulong to void|\t%s\n" "$PFX512" > "$TMP/p512.tsv"
printf "1\t0\t867\t300\tnote synthetic 1025b overflow test|fn solve a edit ulong 8 n ulong to void|\t%s\n" "$PFX1025" > "$TMP/p1025.tsv"

if "$TMP/cortex_ir" build-v2 "$TMP/v2_512.omum01" 10 0 5 867 300 1000 "$PIN_C5" "pat005_512b" "$TMP/p512.tsv" "$P1/primitives/neurons_iteration.tsv" >/dev/null 2>&1 && \
   "$TMP/cortex_ir" verify "$TMP/v2_512.omum01" | grep -q "OMUM01_VERIFY_OK"; then
  ok "pat005_v2_512b_prefix_pass"
else
  fail "pat005_v2_512b_prefix_pass"
fi

"$TMP/cortex_ir" build-v2 "$TMP/v2_1025.omum01" 10 0 5 867 300 1000 "$PIN_C5" "pat005_overflow" "$TMP/p1025.tsv" "$P1/primitives/neurons_iteration.tsv" >/dev/null 2>&1
if [ "$?" -eq 65 ]; then
  ok "nc_pat005_1025b_overflow_rejected (rc=65)"
else
  fail "nc_pat005_1025b_overflow_rejected"
fi

flip_byte "$P1/primitives/iteration.omum01" "$TMP/prim_tamper.omum01" 64
if "$TMP/cortex_ir" verify "$TMP/prim_tamper.omum01" >/dev/null 2>&1; then
  fail "nc_omum01_v2_tamper_rejected"
else
  ok "nc_omum01_v2_tamper_rejected"
fi

# 4. Amendment #3 Isolation: 1A vs 1B manifest & leakage negative controls
if "$REPO/build/contract-check" check-phase1 "$P1/1a/manifest_1a.kv" "$REPO/PIN" >/dev/null 2>&1; then
  ok "manifest_1a_valid"
else
  fail "manifest_1a_valid"
fi

if "$REPO/build/contract-check" check-phase1 "$P1/1b/manifest_1b.kv" "$REPO/PIN" >/dev/null 2>&1; then
  ok "manifest_1b_valid"
else
  fail "manifest_1b_valid"
fi

B_PROMPTS_OK=1
for k in 1 2 3 4 5 6; do
  line=$(head -n 1 "$P1/1b/prompts/prompt-b-$k" | sed 's/^note //')
  sed "s|^prompt_spec=.*|prompt_spec=$line|" "$P1/1b/manifest_1b.kv" > "$TMP/m1b_p$k.kv"
  if ! "$REPO/build/contract-check" check-phase1 "$TMP/m1b_p$k.kv" "$REPO/PIN" >/dev/null 2>&1; then
    B_PROMPTS_OK=0
  fi
done
if [ "$B_PROMPTS_OK" -eq 1 ]; then
  ok "branch_1b_all6_prompts_zero_leakage"
else
  fail "branch_1b_all6_prompts_zero_leakage"
fi

# 1B leakage negative controls
sed 's|^prompt_spec=.*|prompt_spec=Sort array by compare and swap of pairs.|' "$P1/1b/manifest_1b.kv" > "$TMP/m1b_bad_swap.kv"
if "$REPO/build/contract-check" check-phase1 "$TMP/m1b_bad_swap.kv" "$REPO/PIN" >/dev/null 2>&1; then
  fail "nc_1b_swap_leak_rejected"
else
  ok "nc_1b_swap_leak_rejected"
fi

sed 's|^prompt_spec=.*|prompt_spec=Use bubble passes to produce a non-decreasing array.|' "$P1/1b/manifest_1b.kv" > "$TMP/m1b_bad_bubble.kv"
if "$REPO/build/contract-check" check-phase1 "$TMP/m1b_bad_bubble.kv" "$REPO/PIN" >/dev/null 2>&1; then
  fail "nc_1b_bubble_leak_rejected"
else
  ok "nc_1b_bubble_leak_rejected"
fi

sed 's|^examples_count=0|examples_count=1|' "$P1/1b/manifest_1b.kv" > "$TMP/m1b_bad_ex.kv"
if "$REPO/build/contract-check" check-phase1 "$TMP/m1b_bad_ex.kv" "$REPO/PIN" >/dev/null 2>&1; then
  fail "nc_1b_examples_nonzero_rejected"
else
  ok "nc_1b_examples_nonzero_rejected"
fi

sed 's|^gradients_used=0|gradients_used=1|' "$P1/1b/manifest_1b.kv" > "$TMP/m1b_bad_grad.kv"
if "$REPO/build/contract-check" check-phase1 "$TMP/m1b_bad_grad.kv" "$REPO/PIN" >/dev/null 2>&1; then
  fail "nc_1b_gradients_nonzero_rejected"
else
  ok "nc_1b_gradients_nonzero_rejected"
fi

sed 's|^sealed_custody_isolated=1|sealed_custody_isolated=0|' "$P1/1b/manifest_1b.kv" > "$TMP/m1b_bad_custody.kv"
if "$REPO/build/contract-check" check-phase1 "$TMP/m1b_bad_custody.kv" "$REPO/PIN" >/dev/null 2>&1; then
  fail "nc_1b_custody_breach_rejected"
else
  ok "nc_1b_custody_breach_rejected"
fi

# 5. Compact OMDL01 Delta Integrity (< 1 MiB) + Tamper/Truncation Negative Controls
if out=$("$TMP/p1_primitives" check-delta "$P1/1a/delta_1a.omdl01" 2>&1) && echo "$out" | grep -q "OMDL01_VERIFY_OK" && echo "$out" | grep -q "n_neurons=14"; then
  ok "delta_1a_verify_ok"
else
  fail "delta_1a_verify_ok"
fi

if out=$("$TMP/p1_primitives" check-delta "$P1/1b/delta_1b.omdl01" 2>&1) && echo "$out" | grep -q "OMDL01_VERIFY_OK" && echo "$out" | grep -q "n_neurons=5"; then
  ok "delta_1b_verify_ok"
else
  fail "delta_1b_verify_ok"
fi

if out=$("$TMP/p1_primitives" check-delta "$P1/1a/delta_1a_naive_v3.omdl01" 2>&1) && echo "$out" | grep -q "OMDL01_VERIFY_OK"; then
  ok "delta_1a_naive_verify_ok"
else
  fail "delta_1a_naive_verify_ok"
fi

SZ1A=$(wc -c < "$P1/1a/delta_1a.omdl01" | tr -d ' ')
SZ1B=$(wc -c < "$P1/1b/delta_1b.omdl01" | tr -d ' ')
if [ "$SZ1A" -lt 1048576 ] && [ "$SZ1B" -lt 1048576 ]; then
  ok "deltas_compact_under_1mib (1a=${SZ1A}B 1b=${SZ1B}B)"
else
  fail "deltas_compact_under_1mib (1a=${SZ1A}B 1b=${SZ1B}B)"
fi

flip_byte "$P1/1a/delta_1a.omdl01" "$TMP/d1a_hdr_tamper.omdl01" 32
if "$TMP/p1_primitives" check-delta "$TMP/d1a_hdr_tamper.omdl01" >/dev/null 2>&1; then
  fail "nc_delta_1a_header_tamper_rejected"
else
  ok "nc_delta_1a_header_tamper_rejected"
fi

flip_byte "$P1/1a/delta_1a.omdl01" "$TMP/d1a_wt_tamper.omdl01" 512
if "$TMP/p1_primitives" check-delta "$TMP/d1a_wt_tamper.omdl01" >/dev/null 2>&1; then
  fail "nc_delta_1a_weight_tamper_rejected"
else
  ok "nc_delta_1a_weight_tamper_rejected"
fi

flip_byte "$P1/1b/delta_1b.omdl01" "$TMP/d1b_tamper.omdl01" 256
if "$TMP/p1_primitives" check-delta "$TMP/d1b_tamper.omdl01" >/dev/null 2>&1; then
  fail "nc_delta_1b_tamper_rejected"
else
  ok "nc_delta_1b_tamper_rejected"
fi

dd if="$P1/1a/delta_1a.omdl01" of="$TMP/d1a_trunc.omdl01" bs=1 count=$((SZ1A - 1)) 2>/dev/null
if "$TMP/p1_primitives" check-delta "$TMP/d1a_trunc.omdl01" >/dev/null 2>&1; then
  fail "nc_delta_1a_truncated_rejected"
else
  ok "nc_delta_1a_truncated_rejected"
fi

# 6. Held-out 1A Sorting Verification (6/6 len=8 & len=32, inspector CLEAN, canonical semantic_id)
P8_OK=0
P32_OK=0
INSP_SORT_OK=0
for k in 1 2 3 4 5 6; do
  ans="$P1/1a/eval_sort_v5/answer-s-$k"
  if "$TMP/p1_sort_synth" gen-harness "$ans" 8 "$TMP/s8_$k.om" >/dev/null 2>&1 && \
     timeout 60s "$OMC" < "$TMP/s8_$k.om" > "$TMP/s8_$k.bin" 2>/dev/null; then
    chmod +x "$TMP/s8_$k.bin"
    if out8=$(timeout 30s "$TMP/s8_$k.bin" 2>&1) && echo "$out8" | grep -q "cases=12/12" && echo "$out8" | grep -q "semantic_id=$SEM_ID_8"; then
      P8_OK=$((P8_OK + 1))
    fi
    if timeout 60s "$INSP" scan --strict "$TMP/s8_$k.om" --json | grep -q '"verdict":"CLEAN"'; then
      INSP_SORT_OK=$((INSP_SORT_OK + 1))
    fi
  fi
  if "$TMP/p1_sort_synth" gen-harness "$ans" 32 "$TMP/s32_$k.om" >/dev/null 2>&1 && \
     timeout 60s "$OMC" < "$TMP/s32_$k.om" > "$TMP/s32_$k.bin" 2>/dev/null; then
    chmod +x "$TMP/s32_$k.bin"
    if out32=$(timeout 30s "$TMP/s32_$k.bin" 2>&1) && echo "$out32" | grep -q "cases=12/12" && echo "$out32" | grep -q "semantic_id=$SEM_ID_32"; then
      P32_OK=$((P32_OK + 1))
    fi
  fi
done
[ "$P8_OK" -eq 6 ] && ok "1a_held_out_sort_len8_6of6_semid" || fail "1a_held_out_sort_len8_6of6_semid ($P8_OK/6)"
[ "$P32_OK" -eq 6 ] && ok "1a_held_out_sort_len32_6of6_semid" || fail "1a_held_out_sort_len32_6of6_semid ($P32_OK/6)"
[ "$INSP_SORT_OK" -eq 6 ] && ok "1a_held_out_sort_inspector_clean_6of6" || fail "1a_held_out_sort_inspector_clean_6of6 ($INSP_SORT_OK/6)"

# Negative controls: broken sorts MUST emit DISTINGUISHING_WITNESS with exact failure code
cat <<'EOF' > "$TMP/bad_zero.om"
for i ulong n
put a i 0
end
end
EOF
cat <<'EOF' > "$TMP/bad_noop.om"
end
EOF
cat <<'EOF' > "$TMP/bad_tail.om"
put a 7 999
end
EOF
cat <<'EOF' > "$TMP/bad_signed.om"
for i ulong n
for j ulong n
if gt j i
if gt bitcast long get a i bitcast long get a j
s = get a i
put a i get a j
put a j s
end
end
end
end
end
EOF

check_broken_sort() {
  label="$1"
  body="$2"
  want_rc="$3"
  want_inv="$4"
  "$TMP/p1_sort_synth" gen-harness "$body" 8 "$TMP/$label.om" >/dev/null 2>&1
  timeout 60s "$OMC" < "$TMP/$label.om" > "$TMP/$label.bin" 2>/dev/null
  chmod +x "$TMP/$label.bin"
  out=$(timeout 30s "$TMP/$label.bin" 2>&1)
  rc=$?
  if [ "$rc" -eq "$want_rc" ] && echo "$out" | grep -q "DISTINGUISHING_WITNESS" && echo "$out" | grep -q "inv=$want_inv"; then
    ok "$label (rc=$rc inv=$want_inv)"
  else
    fail "$label (got_rc=$rc want_rc=$want_rc out=$out)"
  fi
}

check_broken_sort "nc_sort_zero_fill_witness" "$TMP/bad_zero.om" 30 "FAIL_PERMUTATION"
check_broken_sort "nc_sort_noop_witness" "$TMP/bad_noop.om" 20 "FAIL_SORTEDNESS"
check_broken_sort "nc_sort_tail_clobber_witness" "$TMP/bad_tail.om" 10 "FAIL_TAIL_CLOBBER"
check_broken_sort "nc_sort_signed_u64_extreme_witness" "$TMP/bad_signed.om" 20 "FAIL_SORTEDNESS"
check_broken_sort "nc_1b_b1_closed_diag_witness" "$P1/1b/witnesses/b1_closed_diag.om" 30 "FAIL_PERMUTATION"

# 7. Per-Arm Retention (PAT-006) + Fail-Closed Verdict Audit
if "$TMP/cortex_ir" check-verdict "$P1/1a/eval_ret_v5/score.txt" 24 "$P1/1a/eval_ret_v5" "$DEV0C/tasks.om" | grep -q "VERDICT_CHECK_OK" && \
   grep -q "^SCORE tasks 24 pass 24 " "$P1/1a/eval_ret_v5/score.txt"; then
  ok "1a_retention_24of24_verdict_ok"
else
  fail "1a_retention_24of24_verdict_ok"
fi

if "$TMP/cortex_ir" check-verdict "$P1/1b/eval_ret/score.txt" 24 "$P1/1b/eval_ret" "$DEV0C/tasks.om" | grep -q "VERDICT_CHECK_OK" && \
   grep -q "^SCORE tasks 24 pass 24 " "$P1/1b/eval_ret/score.txt"; then
  ok "1b_retention_24of24_verdict_ok"
else
  fail "1b_retention_24of24_verdict_ok"
fi

if "$TMP/cortex_ir" check-verdict "$P1/1a/eval_ret_naive/score.txt" 24 "$P1/1a/eval_ret_naive" "$DEV0C/tasks.om" | grep -q "VERDICT_CHECK_OK" && \
   grep -q "^SCORE tasks 24 pass 0 " "$P1/1a/eval_ret_naive/score.txt"; then
  ok "nc_1a_naive_collapse_0of24_verdict_ok"
else
  fail "nc_1a_naive_collapse_0of24_verdict_ok"
fi

sed 's/^R d-1 mask_outer_and noend$/R d-1 mask_outer_and pass/' "$P1/1a/eval_ret_naive/score.txt" > "$TMP/fake_score.txt"
if "$TMP/cortex_ir" check-verdict "$TMP/fake_score.txt" 24 "$P1/1a/eval_ret_naive" "$DEV0C/tasks.om" >/dev/null 2>&1; then
  fail "nc_fake_verdict_rejected"
else
  ok "nc_fake_verdict_rejected"
fi

# 8. OMIA01 Cumulative Atlas, Signed OMCR01 Ledger, TSVs & Disk Safety (0 .omc1 copies)
if "$REPO/build/atlas_omia" verify "$P1/phase1_atlas.omia01" | grep -q "OMIA01_VERIFY_OK"; then
  ok "omia01_phase1_atlas_verify"
else
  fail "omia01_phase1_atlas_verify"
fi

if out=$("$REPO/build/atlas_omia" calibration "$P1/phase1_atlas.omia01" 6 2>&1) && echo "$out" | grep -q "status=IMPROVED"; then
  ok "omia01_calib_split6_improved"
else
  fail "omia01_calib_split6_improved"
fi

if out=$("$REPO/build/atlas_omia" calibration "$P1/phase1_atlas.omia01" 18 2>&1) && echo "$out" | grep -q "status=IMPROVED"; then
  ok "omia01_calib_split18_phase1_improved"
else
  fail "omia01_calib_split18_phase1_improved"
fi

flip_byte "$P1/phase1_atlas.omia01" "$TMP/atlas_tamper.omia01" 200
if "$REPO/build/atlas_omia" verify "$TMP/atlas_tamper.omia01" >/dev/null 2>&1; then
  fail "nc_omia01_tamper_rejected"
else
  ok "nc_omia01_tamper_rejected"
fi

if out=$("$REPO/build/crumb_ledger" verify "$P1/phase1_crumbs.oml" "$P1/phase1_key.bin" 2>&1) && echo "$out" | grep -q "CRUMB_VERIFY_PASS" && echo "$out" | grep -q "refusals=4"; then
  ok "omcr01_phase1_refusals_verify"
else
  fail "omcr01_phase1_refusals_verify"
fi

flip_byte "$P1/phase1_crumbs.oml" "$TMP/crumbs_tamper.oml" 100
if "$REPO/build/crumb_ledger" verify "$TMP/crumbs_tamper.oml" "$P1/phase1_key.bin" >/dev/null 2>&1; then
  fail "nc_omcr01_tamper_rejected"
else
  ok "nc_omcr01_tamper_rejected"
fi

if [ -s "$P1/phase1_atlas_dump.tsv" ] && [ -s "$P1/phase1_stage_metrics.tsv" ] && [ -s "$P1/phase1_primitives_summary.tsv" ]; then
  ok "phase1_machine_tsvs_present"
else
  fail "phase1_machine_tsvs_present"
fi

OMC1_CNT=$(find "$P1" -name '*.omc1' -o -name '*.omc1.*' | wc -l | tr -d ' ')
if [ "$OMC1_CNT" -eq 0 ]; then
  ok "disk_safety_zero_omc1_copies"
else
  fail "disk_safety_zero_omc1_copies (found=$OMC1_CNT)"
fi

rm -rf "$TMP"

# 9. Immutable parent & toolchain PIN checks AFTER run
check_sha "post_pin_omc" "$OMC" "$PIN_OMC"
check_sha "post_pin_c5_frozen_A" "$C5" "$PIN_C5"
check_sha "post_pin_rsi_raw" "$RSI" "$PIN_RSI"
check_sha "post_pin_merges4096" "$MERGES" "$PIN_MERGES"

printf "PHASE1_TESTS_SUMMARY pass=%d fail=%d\n" "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
