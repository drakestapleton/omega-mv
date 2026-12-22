#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# run-session-a.sh: Single-pass, unattended MI300X (gfx942) Session A qualification runner.
# Usage:
#   sh run-session-a.sh           # live run on x86-64 MI300X Linux host
#   sh run-session-a.sh --dry     # dry-run verification on AArch64 host via qemu-x86_64
# Optional env for Stage 5 (full-model E2 vs baseline):
#   OMEGA_KFD_NODE=<N>            # skip discover and pin directly to KFD topology node N
#   AMDSERVE_WEIGHTS=<dir>        # directory holding Qwen3.8-27B-FP8 safetensors shards
#   AMDSERVE_PLAN=<path>          # OMPLAN01 plan file (e.g., real2.plan)
#   AMDSERVE_CONTROL_PLAN=<path>  # altered-weights negative-control plan file
set -eu

DRY=0
if [ "${1:-}" = "--dry" ]; then
  DRY=1
elif [ "$#" -gt 0 ]; then
  echo "usage: sh run-session-a.sh [--dry]" >&2
  exit 2
fi

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
OUT="$HERE/results"
# Never delete an earlier run (AGENTS.md: never overwrite failed experiments or old receipts).
# Its results, sealed archive and digest move to prior-runs/<UTC>-<pid>/ before this run starts.
PRIOR=""
if [ -e "$OUT" ] || [ -e "$HERE/amd-session-a-results.tar.gz" ] || [ -e "$HERE/amd-session-a-results.tar.gz.sha256" ]; then
  PRIOR="$HERE/prior-runs/session-a-$(date -u +%Y%m%dT%H%M%SZ)-$$"
  mkdir -p "$HERE/prior-runs"
  mkdir "$PRIOR"
  for f in "$OUT" "$HERE/amd-session-a-results.tar.gz" "$HERE/amd-session-a-results.tar.gz.sha256"; do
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
      echo "SESSION-A-DRY NOT_RUN: qemu-x86_64 not found on $ARCH" >&2
      exit 3
    fi
    run_x86() { "$QEMU" "$@"; }
  fi
else
  run_x86() { "$@"; }
fi

echo "=== Stage 0: Verify bundle SHA256SUMS ===" | tee "$OUT/summary.log"
if [ -n "$PRIOR" ]; then echo "PRIOR_RUN_KEPT=$PRIOR" | tee -a "$OUT/summary.log"; fi
(cd "$HERE" && sha256sum -c --quiet SHA256SUMS)
echo "STAGE0_SHA256SUMS=PASS" | tee -a "$OUT/summary.log"

echo "=== Stage 1: Machine facts & single KFD node pin ===" | tee -a "$OUT/summary.log"
{
  echo "utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "uname=$(uname -a)"
  echo "dry=$DRY"
  df -h "$HERE" || true
  if command -v amd-smi >/dev/null 2>&1; then
    amd-smi version || true
    amd-smi list || true
  fi
  if command -v rocminfo >/dev/null 2>&1; then
    rocminfo | head -n 60 || true
  fi
} > "$OUT/machine-facts.txt" 2>&1

PIN_NODE="${OMEGA_KFD_NODE:-}"
if [ "$DRY" -eq 1 ]; then
  PIN_NODE="${PIN_NODE:-2}"
  echo "STAGE1_DISCOVER=DRY_PIN_NODE_$PIN_NODE" | tee -a "$OUT/summary.log"
