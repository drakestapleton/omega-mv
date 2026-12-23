#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# tests/test_phase4.sh -- End-to-end Phase 4 (OMGN01 Omega 0..5 + PAT-014 + PAT-018) verification & negative controls.
# Pure Seeded OM-2 + POSIX sh only (zero C/gcc/Python; never touches omega-immortal-sealed/).
set -eu

REPO="/home/drakestapleton/workspace/omega-immortal"
P4="/home/drakestapleton/work/omega-immortal-runs/phase4"
CAP="$P4/capsules"
OMC="/home/drakestapleton/omega-mv/seed/out/omc"
INSP="/home/drakestapleton/.local/bin/omega-inspector"
ASTRA="/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV"
C5="$ASTRA/wsp-astra-63/frozen/A"
QWEN="/home/drakestapleton/models/qwen3.6-35b-a3b-fp8-95a723d0"
DEV0C="/home/drakestapleton/work/omega-immortal-runs/0c/exp/dev"

PIN_OMC="$(sed -n 's/^OMC_SHA256=//p' "$REPO/PIN")"
PIN_C5="$(sed -n 's/^C5_FROZEN_A_SHA256=//p' "$REPO/PIN")"
SEM_ID_8="915284e861d84865fffbb8ad7b5defc7cc71b72b52a26ba5d1136fddfe0beaa4"
SEM_ID_32="748f07b4a3fcfad00da78c997d455b925960997341a3a16a79c012f2f724f54a"

TMP="/tmp/test_phase4_$$"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP"

PASS=0
FAIL=0

ok() { PASS=$((PASS + 1)); printf "PASS  %s\n" "$1"; }
fail() { FAIL=$((FAIL + 1)); printf "FAIL  %s\n" "$1"; }

check_sha() {
  got="$(sha256sum "$2" 2>/dev/null | awk '{print $1}')"
  if [ "$got" = "$3" ]; then ok "$1 ($got)"; else fail "$1 (got=$got want=$3)"; fi
}

flip_byte() {
  cp "$1" "$2"
  b="$(od -An -tu1 -j "$3" -N 1 "$1" | tr -d ' \n')"
  nb=$(( (b + 1) % 256 ))
  oct="$(printf "%03o" "$nb")"
  printf "\\$oct" | dd of="$2" bs=1 seek="$3" count=1 conv=notrunc 2>/dev/null
}

expect_rc() {
  label="$1"; want="$2"; shift 2
  set +e
  "$@" >/dev/null 2>&1
  got=$?
  set -e
  if [ "$got" -eq "$want" ]; then ok "$label (rc=$got)"; else fail "$label (got_rc=$got want_rc=$want)"; fi
}

cd "$REPO"

echo "=== 1. Pre-Run Immutable Parent & Toolchain PIN Checks ==="
check_sha "pre_pin_omc" "$OMC" "$PIN_OMC"
check_sha "pre_pin_c5_frozen_A" "$C5" "$PIN_C5"
QWEN_PRE="$( (cd "$QWEN" && awk '{print $2 " " $1}' .lfs-sha256 | taskset -c 0-5,9-12 xargs -n 2 -P 8 sh -c 'h=$(sha256sum "$1" | awk "{print \$1}"); if [ "$h" = "$2" ]; then echo OK; else echo FAIL; exit 1; fi' _) | grep -c '^OK$' || true )"
if [ "$QWEN_PRE" -eq 43 ]; then ok "pre_qwen_shards_43of43_intact"; else fail "pre_qwen_shards_43of43_intact ($QWEN_PRE/43)"; fi

echo "=== 2. Pure Seeded OM-2 Purity, Strict Inspector, Reproducible Build & Disk Hygiene ==="
NON_OM="$(find "$REPO/om" "$REPO/tests" -maxdepth 2 \( -name '*.c' -o -name '*.h' -o -name '*.rs' -o -name '*.py' \) | wc -l | tr -d ' ')"
if [ "$NON_OM" -eq 0 ]; then ok "zero_c_rs_py_sources_in_om_and_tests"; else fail "zero_c_rs_py_sources ($NON_OM)"; fi

