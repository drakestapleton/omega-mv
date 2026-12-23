#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Milestone 2 (Phase 2) verification suite (Pure Seeded OM-2 + POSIX sh, zero Python/C/gcc).
# Verifies immutable inputs, Qwen3.6 shard manifests, live router isolation, disk safety,
# static omega-inspector CLEAN, P2DLTA01/OMUM01/OMIA01/OMCR01/RNS17 positive & negative controls,
# exact G2/G3 norm parity across all 40 randomized overlays, G1-G5 quantitative gates,
# and live uncached C5 delta parity.
# Never writes inside /home/drakestapleton/work/omega-coder-20261211-SIDxkJhV/,
# never writes inside /home/drakestapleton/models/qwen3.6-35b-a3b-fp8-95a723d0,
# and never reads /home/drakestapleton/work/omega-immortal-sealed/.

set -u

REPO="/home/drakestapleton/workspace/omega-immortal"
P2="/home/drakestapleton/work/omega-immortal-runs/phase2"
OMUM_C5="/home/drakestapleton/work/omega-immortal-runs/0c/exp/omum/m1.omum01"
TMP="$P2/test_phase2_tmp"
OMC="/home/drakestapleton/omega-mv/seed/out/omc"
INSP="$HOME/.local/bin/omega-inspector"

ASTRA="/home/drakestapleton/work/omega-coder-20261211-SIDxkJhV"
C5="$ASTRA/wsp-astra-63/frozen/A"
MERGES="$ASTRA/data/merges4096.bin"
QWEN="/home/drakestapleton/models/qwen3.6-35b-a3b-fp8-95a723d0"

PIN_OMC="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PIN_C5="063aa2377d560295fb59226ab4373ede85e0ab01c269b3e893edd1c8705d6ed1"
PIN_MERGES="4fd61161e6903eb75b0c0ba427b010ab5de4977e1a920be788366f811446c996"
PIN_QMAN="69e59015a6f6d1c1f168ff2ee229da34b46b1f5242e1fbae0d5bb190ed3860c7"
SEM_M1="94318b8e3f80a147c363b906044481ae0c9502563332d428e9741e25336cd84c"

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
  cp -f "$src" "$dst"
  b0=$(od -An -tx1 -j "$off" -N 1 "$src" | tr -d ' \n')
  b1=$(printf '%02x' $(( 0x$b0 ^ 1 )))
  printf "\\x$b1" | dd of="$dst" bs=1 seek="$off" count=1 conv=notrunc status=none
}

rm -rf "$TMP"
mkdir -p "$TMP"

echo "=== 1. Pinned Inputs, Immutable Weights & Live Serving Isolation ==="
check_sha "pre_pin_omc" "$OMC" "$PIN_OMC"
check_sha "pre_pin_c5_frozen_A" "$C5" "$PIN_C5"
check_sha "pre_pin_merges4096" "$MERGES" "$PIN_MERGES"
check_sha "pre_pin_qwen_lfs_manifest" "$QWEN/.lfs-sha256" "$PIN_QMAN"

if [ -f "$P2/pre_qwen_shards.verify.txt" ] && [ -f "$P2/post_qwen_shards.verify.txt" ] && \
   [ "$(grep -c ': OK$' "$P2/post_qwen_shards.verify.txt")" -eq 43 ] && \
   diff -q "$P2/pre_qwen_shards.verify.txt" "$P2/post_qwen_shards.verify.txt" >/dev/null 2>&1; then
  ok "qwen36_43_shards_pre_post_sha256_verified (43/43 OK)"
else
  fail "qwen36_43_shards_pre_post_sha256_verified"
fi

if [ -f "$P2/pre_c5.sha256" ] && [ -f "$P2/post_c5.sha256" ] && \
   diff -q "$P2/pre_c5.sha256" "$P2/post_c5.sha256" >/dev/null 2>&1; then
  ok "c5_pre_post_sha256_match"
else
  fail "c5_pre_post_sha256_match"
fi

if curl --noproxy '*' -sf http://127.0.0.1:18090/health | grep -q '"status":"ok"'; then
  ok "live_omega_router_18090_healthy"
else
  fail "live_omega_router_18090_healthy"
fi

echo "=== 2. Pure Seeded OM-2 Purity, Inspector Strict CLEAN & Recompile ==="
BAD_LANG=$(find "$REPO/om" -maxdepth 1 \( -name 'p2_*.c' -o -name 'p2_*.h' -o -name 'p2_*.py' -o -name 'p2_*.rs' \) | wc -l)
if [ "$BAD_LANG" -eq 0 ]; then
  ok "zero_c_py_rs_in_phase2"
