#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# run-session-d.sh: Unattended MI300X (gfx942) Session D runner (E3 Decode + Batched Prefill).
#   D0: Bundle SHA256SUMS + AMDGPU_HSACO load validation for all 17 E3 kernels
#   D1: Machine facts & single KFD node pin
#   D2: Live MI300X 27B qualification & benchmark:
#       - Anchor: e2-plan3-cap286 (Session C record)
#       - E3 Decode (serial plan3 vs parallel plan4)
#       - E3 Full (OMPLAN02 batched prefill + E3 plan4 decode, cap=286 & cap=131072)
#       - E3 coding24 (24/24 golden parity)
#       - E3 256-token batched prefill scaling test
#   D3: Seal amd-session-d-results.tar.gz + SHA256SUMS
# Exit status: 0 only when every arm launched cleanly and every arm with a golden matched it.
# A failed or mismatched arm is still recorded and sealed, then the session exits 1.
set -eu
ARM_FAILED=0
GOLDEN_MISMATCH=0

DRY=0
if [ "${1:-}" = "--dry" ]; then
  DRY=1
elif [ "$#" -gt 0 ]; then
  echo "usage: sh run-session-d.sh [--dry]" >&2
  exit 2
fi

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
OUT="$HERE/results-d"
# Never delete an earlier run (AGENTS.md: never overwrite failed experiments or old receipts).
# Its results, sealed archive and digest move to prior-runs/<UTC>-<pid>/ before this run starts.
PRIOR=""
if [ -e "$OUT" ] || [ -e "$HERE/amd-session-d-results.tar.gz" ] || [ -e "$HERE/amd-session-d-results.tar.gz.sha256" ]; then
  PRIOR="$HERE/prior-runs/session-d-$(date -u +%Y%m%dT%H%M%SZ)-$$"
  mkdir -p "$HERE/prior-runs"
  mkdir "$PRIOR"
  for f in "$OUT" "$HERE/amd-session-d-results.tar.gz" "$HERE/amd-session-d-results.tar.gz.sha256"; do
    if [ -e "$f" ]; then mv "$f" "$PRIOR/"; fi
  done
  echo "PRIOR_RUN_KEPT=$PRIOR" >&2
fi
mkdir "$OUT"

if [ "$DRY" -eq 1 ]; then
  ARCH=$(uname -m)
  if [ "$ARCH" = "x86_64" ]; then
    run_x86() { "$@"; }
  else
    QEMU=$(command -v qemu-x86_64 || true)
    if [ -z "$QEMU" ]; then
      echo "SESSION-D-DRY NOT_RUN: qemu-x86_64 not found on $ARCH" >&2
      exit 3
    fi
    run_x86() { "$QEMU" "$@"; }
  fi
else
  run_x86() { "$@"; }
fi

echo "=== Stage D0: Verify bundle SHA256SUMS & E3 HSACO load ===" | tee "$OUT/summary.log"
if [ -n "$PRIOR" ]; then echo "PRIOR_RUN_KEPT=$PRIOR" | tee -a "$OUT/summary.log"; fi
(cd "$HERE" && sha256sum -c --quiet SHA256SUMS)
echo "STAGE_D0_SHA256SUMS=PASS" | tee -a "$OUT/summary.log"

E3_NEW="fp8gemv_b128f_e3 fp8gemv_gate_up_silu bf16gemv_e3 addnorm5120_e3 gdnstate_step_e3 gdnconv4_qknorm_step fp8gemm_b128f_e3 fp8gemm_mfma64_e3 bf16gemm_e3 embed5120_batch gdnparams_batch gdnconv4_prefill gdnqknorm_batch gdnstate_prefill gdnrmsgate_batch mlpsilu_batch attn256_prep_batch attn256_causal_prefill attn256_gate_batch pos_set"
for obj in $E3_NEW; do
  run_x86 "$HERE/bin/targets" load AMDGPU_HSACO "$HERE/hsaco/e3/$obj.hsaco" gfx942 >> "$OUT/e3-hsaco-load.stdout" 2>&1
done
echo "STAGE_D0_E3_HSACO_LOAD=PASS count=20" | tee -a "$OUT/summary.log"

echo "=== Stage D1: Machine facts & single KFD node pin ===" | tee -a "$OUT/summary.log"
{
  echo "utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "uname=$(uname -a)"
  echo "dry=$DRY"
  if command -v amd-smi >/dev/null 2>&1; then
    amd-smi version || true
    amd-smi list || true
  fi
} > "$OUT/machine-facts.txt" 2>&1

PIN_NODE="${OMEGA_KFD_NODE:-}"
if [ "$DRY" -eq 1 ]; then
  PIN_NODE="${PIN_NODE:-2}"
  echo "STAGE_D1_DISCOVER=DRY_PIN_NODE_$PIN_NODE" | tee -a "$OUT/summary.log"