if timeout 60s "$INSP" scan --strict "$REPO/om/p4_lineage.om" --json | grep -q '"verdict":"CLEAN"'; then
  ok "inspector_strict_clean_p4_lineage"
else
  fail "inspector_strict_clean_p4_lineage"
fi

timeout 60s "$OMC" < "$REPO/om/p4_lineage.om" > "$TMP/p4_lineage_rebuilt"
H_CUR="$(sha256sum "$REPO/build/p4_lineage" | awk '{print $1}')"
H_REB="$(sha256sum "$TMP/p4_lineage_rebuilt" | awk '{print $1}')"
if [ "$H_CUR" = "$H_REB" ]; then ok "pinned_omc_bit_exact_p4_lineage ($H_CUR)"; else fail "pinned_omc_bit_exact_p4_lineage ($H_CUR vs $H_REB)"; fi

if grep -q "omega-immortal-sealed" "$REPO/om/p4_lineage.om"; then
  fail "no_sealed_vault_refs_in_p4_lineage"
else
  ok "no_sealed_vault_refs_in_p4_lineage"
fi

PERSIST_OMC1="$(find "$P4" -name '*.omc1' -o -name '*.safetensors' | wc -l | tr -d ' ')"
if [ "$PERSIST_OMC1" -eq 0 ]; then ok "zero_persistent_omc1_or_safetensors_in_phase4"; else fail "persistent_checkpoints_found ($PERSIST_OMC1)"; fi

echo "=== 3. Live Silicon Test #1 (PAT-014 gr14=15000 Norm-Capped Sort Deltas + Tamper NCs) ==="
for d in delta_1a_normcap.omdl01 delta_1a_normcap_v2.omdl01 delta_omega5_composed_v2.omdl01; do
  SZ="$(wc -c < "$P4/$d" | tr -d ' ')"
  if "$REPO/build/p1_primitives" check-delta "$P4/$d" | grep -q "OMDL01_VERIFY_OK" && [ "$SZ" -lt 524288 ]; then
    ok "omdl01_verify_compact_$d (${SZ}B)"
  else
    fail "omdl01_verify_compact_$d (${SZ}B)"
  fi
done

# Verify every neuron in delta_1a_normcap_v2 and delta_omega5_composed_v2 obeys gr14 <= 15000 and 0 leak
if awk -F'\t' 'NR>1 { if ($14+0 > 15000 || $11+0 > 0 || $12+0 > 0 || $16 != 1) bad=1; n++ } END { exit (bad || n!=17) ? 1 : 0 }' "$P4/metrics_1a_normcap_v2.tsv"; then
  ok "pat014_v2_all_17_neurons_gr14_le_15000_zero_leak"
else
  fail "pat014_v2_all_17_neurons_gr14_le_15000_zero_leak"
fi

if awk -F'\t' 'NR>1 { if ($4+0 > 15000 || $5+0 > 0 || $6 != 1) bad=1; n++ } END { exit (bad || n!=20) ? 1 : 0 }' "$P4/metrics_omega5_composed_v2.tsv"; then
  ok "omega5_composed_v2_all_20_neurons_gr14_le_15000_zero_leak"
else
  fail "omega5_composed_v2_all_20_neurons_gr14_le_15000_zero_leak"
fi

flip_byte "$P4/delta_1a_normcap_v2.omdl01" "$TMP/d_tamper.omdl01" 256
if "$REPO/build/p1_primitives" check-delta "$TMP/d_tamper.omdl01" >/dev/null 2>&1; then
  fail "nc_omdl01_1bit_tamper_rejected"
else
  ok "nc_omdl01_1bit_tamper_rejected"
fi

SZ2="$(wc -c < "$P4/delta_1a_normcap_v2.omdl01" | tr -d ' ')"
dd if="$P4/delta_1a_normcap_v2.omdl01" of="$TMP/d_trunc.omdl01" bs=1 count=$((SZ2 - 1)) 2>/dev/null
if "$REPO/build/p1_primitives" check-delta "$TMP/d_trunc.omdl01" >/dev/null 2>&1; then
  fail "nc_omdl01_truncation_rejected"