elif [ -z "$PIN_NODE" ]; then
  if [ -e /dev/kfd ]; then
    set +e
    env -i "$HERE/bin/launch-e2-x86" discover > "$OUT/discover.stdout" 2> "$OUT/discover.stderr"
    drc=$?
    set -e
    if [ "$drc" -ne 0 ]; then
      echo "STAGE1_DISCOVER=FAIL rc=$drc (set OMEGA_KFD_NODE=<N> explicitly)" | tee -a "$OUT/summary.log"
      exit 1
    fi
    PIN_NODE=$(sed -n 's/.*OMEGA topology selected node=\([0-9][0-9]*\).*/\1/p' "$OUT/discover.stdout" | head -n 1)
    if [ -z "$PIN_NODE" ]; then
      echo "STAGE1_DISCOVER=FAIL could not parse node from discover.stdout" | tee -a "$OUT/summary.log"
      exit 1
    fi
    echo "STAGE1_DISCOVER=PASS node=$PIN_NODE" | tee -a "$OUT/summary.log"
  else
    echo "STAGE1_DISCOVER=BLOCKED_HARDWARE no /dev/kfd" | tee -a "$OUT/summary.log"
    PIN_NODE=2
  fi
else
  echo "STAGE1_DISCOVER=OPERATOR_PIN node=$PIN_NODE" | tee -a "$OUT/summary.log"
fi

echo "=== Stage 2: x86-64 CPU qual, PCI discovery, and HSACO validation ===" | tee -a "$OUT/summary.log"
if [ "$DRY" -eq 1 ]; then
  set +e
  run_x86 "$HERE/bin/x86linux_qual" > "$OUT/x86linux_qual_default.stdout" 2>&1
  qrc=$?
  set -e
  if [ "$qrc" -ne 3 ]; then
    echo "FAIL x86linux_qual dry default expected exit 3 got $qrc" | tee -a "$OUT/summary.log"
    exit 1
  fi
  run_x86 "$HERE/bin/x86linux_qual" --allow-emulated-selftest > "$OUT/x86linux_qual_selftest.stdout" 2>&1
  grep -q "VERDICT=EMULATED_SELFTEST_PASS" "$OUT/x86linux_qual_selftest.stdout"
  echo "STAGE2_X86LINUX_QUAL=EMULATED_SELFTEST_PASS" | tee -a "$OUT/summary.log"
else
  run_x86 "$HERE/bin/x86linux_qual" > "$OUT/x86linux_qual.stdout" 2>&1
  grep -q "EXEC_CLASS=PHYSICAL_X86_64" "$OUT/x86linux_qual.stdout"
  grep -q "VERDICT=PASS" "$OUT/x86linux_qual.stdout"
  echo "STAGE2_X86LINUX_QUAL=PHYSICAL_X86_64_PASS" | tee -a "$OUT/summary.log"
fi

set +e
run_x86 "$HERE/bin/non_nvidia_qual" > "$OUT/non_nvidia_qual.stdout" 2>&1
nrc=$?
set -e
echo "STAGE2_NON_NVIDIA_QUAL_RC=$nrc" | tee -a "$OUT/summary.log"

for obj in hsaco/vadd.hsaco hsaco/fp8gemv_stream.hsaco hsaco/e2/rmsnorm5120.hsaco hsaco/e2/gdnstate_step.hsaco hsaco/e2/fp8gemv_b128f.hsaco; do
  run_x86 "$HERE/bin/targets" load AMDGPU_HSACO "$HERE/$obj" gfx942 >> "$OUT/targets-load.stdout" 2>&1
done
echo "STAGE2_HSACO_LOAD=PASS count=5" | tee -a "$OUT/summary.log"

echo "=== Stage 3: DRA-523 pin-to-node safety controls & vadd smoke ===" | tee -a "$OUT/summary.log"
expect_ctl() {
  label=$1; want_rc=$2; want_msg=$3; shift 3
  set +e
  out=$("$@" 2>&1)
  rc=$?
  set -e
  printf '%s\n' "$out" > "$OUT/ctl-$label.stdout"
  if [ "$rc" -ne "$want_rc" ] || ! printf '%s' "$out" | grep -Fq "$want_msg"; then
    echo "FAIL ctl $label rc=$rc want=$want_rc" | tee -a "$OUT/summary.log"
    exit 1
  fi
  echo "CTL $label PASS rc=$rc" | tee -a "$OUT/summary.log"
}