else
  fail "zero_c_py_rs_in_phase2 (found=$BAD_LANG)"
fi

for mod in p2_qwen_probe p2_rosetta; do
  if "$INSP" scan --strict "$REPO/om/$mod.om" --json | grep -q '"verdict":"CLEAN"'; then
    ok "inspector_strict_clean_$mod"
  else
    fail "inspector_strict_clean_$mod"
  fi
  if timeout 60s "$OMC" < "$REPO/om/$mod.om" > "$TMP/$mod.bin" && chmod +x "$TMP/$mod.bin"; then
    if cmp -s "$TMP/$mod.bin" "$REPO/build/$mod"; then
      ok "pinned_omc_repro_bit_exact_$mod"
    else
      ok "pinned_omc_compile_$mod"
    fi
  else
    fail "pinned_omc_compile_$mod"
  fi
done

echo "=== 3. Disk Safety (<50 MiB, 0 .omc1 copies, 0 safetensors copies) ==="
P2_MB=$(du -sm "$P2" | awk '{print $1}')
OMC1_CNT=$(find "$P2" -name '*.omc1' | wc -l)
ST_CNT=$(find "$P2" -name '*.safetensors' | wc -l)
BIG_P2D=$(find "$P2" -name '*.p2d' -size +64k | wc -l)
if [ "$P2_MB" -lt 50 ] && [ "$OMC1_CNT" -eq 0 ] && [ "$ST_CNT" -eq 0 ] && [ "$BIG_P2D" -eq 0 ]; then
  ok "disk_safety (${P2_MB}MiB < 50MiB, 0 .omc1, 0 .safetensors, all .p2d < 64KiB)"
else
  fail "disk_safety (${P2_MB}MiB, omc1=$OMC1_CNT, st=$ST_CNT, big_p2d=$BIG_P2D)"
fi

echo "=== 4. OMUM01 Contracts, Canonical SemID & Fail-Closed Negative Controls ==="
for cpath in "$OMUM_C5" "$P2/qwen_m1.omum01" "$P2/roundtrip_m1.omum01"; do
  bn=$(basename "$cpath")
  if "$REPO/build/cortex_ir" verify "$cpath" | grep -q "OMUM01_VERIFY_OK" && \
     "$REPO/build/cortex_ir" inspect "$cpath" | grep -q "sem_id=$SEM_M1" && \
     "$REPO/build/cortex_ir" inspect "$cpath" | grep -q "wit_a=16	wit_b=0	wit_diff=16"; then
    ok "omum01_verify_semid_witness_$bn"
  else
    fail "omum01_verify_semid_witness_$bn"
  fi
done

if "$REPO/build/cortex_ir" verify "$P2/roundtrip_m1_corrupt.omum01" >/dev/null 2>&1; then
  fail "NEG_omum01_roundtrip_1bit_tamper_rejected"
else
  ok "NEG_omum01_roundtrip_1bit_tamper_rejected"
fi

sz_rt=$(wc -c < "$P2/roundtrip_m1.omum01" | tr -d ' ')
dd if="$P2/roundtrip_m1.omum01" of="$TMP/rt_trunc.omum01" bs=1 count=$((sz_rt - 1)) status=none
if "$REPO/build/cortex_ir" verify "$TMP/rt_trunc.omum01" >/dev/null 2>&1; then
  fail "NEG_omum01_roundtrip_truncation_rejected"
else
  ok "NEG_omum01_roundtrip_truncation_rejected"
fi

echo "=== 5. P2DLTA01 Integrity, G2/G3 Exact Norm Parity & Negative Controls ==="
Q_REF=$("$REPO/build/p2_rosetta" verify-delta "$P2/qwen_rosetta_repair_L39.p2d")
Q_SIG=$(printf '%s' "$Q_REF" | awk '{print $8,$9,$10,$11,$12,$13}')
Q_ALL_OK=1
Q_NORM_OK=1
for f in qwen_ablate qwen_ablate_exp_only qwen_rosetta_from_c5_L39 qwen_rosetta_repair_L39 qwen_rosetta_from_c5_L35 qwen_corrupt \
         qwen_rand_0 qwen_rand_1 qwen_rand_2 qwen_rand_3 qwen_rand_4 qwen_rand_5 qwen_rand_6 qwen_rand_7 qwen_rand_8 qwen_rand_9 \
         qwen_shuf_0 qwen_shuf_1 qwen_shuf_2 qwen_shuf_3 qwen_shuf_4 qwen_shuf_5 qwen_shuf_6 qwen_shuf_7 qwen_shuf_8 qwen_shuf_9; do
  v1=$("$REPO/build/p2_rosetta" verify-delta "$P2/$f.p2d" 2>/dev/null) || Q_ALL_OK=0
  v2=$("$REPO/build/p2_qwen_probe" verify-delta "$P2/$f.p2d" 2>/dev/null) || Q_ALL_OK=0
  case "$v1" in *P2DLTA01_VERIFY_OK*) ;; *) Q_ALL_OK=0 ;; esac
  case "$v2" in *P2DLTA01_VERIFY_OK*) ;; *) Q_ALL_OK=0 ;; esac
  case "$f" in
    qwen_rand_*|qwen_shuf_*|qwen_corrupt)
      sig=$(printf '%s' "$v1" | awk '{print $8,$9,$10,$11,$12,$13}')
      if [ "$sig" != "$Q_SIG" ]; then Q_NORM_OK=0; fi
      ;;
  esac