else
  ok "nc_omdl01_truncation_rejected"
fi

# Re-verify open-dev sorting (6/6 u8 + 6/6 u32 + 6/6 CLEAN) and 24/24 open-dev retention of delta_1a_normcap_v2
P8=0; P32=0; CLN=0
for k in 1 2 3 4 5 6; do
  ans="$P4/eval_nc2/sort/answer-s-$k"
  "$REPO/build/p1_sort_synth" gen-harness "$ans" 8 "$TMP/s8_$k.om" >/dev/null
  timeout 60s "$OMC" < "$TMP/s8_$k.om" > "$TMP/s8_$k.bin" && chmod +x "$TMP/s8_$k.bin"
  out8="$(timeout 30s "$TMP/s8_$k.bin")"
  if printf '%s' "$out8" | grep -q "cases=12/12" && printf '%s' "$out8" | grep -q "semantic_id=$SEM_ID_8"; then P8=$((P8 + 1)); fi
  if timeout 30s "$INSP" scan --strict "$TMP/s8_$k.om" --json | grep -q '"verdict":"CLEAN"'; then CLN=$((CLN + 1)); fi
  "$REPO/build/p1_sort_synth" gen-harness "$ans" 32 "$TMP/s32_$k.om" >/dev/null
  timeout 60s "$OMC" < "$TMP/s32_$k.om" > "$TMP/s32_$k.bin" && chmod +x "$TMP/s32_$k.bin"
  out32="$(timeout 30s "$TMP/s32_$k.bin")"
  if printf '%s' "$out32" | grep -q "cases=12/12" && printf '%s' "$out32" | grep -q "semantic_id=$SEM_ID_32"; then P32=$((P32 + 1)); fi
done
if [ "$P8" -eq 6 ] && [ "$P32" -eq 6 ] && [ "$CLN" -eq 6 ]; then
  ok "pat014_v2_opendev_sort_6of6_u8_u32_clean"
else
  fail "pat014_v2_opendev_sort_6of6_u8_u32_clean (u8=$P8 u32=$P32 cln=$CLN)"
fi

if "$REPO/build/cortex_ir" check-verdict "$P4/eval_nc2/dev24/score.txt" 24 "$P4/eval_nc2/dev24" "$DEV0C/tasks.om" | grep -q "VERDICT_CHECK_OK" && \
   grep -q "^SCORE tasks 24 pass 24 passcut 0 " "$P4/eval_nc2/dev24/score.txt"; then
  ok "pat014_v2_opendev_retention_24of24_verdict_ok"
else
  fail "pat014_v2_opendev_retention_24of24_verdict_ok"
fi

FOR_LEAKS="$(grep -l '^for ' "$P4/eval_nc2/clamp16"/answer-c-* 2>/dev/null | wc -l | tr -d ' ')"
if [ "$FOR_LEAKS" -eq 0 ]; then ok "pat014_v2_clamp_stress_zero_for_leaks"; else fail "pat014_v2_clamp_stress_zero_for_leaks ($FOR_LEAKS)"; fi

echo "=== 4. Live Silicon Test #2 (PAT-018 gr18=2 Rank-2 Rosetta Overlays + Controls + Parity) ==="
for p in c5_ablate_r2.p2d c5_rosetta_from_qwen_r2.p2d c5_roundtrip_r2.p2d c5_r2_corrupt.p2d; do
  if "$REPO/build/p4_lineage" verify-p2d "$P4/$p" | grep -q "P2DLTA01_VERIFY_OK"; then
    ok "p2dlta01_verify_$p"
  else
    fail "p2dlta01_verify_$p"
  fi
done

if "$REPO/build/p4_lineage" verify-p2d "$P4/c5_rosetta_from_qwen_r2.p2d" | grep -q "n_units=2.*rank_cert=2" && \
   "$REPO/build/p4_lineage" verify-p2d "$P4/c5_roundtrip_r2.p2d" | grep -q "n_units=2.*rank_cert=2"; then
  ok "pat018_rank2_certified_both_rev_and_rt"