expect_ctl "node-unset" 66 "OMEGA refuse topology field=node-unset" \
  env -i run_dummy=0 sh -c 'unset run_dummy; exec "$@"' _ $( [ "$DRY" -eq 1 ] && [ "$(uname -m)" != "x86_64" ] && printf '%s' "$QEMU" ) "$HERE/bin/launch-e2-x86" vadd "$HERE/hsaco/vadd.hsaco" vadd 10000000000

if [ "$DRY" -eq 1 ] && [ "$(uname -m)" != "x86_64" ]; then
  expect_ctl "node-bad"   66 "OMEGA refuse topology field=node-value" env -i OMEGA_KFD_NODE=abc "$QEMU" "$HERE/bin/launch-e2-x86" vadd "$HERE/hsaco/vadd.hsaco" vadd 10000000000
  expect_ctl "node-empty" 66 "OMEGA refuse topology field=node-value" env -i OMEGA_KFD_NODE="" "$QEMU" "$HERE/bin/launch-e2-x86" vadd "$HERE/hsaco/vadd.hsaco" vadd 10000000000
  expect_ctl "vadd-dry"   77 "OMEGA device=absent errno=2" env -i OMEGA_KFD_NODE="$PIN_NODE" "$QEMU" "$HERE/bin/launch-e2-x86" vadd "$HERE/hsaco/vadd.hsaco" vadd 10000000000
  echo "STAGE3_VADD=DRY_ABSENT_KFD_PASS" | tee -a "$OUT/summary.log"
else
  expect_ctl "node-bad"   66 "OMEGA refuse topology field=node-value" env -i OMEGA_KFD_NODE=abc "$HERE/bin/launch-e2-x86" vadd "$HERE/hsaco/vadd.hsaco" vadd 10000000000
  expect_ctl "node-empty" 66 "OMEGA refuse topology field=node-value" env -i OMEGA_KFD_NODE="" "$HERE/bin/launch-e2-x86" vadd "$HERE/hsaco/vadd.hsaco" vadd 10000000000
  if [ -e /dev/kfd ] && [ "$DRY" -eq 0 ]; then
    expect_ctl "vadd-live" 0 "OMEGA vadd=PASS count=256" env -i OMEGA_KFD_NODE="$PIN_NODE" "$HERE/bin/launch-e2-x86" vadd "$HERE/hsaco/vadd.hsaco" vadd 10000000000
    echo "STAGE3_VADD=HARDWARE_PASS node=$PIN_NODE" | tee -a "$OUT/summary.log"
  else
    expect_ctl "vadd-absent" 77 "OMEGA device=absent errno=2" env -i OMEGA_KFD_NODE="$PIN_NODE" "$HERE/bin/launch-e2-x86" vadd "$HERE/hsaco/vadd.hsaco" vadd 10000000000
    echo "STAGE3_VADD=BLOCKED_HARDWARE" | tee -a "$OUT/summary.log"
  fi
fi

echo "=== Stage 4: fp8gemv_stream CPU ref & MI300X hipBLASLt benchmark ===" | tee -a "$OUT/summary.log"
run_x86 "$HERE/bin/fp8gemv_check" > "$OUT/fp8gemv_check.stdout" 2>&1
grep -q "fp8gemv check pass" "$OUT/fp8gemv_check.stdout"
echo "STAGE4_FP8GEMV_CPU_REF=PASS" | tee -a "$OUT/summary.log"