elif [ -z "$PIN_NODE" ]; then
  if [ -e /dev/kfd ]; then
    set +e
    env -i "$HERE/bin/launch-e2-x86" discover > "$OUT/discover.stdout" 2> "$OUT/discover.stderr"
    drc=$?
    set -e
    if [ "$drc" -ne 0 ]; then
      echo "STAGE_D1_DISCOVER=FAIL rc=$drc" | tee -a "$OUT/summary.log"
      exit 1
    fi
    PIN_NODE=$(sed -n 's/.*OMEGA topology selected node=\([0-9][0-9]*\).*/\1/p' "$OUT/discover.stdout" | head -n 1)
    echo "STAGE_D1_DISCOVER=PASS node=$PIN_NODE" | tee -a "$OUT/summary.log"
  else
    echo "STAGE_D1_DISCOVER=BLOCKED_HARDWARE no /dev/kfd" | tee -a "$OUT/summary.log"
    PIN_NODE=2
  fi
else
  echo "STAGE_D1_DISCOVER=OPERATOR_PIN node=$PIN_NODE" | tee -a "$OUT/summary.log"
fi

echo "=== Stage D2: Live MI300X E3 Decode & Batched Prefill 27B Benchmark ===" | tee -a "$OUT/summary.log"
STAGE_D2_RAN=0
if [ "$DRY" -eq 0 ] && [ -e /dev/kfd ] && [ -n "${AMDSERVE_WEIGHTS:-}" ] && [ -d "${AMDSERVE_WEIGHTS:-}" ]; then
  STAGE_D2_RAN=1
  LH_PROMPT="248045,846,198,7734,264,11346,8627,883,279,3712,314,324,21204,19154,11,494,13437,2942,310,3242,13,248046,198,248045,74455,198,248068,271,248069,271"
  LH_GOLDEN="OMEGA_PLAN ids=[2,2732,3986,303,279,11908,25,357,10776,314,436,21204,19154,271,2381,92325,11,279,9117,682,978,2107,21265,725,11848,25882,321,1141,1379,39888,31126,13,1946,20239,279,4118,10685,757,13255,7718,11,53653,69090,1091,11,321,30787,66725,11,66509,599,38589,383,799,314,279,1379,25438,13976,303,3611,3712,25,279,324,55965,13,13065,777,1056,4145,38409,314,9506,11,324,21204,19154,3875,264,18677,4368,314,28069,18204,11,41052,43136,11,321,3611,53113,13,10643,3712,369,264,58170,310,279,50032,12229,310,48827,279,9496,11,39577,494,13437,25250,383,82884,310,25924,11,26606,7143,3106,258,1943,13,271,13962,561,35725,67139,25,6438,321,31860,271,760,7059,314,48559,17199,440,3000,369,430,2235,430,500,2492,3144,4924,13,5546,1518,279,4496,328,75,55965,1,23533,11,13437,82517,1429,5629,57902,321,19820,25250,310,1804,5902,66148,1052,13,733,63490,725,348,64071,51458,11961,279,11482,369,31511,539,279,328,10479,314,279,2274,5734,565,5212,1288,21861,421,49577,25250,998,264,3750,32306,1605,11944,303,279,220,23,337,9018,75887,13,271,10883,11,279,1379,10919,321,28689,25530,324,55965,369,279,2972,3248,240424,314,54248,93868,5617,303,14437,2094,220,17,23,15,75887,2261,279,387,951,273,1667,291,64588,13,43718,383,279,12552,314,84552,428]"
  C24_PROMPT="248045,846,198,7734,264,351,709,421,4523,279,7875,314,1330,52883,13,248046,198,248045,74455,198,248068,271,248069,271"
  C24_GOLDEN="OMEGA_PLAN ids=[71093,66,198,390,1866,1494,264,11,514,292,8,313,198,262,460,318,64,835,292,8,907,264,535,292]"

  # Build an exact 256-token prompt (8x 30-tok LH_PROMPT = 240 + 16 tokens) for long-prefill scaling
  P256="$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,$LH_PROMPT,248045,846,198,7734,264,11346,8627,883,279,3712,314,324,21204,19154,248068,271"

  emit_one() {
    lbl=$1; pfile=$2; cap=$3; ngen=$4; mode=$5; pcsv=$6
    t0=$(date +%s%N)
    env -i "$HERE/bin/emit-plan-x86" "$AMDSERVE_WEIGHTS" "$pfile" "$cap" "$ngen" "$mode" "$pcsv" \
      > "$OUT/emit-$lbl.stdout" 2> "$OUT/emit-$lbl.stderr"
    t1=$(date +%s%N)
    ms=$(( (t1 - t0) / 1000000 ))
    psz=$(wc -c < "$pfile" | tr -d ' ')
    echo "STAGE_D2_EMIT_$lbl=PASS ms=$ms bytes=$psz" | tee -a "$OUT/summary.log"
  }

  emit_one e2-cap286    "$OUT/e2-cap286.plan"     286    256 omega        "$LH_PROMPT"
  emit_one e3-dec-286   "$OUT/e3-dec-286.plan"    286    256 omega-e3-dec "$LH_PROMPT"
  emit_one e3-full-286  "$OUT/e3-full-286.plan"   286    256 omega-e3     "$LH_PROMPT"
  emit_one e3-full-128k "$OUT/e3-full-128k.plan"  131072 256 omega-e3     "$LH_PROMPT"
  emit_one e3-c24       "$OUT/e3-c24.plan"        64     24  omega-e3     "$C24_PROMPT"
  emit_one e3-p256      "$OUT/e3-p256.plan"       512    16  omega-e3     "$P256"

  SHARDS=$(LC_ALL=C ls "$AMDSERVE_WEIGHTS"/*.safetensors | grep -v '/mtp\.safetensors$' | LC_ALL=C sort)

  E2_CODES="argmax_final argmax_part attn256_gate attn256_merge_step attn256_part_step attn256_prep_step bf16gemv2 embed5120_step fp8gemv_b128f gdnconv4_step gdnparams gdnqknorm gdnrmsgate gdnstate_step mlpsilu residual5120 rmsnorm5120 step_advance"
  E3D_CODES="addnorm5120_e3 argmax_final argmax_part attn256_gate attn256_merge_step attn256_part_step attn256_prep_step bf16gemv_e3 embed5120_step fp8gemv_b128f_e3 fp8gemv_gate_up_silu gdnconv4_qknorm_step gdnrmsgate gdnstate_step_e3 rmsnorm5120 step_advance"
  E3F_CODES="addnorm5120_e3 argmax_final argmax_part attn256_causal_prefill attn256_gate attn256_gate_batch attn256_merge_step attn256_part_step attn256_prep_batch attn256_prep_step bf16gemm_e3 bf16gemv_e3 embed5120_batch embed5120_step fp8gemm_b128f_e3 fp8gemm_mfma64_e3 fp8gemv_b128f_e3 fp8gemv_gate_up_silu gdnconv4_prefill gdnconv4_qknorm_step gdnparams_batch gdnqknorm_batch gdnrmsgate gdnrmsgate_batch gdnstate_prefill gdnstate_step_e3 mlpsilu_batch pos_set rmsnorm5120 step_advance"

  run_arm() {
    lbl=$1; mode=$2; pfile=$3; kdir=$4; codes=$5; golden=$6
    args=""
    for c in $codes; do args="$args $kdir/$c.hsaco"; done
    set +e
    # shellcheck disable=SC2086
    env -i OMEGA_KFD_NODE="$PIN_NODE" "$HERE/bin/launch-e2-x86" "$mode" "$pfile" $args $SHARDS 120000000000 \
      > "$OUT/arm-$lbl.stdout" 2> "$OUT/arm-$lbl.stderr"
    rc=$?
    set -e
    if [ "$rc" -ne 0 ]; then
      echo "STAGE_D2_ARM_$lbl=FAIL rc=$rc" | tee -a "$OUT/summary.log"
      tail -n 20 "$OUT/arm-$lbl.stdout" "$OUT/arm-$lbl.stderr" | tee -a "$OUT/summary.log"
      ARM_FAILED=$((ARM_FAILED + 1))
      return 0
    fi
    match="SKIP"
    if [ -n "$golden" ]; then
      ids_line=$(grep '^OMEGA_PLAN ids=' "$OUT/arm-$lbl.stdout" | tail -n 1 || true)
      if [ "$ids_line" = "$golden" ]; then
        match="EXACT"
      else
        match="MISMATCH"
        GOLDEN_MISMATCH=$((GOLDEN_MISMATCH + 1))
        echo "  GOT=$ids_line" | tee -a "$OUT/summary.log"
      fi
    fi
    # Summarize prefill_us and decode_us
    pref_line=$(grep '^OMEGA_PREFILL ' "$OUT/arm-$lbl.stdout" | head -n 1 || true)
    stats=$(awk '
      /^OMEGA_PREFILL / {
        for (i=1; i<=NF; i++) if ($i ~ /^us=/) { p_us = substr($i, 4) + 0 }
        is_v2 = 1
      }
      /^OMEGA_STEP / {
        st = $2 + 0
        for (i=1; i<=NF; i++) if ($i ~ /^us=/) { u = substr($i, 4) + 0 }
        if (!is_v2 && st < 30) { p_us += u }
        else { d_us += u; d_n += 1 }
      }
      END {
        if (d_n > 0) {
          ms = (d_us / d_n) / 1000.0
          tps = 1000.0 / ms
          printf "prefill_ms=%.3f decode_ms=%.3f decode_tps=%.3f dec_steps=%d", p_us/1000.0, ms, tps, d_n
        } else {
          printf "prefill_ms=%.3f dec_steps=0", p_us/1000.0
        }
      }
    ' "$OUT/arm-$lbl.stdout")
    verdict=PASS
    if [ "$match" = "MISMATCH" ]; then verdict=FAIL; fi
    echo "STAGE_D2_ARM_$lbl=$verdict golden=$match $stats" | tee -a "$OUT/summary.log"
  }

  # Warmup + Anchor
  run_arm warmup        plan3 "$OUT/e2-cap286.plan"    "$HERE/hsaco/e2" "$E2_CODES"  "$LH_GOLDEN"
  run_arm e2-anchor     plan3 "$OUT/e2-cap286.plan"    "$HERE/hsaco/e2" "$E2_CODES"  "$LH_GOLDEN"
  # E3 Decode isolation (serial barriers vs parallel plan4)
  run_arm e3-dec-plan3  plan3 "$OUT/e3-dec-286.plan"   "$HERE/hsaco/e3" "$E3D_CODES" "$LH_GOLDEN"
  run_arm e3-dec-plan4  plan4 "$OUT/e3-dec-286.plan"   "$HERE/hsaco/e3" "$E3D_CODES" "$LH_GOLDEN"
  # E3 Full (Batched Prefill + E3 Decode)
  run_arm e3-full-286   plan4 "$OUT/e3-full-286.plan"  "$HERE/hsaco/e3" "$E3F_CODES" "$LH_GOLDEN"
  run_arm e3-full-128k  plan4 "$OUT/e3-full-128k.plan" "$HERE/hsaco/e3" "$E3F_CODES" "$LH_GOLDEN"
  # Second prompt parity (coding24)
  run_arm e3-coding24   plan4 "$OUT/e3-c24.plan"       "$HERE/hsaco/e3" "$E3F_CODES" "$C24_GOLDEN"
  # Long prompt prefill scaling (256 tokens)
  run_arm e3-prefill256 plan4 "$OUT/e3-p256.plan"      "$HERE/hsaco/e3" "$E3F_CODES" ""

  rm -f "$OUT"/*.plan
else
  echo "STAGE_D2_27B=NOT_RUN dry=$DRY" | tee -a "$OUT/summary.log"
fi

if [ -f "$HERE/MANIFEST.txt" ]; then
  cp "$HERE/MANIFEST.txt" "$OUT/bundle-MANIFEST.txt"
else
  echo "STAGE_D3_PROVENANCE=FAIL bundle MANIFEST.txt missing" | tee -a "$OUT/summary.log"
  ARM_FAILED=$((ARM_FAILED + 1))
fi
if [ "$ARM_FAILED" -ne 0 ] || [ "$GOLDEN_MISMATCH" -ne 0 ]; then
  SESSION_VERDICT=FAIL
elif [ "$DRY" -eq 1 ]; then
  SESSION_VERDICT=DRY_PASS
elif [ "$STAGE_D2_RAN" -eq 0 ]; then
  SESSION_VERDICT=BLOCKED_HARDWARE
else
  SESSION_VERDICT=PASS
fi
echo "SESSION_D_VERDICT=$SESSION_VERDICT arms_failed=$ARM_FAILED golden_mismatch=$GOLDEN_MISMATCH stage_d2_ran=$STAGE_D2_RAN dry=$DRY" | tee -a "$OUT/summary.log"

echo "=== Stage D3: Seal amd-session-d-results.tar.gz ===" | tee -a "$OUT/summary.log"
(cd "$OUT" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort | sed 's|^\./||' | xargs sha256sum > SHA256SUMS)
tar -czf "$HERE/amd-session-d-results.tar.gz" -C "$HERE" results-d
rsha=$(sha256sum "$HERE/amd-session-d-results.tar.gz" | awk '{print $1}')
echo "$rsha  amd-session-d-results.tar.gz" > "$HERE/amd-session-d-results.tar.gz.sha256"
# Printed only: summary.log is already hashed into SHA256SUMS and the sealed tarball.
echo "SESSION_D_COMPLETE verdict=$SESSION_VERDICT tarball=$HERE/amd-session-d-results.tar.gz sha256=$rsha"
if [ "$SESSION_VERDICT" != "PASS" ] && [ "$SESSION_VERDICT" != "DRY_PASS" ]; then
  exit 1
fi