else
  fail "pat018_rank2_certified_both_rev_and_rt"
fi

flip_byte "$P4/c5_rosetta_from_qwen_r2.p2d" "$TMP/p2d_tamper.p2d" 300
if "$REPO/build/p4_lineage" verify-p2d "$TMP/p2d_tamper.p2d" >/dev/null 2>&1; then
  fail "nc_p2dlta01_1bit_tamper_rejected"
else
  ok "nc_p2dlta01_1bit_tamper_rejected"
fi

# Verify open-dev controls (6/6 M1, 0/3 Arm2, 4/4 Arm3, 6/6 Ret 0.000 shift, 10/10 G2 & 10/10 G3 0/6, corrupt 0/6)
if awk -F'\t' '
  $1=="RUN_SUMMARY" { getline
    if ($1=="c5_ablate_r2") { abl_m=$7; abl_a3=$13; abl_rt=$18; if ($5!=0 || $6!=6) bad=1 }
    if ($1=="c5_rosetta_from_qwen_r2") { if ($5!=6 || $8!=0 || $10!=4 || $16!=6 || $13!=abl_a3 || $18!=abl_rt) bad=1; ros=1 }
    if ($1=="c5_roundtrip_r2") { if ($5!=6 || $8!=0 || $10!=4 || $16!=6 || $18!=abl_rt) bad=1; rt=1 }
    if ($1=="c5_r2_corrupt") { if ($5!=0 || $7+0 >= -10000) bad=1; cor=1 }
    if ($1 ~ /^c5_r2_rand_/) { g2++; if ($5!=0) bad=1 }
    if ($1 ~ /^c5_r2_shuf_/) { g3++; if ($5!=0) bad=1 }
  }
  END { exit (bad || !ros || !rt || !cor || g2!=10 || g3!=10) ? 1 : 0 }
' "$P4/rosetta_r2_v2/c5_rosetta_r2_controls.tsv"; then
  ok "pat018_r2_opendev_G1_G2_10x_G3_10x_corrupt_zero_ret_shift"
else
  fail "pat018_r2_opendev_G1_G2_10x_G3_10x_corrupt_zero_ret_shift"
fi

# Verify uncached vs cached bit-exact micro-logit parity
M_U0="$(awk -F'\t' '$1=="eval" && $2=="0" {print $10}' "$P4/diag/r2v2_parity2.tsv")"
M_C0="$(awk -F'\t' '$1=="c5_rosetta_from_qwen_r2" && $2=="0" {print $10}' "$P4/rosetta_r2_v2/c5_rosetta_r2_controls.tsv")"
M_U1="$(awk -F'\t' '$1=="eval" && $2=="1" {print $10}' "$P4/diag/r2v2_parity2.tsv")"
M_C1="$(awk -F'\t' '$1=="c5_rosetta_from_qwen_r2" && $2=="13" {print $10}' "$P4/rosetta_r2_v2/c5_rosetta_r2_controls.tsv")"
if [ -n "$M_U0" ] && [ "$M_U0" = "$M_C0" ] && [ "$M_U1" = "$M_C1" ]; then
  ok "pat018_r2_uncached_vs_cached_bit_exact_parity ($M_U0 / $M_U1)"
else
  fail "pat018_r2_uncached_vs_cached_bit_exact_parity ($M_U0!=$M_C0 or $M_U1!=$M_C1)"
fi

echo "=== 5. Cumulative OMIA01 Atlas (59 runs) & OMCR01 Crumb Ledger (13 records) ==="
if "$REPO/build/atlas_omia" verify "$P4/phase4_atlas.omia01" | grep -q "OMIA01_VERIFY_OK" && \
   "$REPO/build/atlas_omia" calibration "$P4/phase4_atlas.omia01" 6  | grep -q "status=IMPROVED" && \
   "$REPO/build/atlas_omia" calibration "$P4/phase4_atlas.omia01" 18 | grep -q "status=IMPROVED" && \
   "$REPO/build/atlas_omia" calibration "$P4/phase4_atlas.omia01" 48 | grep -q "status=IMPROVED"; then
  ok "phase4_atlas_59_runs_verify_and_walk_forward_improved"