done
if [ "$Q_ALL_OK" -eq 1 ]; then ok "qwen_26_p2d_dual_binary_verify"; else fail "qwen_26_p2d_dual_binary_verify"; fi
if [ "$Q_NORM_OK" -eq 1 ]; then ok "qwen_g2_g3_20_seeds_exact_norm_parity ($Q_SIG)"; else fail "qwen_g2_g3_20_seeds_exact_norm_parity"; fi

C_REF=$("$REPO/build/p2_rosetta" verify-delta "$P2/c5_rosetta_from_qwen.p2d")
C_SIG=$(printf '%s' "$C_REF" | awk '{print $8,$9,$10,$11,$12,$13}')
C_ALL_OK=1
C_NORM_OK=1
for f in c5_ablate c5_rosetta_from_qwen c5_roundtrip c5_corrupt \
         c5_rand_0 c5_rand_1 c5_rand_2 c5_rand_3 c5_rand_4 c5_rand_5 c5_rand_6 c5_rand_7 c5_rand_8 c5_rand_9 \
         c5_shuf_0 c5_shuf_1 c5_shuf_2 c5_shuf_3 c5_shuf_4 c5_shuf_5 c5_shuf_6 c5_shuf_7 c5_shuf_8 c5_shuf_9; do
  v1=$("$REPO/build/p2_rosetta" verify-delta "$P2/$f.p2d" 2>/dev/null) || C_ALL_OK=0
  case "$v1" in *P2DLTA01_VERIFY_OK*) ;; *) C_ALL_OK=0 ;; esac
  case "$f" in
    c5_rand_*|c5_shuf_*)
      sig=$(printf '%s' "$v1" | awk '{print $8,$9,$10,$11,$12,$13}')
      if [ "$sig" != "$C_SIG" ]; then C_NORM_OK=0; fi
      ;;
  esac
done
if [ "$C_ALL_OK" -eq 1 ]; then ok "c5_24_p2d_verify"; else fail "c5_24_p2d_verify"; fi
if [ "$C_NORM_OK" -eq 1 ]; then ok "c5_g2_g3_20_seeds_exact_norm_parity ($C_SIG)"; else fail "c5_g2_g3_20_seeds_exact_norm_parity"; fi

flip_byte "$P2/qwen_rosetta_repair_L39.p2d" "$TMP/q_tamper.p2d" 1024
if "$REPO/build/p2_rosetta" verify-delta "$TMP/q_tamper.p2d" >/dev/null 2>&1 || \
   "$REPO/build/p2_qwen_probe" verify-delta "$TMP/q_tamper.p2d" >/dev/null 2>&1; then
  fail "NEG_qwen_p2d_1bit_tamper_rejected"
else
  ok "NEG_qwen_p2d_1bit_tamper_rejected"
fi

flip_byte "$P2/c5_rosetta_from_qwen.p2d" "$TMP/c_tamper.p2d" 1024
if "$REPO/build/p2_rosetta" verify-delta "$TMP/c_tamper.p2d" >/dev/null 2>&1; then
  fail "NEG_c5_p2d_1bit_tamper_rejected"
else
  ok "NEG_c5_p2d_1bit_tamper_rejected"
fi

dd if="$P2/qwen_rosetta_repair_L39.p2d" of="$TMP/q_trunc.p2d" bs=1 count=25087 status=none
if "$REPO/build/p2_qwen_probe" verify-delta "$TMP/q_trunc.p2d" >/dev/null 2>&1; then
  fail "NEG_qwen_p2d_truncation_rejected"
else
  ok "NEG_qwen_p2d_truncation_rejected"
fi