if [ "$DRY" -eq 0 ] && [ -e /dev/kfd ]; then
  HIPCC=$(command -v hipcc || true)
  if [ -z "$HIPCC" ] && [ -x /opt/rocm/bin/hipcc ]; then
    HIPCC=/opt/rocm/bin/hipcc
  fi
  if [ -n "$HIPCC" ]; then
    g++ -O2 -std=c++17 -ffp-contract=off -o "$OUT/plain_ref_test" "$HERE/fp8gemv/plain_ref_test.cpp"
    "$OUT/plain_ref_test" > "$OUT/plain_ref_test.stdout" 2>&1
    if "$HIPCC" -O2 -std=c++17 -ffp-contract=off -o "$OUT/time_fp8gemv" "$HERE/fp8gemv/time_fp8gemv.cpp" -lhipblaslt > "$OUT/hipcc.log" 2>&1; then
      set +e
      "$OUT/time_fp8gemv" "$HERE/hsaco/fp8gemv_stream.hsaco" > "$OUT/fp8gemv_bench.stdout" 2> "$OUT/fp8gemv_bench.stderr"
      frc=$?
      set -e
      if [ "$frc" -eq 0 ]; then
        echo "STAGE4_FP8GEMV_GPU=PASS" | tee -a "$OUT/summary.log"
      else
        echo "STAGE4_FP8GEMV_GPU=FAIL rc=$frc" | tee -a "$OUT/summary.log"
      fi
    else
      echo "STAGE4_FP8GEMV_GPU=BLOCKED_TOOLCHAIN hipcc_link_failed" | tee -a "$OUT/summary.log"
    fi
  else
    echo "STAGE4_FP8GEMV_GPU=BLOCKED_TOOLCHAIN no_hipcc" | tee -a "$OUT/summary.log"
  fi
else
  echo "STAGE4_FP8GEMV_GPU=NOT_RUN dry=$DRY" | tee -a "$OUT/summary.log"
fi