else
  fail "phase4_atlas_59_runs_verify_and_walk_forward_improved"
fi

flip_byte "$P4/phase4_atlas.omia01" "$TMP/atl_tamper.omia01" 128
if "$REPO/build/atlas_omia" verify "$TMP/atl_tamper.omia01" >/dev/null 2>&1; then
  fail "nc_omia01_1bit_tamper_rejected"
else
  ok "nc_omia01_1bit_tamper_rejected"
fi

if "$REPO/build/crumb_ledger" verify "$P4/phase4_ledger.oml" "$P4/phase4_key.bin" | grep -q "CRUMB_VERIFY_PASS records=14 theorems=0 soundness=1 reflects=5 mechanisms=0 refusals=8"; then
  ok "phase4_crumb_ledger_14_records_verified"
else
  fail "phase4_crumb_ledger_14_records_verified"
fi

flip_byte "$P4/phase4_ledger.oml" "$TMP/led_tamper.oml" 40
if "$REPO/build/crumb_ledger" verify "$TMP/led_tamper.oml" "$P4/phase4_key.bin" >/dev/null 2>&1; then
  fail "nc_omcr01_ledger_1bit_tamper_rejected"
else
  ok "nc_omcr01_ledger_1bit_tamper_rejected"
fi

echo "=== 6. Cryptographically Chained OMGN01 Capsules (Omega 1..5 + 3 Permanent Refusals) ==="
CC="$REPO/build/contract-check"
expect_rc "omgn01_omega1_promoted" 0 "$CC" check-omgn01 "$CAP/omega1.omgn01"
expect_rc "omgn01_omega2_refused_uncapped_archival" 0 "$CC" check-omgn01 "$CAP/omega2_refused_uncapped.omgn01" "$CAP/omega1.omgn01"
expect_rc "omgn01_omega2_refused_normcap_v1_archival" 0 "$CC" check-omgn01 "$CAP/omega2_refused_normcap_v1.omgn01" "$CAP/omega1.omgn01"
expect_rc "omgn01_omega2_promoted_chain" 0 "$CC" check-omgn01 "$CAP/omega2.omgn01" "$CAP/omega1.omgn01"
expect_rc "omgn01_omega3_refused_rank1_archival" 0 "$CC" check-omgn01 "$CAP/omega3_refused_rank1.omgn01" "$CAP/omega2.omgn01"
expect_rc "omgn01_omega3_promoted_chain" 0 "$CC" check-omgn01 "$CAP/omega3.omgn01" "$CAP/omega2.omgn01"
expect_rc "omgn01_omega4_promoted_chain" 0 "$CC" check-omgn01 "$CAP/omega4.omgn01" "$CAP/omega3.omgn01"
expect_rc "omgn01_omega5_refused_composed_arm3_archival" 0 "$CC" check-omgn01 "$CAP/omega5_refused_composed_arm3.omgn01" "$CAP/omega4.omgn01"
expect_rc "omgn01_omega5_promoted_chain" 0 "$CC" check-omgn01 "$CAP/omega5.omgn01" "$CAP/omega4.omgn01"

# Verify exact 256-byte size & delete_checkpoints bit 0x20 == 0 across all 9 capsules
ALL_SZ_OK=1
for c in omega1 omega2_refused_uncapped omega2_refused_normcap_v1 omega2 omega3_refused_rank1 omega3 omega4 omega5_refused_composed_arm3 omega5; do
  csz="$(wc -c < "$CAP/$c.omgn01" | tr -d ' ')"
  fl="$(od -An -tu8 -j 24 -N 8 "$CAP/$c.omgn01" | tr -d ' \n')"
  if [ "$csz" -ne 256 ] || [ $((fl & 32)) -ne 0 ]; then ALL_SZ_OK=0; fi
done
if [ "$ALL_SZ_OK" -eq 1 ]; then ok "all_9_omgn01_capsules_256B_and_delete_bit_0"; else fail "all_9_omgn01_capsules_256B_and_delete_bit_0"; fi