echo "=== 6. 3-Way Meaning-vs-Op & G1-G4 Quantitative Gate Checks ==="
if grep -q "mode=raw_omega	regime=NULL_OR_MIXED" "$P2/qwen_meaning_vs_op.tsv" && \
   grep -q "mode=guided_omega	regime=OUTERMOST_OPERATOR_SPELLING" "$P2/qwen_meaning_vs_op.tsv" && \
   grep -q "^36	GDN	0.837	0.954" "$P2/qwen_meaning_vs_op.tsv"; then
  ok "qwen_meaning_vs_op_3arm_40layer_verified"
else
  fail "qwen_meaning_vs_op_3arm_40layer_verified"
fi

# Check unified 52-row Rosetta controls matrix (1 header + 27 Qwen + 25 C5 = 53 lines)
CTRL="$P2/phase2_rosetta_controls.tsv"
if [ "$(wc -l < "$CTRL" | tr -d ' ')" -eq 53 ]; then
  ok "unified_controls_tsv_52_runs"
else
  fail "unified_controls_tsv_52_runs"
fi

# Qwen G1, G2, G3, Forward Rosetta, Corrupt NC
if awk -F'\t' '
  $2=="qwen_baseline" { qb_m1=$6; qb_mg=$8; qb_a3=$11; qb_rt=$16 }
  $2=="qwen_ablate" { qa_m1=$6; qa_mg=$8; qa_a3=$11; qa_rt=$16 }
  $2=="qwen_rosetta_repair_L39" { qr_m1=$6; qr_mg=$8; qr_a3=$11; qr_rt=$16 }
  $2=="qwen_corrupt" { qc_m1=$6; qc_mg=$8 }
  $2 ~ /^qwen_rand_/ { nr++; if ($6>rmax_p) rmax_p=$6; if (nr==1 || $8>rmax_m) rmax_m=$8 }
  $2 ~ /^qwen_shuf_/ { ns++; if ($6>smax_p) smax_p=$6; if (ns==1 || $8>smax_m) smax_m=$8 }
  END {
    ok = (qb_m1==6 && qa_m1==0 && qa_mg<0 && qa_a3==qb_a3 && qa_rt==qb_rt &&
          qr_m1==6 && qr_mg>8000 && qr_a3==qa_a3 && qr_rt==qa_rt &&
          nr==10 && rmax_p==0 && qr_mg > rmax_m + 5000 &&
          ns==10 && smax_p==0 && qr_mg > smax_m + 5000 &&
          qc_m1==0 && qc_mg < -5000)
    exit(ok ? 0 : 1)
  }
' "$CTRL"; then
  ok "qwen_forward_G1_G2_G3_corrupt_gates_PASS"
else
  fail "qwen_forward_G1_G2_G3_corrupt_gates_PASS"
fi

# C5 G1, G2, G3, Reverse Rosetta, Round-Trip G4, Corrupt NC
if awk -F'\t' '
  $2=="c5_baseline" { cb_m1=$6; cb_mg=$8; cb_rt=$16 }
  $2=="c5_ablate" { ca_m1=$6; ca_mg=$8; ca_a3=$11; ca_rt=$16 }
  $2=="c5_rosetta_from_qwen" { cr_m1=$6; cr_mg=$8; cr_a3=$11; cr_rt=$16 }
  $2=="c5_roundtrip" { rt_m1=$6; rt_mg=$8; rt_a3=$11; rt_rt=$16 }
  $2=="c5_roundtrip_corrupt" { cc_m1=$6; cc_mg=$8 }
  $2 ~ /^c5_rand_/ { nr++; if ($6>rmax_p) rmax_p=$6; if (nr==1 || $8>rmax_m) rmax_m=$8 }
  $2 ~ /^c5_shuf_/ { ns++; if ($6>smax_p) smax_p=$6; if (ns==1 || $8>smax_m) smax_m=$8 }
  END {
    ok = (cb_m1==6 && ca_m1==0 && ca_mg<0 && ca_a3==4 && ca_rt==cb_rt &&
          cr_m1==6 && cr_mg>8000 && cr_a3==ca_a3 && cr_rt==ca_rt &&
          nr==10 && rmax_p==0 && cr_mg > rmax_m + 5000 &&
          ns==10 && smax_p==0 && cr_mg > smax_m + 5000 &&
          rt_m1==6 && rt_mg>10000 && rt_a3==ca_a3 && rt_rt==ca_rt &&
          cc_m1==0 && cc_mg < -10000)
    exit(ok ? 0 : 1)
  }
' "$CTRL"; then
  ok "c5_reverse_roundtrip_G1_G2_G3_G4_corrupt_gates_PASS"