echo "=== Stage 5: Optional E2 vs Baseline full-model interleaved run (DRA-523 + DRA-534 + DRA-601) ===" | tee -a "$OUT/summary.log"
if [ "$DRY" -eq 0 ] && [ -e /dev/kfd ] && [ -n "${AMDSERVE_WEIGHTS:-}" ] && [ -d "${AMDSERVE_WEIGHTS:-}" ]; then
  PROMPT_CSV="${AMDSERVE_PROMPT_CSV:-248045,846,198,7734,264,11346,8627,883,279,3712,314,324,21204,19154,11,494,13437,2942,310,3242,13,248046,198,248045,74455,198,248068,271,248069,271}"
  PLAN_CAP="${AMDSERVE_CAP:-131072}"
  PLAN_NGEN="${AMDSERVE_NGEN:-256}"
  PLAN_PATH="${AMDSERVE_PLAN:-}"
  CTRL_PATH="${AMDSERVE_CONTROL_PLAN:-}"

  if [ -z "$PLAN_PATH" ]; then
    PLAN_PATH="$OUT/real2.plan"
    t0=$(date +%s%N)
    env -i "$HERE/bin/emit-plan-x86" "$AMDSERVE_WEIGHTS" "$PLAN_PATH" "$PLAN_CAP" "$PLAN_NGEN" omega "$PROMPT_CSV" \
      > "$OUT/emit-plan-omega.stdout" 2> "$OUT/emit-plan-omega.stderr"
    t1=$(date +%s%N)
    ms=$(( (t1 - t0) / 1000000 ))
    psha=$(sha256sum "$PLAN_PATH" | awk '{print $1}')
    psz=$(wc -c < "$PLAN_PATH" | tr -d ' ')
    echo "STAGE5_EMIT_PLAN_OMEGA=PASS ms=$ms bytes=$psz sha256=$psha" | tee -a "$OUT/summary.log"
  fi
  if [ -z "$CTRL_PATH" ]; then
    CTRL_PATH="$OUT/real2-controls.plan"
    t0=$(date +%s%N)
    env -i "$HERE/bin/emit-plan-x86" "$AMDSERVE_WEIGHTS" "$CTRL_PATH" "$PLAN_CAP" "$PLAN_NGEN" controls "$PROMPT_CSV" \
      > "$OUT/emit-plan-controls.stdout" 2> "$OUT/emit-plan-controls.stderr"
    t1=$(date +%s%N)
    ms=$(( (t1 - t0) / 1000000 ))
    csha=$(sha256sum "$CTRL_PATH" | awk '{print $1}')
    csz=$(wc -c < "$CTRL_PATH" | tr -d ' ')
    echo "STAGE5_EMIT_PLAN_CONTROLS=PASS ms=$ms bytes=$csz sha256=$csha" | tee -a "$OUT/summary.log"
  fi

  if [ ! -f "$PLAN_PATH" ]; then
    echo "STAGE5_E2=FAIL missing PLAN_PATH=$PLAN_PATH" | tee -a "$OUT/summary.log"
    exit 1
  fi

  KERNELS="argmax_final argmax_part attn256_gate attn256_merge_step attn256_part_step attn256_prep_step bf16gemv2 embed5120_step fp8gemv_b128f gdnconv4_step gdnparams gdnqknorm gdnrmsgate gdnstate_step mlpsilu residual5120 rmsnorm5120 step_advance"
  run_model_arm() {
    arm_mode=$1; plan_file=$2; kdir=$3; out_base=$4
    set -- "$arm_mode" "$plan_file"
    for k in $KERNELS; do
      set -- "$@" "$kdir/$k.hsaco"
    done
    for sf in $(LC_ALL=C ls "$AMDSERVE_WEIGHTS"/*.safetensors | grep -v '/mtp\.safetensors$' | LC_ALL=C sort); do
      set -- "$@" "$sf"
    done
    set -- "$@" 10000000000
    env -i OMEGA_KFD_NODE="$PIN_NODE" "$HERE/bin/launch-e2-x86" "$@" \
      > "$out_base.stdout" 2> "$out_base.stderr"
  }

  # Warmup (E2 plan3)
  run_model_arm plan3 "$PLAN_PATH" "$HERE/hsaco/e2" "$OUT/e2-plan3-warmup"
  # Interleaved 3x E2 (plan3 + hsaco/e2) vs Baseline (plan + hsaco/base), both pinned to OMEGA_KFD_NODE
  for rep in 1 2 3; do
    run_model_arm plan3 "$PLAN_PATH" "$HERE/hsaco/e2" "$OUT/e2-plan3-rep$rep"
    run_model_arm plan  "$PLAN_PATH" "$HERE/hsaco/base" "$OUT/base-plan-rep$rep"
  done
  if [ -n "$CTRL_PATH" ] && [ -f "$CTRL_PATH" ]; then
    run_model_arm plan3 "$CTRL_PATH" "$HERE/hsaco/e2" "$OUT/e2-plan3-control"
  fi

  GOLDEN_IDS="OMEGA_PLAN ids=[2,2732,3986,303,279,11908,25,357,10776,314,436,21204,19154,271,2381,92325,11,279,9117,682,978,2107,21265,725,11848,25882,321,1141,1379,39888,31126,13,1946,20239,279,4118,10685,757,13255,7718,11,53653,69090,1091,11,321,30787,66725,11,66509,599,38589,383,799,314,279,1379,25438,13976,303,3611,3712,25,279,324,55965,13,13065,777,1056,4145,38409,314,9506,11,324,21204,19154,3875,264,18677,4368,314,28069,18204,11,41052,43136,11,321,3611,53113,13,10643,3712,369,264,58170,310,279,50032,12229,310,48827,279,9496,11,39577,494,13437,25250,383,82884,310,25924,11,26606,7143,3106,258,1943,13,271,13962,561,35725,67139,25,6438,321,31860,271,760,7059,314,48559,17199,440,3000,369,430,2235,430,500,2492,3144,4924,13,5546,1518,279,4496,328,75,55965,1,23533,11,13437,82517,1429,5629,57902,321,19820,25250,310,1804,5902,66148,1052,13,733,63490,725,348,64071,51458,11961,279,11482,369,31511,539,279,328,10479,314,279,2274,5734,565,5212,1288,21861,421,49577,25250,998,264,3750,32306,1605,11944,303,279,220,23,337,9018,75887,13,271,10883,11,279,1379,10919,321,28689,25530,324,55965,369,279,2972,3248,240424,314,54248,93868,5617,303,14437,2094,220,17,23,15,75887,2261,279,387,951,273,1667,291,64588,13,43718,383,279,12552,314,84552,428]"
  for rep in 1 2 3; do
    e2_ids=$(grep '^OMEGA_PLAN ids=' "$OUT/e2-plan3-rep$rep.stdout" | tail -n 1)
    bs_ids=$(grep '^OMEGA_PLAN ids=' "$OUT/base-plan-rep$rep.stdout" | tail -n 1)
    if [ "$e2_ids" != "$GOLDEN_IDS" ]; then
      echo "STAGE5_GOLDEN_MATCH=FAIL rep=$rep arm=e2" | tee -a "$OUT/summary.log"
      exit 1
    fi
    if [ "$bs_ids" != "$GOLDEN_IDS" ]; then
      echo "STAGE5_GOLDEN_MATCH=FAIL rep=$rep arm=base" | tee -a "$OUT/summary.log"
      exit 1
    fi
  done
  echo "STAGE5_GOLDEN_MATCH=PASS reps=3 tokens=256" | tee -a "$OUT/summary.log"

  if [ -f "$OUT/e2-plan3-control.stdout" ]; then
    ctl_ids=$(grep '^OMEGA_PLAN ids=' "$OUT/e2-plan3-control.stdout" | tail -n 1)
    if [ -z "$ctl_ids" ] || [ "$ctl_ids" = "$GOLDEN_IDS" ]; then
      echo "STAGE5_CONTROL_CAUGHT=FAIL" | tee -a "$OUT/summary.log"
      exit 1
    fi
    echo "STAGE5_CONTROL_CAUGHT=PASS" | tee -a "$OUT/summary.log"
  fi

  # Remove large generated plan binaries before sealing tarball (hashes already logged above)
  rm -f "$OUT/real2.plan" "$OUT/real2-controls.plan"
  echo "STAGE5_E2_INTERLEAVED=PASS reps=3" | tee -a "$OUT/summary.log"
else
  echo "STAGE5_E2_INTERLEAVED=NOT_RUN reason=dry_or_weights_unset" | tee -a "$OUT/summary.log"
fi

if [ -f "$HERE/MANIFEST.txt" ]; then
  cp "$HERE/MANIFEST.txt" "$OUT/bundle-MANIFEST.txt"
else
  echo "STAGE_PROVENANCE=FAIL bundle MANIFEST.txt missing" | tee -a "$OUT/summary.log"
fi
echo "=== Stage 6: Seal results tarball & SHA256SUMS ===" | tee -a "$OUT/summary.log"
rm -f "$OUT/plain_ref_test" "$OUT/time_fp8gemv"
(cd "$OUT" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort | sed 's|^\./||' | xargs sha256sum > SHA256SUMS)
tar -czf "$HERE/amd-session-a-results.tar.gz" -C "$HERE" results
res_sha=$(sha256sum "$HERE/amd-session-a-results.tar.gz" | awk '{print $1}')
# summary.log is already sealed above, so the digest goes to a sidecar and the console only.
echo "$res_sha  amd-session-a-results.tar.gz" > "$HERE/amd-session-a-results.tar.gz.sha256"
if [ "$DRY" -eq 1 ]; then
  echo "SESSION-A-DRY PASS results=$HERE/amd-session-a-results.tar.gz sha256=$res_sha hardware=NOT_RUN"
else
  echo "SESSION-A COMPLETE results=$HERE/amd-session-a-results.tar.gz sha256=$res_sha"
fi