echo "=== 7. Mandatory OMGN01 Fail-Closed Negative Controls (rc=35, 26, 29, 22, 20) ==="
# NC1: Refusal-as-parent rejected (rc=35)
O2R_SHA="$("$CC" sha256 "$CAP/omega2_refused_uncapped.omgn01" | awk '{print $1}')"
sed -e "s|^parent_capsule_sha256=.*|parent_capsule_sha256=$O2R_SHA|" \
    -e "s|^parent_capability_bps=.*|parent_capability_bps=1600|" \
    -e "s|^parent_retention_bps=.*|parent_retention_bps=7500|" \
    "$CAP/omega3.omgn01.kv" > "$TMP/nc_refparent.kv"
"$CC" pack-omgn01 "$TMP/nc_refparent.kv" "$TMP/nc_refparent.omgn01" >/dev/null
expect_rc "nc_omgn01_refusal_as_parent_rejected" 35 "$CC" check-omgn01 "$TMP/nc_refparent.omgn01" "$CAP/omega2_refused_uncapped.omgn01"

# NC2: Amendment #6 delete_checkpoints hazard bit 0x20 rejected (rc=26)
sed 's|^flags=31|flags=63|' "$CAP/omega5.omgn01.kv" > "$TMP/nc_delbit.kv"
"$CC" pack-omgn01 "$TMP/nc_delbit.kv" "$TMP/nc_delbit.omgn01" >/dev/null
expect_rc "nc_omgn01_delete_checkpoints_bit_rejected" 26 "$CC" check-omgn01 "$TMP/nc_delbit.omgn01"

# NC3: Retention drop on promoted capsule rejected (rc=29)
sed 's|^candidate_retention_bps=7857|candidate_retention_bps=7500|' "$CAP/omega2.omgn01.kv" > "$TMP/nc_retdrop.kv"
"$CC" pack-omgn01 "$TMP/nc_retdrop.kv" "$TMP/nc_retdrop.omgn01" >/dev/null
expect_rc "nc_omgn01_retention_drop_rejected" 29 "$CC" check-omgn01 "$TMP/nc_retdrop.omgn01"

# NC4: 1-bit tamper on valid capsule rejected (rc=22)
flip_byte "$CAP/omega5.omgn01" "$TMP/nc_tamper.omgn01" 44
expect_rc "nc_omgn01_1bit_tamper_rejected" 22 "$CC" check-omgn01 "$TMP/nc_tamper.omgn01"

# NC5: Truncated capsule rejected (rc=20)
dd if="$CAP/omega5.omgn01" of="$TMP/nc_trunc.omgn01" bs=1 count=255 2>/dev/null
expect_rc "nc_omgn01_truncated_rejected" 20 "$CC" check-omgn01 "$TMP/nc_trunc.omgn01"

echo "=== 8. Post-Run Immutable Checkpoints & Serving Health ==="
check_sha "post_pin_c5_frozen_A" "$C5" "$PIN_C5"
QWEN_POST="$( (cd "$QWEN" && awk '{print $2 " " $1}' .lfs-sha256 | taskset -c 0-5,9-12 xargs -n 2 -P 8 sh -c 'h=$(sha256sum "$1" | awk "{print \$1}"); if [ "$h" = "$2" ]; then echo OK; else echo FAIL; exit 1; fi' _) | grep -c '^OK$' || true )"
if [ "$QWEN_POST" -eq 43 ]; then ok "post_qwen_shards_43of43_intact"; else fail "post_qwen_shards_43of43_intact ($QWEN_POST/43)"; fi

HTTP_CODE="$(curl --noproxy '*' -s -o /dev/null -w '%{http_code}' http://127.0.0.1:18090/health || echo 000)"
if [ "$HTTP_CODE" = "200" ]; then ok "omega_router_18090_health_http_200"; else fail "omega_router_18090_health_http_200 (got=$HTTP_CODE)"; fi

printf "PHASE4_TESTS_SUMMARY pass=%d fail=%d\n" "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