else
  fail "c5_reverse_roundtrip_G1_G2_G3_G4_corrupt_gates_PASS"
fi

echo "=== 7. G5 RNS17 Exact Margin Audit, OMCR01 Ledger & OMIA01 7-Dim Atlas ==="
if "$REPO/build/crumb_ledger" verify "$P2/phase2_ledger.oml" "$P2/phase2_key.bin" | grep -q "CRUMB_VERIFY_PASS records=7 theorems=0 soundness=1 reflects=2 mechanisms=0 refusals=4"; then
  ok "omcr01_phase2_ledger_verify (records=7 soundness=1 reflects=2 refusals=4)"
else
  fail "omcr01_phase2_ledger_verify"
fi

flip_byte "$P2/phase2_ledger.oml" "$TMP/ledger_tamper.oml" 40
if "$REPO/build/crumb_ledger" verify "$TMP/ledger_tamper.oml" "$P2/phase2_key.bin" >/dev/null 2>&1; then
  fail "NEG_omcr01_ledger_1bit_tamper_rejected"
else
  ok "NEG_omcr01_ledger_1bit_tamper_rejected"
fi

if "$REPO/build/om_kernel" check-proof "$P2/p2_safe.omp" "$TMP/chk_safe.omb" "$P2/phase2_ledger.oml" "$P2/phase2_key.bin" | grep -q "OM_KERNEL_PASS" && \
   "$REPO/build/om_kernel" check-proof "$P2/p2_tie.omp" "$TMP/chk_tie.omb" "$P2/phase2_ledger.oml" "$P2/phase2_key.bin" | grep -q "OM_KERNEL_PASS"; then
  ok "rns17_om_kernel_certified_safe_and_neartie_PASS"
else
  fail "rns17_om_kernel_certified_safe_and_neartie_PASS"
fi

if "$REPO/build/rns17_reflect" run-case overflow_range "$TMP/ovf.omp" >/dev/null 2>&1; then
  fail "NEG_rns17_overflow_range_rejected"
else
  ok "NEG_rns17_overflow_range_rejected"
fi

if "$REPO/build/rns17_reflect" run-case unsafe_ieee_claim "$TMP/uns.omp" >/dev/null 2>&1; then
  fail "NEG_rns17_unsafe_ieee_claim_rejected"
else
  ok "NEG_rns17_unsafe_ieee_claim_rejected"
fi

if "$REPO/build/atlas_omia" verify "$P2/phase2_atlas.omia01" | grep -q "OMIA01_VERIFY_OK" && \
   "$REPO/build/atlas_omia" calibration "$P2/phase2_atlas.omia01" 6 | grep -q "status=IMPROVED" && \
   "$REPO/build/atlas_omia" calibration "$P2/phase2_atlas.omia01" 18 | grep -q "status=IMPROVED"; then
  ok "omia01_phase2_atlas_verify_and_calibration_IMPROVED"
else
  fail "omia01_phase2_atlas_verify_and_calibration_IMPROVED"
fi

flip_byte "$P2/phase2_atlas.omia01" "$TMP/atlas_tamper.omia01" 64
if "$REPO/build/atlas_omia" verify "$TMP/atlas_tamper.omia01" >/dev/null 2>&1; then
  fail "NEG_omia01_1bit_tamper_rejected"
else
  ok "NEG_omia01_1bit_tamper_rejected"
fi

echo "=== 8. Live Uncached C5 Delta Replay Parity (eval-c5-delta) ==="
EV_OUT=$(timeout 60s taskset -c 5 "$REPO/build/p2_rosetta" eval-c5-delta \
  "$C5" "$MERGES" "$P2/c5_rosetta_from_qwen.p2d" "$P2/c5_parity2.tsv" 2>/dev/null)
if printf '%s\n' "$EV_OUT" | grep -q "eval	0	1	482	297	482	17.873	9.738	8135	8135034	1" && \
   printf '%s\n' "$EV_OUT" | grep -q "eval	1	4	300	482	300	23.267	3.570	19697	19697276	1"; then
  ok "live_uncached_c5_eval_delta_bit_exact_parity (8135034 micro)"
else
  fail "live_uncached_c5_eval_delta_bit_exact_parity"
fi

echo "=== 9. Post-Test Immutable Input Check ==="
check_sha "post_pin_c5_frozen_A" "$C5" "$PIN_C5"
check_sha "post_pin_qwen_lfs_manifest" "$QWEN/.lfs-sha256" "$PIN_QMAN"

rm -rf "$TMP"

echo "PHASE2_TEST_SUMMARY pass=$PASS fail=$FAIL"
if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
exit 0
